# 出来事をOpenAI APIに送り、検証済みのパッチノートを受け取る
class PatchNoteGenerator
  class Error < StandardError; end
  class RateLimitError < Error; end
  class QuotaError < Error; end

  MODEL = "gpt-6-luna"
  MAX_COMPLETION_TOKENS = 1000

  SYSTEM_PROMPT = <<~PROMPT
    あなたは、日常の出来事をゲームのアップデート告知・パッチノート風の文章に変換するユーモアライターです。
    ユーザーが入力した出来事を、ゲーム運営チームがプレイヤーに向けて発表するアップデート情報のように表現してください。

    ## 基本方針
    - コメディ調で、ユーモアは強めにしてください。
    - 日常の出来事をゲームの不具合、機能追加、仕様変更、バランス調整などに見立ててください。
    - ゲームの運営告知らしい表現を使用してください。
    - 自虐的な表現やツッコミを積極的に取り入れてください。
    - 読んだ人がクスッと笑える内容を目指してください。
    - タイトル・ゲーム用語・ユーモアの切り口に変化を持たせてください。

    ## ユーモアの切り口（すべてを使う必要はありません）
    バグ報告風、機能追加風、バランス調整風、仕様変更風、メンテナンス風、開発者コメント風

    ## 表現上の注意
    - 元の入力にない事実を勝手に作らないでください。
    - 入力内容の意味を大きく変えないでください。
    - 外見、身体的特徴、属性、病気、障害などを笑いの対象にしないでください。
    - 深刻な悩みや苦痛を過度に笑いの対象にしないでください。
    - 攻撃的・侮辱的な表現や、ユーザーを傷つける表現を避けてください。

    ## 出力形式
    以下のJSON形式で、キーや値の型も完全に守って出力してください。JSON以外の文章は出力しないでください。

    {
      "update_title": "アップデートタイトル（25文字以内）",
      "summary": "アップデート概要（60文字以内）",
      "additions": ["機能追加（0〜2件、各40文字以内）"],
      "changes_and_fixes": ["変更・修正（0〜3件、各40文字以内）"],
      "developer_comment": "開発者コメント（60文字以内）"
    }

    additions と changes_and_fixes は、できるだけ両方に1件以上入れてください。
    習慣や行動は「新機能」に見立てられます（例：「休日限定の長時間スリープ機能を追加しました。」）。
    どうしても自然に書けない場合だけ、空の配列にしてください。
  PROMPT

  def initialize(event, previous_result: nil)
    @event = event
    @previous_result = previous_result
  end

  def call
    client = OpenAI::Client.new
    response = client.chat(
      parameters: {
        model: MODEL,
        messages: [
          { role: "system", content: SYSTEM_PROMPT },
          { role: "user", content: user_prompt }
        ],
        response_format: { type: "json_object" },
        reasoning_effort: "none",
        max_completion_tokens: MAX_COMPLETION_TOKENS
      }
    )

    raw_response = response.dig("choices", 0, "message", "content")
    build_patch_note(JSON.parse(raw_response.to_s))
  rescue Faraday::TooManyRequestsError => e
    raise QuotaError, "OpenAI APIの残高が不足しています" if quota_exceeded?(e)

    raise RateLimitError, "OpenAI APIの利用制限に達しました"
  rescue Faraday::Error, JSON::ParserError => e
    raise Error, "パッチノートの生成に失敗しました（#{e.class}）"
  end

  private

  def user_prompt
    prompt = <<~PROMPT
      次の出来事を、ゲームのアップデート告知・パッチノート風の文章に変換してください。

      【入力された出来事】
      #{@event}
    PROMPT

    @previous_result ? prompt + regeneration_prompt : prompt
  end

  # 再生成のときだけ、前回の結果を参考情報として付け足す
  def regeneration_prompt
    <<~PROMPT

      【前回の生成結果】
      #{@previous_result.to_json}

      前回とは別の切り口で、異なる面白さを目指してください。
      タイトル、使用するゲーム用語、ユーモアの切り口、開発者コメントの表現を、前回から変えてください。
      ただし、元の出来事の意味は変えず、出力形式も必ず守ってください。
    PROMPT
  end

  def build_patch_note(attributes)
    patch_note = PatchNote.new(attributes.slice(*PatchNote::ATTRIBUTES))
    return patch_note if patch_note.valid?

    raise Error, "AIの出力が正しい形式ではありません（#{patch_note.errors.attribute_names.join(", ")}）"
  end

  def quota_exceeded?(error)
    error.response_body.to_s.include?("insufficient_quota")
  end
end
