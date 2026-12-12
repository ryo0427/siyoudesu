require "rails_helper"

RSpec.describe "パッチノート", type: :request do
  describe "GET /new" do
    it "入力ページが表示される" do
      get new_patch_note_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("出来事を入力する")
    end
  end

  describe "POST /new" do
    it "正しい入力なら、結果ページへ移動する" do
      post new_patch_note_path, params: { event_input: { content: "休日に14時間寝た" } }

      expect(response).to redirect_to(result_path)
    end

    it "入力内容が、入力ページに戻っても残る" do
      post new_patch_note_path, params: { event_input: { content: "休日に14時間寝た" } }
      get new_patch_note_path

      expect(response.body).to include("休日に14時間寝た")
    end

    it "空欄なら、エラーを表示する" do
      post new_patch_note_path, params: { event_input: { content: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("出来事を入力してください")
    end

    it "140文字を超えたら、エラーを表示して入力した文章を残す" do
      content = "あ" * 141
      post new_patch_note_path, params: { event_input: { content: content } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("140文字以内で入力してください", content)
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
    it "入力内容が消える" do
      post new_patch_note_path, params: { event_input: { content: "休日に14時間寝た" } }
      post reset_path
      get new_patch_note_path

      expect(response.body).not_to include("休日に14時間寝た")
    end
  end
end
