# Player UI Contract

- Status: Implemented presentation; validation limits recorded in [visual acceptance](VISUAL_ACCEPTANCE.md)
- Decision basis: [ADR-0003](../decisions/0003-player-vtt-shell-and-activity-history.md)
- Target: desktop monitor, mouse primary, 1280 x 720 minimum composition
- History capacity: 200 top-level activity records per campaign

## 1. Authority and scope

This document defines what a player must see and be able to do in the Crown
milestone interface. It is a target contract, not a claim that the current UI
already behaves this way. The approved implementation and visual limits are
recorded in [visual acceptance](VISUAL_ACCEPTANCE.md); obsolete pre-overhaul
research no longer defines the interface.

This contract covers:

- the persistent gameplay shell used by combat, overworld, and dungeon views;
- the activity rail and exact roll-breakdown behavior;
- shared component, interaction, modal, accessibility, and theme boundaries;
- the player-facing shape of menus and secondary gameplay screens; and
- evidence required before the redesign can be called shipped.

Implementation checkpoint (2026-10-04): the shared container shell, grimoire
profile, compact party rail, action dock, Chronicle, modal focus policy, and
secondary screens are implemented. The approved concept and production-scene
captures are retained in [visual acceptance](VISUAL_ACCEPTANCE.md).
Attack records preserve the final d20 terms, modifiers, AC comparison,
applied damage, and grouped Extra Attack swings. Other gameplay messages stay
readable as narrative records; this UI work does not add structured arithmetic
to resolvers that do not already emit it. Existing activity/save validation
and the 200-record campaign boundary remain authoritative.

It does not add network multiplayer, split-screen, controller support, chat,
GM-only information, private rolls, or third-party theme packaging.

## 2. Player-experience invariants

1. **The board owns the room.** World and tactical play receive the largest,
   quietest area. Chrome frames play; it does not compete with it.
2. **Common information stays put.** Party, scene context, activity, and the
   primary action zone occupy consistent edges across gameplay scenes.
3. **The next action is legible.** The current actor and available primary
   actions are visible without opening a menu or reading the activity rail.
4. **Nothing important is hover-only.** Hover is the fast mouse path. Click,
   pinned expansion, and keyboard focus expose the same content.
5. **The UI reports resolved truth.** Cards display values emitted by gameplay
   resolution. Presentation code never re-rolls or re-computes outcomes.
6. **Interruption is survivable.** Changing scenes, opening a modal, saving,
   loading, or reading older activity does not discard context.
7. **A modal is actually modal.** When a modal is open, world input and
   underlying HUD actions are blocked until it closes.
8. **State is not encoded by color alone.** Text, iconography, shape, or
   position accompanies color for selection, danger, success, and ownership.

## 3. Gameplay shell

### 3.1 Reference composition at 1280 x 720

The reference geometry is a layout contract, not an instruction to use fixed
pixel positioning. Godot `Container` nodes own resizing.

Since [UI direction](../planning/ui-direction.md) steps 2-3 (2026-12-05) the
board fills the whole screen, and the UI lies on it as pieces
(`VttShell._place_pieces`):

| Piece | Where | Behavior |
| --- | --- | --- |
| Initiative wire | top centre | `InitiativeWire`. Combat: a medallion per combatant in initiative order, the actor hung lower, larger and named; round on a tag at the left end. Out of combat: the quest note, a paper slip with the place as heading and the objective on one line (full text on hover) |
| Menu | top right | Save, sheet, settings, companions, how to play; M |
| Party medallions | left edge column, out of combat | `PartyMedallion`: portrait in a ring that is the HP track, condition dots, wax seal for a pending level-up; shrinks to 46 px when the card leaves too little room. In combat they hang on the wire instead |
| Character card | bottom left, ≥40% wide | `CharacterCard`: actor (or the clicked character, look only), AC, HP with temp hatched, movement pips in combat, slot pips, class resources, concentration; out of combat, travel facts (hours of travel left, Hit Dice, food, water, lit light); carries the scene's dock |
| Result ribbon | bottom right | `ResultRibbon`: latest non-system activity record; Journal tab beside it |
| Dice | above the ribbon | `DiceTray3D` on the open table; fades after the roll |
| Journal | over the right side | The old Chronicle (`ActivityRailWidget`), closed by default, toggled with J or the tab |
| Board | everything else | Never scrolls; frames itself in `VttShell.framing_rect()` |

