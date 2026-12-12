require "rails_helper"

RSpec.describe "パッチノート", type: :request do
  let(:patch_note) do
    PatchNote.new(
      update_title: "休日限定・超長時間スリープ",
      summary: "休日の休息効率が向上しました。",
      additions: [ "長時間スリープ機能を追加しました。" ],
      changes_and_fixes: [],
      developer_comment: "仕様です。"
    )
  end
  let(:generator) { instance_double(PatchNoteGenerator, call: patch_note) }

  # 本物のAPIを呼ばないように、偽物の生成係を使う
  before do
    allow(PatchNoteGenerator).to receive(:new).and_return(generator)
  end

  def submit(content)
    post new_patch_note_path, params: { event_input: { content: content } }
  end

  describe "GET /new" do
    it "入力ページが表示される" do
      get new_patch_note_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("出来事を入力する")
    end
  end

  describe "POST /new" do
    it "生成に成功したら、結果ページに表示する" do
      submit("休日に14時間寝た")
      expect(response).to redirect_to(result_path)

      follow_redirect!
      expect(response.body).to include("休日限定・超長時間スリープ", "長時間スリープ機能を追加しました。", "仕様です。")
    end

    it "入力内容が、入力ページに戻っても残る" do
      submit("休日に14時間寝た")
      get new_patch_note_path

      expect(response.body).to include("休日に14時間寝た")
    end

    it "空欄なら、生成せずにエラーを表示する" do
      submit("")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("出来事を入力してください")
      expect(generator).not_to have_received(:call)
    end

    it "140文字を超えたら、エラーを表示して入力した文章を残す" do
      content = "あ" * 141
      submit(content)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("140文字以内で入力してください", content)
    end

    it "生成に失敗したら、案内を表示して入力した文章を残す" do
      allow(generator).to receive(:call).and_raise(PatchNoteGenerator::Error)
      submit("休日に14時間寝た")

      expect(response).to have_http_status(:service_unavailable)
      expect(response.body).to include("生成に失敗しました", "休日に14時間寝た")
    end

    it "利用制限なら、時間をおくように案内する" do
      allow(generator).to receive(:call).and_raise(PatchNoteGenerator::RateLimitError)
      submit("休日に14時間寝た")

      expect(response.body).to include("少し時間をおいて")
    end

    it "残高不足なら、生成できないことを案内する" do
      allow(generator).to receive(:call).and_raise(PatchNoteGenerator::QuotaError)
      submit("休日に14時間寝た")

      expect(response.body).to include("現在、パッチノートを生成できません")
    end

    it "1分間に6回目の送信なら、生成せずに待つように案内する" do
      allow(PatchNotesController.cache_store).to receive(:increment).and_return(6)
      submit("休日に14時間寝た")

      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("1分ほど待ってから", "休日に14時間寝た")
      expect(generator).not_to have_received(:call)
    end

    it "生成の回数を、中継サーバーではなく利用者のIPアドレスごとに数える" do
      store = PatchNotesController.cache_store
      allow(store).to receive(:increment).and_return(1)
      post new_patch_note_path,
        params: { event_input: { content: "休日に14時間寝た" } },
        headers: { "CF-Connecting-IP" => "203.0.113.25", "X-Forwarded-For" => "203.0.113.25, 198.51.100.1" }

      expect(store).to have_received(:increment).with(a_string_ending_with(":203.0.113.25"), any_args)
    end

    it "入力も結果も上限いっぱいでも、セッションに保存できる" do
      longest = PatchNote.new(
        update_title: "あ" * 30,
        summary: "あ" * 80,
        additions: [ "あ" * 50 ] * 2,
        changes_and_fixes: [ "あ" * 50 ] * 3,
        developer_comment: "あ" * 80
      )
      allow(generator).to receive(:call).and_return(longest)
      submit("😀" * 140)

      expect(response).to redirect_to(result_path)
    end
  end

  describe "GET /result" do
    it "8つの編集欄に、生成結果が入っている" do
      submit("休日に14時間寝た")
      get result_path
      page = response.parsed_body

      expect(page.at_css("#update_title")["value"]).to eq "休日限定・超長時間スリープ"
      expect(page.at_css("#summary").text.strip).to eq "休日の休息効率が向上しました。"
      expect(page.at_css("#addition_1")["value"]).to eq "長時間スリープ機能を追加しました。"
      expect(page.at_css("#developer_comment").text.strip).to eq "仕様です。"
    end

    it "AIが出力しなかった枠は、空欄で表示する" do
      submit("休日に14時間寝た")
      get result_path
      page = response.parsed_body

      [ "#addition_2", "#change_1", "#change_2", "#change_3" ].each do |id|
        expect(page.at_css(id)["value"]).to be_blank
      end
    end

    it "編集欄と、反映先の数がそろっている" do
      submit("休日に14時間寝た")
      get result_path
      page = response.parsed_body

      expect(page.css("[data-patch-note-editor-target='input']").size).to eq 8
      expect(page.css("[data-patch-note-editor-target='output']").size).to eq 8
    end

    it "生成結果がなければ、入力ページへ移動する" do
      get result_path

      expect(response).to redirect_to(new_patch_note_path)
    end
  end

  describe "POST /reset" do
    it "入力内容と生成結果が消える" do
      submit("休日に14時間寝た")
      post reset_path
      expect(response).to redirect_to(new_patch_note_path)

      follow_redirect!
      expect(response.body).not_to include("休日に14時間寝た")

      get result_path
      expect(response).to redirect_to(new_patch_note_path)
    end
  end
end
