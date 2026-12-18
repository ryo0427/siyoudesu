import { Controller } from "@hotwired/stimulus"

// 入力中の文字数を表示し、上限を超えたら赤くする。入力例を押すと、入力欄に入れる
export default class extends Controller {
  static targets = ["input", "count", "example"]
  static values = { max: Number }

  connect() {
    this.update()
  }

  update() {
    // 絵文字も1文字と数えるため、1文字ずつの配列にしてから数える
    const length = [...this.inputTarget.value].length

    this.countTarget.textContent = `${length} / ${this.maxValue}文字`
    this.countTarget.classList.toggle("text-red-600", length > this.maxValue)
  }

  // 入力例の文章を、入力欄に入れる（自分で書いた文章があるときは、確認してから置き換える）
  fillExample(event) {
    const current = this.inputTarget.value.trim()
    const examples = this.exampleTargets.map((button) => button.dataset.characterCounterTextParam)
    const written = current !== "" && !examples.includes(current)

    if (written && !confirm("書いた文章を、入力例に置き換えますか？")) return

    this.inputTarget.value = event.params.text
    this.update()
  }
}
