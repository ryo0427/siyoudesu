import { Controller } from "@hotwired/stimulus"
import html2canvas from "html2canvas-pro"

// 編集欄に入力した内容を、パッチノートの表示に反映する
export default class extends Controller {
  static targets = ["input", "output", "section", "button", "error", "frame", "card", "downloadButton", "copyButton"]
  static values = { url: String }

  connect() {
    this.update()
    this.resize()
  }

  // 1200×675pxのカードを、画面の幅に合わせて縮小する
  resize() {
    const scale = this.frameTarget.clientWidth / 1200
    this.cardTarget.style.transform = `scale(${scale})`
  }

  update() {
    this.inputTargets.forEach((input, index) => {
      const output = this.outputTargets[index]
      output.textContent = input.value
      output.hidden = input.value.trim() === ""
    })

    // 中身がすべて空なら、見出しごと隠す
    this.sectionTargets.forEach((section) => {
      section.hidden = section.querySelector("li:not([hidden]), p:not([hidden])") === null
    })
  }

  // ページを移動せずに、もう一度生成する
  async regenerate() {
    if (this.edited() && !confirm("編集した内容は消えます。もう一度生成しますか？")) return
    this.setLoading(true)
    this.errorTarget.textContent = ""

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: { "X-CSRF-Token": document.querySelector("meta[name='csrf-token']").content }
      })
      const result = await response.json()

      if (response.ok) {
        this.replace(result)
      } else {
        this.errorTarget.textContent = result.error
      }
    } catch {
      this.errorTarget.textContent = "再生成に失敗しました。もう一度お試しください。"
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

  // カードをPNG画像にして、ダウンロードする
  async download() {
    this.downloadButtonTarget.disabled = true
    this.errorTarget.textContent = ""

    try {
      const canvas = await html2canvas(this.cardTarget, {
        scale: 1,
        // 画像にするときは縮小をやめて、1200×675pxのまま描く
        onclone: (_document, card) => {
          card.style.transform = "none"
        }
      })

      // iPhoneのSafariでも保存できるように、画像を一時的なファイル（Blob）にして渡す
      const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"))
      const url = URL.createObjectURL(blob)

      const link = document.createElement("a")
      link.href = url
      link.download = "patch-note.png"
      link.click()

      // すぐに消すと保存に失敗することがあるため、1分たってから片付ける
      setTimeout(() => URL.revokeObjectURL(url), 60000)
    } catch {
      this.errorTarget.textContent = "画像の作成に失敗しました。もう一度お試しください。"
    } finally {
      this.downloadButtonTarget.disabled = false
    }
  }

  // 編集後の内容を、文章としてコピーする
  async copy() {
    this.errorTarget.textContent = ""

    try {
      await navigator.clipboard.writeText(this.copyText())
      this.copyButtonTarget.textContent = "コピーしました"
      setTimeout(() => {
        this.copyButtonTarget.textContent = "文章をコピー"
      }, 2000)
    } catch {
      this.errorTarget.textContent = "コピーできませんでした。もう一度お試しください。"
    }
  }

  // 編集欄の内容を、見出し付きの文章にまとめる（空欄の項目は入れない）
  copyText() {
    const values = this.inputTargets.map((input) => input.value.trim())
    const additions = values.slice(2, 4).filter((value) => value !== "")
    const changes = values.slice(4, 7).filter((value) => value !== "")
    const comment = values[7]

    const blocks = [values.slice(0, 2).filter((value) => value !== "").join("\n")]
    if (additions.length > 0) blocks.push(["【機能追加】", ...additions.map((text) => `・${text}`)].join("\n"))
    if (changes.length > 0) blocks.push(["【変更・修正】", ...changes.map((text) => `・${text}`)].join("\n"))
    if (comment !== "") blocks.push(`【開発者コメント】\n${comment}`)

    return blocks.filter((block) => block !== "").join("\n\n")
  }

  // 最初に表示した内容から、1つでも変わっていれば「編集した」とみなす
  edited() {
    return this.inputTargets.some((input) => input.value !== input.defaultValue)
  }

  // 生成中は、ボタンと編集欄を使えないようにする
  setLoading(loading) {
    this.buttonTarget.disabled = loading
    this.buttonTarget.textContent = loading ? "生成中…" : "もう一度生成する"
    this.inputTargets.forEach((input) => {
      input.disabled = loading
    })
  }
}
