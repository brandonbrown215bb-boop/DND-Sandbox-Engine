# Measured portions and cumulative fuel (S-197 / CXM-09)

Status: **Bounded runtime delivery**.

## Data contract

### Item `measured` policy (`QuantityRules`)
An item definition may declare `"measured"` separately from `"purchase_quantity"` (which records purchase-lot bundle size and never alters a single copy's capacity):

```json
{
  "id": "example_waterskin",
  "name": "Waterskin",
  "type": "tool",
  "weight": 5,
  "measured": {
    "unit": "pints",
    "capacity": 4,
    "initial": 4,
    "retain_empty": true,
    "substance": "water",
    "weight_basis": "full"
  }
}
```

- **Supported units (`UNITS`)**: `gallons`, `pints`, `ounces`, `pounds`, `sheets`, `days`, `flasks`, `uses`.
  - Discrete whole-number units (`sheets`, `flasks`, `uses`) require whole integer capacities, states, and transfers.
  - Liquid units share one exact binary `1/16`-fluid-ounce step (`ounces` in `1/16`, `pints` in `1/256`, `gallons` in `1/2048`), so `1 gallon = 8 pints = 128 ounces` converts with zero rounding drift across any valid ounce, pint, or gallon increment. `pounds` and `days` use exact `1/16` steps.
  - Unmeasured `food_servings` on room objects has no invented conversion to `pounds` or `days` and refuses transfer.
- **Per-copy state (`state.quantity`)**:
  - Initialized by `InventoryCopies.make_world_record` / `create` to `initial` (default `capacity`).
  - Identical copies keep separate `instance_id` records and independent quantities.
  - When `state.quantity` reaches `0`:
    - `retain_empty: true` keeps the exact empty vessel copy in inventory at `0`.
    - `retain_empty: false` (default) destroys the exhausted copy once via `Inventory.remove_exact(..., "destruction")` (`destroy_instance`, running `CurseRules.on_removed` and `BondRules.on_copy_removed`).
  - Optional `"legacy_quantity_state": "full"` initializes legacy copies missing `state.quantity` on load; without it, missing or out-of-bounds `state.quantity` (carried, contained, attached, projected, or in world `room.objects[*].contents`) fails `SaveManager` preflight.
- **Mass accounting (`QuantityRules.known_mass_lb`)**:
  - `unit_weight` (with optional `empty_weight`) computes `empty_weight + quantity * unit_weight` for `CarryingRules` (carried, self-poured, and loose placed copies) and `ContainerRules` compartment weight checks.
  - `weight_basis: "full"` reports the item's `weight` only when `quantity == capacity`; partially emptied or empty copies report unknown weight (`null`, never `0`), including across room floor placement and pickup.

### Room supply stock
Room objects support either `water_gallons` / `capacity_gallons` or generic `measured_stock` (combining `measured_stock` with `water_gallons` or `food_servings` on the same object fails preflight):

```json
"measured_stock": {
  "unit": "gallons",
  "substance": "water",
  "amount": 10,
  "capacity": 40
}
```

- `QuantityRules.fill_from_room` and `pour_into_room` check actor liveness/incapacitation, adjacency, plane, 5-foot vertical reach, open container state, Carry capacity, and substance/unit compatibility.
- Contaminated room supplies refuse container filling until purified.
- Finite room stock exhausts to `0` once while retaining the room object.
- Overflow mode `"clamp"` (used by room and HUD pours) fills the destination to capacity and leaves unpoured remainder in the source; `"refuse"` aborts before mutating either side.

### Cumulative active fuel (`LightSourceRules`)
`Inventory.consume_instance` delegates `light_source` items to `LightSourceRules.light`, replacing the earlier whole-copy-per-lighting behavior:

- **Self-fueled sources** (`light_source` without `fuel_item_id` or `fuel_kind`, such as Torch or Candle):
  - First lighting sets `light_source_remaining_seconds = duration_seconds` and `light_source_lit = true`.
  - Extinguishing (`LightSourceRules.extinguish` or rain on unenclosed flames) sets `light_source_lit = false` and preserves `light_source_remaining_seconds`.
  - Elapsed campaign time and combat round ticks reduce `light_source_remaining_seconds` only while `light_source_lit == true` (both carried and loose dropped floor copies; stowing or attaching a lit light source is refused until extinguished).
  - Rekindling resumes from the remaining burn time; a burned-out copy (`0` seconds) refuses relighting.
- **External-fuel vessels** (`fuel_item_id` or generic `fuel_kind`; `enclosed` defaults to `true` for external-fuel vessels unless `"enclosed": false` is declared):
  - Rekindling an extinguished vessel with `light_source_remaining_seconds > 0` resumes burning its remaining fuel without consuming another flask or fuel portion.
  - Lighting at `0` seconds (or pressing **Refuel** in a room) draws from a carried matching fuel copy: whole fuel copies / whole-unit `flasks` require room for the whole flask so fuel is never silently wasted, while fractional measured fuel (`pints`, `ounces`, `gallons` with `fuel_seconds_per_unit`) deducts measured increments up to `duration_seconds` (refusing sub-increment shortfalls smaller than one valid fuel step).
  - Burning to `0` extinguishes the light and retains the empty vessel copy.

## Controls
- **Combat HUD (`Features`)**: offers `Light <Item> [<id>]` (using `CombatTurnBudget.budget_kind` on declared `action_cost`) and `Extinguish <Item> [<id>] (Action)`, updating hex-grid light entities immediately.
- **Local room HUD**: offers `Use` (light/rekindle), `Extinguish light`, `Refuel`, `Use portion`, `Pour`, and room-object `Fill container` / `Pour into` through `LocalRoomView.choose_exact` (gated on live, non-incapacitated actors and revalidated against current selection).

## Exclusions
- Catalog promotion of `waterskin`, `healers_kit`, `parchment`, and `oil_flask` measured schemas, Healer's Kit creature stabilization targeting (`CXM-33`), thrown Oil dousing / burning-ground hazards (`CXM-33` / `CXM-35`), Hooded Lantern hood-lowering (`CXM-36`), and spoilage/deprivation schedules (`CXM-49`) remain separate assignments.
