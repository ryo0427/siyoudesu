import { Controller } from "@hotwired/stimulus"

// 編集欄に入力した内容を、パッチノートの表示に反映する
export default class extends Controller {
  static targets = ["input", "output", "section"]

  connect() {
    this.update()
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
}
