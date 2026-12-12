# 利用者が入力した出来事。データベースには保存しない
class EventInput
  include ActiveModel::Model
  include ActiveModel::Attributes
  include ActiveModel::Attributes::Normalization

  MAX_LENGTH = 140

  attribute :content, :string

  # 改行を1文字として数えるため、\r\n を \n にそろえる
  normalizes :content, with: ->(content) { content.gsub("\r\n", "\n") }

  validates :content, presence: { message: "出来事を入力してください" }
  validates :content, length: { maximum: MAX_LENGTH, message: "%{count}文字以内で入力してください" }
end
