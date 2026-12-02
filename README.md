# Gem Cultivation

A native Lua/LÖVE cultivation-fantasy RPG: explore seven hand-authored regions,
fight roaming beasts, cultivate along six paths, and manage a small inventory.

Status: demo release **0.9.0-demo** (see `docs/RELEASE_NOTES.md`). The project is
pure Lua — no Go, no external Lua dependencies, no asset downloads at runtime.

## Implemented features

- **Exploration** — 7 regions (3 overworld, 4 interiors) reachable through 15
  bidirectional exits, each with its own tilemap, spawn point, props, NPCs,
  interactables and creatures.
- **Movement and collision** — 80 px/s walking, tile-based terrain collision plus
  per-prop AABB colliders; bridges are walkable, water/cliffs/rocks are not.
- **Combat** — 26 creatures patrol, chase and strike; abilities damage, ward, heal,
  reveal, refine and sense; creature death grants Strength and a Spirit Herb.
- **Cultivation** — ranks 1-10 over six paths (Strength, Defence, Wisdom,
  Refinement, Healing, Information), Qi spend/regen, breakthrough ranks, and
  capability levels that gate abilities.
- **NPCs and interaction** — 22 NPCs across the regions with dialogue lines,
  plus 56 interactables (shrines, springs, herbs, training dummies, jade veins,
  signposts, lore steles).
- **Quests** — two seeded demo quests track `kill_beast` and `gather_herb`
  objectives and store their progress in the save file.
- **Inventory** — 20-slot stacking inventory for herbs, shards and similar items.
- **Persistence** — single-slot quick save/load (`F5`/`F9`) with validation and
  legacy-save migration.
- **UI** — vitals panel (HP/Qi/Stamina/Dao), ability bar with cooldown fills,
  interaction prompt, dialogue box, status panel, inventory panel, toasts,
  pause overlay and region name.

Not implemented: audio (no `love.audio` usage at all), an in-game equip UI
(`Play:complete_quest` and `Equipment:equip` exist but nothing calls them from the
UI), gamepad support (`t.modules.joystick = false`), touch bindings for
abilities 2-6 and the menus, and more than one save slot.

## Technology stack (verified)

| Component | Version / detail |
|---|---|
| Language | LuaJIT 2.1 (Lua 5.1 syntax) — what LÖVE 11.5 embeds |
| Framework | LÖVE 11.5 (SDL2 + OpenGL 2.1 / OpenGL ES 2) |
| Dependencies | None; JSON, logging, asset pipeline, RNG, EID, serialisation, platform detection are all in `engine/` |
| Tests | Custom harness `tests/harness.lua` driven by `tests/run.lua` |
| Packaging | Reproducible archives via `tools/build-release.sh` (`zip`/`tar`, `python3` zipfile fallback) |
| Asset generation | Python 3 + Pillow (`tools/gen_assets.py`, only needed to regenerate art) |

Verified runtimes on this checkout: `lua` 5.4.8 and `luajit` 2.1 (the interpreter
bundled with the LÖVE 11.5 AppImage in `tools/love/`). The full suite passes on
both; the reference runtime for gameplay is LuaJIT, i.e. LÖVE.

## Supported platforms

| Platform | Status | Launch verified here |
|---|---|---|
| Linux x86_64 | supported | yes — source tree, release tarball and fused `.love` all boot and shut down cleanly |
| Windows x86_64 | builds a complete bundle (LÖVE runtime + `run.bat`) | no — no Windows host or Wine available |
| macOS (Intel/Apple Silicon) | builds a complete `.app` bundle | no — no macOS host available |
| Android / iOS | not supported; code adapted, packaging unverified | no toolchain on this machine |

Gameplay code, map data, assets and the save format are shared by every target;
only the launcher, the bundled runtime and touch input differ. Full details,
build commands and the mobile investigation are in
[`docs/PLATFORMS.md`](docs/PLATFORMS.md).

## Requirements

- LÖVE 11.5 (`https://love2d.org/`) with a working OpenGL 2.1 driver.
- Optional: `curl` for `tools/setup-love.sh`, `tar` and `zip` (or `python3`) for
  packaging, Python 3 with Pillow for `tools/gen_assets.py`.

## Installation

```bash
git clone <repo-url> gem
cd gem
```

Nothing else is required — the game is the repository itself.

To fetch a private LÖVE 11.5 runtime into `tools/love/` (no root needed):

```bash
./tools/setup-love.sh                 # runtime for this host
./tools/setup-love.sh --target windows # or macos, or --all
```

## Running

```bash
./run.sh          # $PATH love, else the bundled runtime in tools/love/
love .            # if LÖVE is already on $PATH
```

