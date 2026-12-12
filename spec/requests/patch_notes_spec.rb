require "rails_helper"

RSpec.describe "パッチノート", type: :request do
  describe "GET /new" do
    it "入力ページが表示される" do
      get new_patch_note_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("出来事を入力する")
    end
  end

  describe "GET /result" do
    it "結果ページに、修正とやり直しの導線が表示される" do
      get result_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("入力内容を修正する", "新しい出来事で作る")
    end
  end

  describe "POST /reset" do
    it "入力ページへ移動する" do
      post reset_path

      expect(response).to redirect_to(new_patch_note_path)
      expect(response).to have_http_status(:see_other)
    end
  end
end
