import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

const ZONES = ["library", "hand", "battlefield", "graveyard", "exile"]
const PILES = ["library", "graveyard", "exile"]
const LABELS = { library: "Library", hand: "Hand", battlefield: "Battlefield", graveyard: "Graveyard", exile: "Exile" }
const OPENING_HAND = 7
// Phones and tablets: no hover, right-click or reliable double-click, so a tap opens the card menu
const TOUCH = window.matchMedia("(hover: none) and (pointer: coarse)").matches
const STARTING_LIFE = 20
const LOG_LIMIT = 200
const DOUBLE_FACED = ["transform", "modal_dfc", "double_faced_token", "reversible_card"]
// [name, type line, power/toughness, color]
const TOKENS = [
  ["Soldier", "Token Creature — Soldier", "1/1", "W"],
  ["Spirit", "Token Creature — Spirit", "1/1", "W"],
  ["Zombie", "Token Creature — Zombie", "2/2", "B"],
  ["Goblin", "Token Creature — Goblin", "1/1", "R"],
  ["Elf Warrior", "Token Creature — Elf Warrior", "1/1", "G"],
  ["Saproling", "Token Creature — Saproling", "1/1", "G"],
  ["Beast", "Token Creature — Beast", "3/3", "G"],
  ["Treasure", "Token Artifact — Treasure", null, "C"],
  ["Food", "Token Artifact — Food", null, "C"],
  ["Clue", "Token Artifact — Clue", null, "C"],
  ["Blood", "Token Artifact — Blood", null, "C"],
]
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
  static targets = ["boards", "menu", "viewer", "preview", "turn", "log", "tabs"]
  static values = { decks: Array, key: String }

  connect() {
    this.state = this.load()
    if (!this.state) this.deal()
    this.viewing = null
    this.shown = 0 // the board on screen when only one fits (small screens)
    this.build()
    this.closeOnOutside = (event) => {
      if (this.menuTarget.contains(event.target)) return
      this.closeMenu()
      if (TOUCH) this.hidePreview()
    }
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
    if (card.token && to !== "battlefield") {
      this.log(`${this.who(p)}: ${card.name} token ceases to exist`)
      return this.refresh(p, from, to) // `to` too: a dragged token is already in that zone's DOM
    }
    if (to !== "battlefield") {
      card.tapped = false
      card.counters = 0
      card.faceDown = false
      card.flipped = false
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
    this.renderTabs()
    this.save()
  }

  changeCounters(p, id, delta) {
    const card = this.state.players[p].zones.battlefield.find((c) => c.id === id)
    card.counters = Math.max(0, (card.counters ?? 0) + delta)
    this.log(`${this.who(p)}: ${card.name} has ${card.counters} counter${card.counters === 1 ? "" : "s"}`)
    this.refresh(p, "battlefield")
  }

  // Tokens only exist on the battlefield and vanish when they leave it
  createToken(p, [name, type, pt, color]) {
    const seq = (this.state.tokenSeq = (this.state.tokenSeq ?? 0) + 1)
    const card = { id: `${p}-t${seq}`, name, type, pt, color, token: true, tapped: false }
    this.state.players[p].zones.battlefield.push(card)
    this.log(`${this.who(p)} creates a ${name} token`)
    this.refresh(p, "battlefield")
  }

  // A prompt like "Dragon 4/4 R": a name, then optional power/toughness and color (W U B R G)
  createCustomToken(p) {
    const answer = prompt("Token: name, then optional power/toughness and color.\nExample: Dragon 4/4 R", "")
    const match = answer?.trim().match(/^(.+?)(?:\s+(\d+\/\d+))?(?:\s+([WUBRG]))?$/i)
    if (!match) return
    const [, name, pt, color] = match
    this.createToken(p, [name, `Token ${pt ? "Creature" : "Artifact"}`, pt ?? null, color?.toUpperCase() ?? "C"])
  }

  showTokenMenu(p, x, y) {
    const items = TOKENS.map((token) => [`${token[0]}${token[2] ? ` ${token[2]}` : ""}`, () => this.createToken(p, token)])
    items.push([ "Custom…", () => this.createCustomToken(p) ])
    this.showMenu(items, x, y, "Create token")
  }

  // Shows the top N cards of the library to act on, and to put back on top in any order
  scry(p) {
    const library = this.state.players[p].zones.library
    if (!library.length) return
    const n = Math.min(library.length, Math.floor(Number(prompt(`Scry how many cards? (1-${library.length})`, "1"))))
    if (!(n > 0)) return
    this.log(`${this.who(p)} scries ${n}`)
    this.openViewer(p, "library", library.slice(0, n).map((card) => card.id))
  }

  // Turns a battlefield card face down (or up), or transforms/flips it
  toggleFace(p, id, flag) {
    const card = this.state.players[p].zones.battlefield.find((c) => c.id === id)
    card[flag] = !card[flag]
    const text = flag === "faceDown" ? (card.faceDown ? "turns a card face down" : `turns ${card.name} face up`) : `${card.layout === "flip" ? "flips" : "transforms"} ${card.name}`
    this.log(`${this.who(p)} ${text}`)
    this.refresh(p, "battlefield")
  }

  canFlip(card) {
    return card.layout === "flip" || (DOUBLE_FACED.includes(card.layout) && card.image.includes("/front/"))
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
    this.shown = p
    this.renderTurn()
    this.renderShown()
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
    this.renderShown()
  }

  // On small screens only one board fits: CSS hides the others and the tabs switch between them
  renderShown() {
    this.state.players.forEach((_, p) => this.boardEls[p].classList.toggle("pt-shown", p === this.shown))
    this.renderTabs()
  }

  renderTabs() {
    const { players } = this.state
    const tabs = players.length < 2 ? [] : players.map((player, p) => {
      const tab = this.button(`${this.who(p)} (${player.life})`, "show", p)
      tab.classList.toggle("active", p === this.shown)
      return tab
    })
    this.tabsTarget.replaceChildren(...tabs)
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
      this.button("Mulligan", "mulligan", p),
      this.button("Token", "token", p),
      this.button("Shuffle", "shuffle", p),
      this.button("Scry", "scry", p),
      this.buildTutor(p)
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
    pile.append(label, this.buildZone(p, zone, "pt-pile-zone"))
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
      delay: 150, // on touch screens a quick swipe scrolls; press and hold to drag
      delayOnTouchOnly: true,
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

  imageOf(card) {
    const backFace = card.flipped && DOUBLE_FACED.includes(card.layout)
    return backFace ? card.image.replace("/front/", "/back/") : card.image
  }

  tokenFace(card) {
    const face = el("div", `pt-token pt-token-${card.color}`)
    face.append(el("div", "pt-token-name", card.name), el("div", "pt-token-type", card.type.replace("Token ", "")))
    if (card.pt) face.append(el("div", "pt-token-pt", card.pt))
    return face
  }

  cardEl(p, zone, card) {
    const node = el("div", `pt-card${card.tapped ? " pt-tapped" : ""}${card.flipped && card.layout === "flip" ? " pt-upside-down" : ""}`)
    node.dataset.player = p
    node.dataset.zone = zone
    node.dataset.id = card.id
    if (card.token) {
      node.append(this.tokenFace(card))
    } else {
      const image = this.imageOf(card)
      node.dataset.image = image // what the hover preview shows, even when the card is face down
      if (card.faceDown) {
        node.append(el("div", "pt-back pt-facedown"))
      } else {
        const img = el("img")
        img.src = image
        img.alt = card.name
        img.draggable = false
        img.loading = "lazy"
        node.append(img)
      }
    }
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
      case "scry": return this.scry(p)
      case "show":
        this.shown = p
        return this.renderShown()
      case "token": {
        event.stopPropagation() // the document listener would close the menu straight away
        const { left, bottom } = target.getBoundingClientRect()
        return this.showTokenMenu(p, left, bottom)
      }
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
    this.hidePreview()
    if (this.viewerTarget.contains(event.target)) {
      // Stop the document listener closing the menu we just opened. The menu is offset from the
      // cursor so the second click of a double-click lands on the card, not on a menu item.
      event.stopPropagation()
      this.openMenu(ref, event.clientX + 8, event.clientY + 8)
    } else if (PILES.includes(ref.zone)) {
      this.openViewer(ref.p, ref.zone)
    } else if (TOUCH) {
      event.stopPropagation()
      this.openMenu(ref, event.clientX, event.clientY)
    }
  }

  // Double-click: tap or untap on the battlefield, play from hand, otherwise return to hand
  dblclick(event) {
    if (TOUCH) return // a tap opens the menu instead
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
    if (TOUCH && !card.token) items.push([ "View card", () => this.showPreview(this.imageOf(card)) ])
    if (zone === "battlefield") {
      items.push([ card.tapped ? "Untap" : "Tap", () => this.toggleTap(p, card.id) ])
      items.push([ "Add counter", () => this.changeCounters(p, card.id, 1) ])
      if (card.counters) items.push([ "Remove counter", () => this.changeCounters(p, card.id, -1) ])
      if (!card.token) items.push([ card.faceDown ? "Turn face up" : "Turn face down", () => this.toggleFace(p, card.id, "faceDown") ])
      if (!card.token && this.canFlip(card)) items.push([ card.layout === "flip" ? "Flip" : "Transform", () => this.toggleFace(p, card.id, "flipped") ])
    }
    if (card.token) {
      items.push([ "Remove token", () => this.move(p, card.id, "graveyard") ])
      return this.showMenu(items, x, y)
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

  // Puts the given cards back on top of the library in that order (they are already the top cards)
  reorderTop(p, ids) {
    const library = this.state.players[p].zones.library
    const byId = new Map(library.map((card) => [card.id, card]))
    library.splice(0, ids.length, ...ids.map((id) => byId.get(id)))
    this.log(`${this.who(p)} reorders the top of their library`)
    this.refresh(p, "library")
  }

  // `ids` limits the viewer to those cards (the top of the library while looking at it)
  openViewer(p, zone, ids = null) {
    this.viewing = { p, zone, ids }
    this.renderViewer()
    this.viewerTarget.show()
  }

  closeViewer() {
    this.viewing = null
    this.viewerSortable?.destroy()
    this.viewerSortable = null
    this.viewerTarget.close()
  }

  renderViewer() {
    const { p, zone, ids } = this.viewing
    const pile = this.state.players[p].zones[zone]
    let cards
    let title
    if (ids) {
      // Cards still among the top of the library, in library order
      cards = pile.slice(0, ids.length).filter((card) => ids.includes(card.id))
      title = `${this.who(p)}: scrying ${ids.length}`
    } else {
      cards = [...pile]
      if (zone !== "library") cards.reverse() // top of the pile first, like the library
      title = `${this.who(p)}: ${LABELS[zone]} (${cards.length}, top first)`
    }
    const head = el("div", "pt-viewer-head")
    head.append(el("strong", "", title), this.button("Close", "close", p, zone))
    const grid = el("div", "pt-viewer-grid")
    grid.append(...cards.map((card) => this.cardEl(p, zone, card)))
    this.viewerSortable?.destroy()
    this.viewerSortable = null
    if (!ids) return this.viewerTarget.replaceChildren(head, grid)

    // Scrying: the first card is the top of the library, and the order can be changed by dragging
    grid.firstElementChild?.classList.add("pt-top")
    this.viewerSortable = Sortable.create(grid, {
      draggable: ".pt-card",
      animation: 120,
      delay: 150,
      delayOnTouchOnly: true,
      onEnd: () => {
        const order = [...grid.children].map((node) => node.dataset.id)
        // Re-render after Sortable has finished with its own DOM changes
        setTimeout(() => this.reorderTop(p, order), 0)
      },
    })
    const hint = el("div", "pt-viewer-hint", "Drag to reorder. The first card, marked TOP, is the top of the library. Cards you don't move stay where they are.")
    this.viewerTarget.replaceChildren(head, hint, grid)
  }

  hover(event) {
    if (TOUCH) return // touch screens fake hover on tap; the menu's "View card" shows the preview
    const node = event.target.closest(".pt-card")
    if (!node) return
    if (node.dataset.image) this.showPreview(node.dataset.image) // tokens have no picture
  }

  showPreview(image) {
    this.previewTarget.src = image
    this.previewTarget.hidden = false
  }

  unhover(event) {
    if (!event.relatedTarget?.closest?.(".pt-card")) this.hidePreview()
  }

  hidePreview() {
    this.previewTarget.hidden = true
  }
}
