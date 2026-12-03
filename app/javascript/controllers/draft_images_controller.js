import { Controller } from "@hotwired/stimulus";
import { FetchRequest } from "@rails/request.js";

const CELL = "td[id^='participant_pick_']";
const SELECTED_IMAGE = "draft-image--selected";
const MAX_BYTES = 3 * 1024 * 1024;

// Adds images to the pick list, by pasting onto a cell or with the "Add image" button,
// and deletes the selected image with its button, Backspace or Delete.
export default class extends Controller {
  static values = { url: String };
  static targets = ["input", "image"];

  // A moved image is re-rendered; keep it selected
  imageTargetConnected(image) {
    if (image.id === this.selectedId) image.classList.add(SELECTED_IMAGE);
  }

  // A clicked image is selected until the next click. Also remembers the last clicked cell. Clicks elsewhere in the pick list (such as the
  // button) keep it; clicks outside clear it.
  select(event) {
    if (event.target === this.inputTarget) return;

    const image = event.target.closest(".draft-image");
    this.element.querySelector(`.${SELECTED_IMAGE}`)?.classList.remove(SELECTED_IMAGE);
    image?.classList.add(SELECTED_IMAGE);
    this.selectedId = image?.id;

    const cell = event.target.closest(CELL);
    if (!cell && !image && this.element.contains(event.target)) return;

    this.cellId = cell?.id;
  }

  remove(event) {
    if (event.key !== "Backspace" && event.key !== "Delete") return;
    if (event.target.closest?.("input, textarea, select")) return;

    const image = this.element.querySelector(`.${SELECTED_IMAGE}`);
    if (!image) return;

    event.preventDefault();
    this.destroy(image);
  }

  removeClicked(event) {
    this.destroy(event.target.closest(".draft-image"));
  }

  // No responseKind: with "turbo-stream", request.js calls Turbo.fetch, which our Turbo
  // version lacks. The stream in the response is still rendered.
  async destroy(image) {
    const response = await new FetchRequest("delete", image.dataset.url).perform();
    if (!response.ok) alert("The image could not be deleted.");
  }

  // Text pastes are left alone
  paste(event) {
    const file = Array.from(event.clipboardData?.files || []).find((f) => f.type.startsWith("image/"));
    if (!file) return;

    const cellId = event.target.closest?.(CELL)?.id || this.cellId;
    if (!cellId) return;

    event.preventDefault();
    this.send(file, cellId);
  }

  choose() {
    if (!this.cellId) return alert("Tap a cell in the pick list first, then add the image.");

    this.inputTarget.click();
  }

  upload() {
    const file = this.inputTarget.files[0];
    if (file) this.send(file, this.cellId);
    this.inputTarget.value = "";
  }

  async send(file, cellId) {
    if (file.size > MAX_BYTES) return alert("Images must be 3 MB or smaller.");

    const body = new FormData();
    body.append("file", file);
    body.append("participant_pick_id", cellId.replace("participant_pick_", ""));

    const response = await new FetchRequest("post", this.urlValue, { body }).perform();
    if (response.ok) return;

    alert(response.statusCode === 422 ? await response.text : "The image could not be added.");
  }
}
