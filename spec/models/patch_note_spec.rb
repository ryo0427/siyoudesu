require "rails_helper"

RSpec.describe PatchNote do
  # 正しいパッチノートを作る。引数で渡した項目だけを変えられる
  def build_patch_note(**changes)
    PatchNote.new(
      update_title: "あ" * 30,
      summary: "あ" * 80,
      additions: [ "あ" * 50 ] * 2,
      changes_and_fixes: [ "あ" * 50 ] * 3,
      developer_comment: "あ" * 80,
      **changes
    )
  end

  it "すべての項目が上限ちょうどなら有効" do
    expect(build_patch_note).to be_valid
  end

  it "箇条書きが空の配列でも有効" do
    expect(build_patch_note(additions: [], changes_and_fixes: [])).to be_valid
  end

  it "文章の項目が上限を超えたら無効" do
    expect(build_patch_note(update_title: "あ" * 31)).to be_invalid
    expect(build_patch_note(summary: "あ" * 81)).to be_invalid
    expect(build_patch_note(developer_comment: "あ" * 81)).to be_invalid
  end

  it "箇条書きの件数が上限を超えたら無効" do
    expect(build_patch_note(additions: [ "あ" ] * 3)).to be_invalid
    expect(build_patch_note(changes_and_fixes: [ "あ" ] * 4)).to be_invalid
  end

  it "箇条書きの1件が上限を超えたら無効" do
    expect(build_patch_note(additions: [ "あ" * 51 ])).to be_invalid
  end

  it "項目が足りなければ無効" do
    expect(build_patch_note(summary: nil)).to be_invalid
    expect(build_patch_note(additions: nil)).to be_invalid
  end

  it "型が違えば無効" do
    expect(build_patch_note(update_title: 123)).to be_invalid
    expect(build_patch_note(additions: "機能を追加しました")).to be_invalid
    expect(build_patch_note(additions: [ 123 ])).to be_invalid
  end
end
