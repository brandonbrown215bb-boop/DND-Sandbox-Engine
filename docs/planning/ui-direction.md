# UI direction: pieces on the table (2026-12-05)

Planning input built on the [UI waste audit](ui-waste-audit.md). Not a queue:
order lives in [roadmap.md](../../roadmap.md). This version merges a first
draft with a counter-proposal; what was dropped and why is at the end.

## The problem in one line

The waste comes from the code, not the paint: roughly 200 hand-placed
`Button.new()` / `OptionButton.new()` calls, one per engine feature
(`local_room_view.gd` alone has "Eat ¼ day", "Eat ½ day", "Eat full day",
"Hood up/down", "Refuel"...). Paint those paper-coloured and you get the same
60 controls on parchment. So the first piece of work is a **verb list**, and
the look comes second.

## The idea

The walnut table fills the whole screen. There are no full-width bars. The UI
is a handful of flat pieces lying on the table at its edges, each casting a
shadow on the wood:

| Piece | Where | Job | Replaces |
|---|---|---|---|
| **Initiative wire** | top centre | Turn order in combat; quest note out of combat | Top bar, mode titles, "Current Turn", "Order:" strip, objective block, initiative popup |
| **Party medallions** | left edge (on the wire in combat) | Everyone's HP and status at a glance | Party rail and its glyphs |
| **Character card** | bottom left | My stats, my resources, my turn | Status line, turn-economy text, action dock |
| **Dice + result line** | bottom right, open table | What just happened | The Chronicle panel |
| **Journal tab** | bottom-right corner | The full log, on J | Chronicle filters |

Pieces are flat, screen-space, crisp and keyboard-driven. They are drawn as
objects (paper, leather, brass), not as panels. The camera frames the board
inside the space the pieces leave open.

Everything you act on works the same way: pick a **thing** (a mini, a door, an
item) or a **resource** (Action coin, a spell-slot pip), and one straight,
numbered list of verbs opens. Hovering a verb previews it on the board.

## The pieces

### Initiative wire (top)

- **Combat:** a thin brass wire across the top centre with a medallion per
  combatant hung in initiative order. The acting one hangs lower and larger,
  and this is the only place the current actor is named. Round number on a
  brass tag at the wire's left end.
- **Out of combat:** the wire holds one paper slip, the quest note: "Find a
  Crown fragment 0/3 · next: Ruins of Ashvale". Where you are is the slip's
  heading. Same height in every mode, so nothing jumps (T1, G4).
- **Initiative exchange (K5):** no popup. If someone can swap (Alert), their
  medallions can be dragged along the wire before round 1, with a "Start"
  tag. Nobody can swap: no step at all.

### Party medallions

- A painted-mini render inside a brass ring; the **ring itself is the HP
  track**, drawn as an arc. Readable first name on a ribbon in seat colour.
  Conditions as small ink marks on the rim (unconscious, poisoned…), with the
  full list on hover.
- Wax seal on the rim when something waits on that character: level-up ready,
  a reaction choice, a pending save (C3).
- Out of combat they stand in a column at the left edge. In combat they move
  onto the wire, so they're never shown twice.
- Click a medallion: the card shows that character (look only). Double-click or
  C: their sheet (P2).
- Portrait: until the hero-mini direction settles, a render of whatever mini
  the party uses. No generated or painted portraits (style.md).

### Character card (bottom left, about 40% of the width)

Shows whoever is acting, or whoever you clicked.

- Portrait, name, class and level, seat ribbon. **AC** as a shield with the
  number. HP bar with temp HP hatched.
- **Turn coins:** Action, Bonus, Reaction as brass coins that go dull when
  spent. Movement as pips, one per 5 ft.
- **Kit:** spell slots as pips per level ("1st ●●○ · 2nd ●○"), class resources
  as small tokens with counts (Channel Divinity 1, Second Wind 2, Ki 3…).
  Labels and counts come from the character's resources, never from a branch
  on a class or feature ID (ADR-0018).
- **Concentration** as a brass pin with the spell name.
- **The coins and pips are buttons.** Click the Action coin: the list of
  everything that spends your Action. Click a 1st-level pip: the spells you can
  cast at 1st. This is how untargeted and area things start (Fireball on an
  empty hex, Bless on three allies, Misty Step, Spirit Guardians).
- **Out of combat** the coins are replaced by travel facts: hexes left today,
  days of food, light left, Hit Dice.
- **End button:** a wax-seal button on the card's right end, Space.
  In combat it says "End turn". On the overworld it says who's next
  ("Pass to Thorin") and, on the last seat's turn, "End the day", because
  that's when the day actually rolls over (`overworld_state.gd`).

### Verb lists

One widget, used everywhere: a paper slip with a straight, numbered list.
Never a radial (a wheel covers the hexes around the target and stops working
past about five options or at "Protection from Evil and Good").

