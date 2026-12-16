import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

const ZONES = ["library", "hand", "battlefield", "graveyard", "exile"]
const PILES = ["library", "graveyard", "exile"]
const LABELS = { library: "Library", hand: "Hand", battlefield: "Battlefield", graveyard: "Graveyard", exile: "Exile" }
const OPENING_HAND = 7
const LANES = 3 // battlefield rows: 0 creatures, 1 other, 2 lands (lands sit nearest their owner's hand)

function el(tag, className = "", text = "") {
  const node = document.createElement(tag)
  if (className) node.className = className
  if (text) node.textContent = text
  return node
}

// A sandbox playtest table. All game state lives here in the browser (and in localStorage so a
// refresh keeps the game); the server only supplies the two decklists.
// Player 0 is the user, player 1 the optional opponent. Library index 0 is the top of the library;
// the last card of the graveyard and exile is the top of the pile.
export default class extends Controller {
  static targets = ["boards", "menu", "viewer", "preview"]
  static values = { decks: Array, key: String }

  connect() {
    this.state = this.load() || this.deal()
    this.viewing = null
    this.build()
    this.closeOnOutside = (event) => { if (!this.menuTarget.contains(event.target)) this.closeMenu() }
    this.closeOnEscape = (event) => { if (event.key === "Escape") { this.closeMenu(); this.closeViewer() } }
    document.addEventListener("click", this.closeOnOutside)
    document.addEventListener("keydown", this.closeOnEscape)
  }

  disconnect() {
    document.removeEventListener("click", this.closeOnOutside)
    document.removeEventListener("keydown", this.closeOnEscape)
    this.sortables.forEach((sortable) => sortable.destroy())
  }

  // ---- state ----

  signature() {
    const text = this.decksValue.map((deck) => deck.cards.map((card) => card.name).sort().join("|")).join("||")
    let hash = 5381
    for (let i = 0; i < text.length; i++) hash = ((hash << 5) + hash + text.charCodeAt(i)) | 0
    return String(hash)
  }

  load() {
    try {
      const saved = JSON.parse(localStorage.getItem(this.keyValue))
      return saved && saved.sig === this.signature() ? saved : null
    } catch {
      return null
    }
  }

  save() {
    try {
      localStorage.setItem(this.keyValue, JSON.stringify(this.state))
    } catch {
      // Storage full or unavailable: the game still works, it just won't survive a refresh
    }
  }

  deal() {
    const players = this.decksValue.map((deck, p) => {
      const library = this.shuffled(deck.cards.map((card, i) => ({ ...card, id: `${p}-${i}`, tapped: false })))
      const hand = library.splice(0, OPENING_HAND)
      return { name: deck.name, zones: { library, hand, battlefield: [], graveyard: [], exile: [] } }
    })
    return { sig: this.signature(), players }
  }

