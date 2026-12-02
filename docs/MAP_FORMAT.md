# Map Format

Reference for the map system implemented in `game/world/`. Everything described
here is what the loader (`game/world/tilemap.lua`, `game/world/builder.lua`,
`game/world/atlas.lua`) and the runtime (`game/world/world.lua`,
`game/play.lua`, `game/render/renderer.lua`) actually do — there is no separate
on-disk map format.

- [Where maps live](#where-maps-live)
- [Dimensions, coordinates and tile size](#dimensions-coordinates-and-tile-size)
- [Terrain tiles](#terrain-tiles)
- [Rendering layers](#rendering-layers)
- [Spec reference](#spec-reference)
- [Paint operations](#paint-operations)
- [Prop operations](#prop-operations)
- [Objects, spawns and exits](#objects-spawns-and-exits)
- [Collision](#collision)
- [Asset references](#asset-references)
- [Build order and reservation](#build-order-and-reservation)
- [Loading and runtime behaviour](#loading-and-runtime-behaviour)
- [Validation rules](#validation-rules)
- [Creating or modifying a map](#creating-or-modifying-a-map)
- [Determinism caveat](#determinism-caveat)

## Where maps live

| Path | Contents |
|---|---|
| `game/world/specs/*.lua` | One declarative spec table per region (the authored map) |
| `game/world/atlas.lua` | Registry: spec module paths, region order, start region, links, legacy names |
| `game/world/builder.lua` | Turns a spec into a map: paint ops, prop placement, colliders |
| `game/world/tilemap.lua` | Tile grid, tile constants, decor list, collider list, pixel helpers |
| `game/world/tileset.lua` | Tile name ↔ id mapping and solidity queries |
| `game/world/nav.lua` | Flood-fill reachability used by validation |

A spec module simply returns a table, e.g. the head of
`game/world/specs/qinghe_valley.lua`:

```lua
return {
  name = "Qinghe Valley",
  kind = "valley",
  seed = "qinghe-valley",
  sky = { R = 96, G = 142, B = 178, A = 255 },
  ambient = { "mote", "leaf" },
  spawn = { tx = 22, ty = 37 },
  -- paint, props, npcs, interactables, creatures and exits follow
}
```

and its entries look like this:

```lua
return {
  paint = { { "fill", "grass" }, { "rect", "dirt", 13, 9, 18, 14 } },
  props = { { "prop", "sign", 28, 5 }, { "grove", "pine", 6, 8, 15, 16, 40 } },
  npcs = { { name = "Fisherman Bo", role = "villager", tx = 23, ty = 37, facing = "left",
    lines = { "Clearwater Lake gives up jade dust in its shallows." } } },
  interactables = { { name = "temple altar", kind = "shrine", tx = 36, ty = 14 } },
  creatures = { { role = "beast", tx = 13, ty = 10 } },
  exits = { { name = "Crane Gate", tx = 29, ty = 2, target = "Skyreach Sect", side = "top" } },
}
```

## Dimensions, coordinates and tile size

- Tile size is a single constant: `tilemap.TILE = 16` pixels.
- Tile coordinates are **1-based**; tile `(1,1)` is the top-left tile and tile
  `(w,h)` the bottom-right one. Out-of-range reads return `rock`, writes are
  discarded (`Map:get`, `Map:set`, `Map:in_bounds`).
- Pixel space has its origin at the top-left of tile `(1,1)`. Helpers:
  - `map:tile_center(tx)` → `(tx - 1) * 16 + 8`
  - `map:pixel_width()` → `w * 16`, `map:pixel_height()` → `h * 16`
  - `map:solid_px(px, py)` → solidity of tile `(floor(px/16)+1, floor(py/16)+1)`
- Defaults: `tilemap.WIDTH = 56`, `tilemap.HEIGHT = 40`. A spec may set `width`
  and `height`; omitting them gives 56x40.

Shipped regions:

| Key | Name | Size | Interior |
|---|---|---|---|
| `qinghe` | Qinghe Valley | 56x40 | no |
| `sect` | Skyreach Sect | 56x40 | no |
| `mistwood` | Mistwood Wilderness | 56x40 | no |
| `library` | Sect Library | 44x24 | yes |
| `alchemy` | Alchemy Pavilion | 44x24 | yes |
| `cavern` | Emerald Cave Depths | 44x24 | yes |
| `hall` | Ruined Ancestral Hall | 44x24 | yes |

## Terrain tiles

Ids come from `game/world/tilemap.lua` and are mapped to names in
`game/world/tileset.lua`. Each id is the frame index of `assets/generated/terrain.png`.

| Id | Name | Solid | Notes |
|---|---|---|---|
| 0 | `grass` | no | default fill of a new map |
| 1 | `grass2` | no | |
| 2 | `flowers` | no | |
| 3 | `dirt` | no | |
| 4 | `path` | no | roads; reserved so props never block them |
| 5 | `sand` | no | banks painted by `shore` |
| 6 | `water` | yes | |
| 7 | `deep` | yes | |
| 8 | `rock` | yes | also the out-of-bounds fallback |
| 9 | `cliff_top` | yes | written by `rim` |
| 10 | `cliff_face` | yes | written by `rim` |
| 11 | `stone` | no | interior floors |
| 12 | `bridge` | no | walkable over water |
| 13 | `jade` | no | |

`tileset.id(name)`, `tileset.name_for(id)`, `tileset.is_valid(id)`,
`tileset.is_solid(id)` and `tileset.is_water(id)` are the only supported
accessors. An unknown name raises `tileset: unknown tile "..."`; an unknown id
fails `tileset.is_valid`.

## Rendering layers

Drawn in this order by `game/render/renderer.lua`:

1. **Sky** — a full-screen fill of `map.sky`; `Play:region_sky_color` falls back
   to a per-kind colour when `sky` is missing.
2. **Terrain** — one `terrain.png` frame per visible tile, view-culled against
   the camera, scaled by the camera zoom (2.0 in game).
3. **Sorted sprites** — decor props, NPCs, creatures and the player are collected
   into one list and sorted by depth: decor uses `d.y + d.h`, actors use their
   `y`. Player, NPCs and creatures get a drop shadow first.
4. **Effects** — particles, bursts and rings from `game/effects.lua`.

There is no separate "collision layer": collision is derived from the tile ids
and from solid decor, see [Collision](#collision).

## Spec reference

| Field | Type | Default | Meaning |
|---|---|---|---|
| `name` | string | required | region name; must equal `atlas.name(key)` and is what exits point at |
| `kind` | string | `name` | free-form category, used only for the sky fallback |
| `width`, `height` | number | `56`, `40` | map size in tiles |
| `interior` | boolean | `false` | surfaced by `atlas.interior(key)` |
| `seed` | string | `name` | seeds the tile-scatter RNG |
| `sky` | table | none | `{ R, G, B, A }` 0-255 |
| `ambient` | array | `{ "mote", "leaf" }` | stored as `map.ambient`; no runtime system reads it yet |
| `spawn` | table | required | `{ tx, ty }`, the arrival point and the flood-fill origin |
| `paint` | array | `{}` | tile operations, applied in order |
| `props` | array | `{}` | prop operations, applied after reservations |
| `npcs` | array | `{}` | `{ name, role, tx, ty, facing, lines }` |
| `interactables` | array | `{}` | `{ name, kind, tx, ty, radius }` |
| `creatures` | array | `{}` | `{ role, tx, ty }` |
| `exits` | array | `{}` | `{ name, tx, ty, target, side }` |

Defaults applied by the builder: `interactables.kind = "lore"`,
`interactables.radius = 26`, `npcs.role = "villager"`, `npcs.facing = "down"`,
`creatures.role = "beast"`, and `exits.side = builder.side_for(tx, ty, w, h)`
(`top`, `bottom`, `left`, `right`, or `none`).

`facing` must be one of `down`, `left`, `right`, `up` (anything else is treated as
`down`). `lines` is an array of dialogue strings; if it is missing or empty the
runtime falls back to the built-in lines for that NPC name, then to `"..."`.

Interactable `kind` values handled by `Play:interact_with`: `lore`, `spring`,
`gather`, `train`, `shrine`, `mine`. An unknown kind still records the
interaction but grants nothing.

## Paint operations

Each entry is `{ "op", arg1, arg2, ... }`. Arguments listed as *tile* are tile
names resolved through `tileset.id`; an unknown name raises an error.

| Op | Arguments | Effect |
|---|---|---|
| `fill` | tile | fills the whole grid |
| `rect` | tile, x0, y0, x1, y1 | inclusive rectangle |
| `frame` | tile, x0, y0, x1, y1 | rectangle border only |
| `disc` | tile, cx, cy, r | filled circle |
| `ellipse` | tile, cx, cy, rx, ry | filled ellipse |
| `line` | tile, points, width = 1 | thick polyline through `points` (`{ {x,y}, ... }`) |
| `road` | points, width = 2 | polyline of `path`, switching to `bridge` over water |
| `bridge` | points, width = 1 | polyline of `bridge` |
| `fence` | tile, x0, y0, x1, y1, gaps = nil | solid rectangle plus `path` gaps of the form `{ {x0,y0,x1,y1}, ... }` |
| `scatter` | tile, count, x0, y0, x1, y1, allowed = scenery | random tiles inside the rect, only where the current tile is in `allowed` |
| `shore` | tile, depth = 1, water = `{ "water", "deep" }` | paints a bank ring of `depth` tiles around existing water |
| `rim` | body, face = `cliff_face`, top = `cliff_top` | turns the outline of a solid mass into `cliff_face`, then bordering cells into `cliff_top` |
| `border` | tile, thickness = 2 | solid frame around the map |
| `rubble` | tile, count, x0, y0, x1, y1, allowed = `{ "stone", "dirt" }` | `scatter` with a different default allow-list |

`scatter` defaults to the scenery set `{ grass, grass2, flowers, dirt, path, sand,
jade, stone, bridge }`; `rubble` defaults to `{ stone, dirt }`. Scatter placement
uses the seeded RNG, so a given spec always produces the same map.

Real excerpt from the `paint` list of `game/world/specs/qinghe_valley.lua`:

```lua
local paint = {
  { "rect", "dirt", 13, 9, 18, 14 },
  { "disc", "stone", 33, 22, 3 },
  { "fence", "rock", 30, 9, 41, 15, { { 35, 15, 36, 15 } } },
  { "line", "water", { { 22, 4 }, { 21, 8 }, { 19, 11 }, { 18, 14 }, { 16, 17 },
    { 15, 20 }, { 16, 23 }, { 18, 26 }, { 20, 29 } }, 3 },
  { "ellipse", "water", 22, 32, 8, 4 },
  { "shore", "sand", 2, { "water", "deep" } },
  { "road", { { 5, 22 }, { 33, 22 }, { 44, 22 } }, 2 },
  { "bridge", { { 22, 36 }, { 22, 37 } }, 1 },
  { "rim", "rock", "cliff_face", "cliff_top" },
  { "scatter", "jade", 50, 12, 20, 40, 36, { "grass", "grass2" } },
}
```

## Prop operations

Prop sprites and footprints come from the fixed table `builder.PROP`. Every entry
is `{ "op", name, ... }`:

| Op | Arguments | Effect |
|---|---|---|
| `prop` | name, tx, ty, solid = nil | places one prop, `solid` overriding the table default |
| `row` | name, x0, y0, x1, y1, step = 1, solid = nil | evenly spaced line of props |
| `grove` | name, x0, y0, x1, y1, count, allowed = natural | random natural tiles: `{ grass, grass2, flowers, dirt, sand, jade }` |
| `trail` | name, x0, y0, x1, y1, count | like `grove` but also on scenery and `path` |

An unknown prop name raises `builder: unknown prop <name>`. Placement is skipped
when any tile the prop spans is already reserved (see
[Build order and reservation](#build-order-and-reservation)).

| Prop | Sprite size | Collider | Solid |
|---|---|---|---|
| `tree`, `tree2`, `pine` | 32x48 | 12x10 | yes |
| `bush` | 20x16 | — | no |
| `rock` | 20x15 | 18x11 | yes |
| `jade_crystal` | 16x26 | 12x12 | yes |
| `lantern` | 12x26 | 8x6 | yes |
| `sign` | 16x22 | — | no |
| `shrine` | 40x44 | 32x14 | yes |
| `house` | 64x64 | 56x58 | yes |
| `well` | 26x22 | 20x12 | yes |
| `dummy` | 16x26 | 10x10 | yes |
| `herb` | 14x14 | — | no |
| `statue` | 24x42 | 16x12 | yes |
| `gate` | 48x42 | — | no |

Decor geometry (`Map:add_decor`): the sprite's left edge is
`(tx - 1) * 16 + ox` and its **bottom** edge is `ty * 16`, so tall props overhang
the tile above. The collider defaults to the sprite width and `min(h, 16)` high,
horizontally centred on the sprite and flush with its bottom edge, unless the prop
table gives explicit `cw`/`ch`.

## Objects, spawns and exits

- **Spawn** — `spawn = { tx, ty }`. It is the flood-fill origin for validation and
  the respawn point after death. On entering a region the runtime moves the player
  to `tile_center(spawn)` if their current tile is not occupiable.
- **NPC** — `{ name, role, tx, ty, facing, lines }`. `role` selects the sprite:
  `elder` → `char_elder`, `cultivator` → `char_cultivator`, anything else →
  `char_villager`. Created as world entities at the tile centre; interaction range
  is 26 px.
- **Creature** — `{ role, tx, ty }`. `spirit` sprites use `creature_spirit`
  (24 HP, speed 26, aggro 40); anything else uses `creature_beast` (40 HP, speed
  34, aggro 56). Creatures return home when the player leaves a 24 px leash and
  attack within 14 px.
- **Interactable** — `{ name, kind, tx, ty, radius }`. Registered with the world at
  the tile centre with `radius` (default 26) as the interaction radius.
- **Exit** — `{ name, tx, ty, target, side }`, where `target` is the **name** of
  another region. When the player comes within 14 px of the exit centre,
  `Play:check_exits` finds the destination map, looks for the destination's exit
  that targets the current region, and lands the player on that return exit plus
  `builder.entry_offset(side)` (`top` → `(0, +20)`, `bottom` → `(0, -20)`,
  `left` → `(+20, 0)`, `right` → `(-20, 0)`, `none` → `(0, 0)`). A 0.5 s cooldown
  prevents bouncing straight back.

Regions may only be walked between adjacent regions: `World:move_entity` refuses
any move that is not a declared connection, so unreachable jumps fail with
`world: region X not connected to region Y` and the player stays put.

## Collision

Two independent layers:

1. **Terrain** — `tilemap.SOLID` covers `water`, `deep`, `rock`, `cliff_top` and
   `cliff_face`. `map:solid_px` samples the tile under a pixel.
2. **Prop colliders** — every solid decor entry produces an AABB, and
   `Map:add_obstacles` copies them into the world as region obstacles when the
   region is populated.

`World:can_occupy(region_id, cx, cy, w, h)` returns true only when:

- the tile is not solid at the centre **and** at all four corners (`±w/2, ±h/2`),
- and the `w × h` AABB centred on `(cx, cy)` overlaps no obstacle in the region.

The player uses a 1x1 px body (`game.lua`, `playerSize = 1.0`) at 80 px/s;
creatures use a 10x10 probe. `game/world/nav.lua` reuses the same rules for a
4 px-step flood fill (`nav.flood`, `nav.point_clear`, `nav.reaches_tile`).

## Asset references

Everything the runtime loads comes from `assets/generated/` (root constant in
`game/render/assets.lua`), decoded through `engine/asset/*`:

| Sprite id | File | Layout |
|---|---|---|
| `terrain` | `terrain.png` | one row of 14 frames, 16x16; frame index = tile id |
| `prop_<name>` | `props/<name>.png` | one of the 15 props in `builder.PROP` |
| `char_player`, `char_villager`, `char_elder`, `char_cultivator` | `characters/<name>.png` | 6 columns x 4 rows of 16x24; rows are `down`, `left`, `right`, `up`; columns are `idle0`, `walk1`, `idle2`, `walk3`, bow, cast |
| `creature_beast`, `creature_spirit` | `creatures/<name>.png` | 4 frames of 24x20 in a row |
| `effect_mote`, `effect_spark`, `effect_leaf`, `effect_qi`, `effect_star`, `effect_ring`, `effect_ring_gold`, `effect_slash`, `effect_smoke` | `effects/<name>.png` | single frames |
| `ui_panel`, `ui_slot`, `ui_icons` | `ui/<name>.png` | HUD widgets; `ui_icons.png` is 4 frames of 16x16 |

`ambient` names are effect ids (`mote`, `leaf`, `qi`, …); they are kept on the map
object but nothing draws them yet. A missing
prop sprite is not fatal at load time — the asset pipeline returns `nil` and the
sprite is skipped — but `tests/test_maps.lua` fails if any of the required files
is missing.

## Build order and reservation

`builder.build(spec)` runs strictly in this order:

1. `tilemap.new_map(kind, seed, width, height)` — every tile starts as `grass`.
2. All `paint` ops, in spec order.
3. `reserve_roads` — every `path` and `bridge` tile is reserved.
4. `reserve_spec` — the tiles of all exits, interactables, NPCs, creatures and
   the spawn are reserved, plus the neighbouring tile in the direction of each
   exit's `side` (`top` → one tile down, `left` → one tile right, and so on), so
   nothing is ever dropped on top of a door or a talker.
5. All `props` ops. `add_prop` skips a placement if any tile it spans is already
   reserved (a prop spanning `ceil(w/16)` tiles), and marks the tiles it used.
6. Exit/interactable/NPC/creature tables are normalised with their defaults;
   interactables also get pixel `x`/`y` equal to the tile centre.
7. `map:build_colliders()` builds the collider list from the decor list.

## Loading and runtime behaviour

- `atlas.spec(key)` requires the spec module (cached); `atlas.map(key)` builds the
  map through the builder and caches it; `atlas.cached(key)` returns the cached
  map; `atlas.forget(key)` drops the cache. `atlas.map` returns `nil, error` for an
  unknown key.
- `atlas.order` lists the regions, `atlas.start` is `qinghe`, `atlas.links` holds
  the undirected adjacency list, and `atlas.neighbors` / `atlas.linked` / 
  `atlas.graph_reachable` query it.
- `Play:map_for_region` resolves a world region id to a map (building it on first
  use); `Play:map_for_key` and `Play:map_for_name` build on top of that.
- `Play:populate(region_id)` runs once per region: it registers the map's
  colliders as world obstacles, then creates an entity per NPC and creature and an
  interactable per POI. Only the regions the player actually visits are populated,
  and only the current region's lists are rebuilt when an entity dies.
- `Play:enter_region` repopulates, nudges the player to the spawn if their tile is
  blocked, and clamps the camera to the map.
- Loading a save rebuilds the region graph from the atlas (`Play:migrate_regions`),
  renaming legacy region names, creating missing regions and re-linking the graph;
  entities other than the player are dropped and obstacles/interactables are
  rebuilt from the map data.

## Validation rules

`atlas.validate(key)` returns a list of problems (empty means valid);
`atlas.validate_all()` does this for every region in `atlas.order`. Both are
asserted by `tests/test_maps.lua` and `tests/test_smoke.lua`.

A map is valid when:

- it builds and `map.name` equals the registry name for the key;
- `w > 0` and `h > 0`;
- every tile id resolves through `tileset.is_valid`;
- every decor entry names a prop in `builder.PROP` (bounds are checked by
  `tests/test_maps.lua`);
- a `spawn` exists and its tile is clear;
- no two of {exit, interactable, NPC, creature} share a tile;
- all of them are clear (`nav.point_clear`) and reachable from the spawn
  (`nav.reaches_tile` over the 4 px flood fill);
- every exit's `target` resolves to a registered region **and** the two regions
  are declared in `atlas.links`.

Commands that run these checks:

```bash
lua tests/run.lua maps     # registry, build determinism, tiles, assets, validation
lua tests/run.lua smoke    # adds a full per-region walkthrough and spawn checks
luajit tests/run.lua       # the same suite on LÖVE's interpreter
```

## Creating or modifying a map

1. Add `game/world/specs/<key>.lua` returning the spec table described above.
2. Register it in `game/world/atlas.lua`: an entry in `SPEC_FILES`, a key in
   `order`, and if it is a new destination, a pair in `links` **and** a return
   exit in the neighbouring specs. If you rename a region, list the old name in
   `atlas.legacy` so existing saves keep loading.
3. Keep every exit, interactable, NPC and creature on its own tile, clear of
   props, and reachable on foot from the spawn — bridges are the usual way to keep
   the far bank reachable.
4. Add the prop sprites you use to `builder.PROP` and generate them with
   `tools/gen_assets.py`; otherwise `assets/generated/props/<name>.png` will be
   missing.
5. Validate:

   ```bash
   lua tests/run.lua maps
   lua tests/run.lua smoke
   ```

   or, from Lua, `require("game.world.atlas").validate("yourkey")`, which prints
   the problem list.

## Determinism caveat

`tilemap.new_map` seeds its LCG from an FNV-style hash of `seed`. The hash
multiplies by `16777619`, which overflows the 53-bit mantissa of a Lua number:
LuaJIT (LÖVE) keeps exact 64-bit integers, while Lua 5.4 rounds. The result is
that `scatter`, `grove` and `trail` place a handful of tiles differently on
Lua 5.4 than on LuaJIT (for example 158 vs 160 decor entries in Qinghe Valley).
Maps are deterministic and reproducible **within** a runtime, and all seven
regions pass validation on both, but only the LuaJIT build is shipped.

See also: [`../README.md`](../README.md) for the game overview and
[`../docs/PLAYTEST_CHECKLIST.md`](PLAYTEST_CHECKLIST.md) for the manual test plan.