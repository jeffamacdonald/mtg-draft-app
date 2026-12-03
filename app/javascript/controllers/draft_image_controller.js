import { Controller } from "@hotwired/stimulus";
import { FetchRequest } from "@rails/request.js";

// Movement below this many pixels is a click, not a drag
const THRESHOLD = 4;
const MIN_WIDTH = 40;
const MAX_WIDTH = 1600;

// Places a floating image over its anchor cell, following it as the table resizes, and
// lets participants drag it to another spot or resize it by its corner handle.
export default class extends Controller {
  static values = { anchor: String, x: Number, y: Number };

  connect() {
    this.savedWidth = parseInt(this.element.style.width, 10);
    this.container = this.element.closest(".table-responsive");
    this.observer = new ResizeObserver(() => this.position());
    this.observer.observe(this.container.querySelector("table"));
  }

  disconnect() {
    this.observer.disconnect();
  }

  start(event) {
    if (!this.element.closest(".draft-images-editable")) return;
    if (event.button !== 0 || event.target.closest("button")) return;
    // On touch screens a tap selects first, so that swiping can still scroll
    if (event.pointerType === "touch" && !this.element.classList.contains("draft-image--selected")) return;

    this.gesture = {
      resizing: !!event.target.closest(".draft-image__resize"),
      x: event.clientX,
      y: event.clientY,
      left: this.element.offsetLeft,
      top: this.element.offsetTop,
      width: this.element.offsetWidth,
      moved: false,
    };
    this.element.setPointerCapture(event.pointerId);
  }

  drag(event) {
    if (!this.gesture) return;

    const { resizing, x, y, left, top, width } = this.gesture;
    const dx = event.clientX - x;
    const dy = event.clientY - y;
    if (!this.gesture.moved && Math.hypot(dx, dy) < THRESHOLD) return;
    this.gesture.moved = true;

    if (resizing) {
      this.element.style.width = `${Math.min(Math.max(width + dx, MIN_WIDTH), MAX_WIDTH)}px`;
    } else {
      // The pick list can't scroll above or left of itself, so don't let an image go there
      this.element.style.left = `${Math.max(left + dx, 0)}px`;
      this.element.style.top = `${Math.max(top + dy, 0)}px`;
    }
  }

  finish() {
    const moved = this.gesture?.moved;
    this.gesture = null;
    if (!moved) return;

    this.keepSelected();
    this.save();
  }

  // A drag can end with a click on whatever is under the pointer, such as a cell's
  // comment link. Select the image, then swallow that click.
  keepSelected() {
    this.element.click();

    const swallow = (event) => {
      event.preventDefault();
      event.stopPropagation();
    };
    window.addEventListener("click", swallow, true);
    setTimeout(() => window.removeEventListener("click", swallow, true));
  }

  cancel() {
    this.gesture = null;
    this.element.style.width = `${this.savedWidth}px`;
    this.position();
  }

  // Anchors the image to the cell nearest its top left corner
  async save() {
    const box = this.element.getBoundingClientRect();
    const distance = (cell) => {
      const r = cell.getBoundingClientRect();
      return Math.hypot(
        Math.max(r.left - box.left, 0, box.left - r.right),
        Math.max(r.top - box.top, 0, box.top - r.bottom),
      );
    };
    const cells = Array.from(this.container.querySelectorAll("td[id^='participant_pick_']"));
    const cell = cells.reduce((a, b) => (distance(b) < distance(a) ? b : a));
    const cellBox = cell.getBoundingClientRect();

    this.anchorValue = cell.id;
    this.xValue = Math.round(box.left - cellBox.left);
    this.yValue = Math.round(box.top - cellBox.top);
    this.savedWidth = this.element.offsetWidth;

    const response = await new FetchRequest("patch", this.element.dataset.url, {
      body: JSON.stringify({
        participant_pick_id: cell.id.replace("participant_pick_", ""),
        offset_x: this.xValue,
        offset_y: this.yValue,
        width: this.savedWidth,
      }),
    }).perform();
    if (!response.ok) alert("The image could not be moved. Refresh the page to see where it is.");
  }

  position() {
    if (this.gesture) return;

    const cell = document.getElementById(this.anchorValue);
    if (!cell) return;

    const cellBox = cell.getBoundingClientRect();
    const box = this.container.getBoundingClientRect();
    this.element.style.left = `${cellBox.left - box.left + this.container.scrollLeft + this.xValue}px`;
    this.element.style.top = `${cellBox.top - box.top + this.container.scrollTop + this.yValue}px`;
  }
}
