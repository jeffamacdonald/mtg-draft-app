import { Controller } from "@hotwired/stimulus";
import { Turbo } from "@hotwired/turbo-rails";

// Live updates only carry what changed, so anything sent while the tab was asleep is
// lost. Reload the page if it comes back after being hidden for a while.
export default class extends Controller {
  static values = { after: Number };

  connect() {
    this.visibilityChanged = this.visibilityChanged.bind(this);
    document.addEventListener("visibilitychange", this.visibilityChanged);
  }

  disconnect() {
    document.removeEventListener("visibilitychange", this.visibilityChanged);
  }

  visibilityChanged() {
    if (document.visibilityState === "hidden") {
      this.hiddenAt = Date.now();
    } else if (this.hiddenAt && Date.now() - this.hiddenAt >= this.afterValue) {
      this.hiddenAt = null;
      Turbo.visit(window.location.href, { action: "replace" });
    }
  }
}