`run.sh` looks for LÖVE on `PATH` first, then in `tools/love/` (Linux AppRun,
macOS app binary, Windows `love.exe`) and next to the script, and forwards any
extra arguments to LÖVE after the game directory. On Windows use the shipped
`run.bat`, which accepts the same directory layout.

Headless (no X server, still creates a real GL context through SDL's offscreen
driver):

```bash
SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy ./run.sh
```

Stop it with `SIGTERM`; LÖVE then runs `love.quit`, which shuts the engine and
the game down cleanly.

## Controls

| Action | Key |
|---|---|
| Move | `W` `A` `S` `D` or arrow keys, or the on-screen d-pad on touch devices |
| Interact / talk / advance dialogue | `Space` or `Enter` (keypad Enter also works), or touch button **A** |
| Cultivate (meditate) | `C`, or touch button **C** |
| Dodge | `K`, or touch button **D** |
| Strike (ability 1) | `1`, or touch button **B** |
| Abilities 1-6 | `1` `2` `3` `4` `5` `6` |
| Status panel | `Tab` |
| Inventory | `I` |
| Pause / resume | `P` |
| Quick save | `F5` |
| Quick load | `F9` |
| Single simulation step (debug) | `F` |
| Close menu or dialogue, otherwise quit | `Escape`, or the **=** touch button |

On touch devices an on-screen d-pad (bottom left) and four action buttons
(bottom right) appear automatically; a **=** button in the top right closes
menus. See [`docs/PLATFORMS.md`](docs/PLATFORMS.md) for the full touch map.

`J` is read as a light-attack key but its branch is disabled in `game/play.lua`,
so it currently does nothing. Cultivation (`C`) blocks movement until the
channel completes; abilities cost Qi and need their path unlocked to at least
Basic.

## Gameplay basics

1. You start on the bridge in **Qinghe Valley** with 2 Spirit Herbs, 1 Jade
   Shard, full HP/Qi and rank 1.
2. Walk to a prompt (`[Space] ...`) to gather, mine, train at a dummy, bow at a
   shrine, drink from a spring or read a signpost.
3. Talk to NPCs for region lore; `C` cultivates in place and grants breakthroughs
   when the Dao bar fills, which raises your rank and unlocks more abilities.
4. Walk into an exit tile to change region; the entry point on the far side is
   computed from the matching return exit.
5. `F5` saves, `F9` loads. Beasts hit you for 6 damage (2 while warded); at 0 HP
   you wake at the region's spawn point.

## Project structure

```
gem/
├── main.lua              # LÖVE callbacks: config, engine, input polling, save/load, quit
├── conf.lua              # identity, window size/highdpi, touch module on, joystick/physics off
├── run.sh                # POSIX launcher (love, bundled runtime or tools/love)
├── run.bat               # Windows launcher for the same layout
├── dist.sh               # compatibility wrapper around tools/build-release.sh
├── VERSION               # release version used by the packaging scripts
├── engine/               # runtime-agnostic services
│   ├── asset/            # registry, loader, cache, pipeline
│   ├── platform/love/    # LÖVE offscreen canvas and touch controls
│   ├── render/           # framebuffer, image, canvas abstraction
│   ├── run/engine.lua    # fixed-timestep loop, pause, single step
│   ├── platform.lua      # os detection, save/config paths, window sizing
│   ├── bit64.lua camera.lua clock.lua config.lua eid.lua event.lua
│   ├── input.lua json.lua log.lua rng.lua serial.lua
├── game/                 # gameplay
│   ├── play.lua          # director: owns the player, NPCs, creatures, UI state, saves
│   ├── game.lua          # authoritative state: clock, world, movement, interactions
│   ├── state.lua player.lua motion.lua collision.lua
│   ├── abilities.lua cultivation/ combat.lua combat_system.lua dialogue.lua effects.lua
│   ├── equipment.lua inventory.lua quest.lua
│   ├── render/           # renderer, hud, palette, asset wiring
│   └── world/            # tilemap, builder, atlas, nav, tileset, world, specs/
├── assets/
│   ├── generated/        # runtime art actually loaded (terrain, props, characters, effects, UI)
│   ├── source/           # reference/concept art (not loaded at runtime)
│   ├── sprites/ maps/ fonts/   # unused reference material and fonts
├── tests/                # harness, runner and 31 test modules
├── tools/                # gen_assets.py, setup-love.sh, build-release.sh,
│                         # Info.plist.in, bundled LÖVE runtimes (git-ignored)
├── docs/                 # playtest, release and roadmap documents, MAP_FORMAT.md
└── builds/               # packaging output (git-ignored)
```

