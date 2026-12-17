class PatchNotesController < ApplicationController
  # レア版「神アップデート」が出る確率（0.1 = 10%）
  RARE_RATE = 0.1

  # 入力エラーを回数制限に数えないよう、rate_limitより先にチェックする
  before_action :validate_event_input, only: :create
  rate_limit to: 5, within: 1.minute, only: [ :create, :regenerate ], by: -> { client_ip }, with: -> {
    render_too_many_requests }
  def new
    @event_input = EventInput.new(content: session[:event_content])
  end

  def create
    patch_note = PatchNoteGenerator.new(@event_input.content).call
    session[:event_content] = @event_input.content
    session[:patch_note] = patch_note.to_h
    session[:rare] = draw_rare
    redirect_to result_path, status: :see_other
  rescue PatchNoteGenerator::Error => e
    Rails.logger.error("#{e.class}: #{e.message}")
    flash.now[:alert] = generation_error_message(e)
    render :new, status: :service_unavailable
  end

  def show
    return redirect_to new_patch_note_path if session[:patch_note].blank?

    @patch_note = PatchNote.new(session[:patch_note])
    @event_content = session[:event_content]
    @rare = session[:rare]
  end

  # 画面を移動せずに結果を置き換えるため、HTMLではなくJSONを返す
  def regenerate
    return render json: { error: "生成結果が見つかりません。入力ページからやり直してください。" }, status: :not_found if session[:patch_note].blank?

    patch_note = PatchNoteGenerator.new(session[:event_content], previous_result: session[:patch_note]).call
    session[:patch_note] = patch_note.to_h
    session[:rare] = draw_rare
    render json: patch_note.to_h.merge(rare: session[:rare])
  rescue PatchNoteGenerator::Error => e
    Rails.logger.error("#{e.class}: #{e.message}")
    render json: { error: generation_error_message(e) }, status: :service_unavailable
  end

  def reset
    reset_session
    redirect_to new_patch_note_path, status: :see_other
  end

  private

  # レア版「神アップデート」に当たったかを、trueかfalseで返す
  def draw_rare
    rand < RARE_RATE
  end

  def validate_event_input
    @event_input = EventInput.new(event_input_params)
    render :new, status: :unprocessable_content if @event_input.invalid?
  end

  def event_input_params
    params.expect(event_input: [ :content ])
  end

  # Renderでは利用者との間にCloudflareが入るため、Cloudflareが伝える利用者のIPアドレスを使う
  def client_ip
    request.headers["CF-Connecting-IP"].presence || request.remote_ip
  end

  def render_too_many_requests
    message = "続けて生成できる回数を超えました。1分ほど待ってから、もう一度お試しください。"
    return render json: { error: message }, status: :too_many_requests if action_name == "regenerate"

    @event_input = EventInput.new(event_input_params)
    flash.now[:alert] = message
    render :new, status: :too_many_requests
  end

  def generation_error_message(error)
    case error
    when PatchNoteGenerator::RateLimitError
      "ただいま混み合っています。少し時間をおいて、もう一度お試しください。"
    when PatchNoteGenerator::QuotaError
      "現在、パッチノートを生成できません。"
    else
      "パッチノートの生成に失敗しました。もう一度お試しください。"
    end
  end
end