- **Opened from the card** (a coin or pip): the list opens directly above the
  card, so the whole board stays clear for previews.
- **Opened from the board** (an enemy, ally, door, chest): the list goes out
  into the nearest open table margin, away from the target and your own minis,
  with a thin ink leader line to the target. It never covers the hexes around
  what you clicked.
- **Click your own mini:** self verbs (Dodge, Dash, Disengage, Hide, move mode
  if there's more than one). This is where the dock's rare buttons and T2's
  orphaned dropdown go.
- **Hover a verb, see it on the board:** the move path, the area template, the
  reach, the hit chance ("16+ to hit · 55%") drawn on the hexes. Click or
  number to commit; a targeted verb then asks for its target on the board.
- **Hidden, not disabled:** a verb you can't use right now isn't listed. One
  you'd expect to see is greyed with the reason ("Shove: move adjacent first").
- **One live list:** only one numbered list takes 1–9 at a time. Opening a new
  one closes the old one. Esc closes the live one.

Under the hood: one list of verb entries per subject kind (self, ally, enemy,
object, item, hex, resource), each a label, a cost, a "can I?" check and the
rules call it already makes today. The coin/pip lists are the same entries
filtered by cost. The existing rules functions don't change.

### Pack (I)

A horizontal leather strip that unrolls beside the card, one chip per item
(name and count, an icon only if one is drawn from data). Selecting an item
opens its verb list above the strip, under the one-live-list rule. Items can be
dragged to an ally or a hex as a shortcut; the list's "Give to…" / "Drop here"
is the keyboard path. This is where the room view's item rows go.

### Dice and the result line (bottom right)

- 3D dice roll onto the open table in the bottom-right margin, not in a box
  and not over the board (K7). After the result line appears they fade, so a
  stale die never sits there while you explore.
- The result sits in a paper ribbon next to them, in plain words and as many
  lines as the event needs: "Aldric hits the Goblin: 16 + 5 = 21 vs AC 15 ·
  8 bludgeoning · the Goblin is bloodied." It stays until the next result.
- The **journal tab** in the corner opens the full log as a book (J), with the
  filters inside it, always at the latest page (C1, C2, X3).
- Prompts ("Select target hex"), slot bookkeeping and save notices never go in
  the journal (C4, G6).

### Things said on the board

Perception and search results that belong to a place ("Mira hears scratching
behind this door") appear as a small ink callout next to that object, and also
go in the journal. These reuse the floating callouts we already have, with one
rule: callouts on the same spot stack, never overlap (X10).

### Modals

One style: a paper sheet on the table, an ink rule under the title, brass for
the primary button only. Gold never means "focused"; focus is an ink underline
(G7, X6).

- **Character sheet:** three pages, Stats / Gear / Growth, paper tabs on the
  right. Ability scores and saves above the fold. Re-choice controls and
  automation toggles live on Growth only (M5, X13).
- **Shop:** a merchant's ledger: stock on the left, the pack of whoever's card
  is up on the right (M6).
- **Roster:** companions as medallions on a seating chart; drag or press a seat
  number (M4).
- **Rest:** Short or Long, then Hit Dice as dice you click, one per remaining
  die (M7).
- Event, Defeat and Crown cards stay (M9).

## Keyboard

Tab cycles targets on the board, Shift+Tab cycles party. Q / E / R open the
Action, Bonus and Reaction lists and F your own (A and B would clash with WASD
camera panning). 1–9 picks from the live list, Esc backs out
(replaces the Cancel button), Space ends the turn, C sheet, I pack, J journal,
M menu. Key hints are printed small on the pieces, not explained in How to Play
(M10).

## Order

1. **Verb list + combat.** Build the slip and the per-subject verb entries.
   Move every dock button (Attack, Spell, Features, Dodge, Actions, Don Shield,
   Cancel, move mode) into target / self / coin lists. Add hover previews.
   Delete the dock.
   *Built 2026-12-05, awaiting playtest.* The combat dock is a coin tray plus End
   Turn; lists open from the board or the coins (`VerbList`, `CombatVerbs`).
   Limits: the slip has the paper style but the coin tray still uses the old
   theme (step 2 restyles it); no "hits on N+" yet, because the attack bonus is
   only worked out inside the roll and isn't shared yet; choice popups (attack
   kind, slot, initiative exchange) are still the old `PopupMenu`; the old grid
   buttons stay as hidden nodes for the Actions menu and tests; Tab target
   cycling isn't built.
2. **Character card + medallions + dice.** Card with coins, kit, AC and seals;
   medallions with HP rings; dice on the table with the result ribbon; journal
   behind J. Delete the Chronicle panel and the party rail; let the board go
   full screen.
   *Built 2026-12-05, awaiting playtest.* `CharacterCard`, `PartyMedallion` and
   `ResultRibbon`; the shell lays them on a full-screen board; the overworld End
   button says "Pass to X" / "End the day". Limits: the card shows no travel
   facts out of combat yet (hexes left, food, light, Hit Dice); the room view's
   controls sit in the card on their old dark panel until step 4; the journal is
   the old Chronicle panel opened over the board, not a book; the ribbon is one
   record, not the full "16 + 5 = 21 vs AC 15" line; medallions stay in the left
   column in combat until step 3 hangs them on the wire.
3. **Initiative wire + quest note.** Initiative exchange as a drag.
   *Built 2026-12-05, awaiting playtest.* `InitiativeWire` replaces the top bar;
   Menu is its own brass button (M). Swaps are a drag or a numbered list from the
   owner's medallion, with a Start seal (`InitiativeTracker.exchange_options()`).
   Limits: the ally still agrees through the old reaction popup; the quest
   note's heading is the scene name ("Overworld Expedition"), not the hex or room
   you're in; the wire is taller than the note, so combat and the map don't share
   one height; monsters on the wire use the same token art as the board and show
   no HP.
4. **Room view + pack.** Convert the ~60 controls into verb entries for object,
   item, ally and self, plus the pack strip. Easier once rooms are on the 3D
   terrain board (X15), because objects are then minis you click.
   *Built 2026-12-05, awaiting playtest.* `RoomVerbs` reads the room view's live
   controls into self / ally / object / item lists; the old rows run on in a
   clipped holder; the card carries a short dock row and the pack strip opens on
   I; a medallion click picks who acts. Limits: rows are the old controls'
   wording and order (choices are "Help whom: Mira ▸" sub-lists, not targets
   picked on the board); no hover previews in rooms; no dragging items to an
   ally or a hex; exact-choice prompts (stow, refuel, pour) are still the old
   `PopupMenu`; rooms are still the 2D board (X15), so objects are clicked as
   hexes, not minis.
5. **Modals:** sheet, shop, rest, roster, creation.
   *Built 2026-12-06, awaiting playtest.* `PaperTheme` is the one modal look
   (via `ModalSurface`, choice popups too). Sheet in three pages; shop with
   shopper buttons and a pack column (and centred: it now sits on the HUD
   layer, fixing X4); rest as two buttons and Hit Dice as dice; roster as cards
   with seat buttons; creation on paper with ticked step tabs, captioned
   pickers and a one-scroll review. Limits: the sheet is still lines of text,
   not a laid-out D&D page, and Growth is the old class-training controls on
   paper; the roster isn't a drag-to-seat chart; creation's step layouts
   (species buttons, point buy) are unchanged; settings, help, events and the
   title menu got the paper look but no layout pass; floating board callouts
   ("Rested") can draw over a modal for a moment.

**Leftovers from steps 1–3**, *built 2026-12-06, awaiting playtest*:
- Out of combat the card shows travel facts: "8 h travel left · Hit Dice 1/1"
  on the map, then food, water and lit light (`CharacterCard.supply_line`).
- The Attack row says "hits on N+ (P%)" (`CombatVerbs.hit_estimate`).
- Tab steps through the enemies you can locate, nearest first, opening each
  one's list beside it. Shift+Tab steps the card through the party.
- The quest note's heading names the place: the hex's location or terrain, or
  the dungeon and room.

Limits: the odds are a plain d20 against AC (Advantage, Bless, cover and
reactions aren't counted), aren't drawn on the hexes, and a greyed
out-of-reach row shows its reason instead of the odds; travel is hours left
today, not hexes; Tab skips allies and objects.

The open quick fixes in the audit (X3, X4, K2, T2, G6 placeholder, M1) live in
UI that steps 1–3 delete; do them only if a playtest hits them first.

Done for each step: the logic suite passes, a 1280×720 capture shows the board
framed in the open space, every verb on that screen is reachable by keyboard,
and nothing appears twice.

## What was dropped, and why

- **Full-width top and bottom bars** (first draft): they framed the table like
  a browser window. Floating pieces cost about the same space and keep the wood.
- **Target-first only** (first draft): untargeted and area spells needed three
  clicks. The coins and pips fix it.
- **Two-letter party squares** (first draft): no HP, no status. Replaced by
  medallions.
- **A dice box** (first draft): empty most of the time.
- **Radial command arc** (counter-proposal): covers the hexes around the
  target, overflows past five verbs, and wraps long names onto three lines.
- **Generated or painted portraits** (counter-proposal mockups): style.md
  rules out generated pictures; portraits are mini renders.
- **Fanned spell cards** and **a sheet laid out like the printed D&D sheet**
  (audit): tiny, rotated or dense text at 720p.

## Open questions for the owner

- **Seats:** is it always hotseat on one monitor? If seats ever get separate
  screens, the card becomes per-seat; if not, seat colour on ribbons and base
  rings is enough.
- **Portraits:** the medallions and card need a mini render. That waits on the
  hero-mini direction; until then the current medallion art in a brass ring is
  fine.