The 3D battle board and the 2D dungeon camera frame the room inside
`frame_margins()` (the space the pieces leave open), and `allows_world_point`
ignores pointer input over a piece. Keys: J journal, C sheet of whoever is on the
card, M menu, Esc returns a look-only card to the actor. In combat Tab opens the
next locatable enemy's list (nearest first) and Shift+Tab steps the card through
the party.

The old context bar stays as a hidden node so scene code that writes its labels
keeps working; the shell reads the objective label for the quest note, and the
heading from the scene's `place_name()` (hex location or terrain; dungeon · room).

**Initiative exchange (step 3):** no popup. Before round 1, when someone can swap
(`InitiativeTracker.exchange_options()`), the wire shows everyone's roll in the
order round 1 will run, rings the owners who can swap, and adds a Start seal.
Drag an owner onto an ally, or click/Enter the owner for a numbered list of
allies. The ally still agrees through the ordinary reaction prompt. Start ends
the swaps; nobody able to swap means no step at all.

```text
| (o)           [R2]--(o)-(o)-(O)-(x)-(x)--  or  [quest note]          [Menu] |
| (o)               out of combat only: medallions left      [journal on J] |
| (o)                         BOARD                                           |
| (o)                    world or tactical                                    |
| (o)                                                                         |
| +----------- character card ------------+            [dice]                 |
| | portrait  name  AC  HP / kit          |  +------- result ribbon ---+---+  |
| | dock: coins · End Turn                |  | latest result           | J |  |
+-+---------------------------------------+--+-------------------------+---+--+
```

### 3.2 Top of the table

The wire or quest note says where you are and what's next (or whose turn, in
combat); the Menu button is the only control beside it. Neither becomes an
action bar: save, settings, character sheet, return-to-menu and quit live behind
Menu unless a scene requires one of them as its primary task.

### 3.3 Party rail

Each occupied slot shows, in this order:

- portrait or stable silhouette;
- character name or an unambiguous shortened form;
- HP as bar plus current/max values;
- condition markers; and
- logical-seat ownership when more than one seat exists.

Current actor, selected character, downed state, and acting seat must remain
distinct visual states. Clicking a slot selects or inspects according to the
current scene; it never silently changes party leadership or seat ownership.

### 3.4 Action dock

The action dock mounts the existing contextual-action concept as one shared
component. It contains:

- the current actor identity and remaining action resources;
- three to six primary actions as icon-plus-label controls;
- an overflow control for lower-frequency actions; and
- a scene-specific end/confirm action at the far edge when one exists.

Unavailable actions remain in place when their location aids learning, but
show a concise disabled reason on hover/focus. A scene must not expose two
equally dominant confirm buttons.

Combat may add a compact initiative strip directly above the dock. Overworld
and dungeon views may replace that strip with travel, formation, or room
context. They do not rearrange the shell edges.

**Combat (2026-12-05, [UI direction](../planning/ui-direction.md) step 1):** the
combat dock no longer shows the button grid. It shows a coin tray (Action ·
Q, Bonus · E, Reaction · R, Yourself · F) and End Turn. Every combat verb opens
in one numbered `VerbList` (`src/ui/widgets/verb_list.gd`): click an enemy, an
ally or yourself on the board, or press a coin. Rows come from `CombatVerbs`
(`src/combat/combat_verbs.gd`), which reads the HUD's existing spell, feature and
ordinary-action projections. Target-first rows start the normal action and then
pass the click on that creature to `CombatState._on_hex_clicked`, so every rule
path is unchanged. An enemy's list offers only spells whose data has an attack
roll, a save or damage (`CombatVerbs.is_hostile`); an ally's list offers the
rest. Rows that would read identically (the same spell granted by two sources and
paid the same way) are merged. Hovering a row previews it on the board: attack reach and the
AC/cover badge, or a spell's range and sphere. The old grid buttons stay as
hidden nodes that still drive the same signals. Choice popups (attack kind, slot)
are still `PopupMenu`s; the initiative exchange moved onto the wire (§3.1).

