require "rails_helper"

RSpec.describe PatchNoteGenerator do
  # 本物のAPIには通信しない、偽物のクライアントを使う
  let(:client) { instance_double(OpenAI::Client) }

  before do
    allow(OpenAI::Client).to receive(:new).and_return(client)
  end

  def stub_content(content)
    allow(client).to receive(:chat).and_return({ "choices" => [ { "message" => { "content" => content } } ] })
  end

  def stub_rate_limit(code)
    error = Faraday::TooManyRequestsError.new("429", { body: { "error" => { "code" => code } } })
    allow(client).to receive(:chat).and_raise(error)
  end

  def generate
    PatchNoteGenerator.new("休日に14時間寝た").call
  end

  it "AIが返したJSONを、ハッシュにして返す" do
    stub_content('{ "update_title": "休日限定・超長時間スリープ" }')

    expect(generate).to eq({ "update_title" => "休日限定・超長時間スリープ" })
  end

  it "入力された出来事を、AIに渡す" do
    stub_content("{}")
    generate

    expect(client).to have_received(:chat) do |parameters:|
      expect(parameters[:messages].last[:content]).to include("休日に14時間寝た")
    end
  end

  it "JSONとして読めない文章なら、エラーにする" do
    stub_content('{ "update_title": "休日限')

    expect { generate }.to raise_error(PatchNoteGenerator::Error)
  end

  it "文章が空なら、エラーにする" do
    stub_content(nil)

    expect { generate }.to raise_error(PatchNoteGenerator::Error)
  end

  it "利用制限なら、RateLimitErrorにする" do
    stub_rate_limit("rate_limit_exceeded")

    expect { generate }.to raise_error(PatchNoteGenerator::RateLimitError)
  end

  it "残高不足なら、QuotaErrorにする" do
    stub_rate_limit("insufficient_quota")

    expect { generate }.to raise_error(PatchNoteGenerator::QuotaError)
  end

  it "時間切れなら、エラーにする" do
    allow(client).to receive(:chat).and_raise(Faraday::TimeoutError)

    expect { generate }.to raise_error(PatchNoteGenerator::Error, /TimeoutError/)
  end
end