  shuffled(cards) {
    for (let i = cards.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1))
      ;[cards[i], cards[j]] = [cards[j], cards[i]]
    }
    return cards
  }

  newGame() {
    if (!confirm("Start a new game?")) return
    this.state = this.deal()
    this.closeViewer()
    this.build()
    this.save()
  }

  // Moves a card between zones. `index` is the position in the target zone (default: top of the
  // library, end of any other zone, which is the top of a pile). On the battlefield `lane` is the
  // row to put it in (default: by card type) and `index` is the position within that row.
  move(p, id, to, index = null, lane = null) {
    const zones = this.state.players[p].zones
    const from = ZONES.find((zone) => zones[zone].some((card) => card.id === id))
    const [card] = zones[from].splice(zones[from].findIndex((c) => c.id === id), 1)
    const list = zones[to]
    if (to !== "battlefield") card.tapped = false
    if (to === "battlefield") {
      card.lane = lane ?? this.defaultLane(card)
      const anchor = index === null ? null : list.filter((c) => this.laneOf(c) === card.lane)[index]
      index = anchor ? list.indexOf(anchor) : null
    }
    list.splice(index ?? (to === "library" ? 0 : Infinity), 0, card)
    this.refresh(p, from, to)
  }

  defaultLane(card) {
    const type = card.type.split(" // ")[0]
    if (type.includes("Land")) return 2
    return type.includes("Creature") ? 0 : 1
  }

  laneOf(card) {
    card.lane ??= this.defaultLane(card)
    return card.lane
  }

  draw(p) {
    const top = this.state.players[p].zones.library[0]
    if (top) this.move(p, top.id, "hand")
  }

  toggleTap(p, id) {
    const card = this.state.players[p].zones.battlefield.find((c) => c.id === id)
    card.tapped = !card.tapped
    this.refresh(p, "battlefield")
  }

  refresh(p, ...zones) {
    new Set(zones).forEach((zone) => this.renderZone(p, zone))
    if (this.viewing) this.renderViewer()
    this.save()
  }

  // ---- rendering ----

  build() {
    this.sortables?.forEach((sortable) => sortable.destroy())
    this.sortables = []
    this.zoneEls = {}
    this.laneEls = {}
    // The opponent (player 1) sits at the top
    const boards = this.state.players.map((_, p) => this.buildBoard(p)).reverse()
    this.boardsTarget.replaceChildren(...boards)
    this.state.players.forEach((_, p) => ZONES.forEach((zone) => this.renderZone(p, zone)))
  }

  buildBoard(p) {
    const board = el("section", `pt-board ${p === 0 ? "pt-me" : "pt-opp"}`)
    const header = el("div", "pt-header")
    header.append(el("strong", "text-light", this.state.players[p].name), this.button("Untap all", "untap", p))

    // The name and untap button sit above the piles so the battlefield gets the full width and height
    const piles = el("div", "pt-piles")
    piles.append(header)
    PILES.forEach((zone) => piles.append(this.buildPile(p, zone)))

    const hand = this.buildZone(p, "hand", "pt-hand")
    const battlefield = this.buildBattlefield(p)
    const main = el("div", "pt-main")
    main.append(...(p === 0 ? [battlefield, hand] : [hand, battlefield]))

    const body = el("div", "pt-body")
    body.append(piles, main)
    board.append(body)
    return board
  }

  buildPile(p, zone) {
    const pile = el("div", "pt-pile")
    const label = el("div", "pt-pile-label text-light")
    label.append(el("span", "", LABELS[zone]), el("span", "pt-count ms-1"), this.button("View", "view", p, zone))
    if (zone === "library") label.append(this.button("Shuffle", "shuffle", p))
    pile.append(label, this.buildZone(p, zone, "pt-pile-zone"))
    return pile
  }

  buildZone(p, zone, className) {
    const zoneEl = el("div", `pt-zone ${className}`)
    zoneEl.dataset.player = p
    zoneEl.dataset.zone = zone
    this.zoneEls[`${p}:${zone}`] = zoneEl
    this.makeDroppable(zoneEl, p, zone)
    return zoneEl
  }

  // The battlefield is a stack of rows; cards can be dragged between them
  buildBattlefield(p) {
    const battlefield = el("div", "pt-battlefield")
    this.laneEls[p] = Array.from({ length: LANES }, (_, lane) => {
      const laneEl = el("div", "pt-zone pt-lane")
      laneEl.dataset.player = p
      laneEl.dataset.zone = "battlefield"
      laneEl.dataset.lane = lane
      this.makeDroppable(laneEl, p, "battlefield")
      return laneEl
    })
    battlefield.append(...this.laneEls[p])
    return battlefield
  }

  makeDroppable(zoneEl, p, zone) {
    this.sortables.push(Sortable.create(zoneEl, {
      group: `player-${p}`, // cards stay on their owner's side of the table
      draggable: ".pt-card",
      sort: !PILES.includes(zone),
      animation: 120,
      onEnd: (event) => {
        const to = event.to.dataset.zone
        const index = PILES.includes(to) ? null : event.newIndex
        const lane = to === "battlefield" ? Number(event.to.dataset.lane) : null
        // Re-render after Sortable has finished with its own DOM changes
        setTimeout(() => this.move(p, event.item.dataset.id, to, index, lane), 0)
      },
    }))
  }

  button(label, action, p, zone = "") {
    const button = el("button", "btn btn-sm btn-outline-light pt-btn", label)
    button.type = "button"
    button.dataset.pt = action
    button.dataset.player = p
    button.dataset.zone = zone
    return button
  }

  cardEl(p, zone, card) {
    const node = el("div", `pt-card${card.tapped ? " pt-tapped" : ""}`)
    node.dataset.player = p
    node.dataset.zone = zone
    node.dataset.id = card.id
    const img = el("img")
    img.src = card.image
    img.alt = card.name
    img.draggable = false
    img.loading = "lazy"
    node.append(img)
    return node
  }

  renderZone(p, zone) {
    const cards = this.state.players[p].zones[zone]
    if (zone === "battlefield") {
      return this.laneEls[p].forEach((laneEl, lane) => {
        const inLane = cards.filter((card) => this.laneOf(card) === lane)
        laneEl.replaceChildren(...inLane.map((card) => this.cardEl(p, zone, card)))
      })
    }

    const zoneEl = this.zoneEls[`${p}:${zone}`]
    if (PILES.includes(zone)) zoneEl.parentElement.querySelector(".pt-count").textContent = `(${cards.length})`

    if (zone === "library") {
      const back = el("div", "pt-back")
      back.dataset.pt = "draw"
      back.dataset.player = p
      back.title = "Click to draw"
      zoneEl.replaceChildren(...(cards.length ? [back] : []))
    } else if (PILES.includes(zone)) {
      const top = cards[cards.length - 1]
      zoneEl.replaceChildren(...(top ? [this.cardEl(p, zone, top)] : []))
    } else {
      zoneEl.replaceChildren(...cards.map((card) => this.cardEl(p, zone, card)))
    }
  }

  // ---- events ----

  cardRef(event) {
    const node = event.target.closest(".pt-card")
    if (!node) return null
    const p = Number(node.dataset.player)
    const zone = node.dataset.zone
    const card = this.state.players[p].zones[zone].find((c) => c.id === node.dataset.id)
    return card ? { p, zone, card } : null
  }

  click(event) {
    const target = event.target.closest("[data-pt]")
    if (!target) return this.clickCard(event)
    const p = Number(target.dataset.player)
    const zone = target.dataset.zone
    switch (target.dataset.pt) {
      case "draw": return this.draw(p)
      case "shuffle": this.shuffled(this.state.players[p].zones.library); return this.refresh(p, "library")
      case "untap":
        this.state.players[p].zones.battlefield.forEach((card) => { card.tapped = false })
        return this.refresh(p, "battlefield")
      case "view": return this.openViewer(p, zone)
      case "close": return this.closeViewer()
    }
  }

  // In the viewer a click opens the card's menu; clicking a pile's top card opens the viewer
  clickCard(event) {
    const ref = this.cardRef(event)
    if (!ref) return
    if (this.viewerTarget.contains(event.target)) {
      // Stop the document listener closing the menu we just opened. The menu is offset from the
      // cursor so the second click of a double-click lands on the card, not on a menu item.
      event.stopPropagation()
      this.openMenu(ref, event.clientX + 8, event.clientY + 8)
    } else if (PILES.includes(ref.zone)) {
      this.openViewer(ref.p, ref.zone)
    }
  }

  // Double-click: tap or untap on the battlefield, play from hand, otherwise return to hand
  dblclick(event) {
    const ref = this.cardRef(event)
    if (!ref) return
    this.hidePreview()
    this.closeMenu()
    if (ref.zone === "battlefield") this.toggleTap(ref.p, ref.card.id)
    else this.move(ref.p, ref.card.id, ref.zone === "hand" ? "battlefield" : "hand")
  }

  contextmenu(event) {
    const ref = this.cardRef(event)
    if (!ref) return
    event.preventDefault()
    this.openMenu(ref, event.clientX, event.clientY)
  }

  openMenu({ p, zone, card }, x, y) {
    const menu = this.menuTarget
    const add = (label, action) => {
      const item = el("button", "pt-menu-item", label)
      item.type = "button"
      item.addEventListener("click", () => { this.closeMenu(); action() })
      menu.append(item)
    }
    menu.replaceChildren()
    if (zone === "battlefield") add(card.tapped ? "Untap" : "Tap", () => this.toggleTap(p, card.id))
    ZONES.filter((to) => to !== zone && to !== "library").forEach((to) => add(`To ${LABELS[to].toLowerCase()}`, () => this.move(p, card.id, to)))
    add("To library (top)", () => this.move(p, card.id, "library", 0))
    add("To library (bottom)", () => this.move(p, card.id, "library", Infinity))
    menu.hidden = false
    menu.style.left = `${Math.max(0, Math.min(x, window.innerWidth - menu.offsetWidth))}px`
    menu.style.top = `${Math.max(0, Math.min(y, window.innerHeight - menu.offsetHeight))}px`
  }

  closeMenu() {
    this.menuTarget.hidden = true
  }

  openViewer(p, zone) {
    this.viewing = { p, zone }
    this.renderViewer()
    this.viewerTarget.show()
  }

  closeViewer() {
    this.viewing = null
    this.viewerTarget.close()
  }

  renderViewer() {
    const { p, zone } = this.viewing
    const cards = [...this.state.players[p].zones[zone]]
    if (zone !== "library") cards.reverse() // top of the pile first, like the library
    const head = el("div", "pt-viewer-head")
    head.append(el("strong", "", `${this.state.players[p].name}: ${LABELS[zone]} (${cards.length}, top first)`), this.button("Close", "close", p, zone))
    const grid = el("div", "pt-viewer-grid")
    grid.append(...cards.map((card) => this.cardEl(p, zone, card)))
    this.viewerTarget.replaceChildren(head, grid)
  }

  hover(event) {
    const node = event.target.closest(".pt-card")
    if (!node) return
    this.previewTarget.src = node.querySelector("img").src
    this.previewTarget.hidden = false
  }

  unhover(event) {
    if (!event.relatedTarget?.closest?.(".pt-card")) this.hidePreview()
  }

  hidePreview() {
    this.previewTarget.hidden = true
  }
}