**Rooms (2026-12-05, step 4):** the room view's old rows (`LocalRoomView`) still
run every rule call and the checks still drive them, but they sit in a zero-size
clipped holder: not drawn, not clickable, not tabbable, yet not hidden, because a
hidden parent stops their choice popups from opening. The card shows a short
dock row (Yourself · F, Pack · I, Room map, the encounter, End Turn), and
`RoomVerbs` (`src/dungeon/room_verbs.gd`) reads the live controls into numbered
lists: your own (F or your mini), an ally's mini (Act as, spells aimed at them,
Rescue/Cut tether), an object, or a pack item (I opens the strip of chips above
the card). Clicking a medallion in a room picks who acts. A Button becomes a
row; a disabled one isn't listed; an OptionButton becomes "Name: choice ▸" that
opens its options and returns; a toggle flips; a LineEdit asks for text; Labels
become the subtitle. A row added to the room view appears in its list without
changing `RoomVerbs`.

## 4. Activity rail

### 4.1 Purpose and contents

The activity rail is the recoverable account of what the game resolved. It
contains rolls, combat outcomes, healing, resource changes, important travel
or event results, and concise system notices. It is not debug output and does
not print stack traces, internal IDs, or implementation diagnostics.

For player-visible outcomes, structured cards replace the global transient
dice popup and legacy text log. Brief world-anchored callouts may reinforce an
outcome, but they cannot become a second competing history or obscure input.

The default tabs are:

- **All** - every player-facing record;
- **Rolls** - checks, saves, attacks, damage, healing, and table rolls;
- **Combat** - turn, condition, damage, healing, defeat, and resource events;
- **System** - save/load and other player-relevant state notices.

Filters change the view, not stored history. The Crown milestone has no
destructive player-facing "clear history" action.

### 4.2 Ordering and scrolling

Records are chronological, oldest at the top and newest at the bottom.

- If the player is at the bottom, a new record follows automatically.
- If the player has scrolled upward, the viewport does not move. A `New (N)`
  control appears and returns to the newest record when activated.
- Switching filters preserves an independent scroll position per filter for
  the session when the matching content still exists.
- Loading a campaign opens at the newest record. Scene transitions preserve
  the current rail position.
- The rail scrolls independently of the board and action dock.

### 4.3 Record-card anatomy

Every card has a collapsed summary that is useful without hover:

```text
+--------------------------------------+
| 12  Elowen - Longsword      HIT       |  outcome and actor
|     1d20 + 5 = 17 vs AC 14            |  concise resolved summary
|     8 slashing                         |  optional secondary outcome
+--------------------------------------+
```

Hovering or keyboard-focusing the arithmetic row opens a non-blocking detail
surface. Clicking the card pins the same detail inline until clicked again.

```text
Attack roll
  d20                     12
  Strength                 +3
  Proficiency              +2
  --------------------------------
  Final total              17
  Target AC                14
  Result                   Hit by 3

Damage
  1d8                       5
  Strength                 +3
  --------------------------------
  Slashing damage           8
```

Individual die results are shown for multi-die rolls. Kept, discarded,
critical, minimum, and maximum dice have labels or marks in addition to color.
Source labels use player language such as `Bless`, `Cover`, or `Proficiency`,
not resolver property names.

### 4.4 Grouping

One player intent produces one top-level card when its results belong together.
An attack card may contain attack and damage sections. A spell affecting many
targets may contain a parent summary with expandable target rows.

The 200-record capacity counts top-level cards. A complete parent and its child
rows are trimmed as one unit; history must never retain orphaned arithmetic.

## 5. Activity data contract

### 5.1 Ownership boundary

The component that knows the final gameplay outcome publishes the record.
`Dice` may generate primitive die results, but it does not know enough to
publish an attack, save, check, damage, or healing record on its own.

The resolver publishes exactly once after modifiers, target numbers, and
outcomes are settled. The UI renders the published values and does not infer
missing math. Records are immutable after publication except for explicit
version migration during load.

### 5.2 Versioned plain DTO

The implementation may use typed resources or classes internally, but the
persistence boundary is a versioned dictionary containing only JSON-safe
values. Its canonical top-level fields are:

| Field | Contract |
| --- | --- |
| `schema_version` | Positive integer; current writer version |
| `id` | Campaign-unique stable string |
| `sequence` | Monotonically increasing integer used for ordering |
| `category` | `roll`, `combat`, `world`, or `system` |
| `kind` | Stable subtype such as `attack`, `saving_throw`, or `damage` |
| `actor` | Optional stable character/entity reference plus captured display name |
| `targets` | Present array containing zero or more stable references plus captured display names |
| `title` | Player-facing short label |
| `summary` | Player-facing collapsed result |
| `outcome` | Optional stable result code plus player-facing label |
| `campaign_time` | Optional turn/day/scene context; not wall-clock authority |
| `scene_context` | Stable encounter, room, or region references when available |
| `payload` | Kind-specific resolved detail |
| `visibility` | `public`; reserved for future networking without enabling secrecy |

