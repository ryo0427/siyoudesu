module ApplicationHelper
  # ロード画面に表示するTIPSの候補
  LOADING_TIPS = [
    "不具合は、仕様にすれば直ります。",
    "寝坊は、ログイン時刻の仕様変更です。",
    "三日坊主は、3日分の実績解除です。",
    "二度寝は、睡眠のリトライ機能です。",
    "忘れ物は、次回のアップデートで対応予定です。"
  ].freeze

  # TIPSの候補から、ランダムに1つ選ぶ
  def random_loading_tip
    LOADING_TIPS.sample
  end
end
