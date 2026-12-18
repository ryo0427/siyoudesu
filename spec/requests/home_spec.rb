require "rails_helper"

RSpec.describe "トップページ", type: :request do
  describe "GET /" do
    before { get root_path }

    it "タイトル画面に、サービス名・サブタイトル・キャッチコピーが表示される" do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("仕様です。", "LIFE PATCH NOTE GENERATOR", "あなたの人生の不具合、仕様にします。")
    end

    it "はじめるボタンが、タイトル画面とページの最後の2か所にある" do
      buttons = response.parsed_body.css("form[action='#{reset_path}'] button")

      expect(buttons.size).to eq 2
      expect(buttons.map(&:text)).to all(include("はじめる"))
    end

    it "利用方法の3ステップが表示される" do
      steps = response.parsed_body.css("ol li")

      expect(steps.size).to eq 3
      expect(steps.text).to include("STEP 1", "STEP 2", "STEP 3")
    end

    it "生成サンプルが、パッチノートの形で表示される" do
      expect(response.body).to include("生成サンプル", "機能追加", "変更・修正", "開発者コメント")
    end

    it "面白さが早く伝わるよう、生成サンプルをあそびかたより上に置く" do
      headings = response.parsed_body.css("main h2").map(&:text)

      expect(headings).to eq [ "どんなサービス？", "生成サンプル", "あそびかた" ]
    end

    it "タイトル画面と重複するため、ヘッダーを表示しない" do
      expect(response.parsed_body.css("header")).to be_empty
    end


    it "URLを共有したときのカード（OGP）の情報があり、画像のファイルもある" do
      page = response.parsed_body

      expect(page.at_css("meta[property='og:title']")["content"]).to include("仕様です。")
      expect(page.at_css("meta[property='og:image']")["content"]).to eq "http://www.example.com/ogp.png"
      expect(page.at_css("meta[name='twitter:card']")["content"]).to eq "summary_large_image"
      expect(Rails.public_path.join("ogp.png")).to exist
    end

    it "フッターに、利用規約とプライバシーポリシーへのリンクがある" do
      links = response.parsed_body.css("footer a").map { |link| link["href"] }

      expect(links).to include(terms_path, privacy_path)
    end
  end
end
