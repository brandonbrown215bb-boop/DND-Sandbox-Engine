# Campaign events and bounties

An overworld arrival rolls the tile's `event_table`, or its terrain's entry in
`map.event_tables`. The town arrival uses the same weighted roll. The Town menu
opens the native General Store and the events listed in `map.town_services` for
the current table. Elderwick offers the Quest Board from the starting tile.

An event room rolls the dungeon's declared `event_table` during generation.
The room stores the result's ID in its existing save data and reuses it on
entry. An older Trapped Chest room still resolves that stored ID. Authored
tactical rooms and generated loot keep their own routes. A boss uses its
original monster template with the dungeon's `name` and `bonus_hp` applied to
the spawned instance. A combat event retains monster order and repeats.
`surprise` gives the party Disadvantage on initiative, with normal cancellation
when an actor also has Advantage.

A `shop` event opens the merchant with `data.items` as the purchase list.
`data.price_modifier` multiplies the base GP price. Display and payment use
the same price, rounded to the nearest whole GP with a minimum of 1 GP.
Event merchants have no tavern service. The General Store still has its usual
catalog and tavern button.

The dialog resolves each branch once and follows `chain_event` inside the same
occurrence. The overworld applies its ordered map effects on close.
`reveal_map.radius` reveals represented hexes without extending sight or counting
them as visited. The revealed tiles persist at supported checkpoints. The
Fairy Ring chooses a legal map arrival and the Fairy Court's explicit
`return_to_origin` effect returns to the triggering hex when the party declines.

When a branch launches `start_combat`, its `reward` can declare `give_item` with
an `item_id`. That reward follows the exact child encounter and the character
who selected it. Only its victory can deliver the bundle. The Quest Board's
`gold_100` pays 100 GP directly, even with a full backpack. A refused physical
victory reward reports the refusal. Immediate `give_item` effects still resolve
on their own branch. A fresh event may open a fresh encounter. The event dialog,
active combat and scene transition are outside the allowed save checkpoints.

The Inn's event uses existing character recovery and the Temple Healer uses
existing HP and legacy condition operations. Shared timed rest, the scope of
source-owned cures, and the clocks or additional mechanics for custom event
conditions remain [held](../planning/crown-engine-mapping/unresolved.md).
Monster loot settlement has its own assignment.
