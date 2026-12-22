import { Controller } from "@hotwired/stimulus"

// パッチノートの文章を編集・再生成し、表示に反映する
// 画像・コピー・共有は patch_note_share_controller.js が受け持つ
export default class extends Controller {
  static targets = ["input", "output", "section", "button", "frame", "card", "sheet", "mobileOutput", "regenerateError", "version"]
  static values = { url: String }

  connect() {
    this.update()
    this.resize()
    // Webフォントの読み込みが終わると文字の幅が変わるため、測り直す
    document.fonts.ready.then(() => this.fit())
  }

  // 1200×675pxのカードを、画面の幅に合わせて縮小する
  resize() {
    const scale = this.frameTarget.clientWidth / 1200
    this.cardTarget.style.transform = `scale(${scale})`
  }

  update() {
    this.inputTargets.forEach((input, index) => {
      // 画像用とスマートフォン用の2か所に、同じ内容を反映する
      const outputs = [this.outputTargets[index], this.mobileOutputTargets[index]]
      outputs.forEach((output) => {
        output.textContent = input.value
        output.hidden = input.value.trim() === ""
      })
    })

    // 中身がすべて空なら、見出しごと隠す
    this.sectionTargets.forEach((section) => {
      section.hidden = section.querySelector("li:not([hidden]), p:not([hidden])") === null
    })
    this.fit()
  }

  // 内容が白いカードに収まるまで、文字を1pxずつ小さくする
  fit() {
    for (let size = 26; size >= 12; size--) {
      this.sheetTarget.style.fontSize = `${size}px`
      if (this.sheetTarget.scrollHeight <= this.sheetTarget.clientHeight) break
    }
  }

  // ページを移動せずに、もう一度生成する
  async regenerate() {
    if (this.edited() && !confirm("編集した内容は消えます。別の文章を作りますか？")) return
    this.setLoading(true)
    this.regenerateErrorTarget.textContent = ""

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: { "X-CSRF-Token": document.querySelector("meta[name='csrf-token']").content }
      })
      const result = await response.json()

      if (response.ok) {
        this.replace(result)
        // レア版なら印を付け、違えば外す（見た目は、この印を見てCSSで切り替える）
        this.element.toggleAttribute("data-rare", result.rare)
        // バージョン番号と日付を、新しいものに変える（番号は、画像・共有の側でも使う）
        this.element.dataset.version = result.version
        this.versionTargets.forEach((element) => {
          element.textContent = `${result.version}（${result.released_on}）`
        })
        // ボタンはページの下にあるため、新しい文章が見えるように一番上へ移動する
        window.scrollTo(0, 0)
      } else {
        this.regenerateErrorTarget.textContent = result.error
      }
    } catch {
      this.regenerateErrorTarget.textContent = "再生成に失敗しました。もう一度お試しください。"
    } finally {
      this.setLoading(false)
    }
  }

  // 編集欄の中身を、新しい結果に置き換える（編集欄と同じ順番に並べる）
  replace(result) {
    const texts = [
      result.update_title,
      result.summary,
      result.additions[0],
      result.additions[1],
      result.changes_and_fixes[0],
      result.changes_and_fixes[1],
      result.changes_and_fixes[2],
      result.developer_comment
    ]

    this.inputTargets.forEach((input, index) => {
      input.value = texts[index] ?? ""
      input.defaultValue = input.value
    })
    this.update()
  }

  // 最初に表示した内容から、1つでも変わっていれば「編集した」とみなす
  edited() {
    return this.inputTargets.some((input) => input.value !== input.defaultValue)
  }

  // 生成中は、ボタンと編集欄を使えないようにする
  setLoading(loading) {
    this.buttonTarget.disabled = loading
    this.buttonTarget.textContent = loading ? "生成中…" : "同じ出来事で別の文章を作る"
    this.inputTargets.forEach((input) => {
      input.disabled = loading
    })
    // 入力ページと同じロード画面を表示する（aria-busy="true" の間だけ表示される）
    if (loading) {
      this.element.setAttribute("aria-busy", "true")
    } else {
      this.element.removeAttribute("aria-busy")
    }
  }
}