## Architecture

- **Boot** — `main.lua` asks `engine/platform.lua` for the OS, save directory and
  display size, merges `config.json` (game directory, then save directory) over
  `engine/config.lua` defaults, clamps the window to the screen, creates the
  `game.play` director and the fixed step engine, then calls `engine:init(app)`,
  which is where regions, maps, spawn position, starting inventory and the two
  demo quests are created.
- **Loop** — `love.update` polls the keyboard (when one exists) and the touch
  adapter into the shared `engine.input` held-key state, then `Engine:advance`
  runs 1/60 s ticks (configurable). `love.draw` renders the world into an
  offscreen LÖVE canvas and blits it to the window.
- **Platform split** — `main.lua` plus `engine/platform/` hold every `love.*`
  interaction; gameplay modules never inspect the operating system.
- **Data flow** — `Play:update` reads input edges, calls `Game:move_player`
  (which asks `World:can_occupy` before committing), updates cultivation,
  abilities, creatures, effects and toasts, and finally checks region exits.
- **Determinism** — the fixed timestep, `engine.rng` and the seeded map builders
  keep simulation reproducible; rendering is view-culled around the camera.
- **Events** — `engine.event` carries `EntityCreated`, `EntityDestroyed`,
  `RegionTransitioned` and `Interacted` notifications to the logger.

## Map system

Every region is a Lua spec table in `game/world/specs/`, built by
`game/world/builder.lua` into a `game/world/tilemap.lua` map:

- 16 px tiles, 1-based tile coordinates, default 56x40 overworld and 44x24
  interiors.
- 14 terrain tiles (`grass` … `jade`) painted by declarative ops (`fill`, `rect`,
  `road`, `shore`, `rim`, `scatter`, …).
- Props come from a fixed table (`builder.PROP`); solid props generate AABB
  colliders that are handed to the world as obstacles.
- Each spec declares `spawn`, `exits`, `npcs`, `interactables` and `creatures`,
  and `atlas.validate(key)` proves the spawn, exits and points of interest are
  unblocked and reachable by flood fill.

Full details, including the op tables and validation rules, are in
[`docs/MAP_FORMAT.md`](docs/MAP_FORMAT.md).

## Save / load behaviour

- **File**: `save.json` in the LÖVE save directory for the `gem-cultivation`
  identity — `~/.local/share/love/gem-cultivation/save.json` on Linux,
  `%APPDATA%\LOVE\gem-cultivation\save.json` on Windows,
  `~/Library/Application Support/LOVE/gem-cultivation/save.json` on macOS and
  app-internal storage on mobile. Writes go through `love.filesystem`, so a
  fused `.love` still writes to the save directory instead of into the archive
  (verified).
- **Write**: `F5` serialises the director to JSON and writes it in one go.
  The payload is `{ version = 1, game = "<json string>", hp, max_hp, stamina,
  max_stamina, inventory, quests, active_quest, equipment }`, where `game` is the
  `engine.serial` document (`{ version = 1, state = { clock, world, player } }`).
- **Read**: `F9` parses and validates before touching the running session. Bad
  JSON, a missing `game` field, or a `state` version other than 1 is refused with
  an error message and logged; the current game keeps running unchanged.
- **Sanitising**: non-numeric, negative or `NaN` HP values fall back to 100, and
  HP is clamped to `max_hp`.
- **Reconciliation after load**: the region graph is rebuilt from
  `game/world/atlas.lua`, legacy region names (for example *The Jade Shore*) are
  renamed to their current names, missing regions are created, connections are
  re-established, every entity except the player is dropped, and obstacles,
  interactables, NPCs and creatures are rebuilt for the region the player is in.
  Loading never writes to disk, so existing saves stay untouched.
- **Compatibility**: existing version 1 saves (including saves made by earlier
  region-naming schemes) load successfully; a legacy save round trip preserves
  progression, inventory, quests, equipment and location.

## Building releases

```bash
./tools/build-release.sh            # all desktop targets
./tools/build-release.sh love       # builds/gem-cultivation.love (shared payload)
./tools/build-release.sh linux      # ...-linux-x86_64.tar.gz  (bundles the LÖVE runtime)
./tools/build-release.sh windows    # ...-windows-x86_64.zip   (love.exe + DLLs + run.bat)
./tools/build-release.sh macos      # ...-macos.zip            (Gem Cultivation.app)
./dist.sh                           # builds/gem-cultivation.zip (compatibility name)
```

The version in the file names comes from `VERSION`. Builds are reproducible:
two consecutive runs produce byte-identical archives (checked with `md5sum`).

## Testing and validation

