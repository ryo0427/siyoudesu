import { Controller } from "@hotwired/stimulus"
import html2canvas from "html2canvas-pro"

// 編集欄に入力した内容を、パッチノートの表示に反映する
export default class extends Controller {
  static targets = ["input", "output", "section", "button", "error", "frame", "card", "downloadButton", "copyImageButton", "copyButton", "shareButton", "shareHint", "sheet", "mobileOutput", "regenerateError", "version"]
  static values = { url: String, shareUrl: String }

  connect() {
    this.update()
    this.resize()
    // Webフォントの読み込みが終わると文字の幅が変わるため、測り直す
    document.fonts.ready.then(() => this.fit())
    // 画像付きで共有できる端末（主にスマートフォン）では、案内文を隠し「画像を共有」を目立たせる
    // それ以外（主にパソコン）では、押す前に読めるよう最初から案内文を出す
    const canShare = this.canShareImage()
    this.shareHintTarget.hidden = canShare
    if (canShare) this.emphasizeShare()
    // 画像をコピーできるパソコンのブラウザだけ、「画像をコピー」を表示し、一番目立たせる
    const canCopy = this.canCopyImage()
    this.copyImageButtonTarget.hidden = !canCopy
    if (canCopy) this.emphasizeCopy()
  }

  // 「画像をダウンロード」と共有ボタンの見た目を入れ替え、共有ボタンを先頭に並べる
  // 共有メニューにはX以外のアプリも出るため、押した結果に合わせて文言を「画像を共有」にする
  emphasizeShare() {
    this.downloadButtonTarget.classList.replace("btn-primary", "btn-secondary")
    this.shareButtonTarget.classList.replace("btn-secondary", "btn-primary")
    this.shareButtonTarget.classList.add("order-first")
    this.shareButtonTarget.textContent = "画像を共有"
  }

