import { Controller } from "@hotwired/stimulus"

// 入力中の文字数を表示し、上限を超えたら赤くする
export default class extends Controller {
  static targets = ["input", "count"]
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
}
