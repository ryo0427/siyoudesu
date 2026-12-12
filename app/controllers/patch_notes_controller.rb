class PatchNotesController < ApplicationController
  rate_limit to: 5, within: 1.minute, only: :create, by: -> { client_ip }, with: -> {
    render_too_many_requests }
  def new
    @event_input = EventInput.new(content: session[:event_content])
  end

  def create
    @event_input = EventInput.new(event_input_params)
    return render :new, status: :unprocessable_content if @event_input.invalid?

    session[:event_content] = @event_input.content
    session[:patch_note] = PatchNoteGenerator.new(@event_input.content).call.to_h
    redirect_to result_path, status: :see_other
  rescue PatchNoteGenerator::Error => e
    Rails.logger.error("#{e.class}: #{e.message}")
    flash.now[:alert] = generation_error_message(e)
    render :new, status: :service_unavailable
  end

  def show
    return redirect_to new_patch_note_path if session[:patch_note].blank?

    @patch_note = PatchNote.new(session[:patch_note])
  end

  def reset
    reset_session
    redirect_to new_patch_note_path, status: :see_other
  end

  private

  def event_input_params
    params.expect(event_input: [ :content ])
  end

  # Renderでは利用者との間にCloudflareが入るため、Cloudflareが伝える利用者のIPアドレスを使う
  def client_ip
    request.headers["CF-Connecting-IP"].presence || request.remote_ip
  end

  def render_too_many_requests
    @event_input = EventInput.new(event_input_params)
    flash.now[:alert] = "続けて生成できる回数を超えました。1分ほど待ってから、もう一度お試しください。"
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
