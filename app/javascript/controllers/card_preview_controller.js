import { Controller } from "@hotwired/stimulus";

const LONG_PRESS_MS = 400;
const OFFSET = 16;

// Only one preview is ever showing. A missed mouseleave (fast movement, a modal opening over the
// card) would otherwise strand it, so any mouse movement off the owning element also hides it.
let active = null;
document.addEventListener(
  "mousemove",
  (event) => {
    if (active && !active.element.contains(event.target)) active.hide();
  },
  true
);

// Shows the card image in a floating preview on mouse hover (desktop)
// or long press (touch).
export default class extends Controller {
  static values = { src: String };

  connect() {
    this.preview = null;
    this.timer = null;
    this.longPressed = false;
  }

  disconnect() {
    this.hide();
  }

  mouseenter(event) {
    this.show(event);
  }

  mousemove(event) {
    this.position(event.clientX, event.clientY);
  }

  mouseleave() {
    this.hide();
  }

  touchstart(event) {
    this.longPressed = false;
    const touch = event.touches[0];
    this.timer = setTimeout(() => {
      this.longPressed = true;
      this.show({ clientX: touch.clientX, clientY: touch.clientY });
    }, LONG_PRESS_MS);
  }

  touchend(event) {
    clearTimeout(this.timer);
    if (this.longPressed) {
      // Don't let the long press also open the card modal.
      event.preventDefault();
      this.hide();
    }
  }

  touchcancel() {
    clearTimeout(this.timer);
    this.hide();
  }

  // Cancel the long press if the finger moves (scrolling).
  touchmove() {
    clearTimeout(this.timer);
  }

  contextmenu(event) {
    event.preventDefault();
  }

  show({ clientX, clientY }) {
    if (active && active !== this) active.hide();
    if (this.preview) return;

    active = this;
    this.preview = document.createElement("img");
    this.preview.src = this.srcValue;
    this.preview.style.cssText =
      "position:fixed;z-index:2000;width:250px;pointer-events:none;border-radius:10px;box-shadow:0 4px 16px rgba(0,0,0,.6);";
    document.body.appendChild(this.preview);
    this.position(clientX, clientY);
  }

  position(x, y) {
    if (!this.preview) return;

    const width = this.preview.offsetWidth || 250;
    const height = this.preview.offsetHeight || 350;
    let left = x + OFFSET;
    let top = y + OFFSET;
    if (left + width > window.innerWidth) left = x - width - OFFSET;
    if (top + height > window.innerHeight) top = window.innerHeight - height - OFFSET;
    this.preview.style.left = `${Math.max(OFFSET, left)}px`;
    this.preview.style.top = `${Math.max(OFFSET, top)}px`;
  }

  hide() {
    clearTimeout(this.timer);
    this.preview?.remove();
    this.preview = null;
    if (active === this) active = null;
  }
}
