import { Controller } from "@hotwired/stimulus";

// Connects to data-controller="round-clock"
// Counts down the round and announces (spoken + banner) when 30, 15 and 5 minutes remain.
const ANNOUNCE_MINUTES = [30, 15, 5];
const BANNER_SECONDS = 10;

export default class extends Controller {
  static targets = ["time", "banner"];
  static values = { secondsRemaining: Number };

  connect() {
    // Seconds-remaining (not a timestamp) so a skewed device clock can't shift the countdown
    this.endTime = Date.now() + this.secondsRemainingValue * 1000;

    // Only announce marks reached while watching; a few seconds' grace covers a freshly started 30-minute round
    this.announced = new Set(
      ANNOUNCE_MINUTES.filter((minutes) => this.secondsRemaining() < minutes * 60 - 5)
    );

    this.tick();
    this.interval = setInterval(() => this.tick(), 250);
  }

  // Live updates replace the clock, so stop the old one's interval
  disconnect() {
    clearInterval(this.interval);
    clearTimeout(this.bannerTimeout);
  }

  secondsRemaining() {
    return Math.max(0, Math.ceil((this.endTime - Date.now()) / 1000));
  }

  tick() {
    const seconds = this.secondsRemaining();
    this.render(seconds);

    ANNOUNCE_MINUTES.forEach((minutes) => {
      if (seconds <= minutes * 60 && !this.announced.has(minutes)) {
        this.announced.add(minutes);
        this.announce(`${minutes} minutes remaining`);
      }
    });

    // Blink red/black for the last minute, then hold solid red at zero
    this.timeTarget.classList.toggle("last-minute", seconds > 0 && seconds <= 60);
    if (seconds === 0) {
      clearInterval(this.interval);
      this.timeTarget.classList.add("text-danger");
    }
  }

  render(seconds) {
    const hours = Math.floor(seconds / 3600);
    const minutes = String(Math.floor((seconds % 3600) / 60)).padStart(2, "0");
    const secs = String(seconds % 60).padStart(2, "0");
    this.timeTarget.classList.toggle("with-hours", hours > 0);
    this.timeTarget.textContent = hours > 0 ? `${hours}:${minutes}:${secs}` : `${minutes}:${secs}`;
  }

  announce(message) {
    this.bannerTarget.textContent = message;
    this.bannerTarget.hidden = false;
    clearTimeout(this.bannerTimeout);
    this.bannerTimeout = setTimeout(() => (this.bannerTarget.hidden = true), BANNER_SECONDS * 1000);

    this.speak(`Attention. ${message}.`);
  }

  // Slightly slow, full volume, and the best-sounding English voice the device has
  speak(text) {
    if (!("speechSynthesis" in window)) return;

    const utterance = new SpeechSynthesisUtterance(text);
    utterance.rate = 0.9;
    utterance.volume = 1;
    utterance.lang = "en-US";
    const voice = this.preferredVoice();
    if (voice) utterance.voice = voice;
    window.speechSynthesis.cancel(); // never talk over an earlier announcement
    window.speechSynthesis.speak(utterance);
  }

  // Neural/"natural" and Google voices are clearer than the default robotic ones
  preferredVoice() {
    const english = window.speechSynthesis.getVoices().filter((voice) => voice.lang.startsWith("en"));
    return (
      english.find((voice) => /natural|neural/i.test(voice.name)) ||
      english.find((voice) => /google us english|samantha|aria|jenny/i.test(voice.name)) ||
      english.find((voice) => voice.lang === "en-US")
    );
  }
}
