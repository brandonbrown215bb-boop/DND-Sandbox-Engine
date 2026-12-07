# UI waste audit (2026-12-05)

Input for planning the UI restructure. Not a queue: order lives in
[roadmap.md](../../roadmap.md).

The world now follows [the table style](../art/style.md) (walnut table, paper
map, terrain tiles, minis, one lamp, one serif). The UI is still the October
"Grimoire" shell: cool slate panels, sans-serif body text, gold corner
filigree, and a button for every engine feature that landed since. It looks
like a different game wrapped around the board, and it eats most of the screen.

Each item is tagged **bug** (wrong or broken), **waste** (space, clicks or
words that buy nothing), or **style** (fights the table look).

## Evidence

Recent (Dec 4–5):
- `.artifacts/playtest-stat-sculpt/01_overworld_table_day.png`, `02_overworld_table_night.png` — new paper map with the current HUD.
- `.artifacts/playtest-stat-sculpt/03…08*.png` — new terrain-tile board, **no HUD captured**.
- `.artifacts/crown-playtest-20261204/shots/` — full run on the old hex textures: setup, creation, roster, overworld, dungeon, combat, events, defeat, completion.

Older (Oct 4, layout mostly unchanged): `docs/ui/reference/implemented/`
— title menu, character sheet, shop, dungeon.

Gap-fill capture (Dec 5, 1280×720, table map and 3D board turned on, isolated
save profile): `.artifacts/ui-capture-20261205/shots/` (70 shots; driver
`capture_ui.gd`, logs `run2.log`). It covers: title, settings, setup, every
creation step, roster, overworld table with Menu / How to play / portrait
inspector / Town menu / shop / rest, both character sheets paged through
(including Fighter training and the level-up section), dungeon map, the local
room view paged through, and two combats on the 3D board (initiative popup,
turn start for fighter, cleric and ranger, spell / feature / Actions menus,
attack targeting, attack-choice and slot popups, victory overlay).

**Still not captured:** reaction prompts (none fired), the Hit Dice spender
(the party was at full HP), Wizard spell prep and Druid forms (no such class
in the party), and the defeat/completion screens on the new look (the Dec 4
shots of those still apply).

## Everywhere

