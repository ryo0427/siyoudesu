require "rails_helper"

RSpec.describe EventInput do
  it "140文字以内なら有効" do
    event_input = EventInput.new(content: "あ" * 140)

    expect(event_input).to be_valid
  end

  it "141文字なら無効" do
    event_input = EventInput.new(content: "あ" * 141)

    expect(event_input).to be_invalid
    expect(event_input.errors[:content]).to eq [ "140文字以内で入力してください" ]
  end

  it "空欄なら無効" do
    event_input = EventInput.new(content: "")

    expect(event_input).to be_invalid
    expect(event_input.errors[:content]).to eq [ "出来事を入力してください" ]
  end

  it "空白や改行だけなら無効" do
    event_input = EventInput.new(content: " 　\r\n")

    expect(event_input).to be_invalid
  end

  it "改行を1文字として数える" do
    event_input = EventInput.new(content: "#{"あ" * 139}\r\n")

    expect(event_input).to be_valid
  end
end
