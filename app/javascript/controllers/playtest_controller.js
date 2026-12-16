import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

const ZONES = ["library", "hand", "battlefield", "graveyard", "exile"]
const PILES = ["library", "graveyard", "exile"]
const LABELS = { library: "Library", hand: "Hand", battlefield: "Battlefield", graveyard: "Graveyard", exile: "Exile" }
const OPENING_HAND = 7
const STARTING_LIFE = 20
const LOG_LIMIT = 200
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
  static targets = ["boards", "menu", "viewer", "preview", "turn", "log"]
  static values = { decks: Array, key: String }

  connect() {
    this.state = this.load()
    if (!this.state) this.deal()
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
      if (!saved || saved.sig !== this.signature()) return null
      // Games saved before these existed
      saved.turn ??= 1
      saved.active ??= 0
      saved.log ??= []
      saved.players.forEach((player) => { player.life ??= STARTING_LIFE })
      return saved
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

  // Starts a new game; `first` is the index of the player with turn 1 (default: random)
  deal(first = null) {
    const players = this.decksValue.map((deck, p) => {
      const library = this.shuffled(deck.cards.map((card, i) => ({ ...card, id: `${p}-${i}`, tapped: false })))
      const hand = library.splice(0, OPENING_HAND)
      return { name: deck.name, life: STARTING_LIFE, mulligans: 0, zones: { library, hand, battlefield: [], graveyard: [], exile: [] } }
    })
    const active = first ?? Math.floor(Math.random() * players.length)
    this.state = { sig: this.signature(), players, turn: 1, active, log: [] }
    this.log(`Turn 1: ${this.who(active)}`)
  }

  shuffled(cards) {
    for (let i = cards.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1))
      ;[cards[i], cards[j]] = [cards[j], cards[i]]
    }
    return cards
  }

  // With an opponent, asks who goes first; a goldfish game just asks for confirmation
  newGame(event) {
    if (this.state.players.length === 1) {
      if (confirm("Start a new game?")) this.restart()
      return
    }
    event.stopPropagation() // the document listener would close the menu straight away
    const { left, bottom } = event.currentTarget.getBoundingClientRect()
    this.showMenu([
      [ "Random player first", () => this.restart() ],
      ...this.state.players.map((_, p) => [ `${this.who(p)} first`, () => this.restart(p) ]),
    ], left, bottom, "New game")
  }

  restart(first = null) {
    this.deal(first)
    this.logTarget.hidden = true
    this.closeViewer()
    this.build()
    this.save()
  }

  // Moves a card between zones. `index` is the position in the target zone (default: top of the
  // library, end of any other zone, which is the top of a pile). On the battlefield `lane` is the
  // row to put it in (default: by card type) and `index` is the position within that row.
  move(p, id, to, index = null, lane = null, quiet = false) {
    const zones = this.state.players[p].zones
    const from = ZONES.find((zone) => zones[zone].some((card) => card.id === id))
    const [card] = zones[from].splice(zones[from].findIndex((c) => c.id === id), 1)
    const list = zones[to]
    if (to !== "battlefield") {
      card.tapped = false
      card.counters = 0
    }
    if (from !== to && !quiet) this.log(`${this.who(p)}: ${card.name} ${LABELS[from].toLowerCase()} → ${LABELS[to].toLowerCase()}`)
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
    if (!top) return
    this.log(`${this.who(p)} draws a card`)
    this.move(p, top.id, "hand", null, null, true)
  }

  // Everything back in the library, then a new seven. Any cards to bottom are put back by hand.
  mulligan(p) {
    const player = this.state.players[p]
    const { library, hand } = player.zones
    library.unshift(...hand.splice(0))
    this.shuffled(library)
    hand.push(...library.splice(0, OPENING_HAND))
    player.mulligans = (player.mulligans ?? 0) + 1
    this.log(`${this.who(p)} takes mulligan #${player.mulligans}`)
    this.refresh(p, "hand", "library")
  }

  changeLife(p, delta) {
    const player = this.state.players[p]
    this.log(`${this.who(p)}: life ${player.life} → ${player.life + delta}`)
    player.life += delta
    this.lifeEls[p].textContent = player.life
    this.save()
  }

  changeCounters(p, id, delta) {
    const card = this.state.players[p].zones.battlefield.find((c) => c.id === id)
    card.counters = Math.max(0, (card.counters ?? 0) + delta)
    this.log(`${this.who(p)}: ${card.name} has ${card.counters} counter${card.counters === 1 ? "" : "s"}`)
    this.refresh(p, "battlefield")
  }

  untapAll(p) {
    this.state.players[p].zones.battlefield.forEach((card) => { card.tapped = false })
    this.log(`${this.who(p)} untaps everything`)
    this.refresh(p, "battlefield")
  }

  // Passes the turn to the next player, who untaps everything and draws a card
  nextTurn() {
    this.state.turn += 1
    if (this.state.players.length > 1) this.state.active = (this.state.active + 1) % this.state.players.length
    const p = this.state.active
    this.log(`Turn ${this.state.turn}: ${this.who(p)}`)
    this.untapAll(p)
    this.draw(p)
    this.renderTurn()
    this.save()
  }

  // The name shown for a player; the second player of a mirror match is told apart
  who(p) {
    const [first, second] = this.state.players
    return p === 1 && first.name === second.name ? `${second.name} (2)` : this.state.players[p].name
  }

  log(text) {
    this.state.log.push(text)
    if (this.state.log.length > LOG_LIMIT) this.state.log.shift()
    if (!this.logTarget.hidden) this.appendLog(text)
  }

  toggleLog() {
    this.logTarget.hidden = !this.logTarget.hidden
    if (this.logTarget.hidden) return
    this.logTarget.replaceChildren(...this.state.log.map((text) => el("div", "pt-log-line", text)))
    this.logTarget.scrollTop = this.logTarget.scrollHeight
  }

  appendLog(text) {
    this.logTarget.append(el("div", "pt-log-line", text))
    while (this.logTarget.children.length > LOG_LIMIT) this.logTarget.firstChild.remove()
    this.logTarget.scrollTop = this.logTarget.scrollHeight
  }

  toggleTap(p, id) {
    const card = this.state.players[p].zones.battlefield.find((c) => c.id === id)
    card.tapped = !card.tapped
    this.log(`${this.who(p)} ${card.tapped ? "taps" : "untaps"} ${card.name}`)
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
    this.boardEls = {}
    this.lifeEls = {}
    this.tutorEls = {}
    // The opponent (player 1) sits at the top
    const boards = this.state.players.map((_, p) => this.buildBoard(p)).reverse()
    this.boardsTarget.replaceChildren(...boards)
    this.state.players.forEach((_, p) => ZONES.forEach((zone) => this.renderZone(p, zone)))
    this.renderTurn()
  }

  renderTurn() {
    const { turn, active, players } = this.state
    this.turnTarget.textContent = `Turn ${turn}: ${this.who(active)}`
    players.forEach((_, p) => this.boardEls[p].classList.toggle("pt-active", players.length > 1 && p === active))
  }

  buildBoard(p) {
    const board = el("section", `pt-board ${p === 0 ? "pt-me" : "pt-opp"}`)
    // Far left: the piles. Next to them: the player's name and actions.
    const controls = el("div", "pt-controls")
    const life = el("span", "pt-life text-light", String(this.state.players[p].life))
    this.lifeEls[p] = life
    const lifeControls = el("div", "pt-life-controls")
    lifeControls.append(life, this.lifeButton(p, -1), this.lifeButton(p, 1), this.lifeButton(p, -5), this.lifeButton(p, 5))
    controls.append(
      el("strong", "text-light", this.who(p)),
      lifeControls,
      this.button("Untap all", "untap", p),
      this.button("Mulligan", "mulligan", p)
    )

    const piles = el("div", "pt-piles")
    PILES.forEach((zone) => piles.append(this.buildPile(p, zone)))

    const hand = this.buildZone(p, "hand", "pt-hand")
    const battlefield = this.buildBattlefield(p)
    const main = el("div", "pt-main")
    main.append(...(p === 0 ? [battlefield, hand] : [hand, battlefield]))

    const body = el("div", "pt-body")
    body.append(piles, controls, main)
    board.append(body)
    this.boardEls[p] = board
    return board
  }

  buildPile(p, zone) {
    const pile = el("div", "pt-pile")
    const label = el("div", "pt-pile-label text-light")
    label.append(el("span", "", LABELS[zone]), el("span", "pt-count ms-1"))
    pile.append(label)
    if (zone === "library") {
      label.append(this.button("Shuffle", "shuffle", p))
      pile.append(this.buildTutor(p))
    }
    pile.append(this.buildZone(p, zone, "pt-pile-zone"))
    return pile
  }

  // A dropdown of the library's cards; choosing one puts it in hand
  buildTutor(p) {
    const select = el("select", "form-select form-select-sm pt-tutor")
    select.dataset.pt = "tutor"
    select.dataset.player = p
    this.tutorEls[p] = select
    return select
  }

  renderTutor(p) {
    const found = new Map() // card name => { id of one copy, copies }
    this.state.players[p].zones.library.forEach((card) => {
      const entry = found.get(card.name) ?? { id: card.id, copies: 0 }
      entry.copies += 1
      found.set(card.name, entry)
    })
    const options = [...found.keys()].sort((a, b) => a.localeCompare(b)).map((name) => {
      const { id, copies } = found.get(name)
      return Object.assign(el("option", "", copies > 1 ? `${name} (${copies})` : name), { value: id })
    })
    const placeholder = Object.assign(el("option", "", "Tutor…"), { value: "" })
    this.tutorEls[p].replaceChildren(placeholder, ...options)
    this.tutorEls[p].disabled = options.length === 0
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

  lifeButton(p, delta) {
    const button = this.button(delta > 0 ? `+${delta}` : `${delta}`, "life", p)
    button.dataset.delta = delta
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
    if (card.counters) node.append(el("span", "pt-counter", String(card.counters)))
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
      this.renderTutor(p)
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
      case "shuffle":
        this.shuffled(this.state.players[p].zones.library)
        this.log(`${this.who(p)} shuffles their library`)
        return this.refresh(p, "library")
      case "untap": return this.untapAll(p)
      case "mulligan": return this.mulligan(p)
      case "life": return this.changeLife(p, Number(target.dataset.delta))
      case "close": return this.closeViewer()
    }
  }

  // Tutoring: the chosen library card goes to hand
  change(event) {
    const select = event.target.closest("[data-pt='tutor']")
    if (!select?.value) return
    const p = Number(select.dataset.player)
    const card = this.state.players[p].zones.library.find((c) => c.id === select.value)
    this.log(`${this.who(p)} tutors ${card.name}`)
    this.move(p, card.id, "hand", null, null, true)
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
    const items = []
    if (zone === "battlefield") {
      items.push([ card.tapped ? "Untap" : "Tap", () => this.toggleTap(p, card.id) ])
      items.push([ "Add counter", () => this.changeCounters(p, card.id, 1) ])
      if (card.counters) items.push([ "Remove counter", () => this.changeCounters(p, card.id, -1) ])
    }
    ZONES.filter((to) => to !== zone && to !== "library").forEach((to) => items.push([ `To ${LABELS[to].toLowerCase()}`, () => this.move(p, card.id, to) ]))
    items.push([ "To library (top)", () => this.move(p, card.id, "library", 0) ])
    items.push([ "To library (bottom)", () => this.move(p, card.id, "library", Infinity) ])
    this.showMenu(items, x, y)
  }

  // A popup of [label, action] items at the given point, kept on screen
  showMenu(items, x, y, title = null) {
    const menu = this.menuTarget
    menu.replaceChildren()
    if (title) menu.append(el("div", "pt-menu-title", title))
    items.forEach(([label, action]) => {
      const item = el("button", "pt-menu-item", label)
      item.type = "button"
      item.addEventListener("click", () => { this.closeMenu(); action() })
      menu.append(item)
    })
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