`schema_version`, `id`, `sequence`, `category`, `kind`, `title`, `summary`,
`targets`, `payload`, and `visibility` are required. `actor`, `outcome`,
`campaign_time`, and `scene_context` may be absent when they have no truthful
value. An empty string does not substitute for a missing optional value.

Captured display names preserve readable history if content labels change.
Stable references retain traceability. Missing optional references do not make
an otherwise readable historical card unloadable.

### 5.3 Roll payload

A roll payload contains:

| Field | Contract |
| --- | --- |
| `formula` | Player-readable formula at resolution time |
| `dice_terms` | Dice groups with count, sides, individual results, kept flags, labels, and subtotal |
| `modifiers` | Ordered player-facing label, signed value, and optional source reference |
| `natural_total` | Sum of kept dice before modifiers |
| `final_total` | Authoritative resolved total |
| `comparison` | Optional comparison kind, target value, margin, and result |
| `sections` | Optional nested resolved sections such as attack and damage |

Example shape:

```json
{
  "schema_version": 1,
  "id": "activity-004281",
  "sequence": 4281,
  "category": "roll",
  "kind": "attack",
  "actor": { "id": "pc-elowen", "name": "Elowen" },
  "targets": [{ "id": "goblin-3", "name": "Goblin" }],
  "title": "Longsword",
  "summary": "17 vs AC 14 - Hit",
  "outcome": { "code": "hit", "label": "Hit" },
  "visibility": "public",
  "payload": {
    "formula": "1d20 + 3 + 2",
    "dice_terms": [{
      "count": 1,
      "sides": 20,
      "results": [12],
      "kept": [true],
      "label": "d20",
      "subtotal": 12
    }],
    "modifiers": [
      { "label": "Strength", "value": 3 },
      { "label": "Proficiency", "value": 2 }
    ],
    "natural_total": 12,
    "final_total": 17,
    "comparison": {
      "kind": "armor_class",
      "target": 14,
      "margin": 3,
      "result": "hit"
    }
  }
}
```

### 5.4 Persistence and failure behavior

- Activity history is campaign-scoped and saved through `SaveManager` as a
  versioned plain DTO collection.
- Save/load preserves record order, the next sequence value, and every value
  required to display arithmetic after a fresh-process relaunch.
- The writer stores at most 200 top-level records. The loader also clamps to
  the newest 200 so older or externally modified saves cannot bypass the cap.
- A malformed record is skipped with a non-fatal diagnostic. One bad record
  must not prevent the campaign from loading or mutate active managers before
  save validation succeeds.
- Unsupported future record versions are not guessed at. They are omitted with
  a player-safe notice and a diagnostic suitable for test evidence.
- UI-only state such as filter, pinned cards, rail width, and hover state is not
  campaign save data.

## 6. Shared component contracts

| Component | Responsibility | Must not own |
| --- | --- | --- |
| `VttShell` | Stable edge layout, modal layer, board slot | Gameplay resolution |
| `ContextBar` | Place, objective, turn/round, global menu | Scene-specific action grids |
| `PartyRail` | Party summary and selection/inspect intent | Party mutation rules |
| `ActivityRail` | Filtering, scrolling, record presentation | Roll calculation or persistence writes |
| `ActivityCard` | Collapsed, hover/focus, pinned detail states | Domain labels inferred from raw IDs |
| `ActionDock` | Contextual action presentation and intent signals | Action validity or resource mutation |
| `ModalSurface` | Focus trap, dismissal policy, underlying-input block | Direct scene-tree replacement |
| `StatBar` | Labeled current/max visualization | Entity mutation |
| `Tooltip` | Short explanation anchored to a control | Sole access to required information |

Scene coordinators provide models and receive intent signals. Reusable UI
components do not reach through deep scene paths to gameplay nodes.

## 7. Secondary screen contracts

### Main menu

The first screen presents `Continue` when a valid campaign exists, `New
Campaign`, `Load`, `Settings`, and `Quit`. Mod diagnostics and content-collision
details move to a deliberately opened diagnostics surface, not the primary
menu.

### Character creation

Creation is a stepped, reversible flow with persistent visible progress. Each
choice shows its gameplay consequence before confirmation. Generated names are
editable and never replace intentional naming. Summary and backtracking are
available before committing the character.

