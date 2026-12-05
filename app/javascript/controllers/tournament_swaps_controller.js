import { Controller } from "@hotwired/stimulus"

// Adds missing player / surrogate dropdown pairs and keeps each choice unique across rows
export default class extends Controller {
  static targets = ["rows", "template", "row"]

  add(event) {
    event.preventDefault()
    this.rowsTarget.append(this.templateTarget.content.cloneNode(true))
    this.rowsTarget.querySelectorAll("select").forEach((select) => (select.disabled = false))
    this.sync()
  }

  // Hide options already picked in another row
  sync() {
    const selects = Array.from(this.rowsTarget.querySelectorAll("select"))
    selects.forEach((select) => {
      const taken = selects
        .filter((other) => other !== select && other.name === select.name)
        .map((other) => other.value)
      Array.from(select.options).forEach((option) => {
        option.hidden = option.value !== "" && taken.includes(option.value)
      })
    })
  }
}