```bash
lua tests/run.lua                 # full suite
lua tests/run.lua smoke           # only tests whose name contains "smoke"
lua tests/run.lua maps            # map registry, build determinism, asset checks
lua tests/run.lua collision       # collision/terrain smoke checks
lua tests/run.lua platform        # platform detection and touch controls
luajit tests/run.lua              # same suite on LÖVE's interpreter
GEM_LEGACY_SAVE=/path/to/save.json lua tests/run.lua smoke   # adds the legacy save check
```

A filter that matches no test fails the run, so a typo cannot pass silently.

Observed results on this checkout (2026-10-04):

- `lua tests/run.lua` — 296 passed, 0 failed.
- `luajit tests/run.lua` — 296 passed, 0 failed.
- Full suite inside LÖVE 11.5 with SDL's offscreen driver — 296 passed, 0 failed.
- `GEM_LEGACY_SAVE` pointed at a copy of an existing save — 296 passed,
  0 failed; the original file was not modified.

Other validation commands:

```bash
SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy ./run.sh   # headless boot smoke check
SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy love builds/gem-cultivation.love
./tools/build-release.sh all && md5sum builds/*            # packaging + reproducibility
python3 tools/gen_assets.py                                # regenerate art (needs Pillow)
```

`tests/test_maps.lua` also asserts that every generated asset referenced by a map
exists under `assets/generated/`, and `atlas.validate_all()` (exercised by
`tests/test_smoke.lua`) fails loudly if a spec ever places a blocked or
unreachable exit, NPC, interactable or creature.

## Current limitations

- **Windows and macOS builds are unverified at runtime.** The bundles are
  complete and structurally checked, but no Windows or macOS machine (and no
  Wine) was available here, so only Linux was actually launched.
- **No Android or iOS build.** The code is adapted (touch controls, no keyboard
  dependency, full-screen sizing, save-directory config), but neither platform
  has a verified build or a device run; see
  [`docs/PLATFORMS.md`](docs/PLATFORMS.md).
- **Touch devices cannot reach everything yet**: abilities 2-6, the status and
  inventory panels, pause and quick save/load stay keyboard only.
- **No audio.** Nothing calls `love.audio`.
- **Headless requires SDL's offscreen driver.** `SDL_VIDEODRIVER=dummy` cannot
  create a GL context and fails; `SDL_VIDEODRIVER=offscreen` works.
- **Map generation is deterministic per Lua runtime.** The tile-scatter RNG is
  seeded from an FNV-style hash whose multiply exceeds 2^53, so Lua 5.4 rounds
  and LuaJIT does not: decor and scatter differ slightly between the two
  interpreters. Both pass validation; only LuaJIT (LÖVE) is shipped.
- **Equipment and quest completion are not reachable from the UI** — the systems
  and save fields exist and are tested, but no menu calls them.
- **Stamina is display-only**: it is stored and drawn but never spent.
- **One save slot, no autosave**, and no save-file browser.
- **Only two demo quests** and no scripted story beyond NPC dialogue.
- **Gamepad input is off** (`t.modules.joystick = false`).
- There are no screenshots in the repository.

## Project status and further documents

- `docs/RELEASE_NOTES.md` — release notes for 0.9.0-demo.
- `docs/CHANGELOG.md` — change history.
- `docs/ROADMAP.md` — planned work (maintenance, usability, content).
- `docs/PLATFORMS.md` — platform matrix, per-platform build steps, mobile investigation.
- `docs/PLAYTEST_CHECKLIST.md`, `docs/README_PLAYTEST.md` — manual test plan.
- `docs/BUG_REPORT.md`, `docs/FEEDBACK_TEMPLATE.md` — reporting templates.
- `docs/MAP_FORMAT.md` — map specification reference.

## License and asset attribution

- **Game code**: no license file is present in this repository, so no grant is
  stated here. Add one before distributing.
- **Runtime art** (`assets/generated/`): produced by `tools/gen_assets.py`, which
  is part of this repository and draws the tiles, characters, creatures, effects
  and UI procedurally.
- **Fonts** (`assets/fonts/Noto_Sans/`): Noto Sans, © 2022 The Noto Project
  Authors, SIL Open Font License 1.1 — the full text is in
  `assets/fonts/Noto_Sans/OFL.txt`. These fonts are not loaded by the game.
- **Reference art** (`assets/source/`, `assets/sprites/`, `assets/maps/`): kept in
  the repository as concept material; not loaded at runtime and not covered by a
  licence file in the repository.
- **LÖVE** (`tools/love/`, git-ignored): downloaded on demand by
  `tools/setup-love.sh`; its own licence text ships with the AppImage at
  `tools/love/squashfs-root/license.txt`.