require "rails_helper"

RSpec.describe "ヘルスチェック", type: :request do
  describe "GET /up" do
    it "正常に応答する" do
      get "/up"

      expect(response).to have_http_status(:ok)
    end
  end
end