Creation is a paper spread on the walnut table (`PaperTheme`). Step tabs tick
the steps that are done and raise the open one; a picker whose first entry is
"Choose …" gets that phrase as a caption above it. Review has one scroll, no
Name row (the name field is beside it) and gear without inline descriptions.

### Camp roster

Camp roster remains a focused modal task. Character identity and status lead;
seat, companion, leadership, and formation controls are grouped by decision
rather than repeated as a dense row of equal-weight buttons.

Companions are cards side by side. Seats are numbered buttons ("Played by seat
1 2"); with one seat nothing is shown. Recruit is the brass button, "Not now"
sits beside it. The seat dropdowns stay hidden as the selection.

### Character sheet, settings, shop, and event dialogs

These use the shared modal surface when invoked during play. Opening them
blocks underlying map and action-dock input. Close behavior, title placement,
spacing, and focus treatment are consistent.

Every modal is a paper sheet on the dimmed table: `ModalSurface` gives its
content `PaperTheme` (paper, ink, one serif; brass only on the primary button;
focus is an ink underline) and turns light colour overrides into ink
(`PaperTheme.ink`). Choice popups get the same theme. No gold frames.

- **Character sheet:** three pages on paper tabs at the right, Stats / Gear /
  Growth, keys 1–3. Stats leads with vitals and six ability cells (score,
  modifier, save). Re-choice controls, training and the standing choices
  (revival, willing target) live on Growth. Sections stay direct children of
  the sheet's content, tagged with a `sheet_page` meta.
- **Shop:** one button per shopper, stock / details / the shopper's pack in
  three columns; a buy you can't afford says how much gold is missing. The shop
  sits on the overworld HUD layer so the camera can't move it.
- **Rest:** "Make camp" with Short and Long as two buttons, no rules paragraph.
  Hit Dice are one die button per remaining die.

Settings expose only working settings. `High Contrast` is either wired to a
complete profile and verified or absent from the player-facing surface.

### Terminal victory and defeat

Terminal screens state the campaign outcome, preserve access to relevant final
activity, and offer one obvious continuation path. They do not drop the player
onto a blank or generic scene.

## 8. Theme contract

### 8.1 Profile boundary

The shell consumes one `UiThemeProfile`-equivalent resource selected outside
gameplay widgets. The exact Godot class name may change, but the profile owns:

- a Godot `Theme` resource;
- semantic color and spacing tokens;
- typography roles;
- icon and decorative texture catalogs;
- sound and motion treatment for UI feedback; and
- a stable profile ID and display name.

Gameplay screens do not branch on that ID. Swapping profiles changes chrome
without changing gameplay scene code. Missing optional art falls back to a
neutral built-in treatment rather than breaking the control.

### 8.2 Semantic roles

Widgets consume roles or Godot theme type variations, including:

- `surface/base`, `surface/raised`, `surface/overlay`, `surface/selected`;
- `text/primary`, `text/muted`, `text/inverse`;
- `accent/primary`, `accent/secondary`, `focus/ring`;
- `state/success`, `state/warning`, `state/danger`, `state/info`;
- `border/subtle`, `border/strong`; and
- `space/1` through `space/6`, corner, elevation, and motion roles.

Runtime color overrides are reserved for data-driven identity colors and world
visualization such as ownership, faction, range, path, or hazard overlays.
Chrome state uses semantic roles.

### 8.3 Dark-fantasy baseline

These values establish direction and token relationships. Visual QA may adjust
them to meet contrast requirements without changing component code.

| Role | Baseline |
| --- | --- |
| `surface/base` | `#0C0D10` soot |
| `surface/raised` | `#17191F` iron |
| `surface/overlay` | `#20232B` slate |
| `text/primary` | `#E8E0D1` parchment |
| `text/muted` | `#AAA190` ash parchment |
| `accent/primary` | `#C69A4A` aged brass |
| `accent/secondary` | `#6F829C` cold steel |
| `state/success` | `#739B69` moss |
| `state/warning` | `#D19A52` ember |
| `state/danger` | `#B5524F` dried blood |
| `focus/ring` | `#F0C96D` candle gold |

Surfaces use restrained texture and ornament. Decorative frames cannot reduce
text contrast, shrink hit targets, or make repeated cards visually noisy.
Body copy uses a highly legible UI face; a display face may be used for short
titles only. The shipped profile enables readable font antialiasing.

## 9. Interaction and accessibility

- Mouse hit targets are at least 40 x 40 px at the 1280 x 720 reference size;
  primary buttons target 44 px height.
- Body text is at least 15 px equivalent at the reference size. Dense secondary
  labels may use 13 px only when they are not required to act.
- Every interactive control has normal, hover, pressed, keyboard-focus,
  selected, disabled, loading, and error treatment where those states apply.
- Tooltips appear after a short delay of roughly 350-500 ms and remain while
  the pointer moves into an interactive detail surface.
- Focus order follows visual reading order. Modals trap focus and restore it to
  their opener when closed.
- Escape closes the top dismissible layer. It never bypasses a confirmation
  that protects campaign state.
- Animation communicates relationship and state change, stays under 200 ms for
  routine chrome, and has a reduced-motion path.
- Text and essential icons maintain at least WCAG 2.2 AA contrast. Large
  decorative titles may use the large-text threshold; arithmetic may not.

Mouse-first does not mean mouse-exclusive. Full controller navigation is out of
scope, but keyboard focus must make hover detail testable and recoverable.

## 10. Acceptance evidence

The redesign is not accepted from a green logic suite alone. Evidence must
exercise production scenes and exact player-visible states.

### Shell and visual hierarchy

- Fresh captures at 1280 x 720 and 1920 x 1080 for main menu, character
  creation, overworld, dungeon, combat, camp roster, character sheet/settings,
  and terminal outcome.
- Captures show the activity rail open and collapsed, the party rail expanded,
  a modal over gameplay, and disabled/hover/focus action states.
- At 1280 x 720 the board remains at least 888 x 600 px with both rails open;
  no essential text clips and rails scroll independently.

### Activity and rolls

- A deterministic attack fixture proves displayed dice, modifiers, final
  total, comparison, margin, outcome, and damage equal resolver output.
- Hover, keyboard focus, and pinned click expansion reveal equivalent math.
- While reading older activity, new records do not steal scroll; `New (N)`
  returns to the bottom and resets correctly.
- Filtering never deletes records or changes their order.
- The 201st top-level record trims exactly the oldest complete card.
- Scene transition, save, fresh-process relaunch, and load preserve the newest
  200 records and exact arithmetic.
- A malformed record is skipped without losing the campaign; an unsupported
  future schema produces a safe notice and diagnostic evidence.

### Theme boundary

- A minimal second test profile swaps surface, text, accent, icon, and spacing
  treatments without editing gameplay scene code.
- A source check rejects new hardcoded chrome colors outside the approved
  data-driven exceptions.
- Contrast is measured for body text, arithmetic, buttons, focus rings, and
  state badges in the dark-fantasy profile.

### Input and continuity

- Opening every gameplay modal blocks map selection, movement, and action-dock
  activation beneath it; closing restores focus to its opener.
- Shared-keyboard seat and current-actor cues remain distinct through turns,
  save/load, recruitment, leadership change, and formation change.
- Production-path smoke is run in isolated profile roots so real player saves
  and settings cannot decide the result.

## 11. Implementation order

This order limits rework without turning the contract into one giant quest:

1. **Activity foundation:** immutable DTO, publisher boundary, bounded store,
   SaveManager round trip, and deterministic roll fixture.
2. **Shell skeleton:** shared container layout, modal layer, theme-profile seam,
   and empty activity/party/action slots.
3. **Combat vertical slice:** structured attack/damage cards, party rail,
   action dock, initiative context, and visual evidence.
4. **Overworld and dungeon adoption:** same shell, scene-specific context and
   actions, uninterrupted history.
5. **Secondary screens:** menus, creation, camp roster, sheets, settings,
   events, shop, and terminal states.
6. **Dark-fantasy finish:** licensed typography/icons/textures, motion/sound,
   contrast pass, and second-profile swap proof.

The owner approved completing the full presentation journey together on
2026-10-04, expanding the existing shell quest. A later art refinement may
not violate the data, persistence, layout, or interaction boundaries here
without a superseding decision.

## 12. Accepted art direction

The approved profile uses soot/slate surfaces, parchment type, aged-brass
engraved frames, classical serif headings and clear sans-serif body text.
Georgia/Segoe UI are host system fonts with serif/sans fallbacks; no font
files are redistributed. The icons, crest, corners and title silhouette are
repository-native SVG assets. Existing world and token art is retained.
1080p is the primary presentation target, 720p the supported minimum, and
larger windows gain logical board area rather than stretching the UI.
Whether the 200-record capacity becomes configurable remains a later choice.
