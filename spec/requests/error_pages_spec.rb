require "rails_helper"

RSpec.describe "エラーページ", type: :request do
  {
    "400" => "リクエストを読み取れませんでした",
    "404" => "このページは未実装です",
    "406-unsupported-browser" => "お使いのブラウザには対応していません",
    "422" => "操作を完了できませんでした",
    "500" => "予期しない不具合が発生しました"
  }.each do |file_name, heading|
    it "#{file_name}のページに、日本語の見出しとトップページへのリンクがある" do
      get "/#{file_name}.html"
      page = response.parsed_body

      expect(page.at_css("title").text).to eq "#{heading} | 仕様です。"
      expect(page.at_css("h1").text).to eq heading
      expect(page.at_css("a.button")["href"]).to eq root_path
    end
  end
end
