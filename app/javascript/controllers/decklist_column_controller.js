import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

// Reloads the stats panel once the decklist settles, but only if it has been opened
let metricsTimer = null
function refreshMetrics() {
  clearTimeout(metricsTimer)
  metricsTimer = setTimeout(() => {
    const frame = document.getElementById("decklist_metrics")
    if (frame?.complete) frame.reload()
  }, 200)
}

// One decklist column. Cards can be dragged between all columns; every column whose
// contents change saves its full ordered list.
export default class extends Controller {
  static values = { url: String, zone: String, column: Number }

  connect() {
    this.sortable = Sortable.create(this.element, {
      group: "decklist",
      animation: 150,
      ghostClass: "sortable-ghost",
      onSort: this.save.bind(this),
    })
    // Keeps the counts right when a card is removed from the page (e.g. taken out of the queue).
    this.observer = new MutationObserver(() => this.updateCounts())
    this.observer.observe(this.element, { childList: true })
    // Adding or removing a card re-renders the whole decklist, so recount when columns connect
    this.updateCounts()
    refreshMetrics()
  }

  disconnect() {
    this.observer?.disconnect()
    this.sortable?.destroy()
  }

  updateCounts() {
    document.querySelectorAll("[data-zone-count]").forEach((el) => {
      const zone = el.dataset.zoneCount
      el.textContent = document.querySelectorAll(
        `[data-decklist-column-zone-value="${zone}"] [data-card-key]`
      ).length
    })

    // The submit button (completed drafts) needs enough cards in the main deck
    const submit = document.querySelector("[data-submit-main-min]")
    if (submit) {
      const main = document.querySelector('[data-zone-count="main"]')
      submit.disabled = Number(main.textContent) < Number(submit.dataset.submitMainMin)
    }
  }

  async save() {
    this.updateCounts()
    const ids = Array.from(this.element.querySelectorAll("[data-card-key]")).map((el) => el.dataset.cardKey)

    const response = await fetch(this.urlValue, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content,
      },
      body: JSON.stringify({ zone: this.zoneValue, column: this.columnValue, items: ids }),
    })

    if (!response.ok) console.error("Failed to save decklist column")
    refreshMetrics()
  }
}