  // 「画像をダウンロード」と「画像をコピー」の見た目を入れ替え、「画像をコピー」「Xで共有」の順に先頭へ並べる
  // コピーした画像を、Xの投稿画面に貼り付けてもらうため
  emphasizeCopy() {
    this.downloadButtonTarget.classList.replace("btn-primary", "btn-secondary")
    this.copyImageButtonTarget.classList.replace("btn-secondary", "btn-primary")
    this.copyImageButtonTarget.classList.add("order-first")
    this.shareButtonTarget.classList.add("order-first")
    this.shareHintTarget.textContent = "「画像をコピー」してから「Xで共有」を押すと、投稿に画像を貼り付けられます"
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
        // バージョン番号と日付を、新しいものに変える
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

  // カードをPNG画像にして、ダウンロードする
  async download() {
    this.downloadButtonTarget.disabled = true
    this.errorTarget.textContent = ""

    try {
      // iPhoneのSafariでも保存できるように、画像を一時的なファイル（Blob）にして渡す
      const blob = await this.createImage()
      const url = URL.createObjectURL(blob)

      const link = document.createElement("a")
      link.href = url
      link.download = this.imageFileName()
      link.click()

      // すぐに消すと保存に失敗することがあるため、1分たってから片付ける
      setTimeout(() => URL.revokeObjectURL(url), 60000)
    } catch {
      this.errorTarget.textContent = "画像の作成に失敗しました。もう一度お試しください。"
    } finally {
      this.downloadButtonTarget.disabled = false
    }
  }

  // カードをPNG画像にして、クリップボードにコピーする
  async copyImage() {
    this.copyImageButtonTarget.disabled = true
    this.errorTarget.textContent = ""

    try {
      // Safariは、ボタンを押してすぐにコピーを始めないと断る
      // そのため、画像ができるのを待たずに「あとで画像が入る箱」を先に渡す
      const item = new ClipboardItem({ "image/png": this.createImage() })
      await navigator.clipboard.write([item])

      this.copyImageButtonTarget.textContent = "コピーしました"
      setTimeout(() => {
        this.copyImageButtonTarget.textContent = "画像をコピー"
      }, 2000)
    } catch {
      this.errorTarget.textContent = "画像をコピーできませんでした。もう一度お試しください。"
    } finally {
      this.copyImageButtonTarget.disabled = false
    }
  }

  // カードを、1200×675pxのPNG画像（Blob）にする
  async createImage() {
    const canvas = await html2canvas(this.cardTarget, {
      scale: 1,
      // 画像にするために複製されたページを、描く前に整える
      onclone: async (clonedDocument, card) => {
        await this.waitForStyles(clonedDocument)
        // CSSを読み込めないとカードの幅が変わる。崩れた画像は渡さず、エラーにする
        if (card.offsetWidth !== 1200) throw new Error("CSSを読み込めませんでした")

        // 縮小をやめて、1200×675pxのまま描く
        card.style.transform = "none"
      }
    })

    return new Promise((resolve) => canvas.toBlob(resolve, "image/png"))
  }

  // 複製されたページのCSSとフォントの読み込みを待つ（Safariでは、待たずに画像にされることがあるため）
  async waitForStyles(clonedDocument) {
    const links = [...clonedDocument.querySelectorAll("link[rel='stylesheet']")]

    await Promise.all(links.map((link) => {
      if (link.sheet) return // すでに読み込み済み

      return new Promise((resolve) => {
        link.onload = resolve
        link.onerror = resolve
        // 読み込みが終わらないときに、待ち続けないようにする
        setTimeout(resolve, 5000)
      })
    }))

    await clonedDocument.fonts.ready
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

  // カードの内容を、見出し付きの文章にまとめる（空欄の項目は入れない）
  copyText() {
    const values = this.outputTargets.map((output) => output.textContent.trim())
    const additions = values.slice(2, 4).filter((value) => value !== "")
    const changes = values.slice(4, 7).filter((value) => value !== "")
    const comment = values[7]

    const blocks = [values.slice(0, 2).filter((value) => value !== "").join("\n")]
    if (additions.length > 0) blocks.push(["【機能追加】", ...additions.map((text) => `・${text}`)].join("\n"))
    if (changes.length > 0) blocks.push(["【変更・修正】", ...changes.map((text) => `・${text}`)].join("\n"))
    if (comment !== "") blocks.push(`【開発者コメント】\n${comment}`)

    return blocks.filter((block) => block !== "").join("\n\n")
  }

  // 生成結果をXに共有する
  async share() {
    this.errorTarget.textContent = ""
    const text = this.shareText()

    if (!this.canShareImage()) {
      this.openXIntent(text)
      return
    }

    this.shareButtonTarget.disabled = true
    try {
      const blob = await this.createImage()
      const file = new File([blob], this.imageFileName(), { type: "image/png" })
      await navigator.share({ files: [file], text })
    } catch (error) {
      // 利用者が共有メニューを閉じたときは、エラーにしない
      if (error.name !== "AbortError") {
        this.errorTarget.textContent = "共有できませんでした。もう一度お試しください。"
      }
    } finally {
      this.shareButtonTarget.disabled = false
    }
  }

  // Xの投稿画面を新しいタブで開く
  openXIntent(text) {
    const url = `https://x.com/intent/post?text=${encodeURIComponent(text)}`
    window.open(url, "_blank", "noopener")
  }

  // 画像付きで共有メニューを開ける環境か調べる
  canShareImage() {
    // パソコンは共有メニューにXが出ないことが多いため、スマートフォンなどタッチ操作の端末だけ共有メニューを使う
    if (!window.matchMedia("(pointer: coarse)").matches) return false

    // 画像の中身は空でも、ファイルの種類で判定できる
    const sample = new File([""], "patch-note.png", { type: "image/png" })
    return navigator.canShare?.({ files: [sample] }) === true
  }

  // 画像をクリップボードにコピーできる、パソコンのブラウザか調べる
  canCopyImage() {
    // スマートフォンなどタッチ操作の端末は、共有メニューで画像を渡せるため使わない
    if (window.matchMedia("(pointer: coarse)").matches) return false

    // 画像などをクリップボードに入れる仕組み（ClipboardItem）に対応しているか
    return typeof ClipboardItem !== "undefined" && typeof navigator.clipboard?.write === "function"
  }

  // 共有文を作る（タイトルは編集後の内容を使う。レア版のときは目立つ表記に変える）
  shareText() {
    const title = this.outputTargets[0].textContent.trim()
    const label = this.element.hasAttribute("data-rare") ? "【神アップデート】" : `【${this.element.dataset.version}】`
    return `人生にパッチを適用しました。\n${label}${title}\n#仕様です\n${this.shareUrlValue}`
  }

  // 画像のファイル名を作る（例：仕様です_休日スリープ延長パッチ_Ver.1.2.0.png）
  imageFileName() {
    // ファイル名に使えない文字を「_」に置き換える
    const title = this.outputTargets[0].textContent.trim().replace(/[\\/:*?"<>|]/g, "_")

    if (title === "") return `仕様です_${this.element.dataset.version}.png`
    return `仕様です_${title}_${this.element.dataset.version}.png`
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
