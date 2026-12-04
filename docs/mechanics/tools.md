# Tool use and the one written tool output (CXM-32/52)

Source: SRD 5.2.1 p.93-94 (Tools) and the Crowbar entry. Code:
[tool_rules.gd](../../src/characters/tool_rules.gd); room host
[local_room_rules.gd](../../src/dungeon/local_room_rules.gd) (`pick_lock`,
`pry`, `seal`); combat delivery [combat_utilize_rules.gd](../../src/combat/combat_utilize_rules.gd).

## Data

A tool item declares `tool_use`:

```json
"tool_use": {"ability": "DEX", "tasks": [
  {"id": "pick_lock", "name": "Pick a lock", "dc": 15, "skills": ["Sleight of Hand"], "operation": "pick_lock"},
  {"id": "disarm_trap", "name": "Disarm a trap", "dc": 15, "skills": ["Sleight of Hand"], "operation": "disarm_trap"}
]}
```

- `ability`: STR/DEX/CON/INT/WIS/CHA, from the tool's SRD entry.
- `dc`: the listed Utilize DC. A room object's own `lock_dc`, `pry_dc` or
  `seal_dc` replaces it; Arcane Lock still adds its bonus to picking and prying.
  A [positioned trap](ordinary-actions.md#positioned-room-traps) supplies the
  disarm DC for its own tool check.
- `skills` (optional): which skill counts as "used with that check". The SRD
  leaves this to the GM, so these are Crown's authored picks.
- At most one outcome:
  - `operation`: `pick_lock` (unlocks, stays closed), `pry` (unlocks and opens),
    `seal` (makes a closed door/container stuck). Offered on the object, not in
    the tool's own menu.
  - `creates`: `{item_id, lifetime_seconds}`. Success puts one new copy in the
    backpack with `state.expires_at_seconds`. The copy is removed at that deadline,
    whether carried or lying in a room.
  - `blocked`: a reason. The task is listed but refused before any roll or time.
  - none: a plain check. It rolls, reports the result and changes nothing else.

DataLoader rejects `tool_use` on non-tools, unknown abilities/skills/operations,
duplicate task ids, mixed outcomes and `creates` without a lifetime.

All 37 SRD tools, instruments and gaming sets carry their SRD tasks. Each
instrument and gaming-set variant is its own item, so each needs its own
proficiency.

## The check

`ToolRules.roll` calls `EventResolver.resolve_skill_check` with no skill and a
`tool_check` block:

- the tool's ability modifier;
- plus PB only if the character is proficient with **that exact tool id**
  (`tool_proficiencies`). Owning the tool is not proficiency;
- Advantage only if that tool proficiency **and** proficiency in one of the
  task's `skills` are both present. A skill on its own adds nothing.

The receipt includes `tool_check` (`proficient`, `bonus`, `advantage_skill`), plus
`tool_item_id`, `tool_instance_id` and `tool_task_id`. Tool-ID Help uses the
existing `tool_id` match. A failed rolled attempt still costs the Utilize
(6 seconds in a room, the action in combat). A refusal (wrong or missing tool, a
stale copy, a blocked task, a full backpack for an output) costs nothing.

## Crowbar

The Crowbar no longer gates prying and no longer adds +2. Its effect is
`{"type": "check_advantage", "abilities": ["STR"], "purposes": ["leverage"]}`,
which grants Advantage on Strength checks with `purpose: "leverage"`. Force open
and tool prying both declare that purpose. A Crowbar alone can't pry. Use
Carpenter's or Smith's Tools to pry, or Force open with the Crowbar's Advantage.
The Portable Ram's flat +4 on Force open is unchanged.

## Controls

- Room: **Pick lock**, **Pry** and **Seal** on doors and containers. Each one
  lists the owned tool copies that can do it. **Use tool** on a selected
  backpack tool lists its own tasks.
- Combat Utilize: `pick_lock`, `pry` and `seal` ask which tool copy to use when
  more than one qualifies. Thief Fast Hands still names `pick_lock`.

## Crafting (CXM-52)

The only implemented recipe is Tinker's Tools *Assemble a Tiny item from scrap*
(DEX, DC 20). Success creates one `tinker_scrap_item`, which falls apart after
60 seconds. Craft lists stay as description text. They grant and select no
products, and there is no general "craft any listed item" procedure.

## Not covered

- Cobbler's footwear Advantage: blocked until recipient benefits exist (CXM-20).
- Plain-check tasks (identify a substance, draft a map, play a tune, and so on)
  report success or failure only. No world fact such as "this drink is poisoned"
  exists yet for them to reveal.
- Nonmagical crafting (materials, days of work, helpers), potion brewing and
  scroll scribing.
- Rock Gnome clockwork devices (SPECIES).
- Guidance doesn't apply to tool checks, because they have no skill.
