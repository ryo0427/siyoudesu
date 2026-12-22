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
    before { get new_patch_note_path }

    it "見出しが、入力欄のラベルになっている" do
      expect(response).to have_http_status(:ok)
      label = response.parsed_body.at_css("h1 label")

      expect(label.text).to eq "最近あった出来事や失敗は？"
      expect(label["for"]).to eq "event_input_content"
    end

    it "入力例と、個人情報の注意書きが表示される" do
      expect(response.body).to include("入力例", "個人情報")
    end

    it "入力例は、押すと入力欄に入るボタンになっている（押しても送信はしない）" do
      buttons = response.parsed_body.css("[data-character-counter-target='example']")

      expect(buttons.size).to eq 3
      expect(buttons.map { |button| button["type"] }).to all(eq "button")
      expect(buttons.first["data-character-counter-text-param"]).to eq "休日に14時間寝てしまい、起きたら夕方だった"
      expect(buttons.first["data-action"]).to eq "character-counter#fillExample"
    end

    it "入力欄が空のときに、書き方のヒントが表示される" do
      textarea = response.parsed_body.at_css("textarea")

      expect(textarea["placeholder"]).to include("いつ・何回・どうなったか")
    end

    it "生成中のロード画面がある" do
      loading = response.parsed_body.at_css("[role='status']")

      expect(loading.text).to include("NOW LOADING")
    end

    it "ロード画面に、候補から選んだTIPSと、レア版の確率のTIPSが表示される" do
      tips = response.parsed_body.css("[role='status'] p").map(&:text).select { |text| text.start_with?("TIPS：") }

      expect(tips.size).to eq 2
      expect(ApplicationHelper::LOADING_TIPS).to include(tips.first.delete_prefix("TIPS："))
      expect(tips.last).to eq "TIPS：10%の確率で、神アップデートが配信されます。"
    end

    it "ヘッダーのロゴから、トップページへ戻れる" do
      logo = response.parsed_body.at_css("header a")

      expect(logo.text).to eq "仕様です。"
      expect(logo["href"]).to eq root_path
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

    it "入力エラーの送信は、生成の回数に数えない" do
      store = PatchNotesController.cache_store
      allow(store).to receive(:increment).and_return(1)
      submit("")
      submit("あ" * 141)

      expect(store).not_to have_received(:increment)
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
    it "画像用のカードに、サービス名と生成結果が入っている" do
      submit("休日に14時間寝た")
      get result_path
      card = response.parsed_body.at_css("[data-patch-note-editor-target='card']")

      expect(card.text).to include("UPDATE", "休日限定・超長時間スリープ", "休日の休息効率が向上しました。")
      # 開発者コメントも「仕様です。」なので、サービス名と合わせて2つある
      expect(card.text.scan("仕様です。").size).to eq 2
      expect(response.body).to include("画像をダウンロード")
      expect(response.body).to include("文章をコピー")
      expect(response.body).to include("Xで共有")
    end

    it "入力した出来事を、画像用のカードの外にそのまま表示する" do
      content = "休日に\n<b>14時間</b>寝た"
      submit(content)
      get result_path
      page = response.parsed_body
      heading = page.css("h2").find { |element| element.text == "入力した出来事" }

      expect(heading.parent.at_css("p").text).to eq content
      expect(page.at_css("[data-patch-note-editor-target='card']").text).not_to include("14時間")
      # コピーする文章と共有文は、編集欄の内容から作られる
      expect(page.at_css("details").to_s).not_to include("14時間")
    end

    it "共有文に入れるサービスのURLを、JavaScriptに渡している" do
      submit("休日に14時間寝た")
      get result_path
      editor = response.parsed_body.at_css("[data-controller~='patch-note-editor']")

      expect(editor["data-patch-note-share-url-value"]).to eq "http://www.example.com/"
    end

    it "再生成中に表示するロード画面と、それを表示する親の要素がある" do
      submit("休日に14時間寝た")
      get result_path
      page = response.parsed_body

      expect(page.at_css("[role='status']").text).to include("NOW LOADING")
      expect(page.at_css("[data-controller~='patch-note-editor']")["class"]).to include("group")
    end

    it "スマートフォン用の文字のカードに、画像と同じ順番で生成結果が入っている" do
      submit("休日に14時間寝た")
      get result_path
      page = response.parsed_body
      outputs = page.css("[data-patch-note-editor-target='output']").map { |element| element.text.strip }
      mobile_outputs = page.css("[data-patch-note-editor-target='mobileOutput']").map { |element| element.text.strip }

      expect(mobile_outputs.size).to eq 8
      expect(mobile_outputs).to eq outputs
    end

    it "作り直す3つのボタンに、押すと何が起きるかの説明が付いている" do
      submit("休日に14時間寝た")
      get result_path
      page = response.parsed_body
      heading = page.css("h2").find { |element| element.text == "作り直す" }
      rows = heading.parent.css("> div").map { |row| row.text.squish }

      expect(rows).to eq [
        "同じ出来事で別の文章を作る 出来事はそのままで、AIが文章を考え直します",
        "出来事を書き直す 入力した出来事が残った状態で、入力ページに戻ります",
        "新しい出来事で作る 入力を空にして、最初から作ります"
      ]
      expect(page.css("[data-patch-note-editor-target='regenerateError']").size).to eq 1
    end

    it "編集欄は最初は閉じていて、目的の説明と8つの入力欄が入っている" do
      submit("休日に14時間寝た")
      get result_path
      editor = response.parsed_body.at_css("details")

      expect(editor.key?("open")).to be false
      expect(editor.at_css("summary").text).to include("文章を微調整する")
      expect(editor.text).to include("変えた文字は画像にすぐ反映されます。")
      expect(editor.css("[data-patch-note-editor-target='input']").size).to eq 8
    end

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
      expect(page.css("[data-patch-note-share-target='text']").size).to eq 8
    end

    it "生成結果がなければ、入力ページへ移動する" do
      get result_path

      expect(response).to redirect_to(new_patch_note_path)
    end
  end

  describe "POST /regenerate" do
    let(:new_patch_note) do
      PatchNote.new(
        update_title: "睡眠時間の上限を撤廃",
        summary: "起床処理を見直しました。",
        additions: [],
        changes_and_fixes: [ "起床時刻を夕方に変更しました。" ],
        developer_comment: "想定内の挙動です。"
      )
    end

    it "前回の結果をもとに生成し、新しい結果に置き換える" do
      submit("休日に14時間寝た")
      allow(generator).to receive(:call).and_return(new_patch_note)
      post regenerate_path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["update_title"]).to eq "睡眠時間の上限を撤廃"
      expect(PatchNoteGenerator).to have_received(:new).with("休日に14時間寝た", previous_result: patch_note.to_h)

      get result_path
      expect(response.body).to include("睡眠時間の上限を撤廃")
    end

    it "生成に失敗したら、案内を返して今の結果を残す" do
      submit("休日に14時間寝た")
      allow(generator).to receive(:call).and_raise(PatchNoteGenerator::Error)
      post regenerate_path

      expect(response).to have_http_status(:service_unavailable)
      expect(response.parsed_body["error"]).to include("生成に失敗しました")

      get result_path
      expect(response.body).to include("休日限定・超長時間スリープ")
    end

    it "生成結果がなければ、生成せずに案内を返す" do
      post regenerate_path

      expect(response).to have_http_status(:not_found)
      expect(generator).not_to have_received(:call)
    end

    it "最初の生成と合わせて6回目なら、生成せずに待つように案内する" do
      counts = Hash.new(0)
      allow(PatchNotesController.cache_store).to receive(:increment) { |key, *| counts[key] += 1 }
      submit("休日に14時間寝た")
      5.times { post regenerate_path }

      expect(response).to have_http_status(:too_many_requests)
      expect(response.parsed_body["error"]).to include("1分ほど待ってから")
      expect(generator).to have_received(:call).exactly(5).times
    end
  end

  describe "レア版「神アップデート」" do
    # trueなら必ず当たり、falseなら必ず外れにする
    def set_rare(rare)
      stub_const("PatchNotesController::RARE_RATE", rare ? 1.0 : 0.0)
    end

    def rare_result?
      get result_path
      response.parsed_body.at_css("[data-controller~='patch-note-editor']").key?("data-rare")
    end

    it "確率は10%で、ロード画面の案内と同じになっている" do
      get new_patch_note_path

      expect(PatchNotesController::RARE_RATE).to eq 0.1
      expect(response.body).to include("10%の確率で、神アップデートが配信されます。")
    end

    it "当たると結果ページに印が付き、再読み込みしても変わらない" do
      set_rare(true)
      submit("休日に14時間寝た")
      expect(rare_result?).to be true

      set_rare(false)
      expect(rare_result?).to be true
    end

    it "外れると、結果ページに印が付かない" do
      set_rare(false)
      submit("休日に14時間寝た")

      expect(rare_result?).to be false
    end

    it "再生成でも抽選し、結果をJSONで返して保存する" do
      set_rare(false)
      submit("休日に14時間寝た")
      set_rare(true)
      post regenerate_path

      expect(response.parsed_body["rare"]).to be true
      expect(rare_result?).to be true
    end

    it "再生成に失敗したら、今の当たり外れを残す" do
      set_rare(true)
      submit("休日に14時間寝た")
      set_rare(false)
      allow(generator).to receive(:call).and_raise(PatchNoteGenerator::Error)
      post regenerate_path

      expect(rare_result?).to be true
    end
  end

  describe "バージョン番号と日付" do
    def set_rare(rare)
      stub_const("PatchNotesController::RARE_RATE", rare ? 1.0 : 0.0)
    end

    # 結果ページに表示されている、バージョン番号と日付
    def shown_versions
      get result_path
      response.parsed_body.css("[data-patch-note-editor-target='version']").map(&:text)
    end

    before { set_rare(false) }

    it "最初はVer.1.0.0で、日付は日本時間の生成した日になる" do
      # 日本時間の12月18日の朝8時（イギリス時間ではまだ12月17日）
      travel_to Time.new(2026, 12, 18, 8, 0, 0, "+09:00") do
        submit("休日に14時間寝た")
      end

      expect(shown_versions).to all(eq "Ver.1.0.0（2026.12.18）")
    end

    it "再生成するたびに、真ん中の数字が上がる" do
      submit("休日に14時間寝た")
      2.times { post regenerate_path }

      expect(response.parsed_body["version"]).to eq "Ver.1.2.0"
      expect(shown_versions.first).to start_with("Ver.1.2.0")
    end

    it "神アップデートに当たると、一番左の数字が上がり、真ん中が0に戻る" do
      submit("休日に14時間寝た")
      post regenerate_path
      set_rare(true)
      post regenerate_path

      expect(response.parsed_body["version"]).to eq "Ver.2.0.0"
    end

    it "再生成に失敗したら、番号は変わらない" do
      submit("休日に14時間寝た")
      allow(generator).to receive(:call).and_raise(PatchNoteGenerator::Error)
      post regenerate_path

      expect(shown_versions.first).to start_with("Ver.1.0.0")
    end

    it "入力ページから生成し直すと、Ver.1.0.0に戻る" do
      submit("休日に14時間寝た")
      post regenerate_path
      submit("休日に15時間寝た")

      expect(shown_versions.first).to start_with("Ver.1.0.0")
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
