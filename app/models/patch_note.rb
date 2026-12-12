# AIが生成したパッチノート。データベースには保存しない
class PatchNote
  include ActiveModel::Model

  # 文章の項目と、最大の文字数
  TEXT_LIMITS = { update_title: 30, summary: 80, developer_comment: 80 }.freeze
  # 箇条書きの項目と、最大の件数
  LIST_LIMITS = { additions: 2, changes_and_fixes: 3 }.freeze
  # 箇条書き1件の、最大の文字数
  ITEM_MAX_LENGTH = 50

  ATTRIBUTES = %w[update_title summary additions changes_and_fixes developer_comment].freeze

  attr_accessor(*ATTRIBUTES)

  validate :texts_must_be_valid
  validate :lists_must_be_valid

  # セッションに保存するため、ハッシュに変える
  def to_h
    ATTRIBUTES.index_with { |name| public_send(name) }
  end

  private

  def texts_must_be_valid
    TEXT_LIMITS.each do |name, max_length|
      errors.add(name, :invalid) unless valid_text?(public_send(name), max_length)
    end
  end

  def lists_must_be_valid
    LIST_LIMITS.each do |name, max_count|
      list = public_send(name)
      valid = list.is_a?(Array) && list.size <= max_count && list.all? { |item| valid_text?(item, ITEM_MAX_LENGTH) }

      errors.add(name, :invalid) unless valid
    end
  end

  def valid_text?(text, max_length)
    text.is_a?(String) && text.present? && text.length <= max_length
  end
end