- **G1 style.** Two art directions on one screen. The world is warm paper, walnut and brass. The UI is cool slate (#1e2028-ish) with a sans body font. style.md says "one serif family for everything in the world and the HUD", and the HUD breaks that on every label.
- **G2 style.** Gold filigree corners on every panel, nested panels included. It's the only brass in the UI, and it reads as stock fantasy-app chrome rather than an object on the table.
- **G3 waste.** At 1280×720 the overworld board gets about 55% of the screen. The Chronicle alone takes a fixed 25% of the width in every mode.
- **G4 waste.** Every mode has a caps title nobody needs: OVERWORLD EXPEDITION, DUNGEON DELVE + "Dungeon Crawler Mode", TACTICAL COMBAT. The board already tells you where you are.
- **G5 waste.** The current actor shows up in three places at once: the top bar ("Current Turn: Lydia Windrider"), the ▶ on the party rail, and the bottom status line.
- **G6 bug (fixed 2026-12-05, except the placeholder strip).** Debug and placeholder text reaches the player: the scene default "Initiative Tracker List" (combat dock), "=== Round 1: X's Turn ===" with literal equals signs, "moved to hex (3, -1) (Spent 4.0 movement points, 300 min travel)", "Moved to room (5, 0) (4)", "Game saved to 'quicksave'".
- **G7 style.** Button styles disagree. There are filled, outlined and borderless variants, icon+text next to text-only, and the gold highlight means "primary", "selected tab" and "focused" depending on the screen.
- **G8 waste.** Names are cut to 6 characters ("Alustr", "Sir Ka") to fit a 72px rail.

## Party rail (left)

- **P1 waste.** Each member is a medallion, a cut-off name, "12/12", a thin bar, "P1 *" and sometimes "• Status". The ▶ ◇ * glyphs are cryptic enough that the How to Play text has a paragraph explaining them, which is a sign they don't work.
- **P2 waste.** Clicking a portrait opens a small popup, and that popup has a "Character sheet" button. That's two clicks to reach the sheet.
- **P3 style.** The portraits are generic medallions. Now that party members are painted minis, the mini itself is the obvious portrait.

## Top bar

- **T1 waste.** The overworld objective block is three lines, so the header is 80px on the overworld and 45px everywhere else. The layout jumps every time the mode changes.
- **T2 bug/waste.** In combat, an unlabeled empty dropdown sits next to Menu. It's the movement-mode picker (`combat_hud.gd` puts it in `RightBox`), parked far from the board and with no label.

## Bottom bar (overworld / dungeon)

- **B1 waste.** "Race: Elf | Level: 1 | Speed: 6 hexes | Shared controls" is a dev status line. Race never changes mid-turn, and "Shared controls" is jargon.
- **B2 waste.** "Town" looks like a plain label, but it's how you get into town.
- **B3 waste.** "Explore room-by-room to find the crown fragment." is a fixed hint that takes up the dungeon bar for the whole delve.

## Chronicle (right)

- **C1 waste.** Each entry is a card with a sequence number, a category header and wrapped text, which comes to about 3 lines per event and 7–8 events on screen. Players never use the sequence numbers.
- **C2 waste.** The All / Rolls / Combat / System filter row is always on screen, and it's a niche feature.
- **C3 bug.** Instructions go into the log and scroll away. For example, "earned a level-up. Open the character sheet and press Advance class level to take it." A pending level-up should show on the character, not in the log.
- **C4 waste.** UI prompts get logged as events ("Casting Guiding Bolt. Select target hex."), along with bookkeeping ("expended a level 1 spell slot") and repeats ("Stumbled upon a Dungeon entrance" followed by "Entered Dungeon").

## Combat

- **K1 waste.** The action dock has 8 buttons in two rows: Attack, Spell, Features, Dodge, Cancel, End Turn, then Actions and Don Shield. Cancel is visible with nothing to cancel. Dodge gets its own button while Dash, Disengage and Help are buried under "Actions", which is arbitrary. Don Shield is rare and still always on screen. Flight Up/Down and the movement picker get added on top of that.
- **K2 bug.** The dock says "Enemy turn" while the banner says "● SELECT — choose an action". `vtt_shell.gd` prints "Enemy turn" whenever there's no active character, and that includes the start-of-combat initiative step.
- **K3 waste.** The most important combat information, Action / Bonus / Reaction / Move left, is one small trimmed text line ("Action ✓ · Bonus – · …").
- **K4 waste.** The banner shows the internal mode name ("● SELECT", "● SPELL", "● FEATURE").
- **K5 bug/waste.** Every combat opens with an initiative-exchange popup for each eligible player, sitting on top of the board. In the screenshots its question isn't visible, only the options "Keep initiative / Name (roll)…". It's nearly always "keep", and it blocks the start of every fight.
- **K6 waste.** Initiative order is a text strip ("Order: a › b › c") jammed next to the status line.
- **K7 style.** The 3D dice roll in black space at an arbitrary screen spot, not on the table.
- **K8 waste.** Spell list rows are long strings ("Guiding Bolt (1st) — Cleric 1st slot") in a plain ItemList.
- **K9 waste.** HP over the tokens is a hairline green bar, which is hard to read on the busy tile textures.

## Dungeon map

- **D1 waste.** The dungeon screen is six hexes in a field of black, so about 80% of the screen is empty.
- **D2 waste (worst offender, code only).** The local room view is a stacked control panel: actor picker, movement mode, "Slow crossing" toggle, search sense (Look / Listen / Medicine / Survival), help choice + recipient + mode, objects dropdown, study topics, a knowledge text box, then rows for containment, familiar summon/presence, revival targets, created creatures, alarm modes, item lifecycle, aftermath and item / slot / recipient. That's about 23 buttons and 20 dropdowns. You choose what's on the board from dropdowns instead of clicking it.

## Overworld map

- **O1 style.** The new paper map is the best-looking thing in the game. It sits inside a dark slate frame that kills the warmth.
- **O2 waste.** Place labels ("Caverns of Gloom") are tiny red italics that can't be read at default zoom.

## Modals and menus

- **M1 waste.** Title menu: "Content diagnostics" is a dev tool on the player's title screen. The game is called "Top Down Party Game" in some places and "Crown & Company" in others.
- **M2 waste.** Campaign setup: the one campaign sits in a full-height list that's 80% empty. It shows "Created by Unknown Creator", and the party-size − / + buttons are 600px apart.
- **M3 waste.** Character creation review: the name appears three times (text field, summary list, footer card), as does class / species / background. The summary's inner scrollbar cuts off the skills list. Item descriptions sit inline in parentheses. The six step tabs look like buttons and don't show which steps are done.
- **M4 waste.** Camp roster: in a 560px modal with the rest of the screen empty, only 1.5 companion cards fit, so it scrolls. Each card has "Join under [Seat ▾]" + Recruit + a full-width "Not now", and there's a paragraph of instructions on top.
- **M5 waste.** Character sheet: one long column where automation toggles ("Automatically use Indomitable…"), equipment actions (Stow shield), progression links and vitals are mixed together, with ability scores pushed below the fold. Revival consent shows as "Target permission: Unknown".
- **M6 waste.** Shop: a "Shopper" dropdown where clicking a portrait should do, two nested scrollbars in a small modal, and "Insufficient Gold" as a disabled button.
- **M7 waste.** Rest: "Make Camp — Choose Rest" opens with a paragraph of rules text. Hit Dice are one button per die type with long labels ("Spend Fighter d10 Hit Die (1 remaining)").
- **M8 unaudited.** Class training / level-up creates 76 buttons in code. It's very likely the second-worst screen and needs a capture.
- **M9 fine.** Event cards, Defeat and Crown Reclaimed are small, clear and do one job. Only the wording needs work ("Load Safe Save", "Next event…").
- **M10 waste.** How to Play is a wall of text, mostly explaining UI glyphs (see P1).

## New from the gap-fill capture

Confirmed on the new look: G1–G8, P1–P3, T1–T2 (the dropdown is "Walk · 30 ft" once a
turn starts and empty before that), C1–C4, K1–K6, K8, D1, D2, M1, M3, M5, M10.

- **X1 bug (fixed 2026-12-05: `ModalSurface.show_title`).** Choice popups never show their question. The initiative exchange shows only "Keep initiative / Thorin [Seat 1] (13)…". The slot picker shows only "Level 1 (3 remaining)" with no spell named. The attack-choice popup has no title. Everything that goes through `_request_popup_choice` has this problem.
- **X2 bug (IDs fixed 2026-12-05; the Adrenaline Rush count is still open).** Raw IDs reach the player. On the sheet: "priests_pack", "guiding_bolt, shield_of_faith". In the feature list: "short_or_long_rest". As a room-view spell target: "Thorin Oakshield · pc_orc_-9223371408011163195". The feature list also shows "Adrenaline Rush (2/1 uses…)" with the count the wrong way round.
- **X3 bug.** The Chronicle doesn't follow play. Through both fights it sat on entries 2–7 ("Aldric joined the party…") with "New (24) ↓" at the bottom, so during combat the log only ever showed old history.
- **X4 bug (table map on).** The General Store opened off-centre: bottom right, clipped behind the Chronicle, mostly off-screen. Seen once in capture, needs a live check.
- **X5 waste (D2, now seen).** The room view squeezes the board into the top ~400px and puts a scrolling panel of about 60 controls under it. Many are disabled ("Eat ¼ day", "Hood up/down", "Refuel", "Pour", "Cut tether", "Wait 8 hours"), several dropdowns are empty with no label, and End Turn / Inspect / Open / Unlock / Pick lock / Pry are stretched into tall empty boxes. The board itself is still the old flat textures, with "Stone 10 ft" / "Wood 10 ft" text printed on wall hexes, plain yellow squares for objects, and a name tag covering the door.
- **X6 style.** There are four modal looks. Gold-framed: sheet, help, settings. Frameless dark box: rest, victory, the spell/feature picker. Bare PopupMenu: Actions, initiative, slots. Tooltip card: portrait inspector. VICTORY is green sans text.
- **X7 waste.** The victory overlay puts "Main Menu" right next to Continue.
- **X8 waste.** The spell/feature picker covers the left half of the board, where your own minis are, at the moment you need to see the board. It shows four rows, with jargon like "Spellcasting (WIS) ordinary slot".
- **X9 waste.** Dodge has its own button and is also in the Actions menu. That menu is a flat list of 12 lines that all end in "(Action)".
- **X10 bug.** Floating callouts pile up on the overworld: "+H… Restored" overlaps "Rest…" on the party flag.
- **X11 waste.** Settings opened from the title screen offers "Resume" and "Quit to Menu". Toggles that are on get the same gold highlight as focus. Preview toggles (table map, 3D board) are exposed as player settings.
- **X12 waste.** Character creation: the Equipment step also holds the background skills and origin feat. Its dropdowns have no labels (a bare "INT", a bare "Spare the Dying"). Review has three scrollbars on one screen. On the species step the info panel is mostly empty next to 11 big buttons.
- **X13 waste.** The character sheet is about six screens tall at 1280×720. Re-choice controls (Choose two Fighter skills, Replace style 1, Replace mastery 1–3) sit inline on it permanently, and the skills column doesn't line up.
- **X14 waste.** The combat header changes from "TACTICAL COMBAT" to "Combat · Round 1", the turn banner says "Round 2" again, and the status line cuts names off ("Thorin Oakshie", "Varis Firehear").
- **X15 style.** The art changes style on the way in. The dungeon map and room view are flat old textures in black space (with dice floating in that space), and then combat cuts to the 3D table. style.md says that's never supposed to happen.
- **X16 waste.** The portrait inspector is a half-empty card that overlaps the header and repeats what the rail shows.

What works and is worth keeping: the 3D board reads well at 1280×720, the
centred "Mira's Turn / Round 2" banner, dice landing on the table in combat
with a small "d6 1" result chip, the event cards, and the attack-choice popup
opening *at the target*. That popup is already the "verbs on the thing" idea
below, just unstyled and missing its title.

## Patterns

Almost all of the above falls into six buckets:
1. **Rare actions on permanent buttons:** Don Shield, Cancel, Dodge, log filters, movement picker, Content diagnostics.
2. **Dropdowns instead of pointing at things:** seats, shopper, room objects, help recipients, item recipients.
3. **Words where a token would do, and glyphs where words are needed:** turn economy, HP and seat ownership are text; ▶ ◇ * need a manual.
4. **The same fact shown several times:** current actor ×3, name ×3, mode titles.
5. **The log used as UI:** instructions, prompts and debug coordinates in the Chronicle.
6. **Two art directions:** a slate/sans app shell around a paper/brass/serif table.

## Directions to evaluate

The worked-out proposal is [UI direction](ui-direction.md); the list below is
the raw input it was built from.

The idea that fits ADR-0035: **the table is the UI.** Anything the player
handles is a paper or brass object at the edge of the table under the same
lamp, never an app panel floating over it. The catch, so we don't fool
ourselves: this is a *skin and a layout*, not literal 3D. Panels stay flat,
screen-space, crisp, and fully keyboard-driven. Text tilted in perspective
or a sheet you have to zoom into is a worse UI with a nicer story.

Candidates, roughly by payoff:

1. **Character card tray (bottom edge).** The active character is one paper card: the mini as portrait, an HP track, and Action / Bonus / Reaction as three brass tokens that flip when spent, plus movement pips. The other party members are small cards stacked along the left edge, with seat colour on the card edge instead of "P1 *". A pending level-up is a wax seal on the card. *Fixes P1–P3, K3, G5, C3.*
2. **Verbs live on the thing.** Click your mini to get its moves; click a target to get the verbs that apply ("Longsword +5", "Guiding Bolt", "Shove"). Spells come up as a fanned hand of cards with slot pips. The dock shrinks to End Turn plus a single "More…" for rare actions, and numbered hotkeys work for every verb. In rooms, the same click-the-object rule replaces the dropdown farm. *Fixes K1, K4, K8, D2, pattern 2.*
3. **Chronicle as a scribe's strip.** By default it's one or two lines at the bottom of the board with the latest roll result. The full journal opens as a book on demand. Prompts and bookkeeping never get logged. *Gives the board its 25% back. Fixes C1–C4, G6.*
4. **Quest note.** Objectives go on a pinned paper slip in a map corner (a folded tab during fights). No mode titles, a single header height. *Fixes T1, G4, G5.*
5. **Modals as table papers.** The character sheet laid out like an actual D&D sheet, the shop as a merchant's ledger, events as cards drawn from a deck, and the roster as a seating chart where companion minis get dragged to a seat. *Fixes M3–M7.*
6. **Dice land on the table.** *Fixes K7.*
7. **Initiative exchange becomes an opt-in.** "Keep" is the default, and a swap is offered from the initiative strip, not as a blocking popup. *Fixes K5.*

Quick fixes that don't need the redesign: X1, X2 and G6's log wording are done.
The rest (X3 Chronicle not following, X4 shop placement, the G6 "Initiative
Tracker List" placeholder, K2 "Enemy turn" mislabel, T2 the orphaned movement
dropdown, M1 dev button on the title screen) live in UI the restructure
replaces, so they wait for it.

Suggested order if this goes ahead: quick fixes → combat tray
+ verbs-on-target (that's where play time goes) → Chronicle strip → room view
→ modals. Each step needs keyboard paths and 1280×720 legibility as part of
done.
