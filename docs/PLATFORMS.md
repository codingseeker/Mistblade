# Platform Support and Builds

This document records what was actually built and launched, what each platform
needed in the code, and what is still blocked. Support is only claimed where a
build was produced **and** the game was started.

## Support matrix

| Platform | Status | Build artifact | Launched here |
|---|---|---|---|
| Linux x86_64 | supported, verified | `gem-cultivation-<version>-linux-x86_64.tar.gz`, `gem-cultivation.love` | yes — source tree, bundled tarball and fused `.love` all booted and shut down cleanly |
| Windows x86_64 | build verified, launch not verified | `gem-cultivation-<version>-windows-x86_64.zip` (LÖVE 11.5 runtime + `run.bat`) | no — this machine is Linux and has no Wine, so `love.exe` could not be started |
| macOS (Intel + Apple Silicon) | build verified, launch not verified | `gem-cultivation-<version>-macos.zip` (`Gem Cultivation.app` with LÖVE 11.5 framework bundle, plus a source folder) | no — this machine is Linux |
| Android | not supported, not attempted | — | no — no Android SDK/NDK/Gradle here |
| iOS | not supported, not attempted | — | no — requires macOS and Xcode |

The gameplay payload (`gem-cultivation.love`) is identical in every desktop
bundle, so map data, assets and code are shared verbatim across platforms; only
the launcher and the bundled runtime differ.

## Runtime requirements

LÖVE 11.5 with a working OpenGL 2.1 (or OpenGL ES 2) driver. LÖVE 11.5 upstream
targets Windows 7+ x64, macOS 10.11+ and Linux (for example Ubuntu 20.04+). The
game itself adds no dependencies: no Lua rocks, no native modules.

Verified interpreters for the test suite: `lua` 5.4.8 and `luajit` 2.1 (the
interpreter embedded in the LÖVE 11.5 AppImage used for the runtime checks).

## Where platform differences live

| Concern | Location | Behaviour |
|---|---|---|
| OS detection | `engine/platform.lua` (`system`, `is_windows`, `is_macos`, `is_android`, `is_ios`, `is_mobile`) | uses `love.system.getOS()` when LÖVE is present, otherwise falls back to `package.config` (`Windows` vs `Linux`) so the module also works in plain Lua |
| Feature probing | `engine/platform.lua` (`has_touch`, `has_keyboard`) | checks the LÖVE modules instead of trusting the OS string; on mobile the keyboard is reported as unavailable |
| File access | `engine/platform.lua` (`read`, `write`, `exists`, `save_directory`, `config_paths`) | `love.filesystem` first (handles fused `.love` archives and the per-platform save directory), `io` fallback; backslashes are normalised to `/` |
| Window sizing | `engine/platform.lua` (`clamp`, `window_size`, `screen_size`) | the requested 1280x720 window is clamped to the current display mode (floor 480x320); mobile is always full screen, so no `setMode` call is issued |
| Touch input | `engine/platform/love/touch.lua` | translates touches into the same `engine.input` held-key state the keyboard writes, so `game/play.lua` and `game/game.lua` are unchanged |
| Touch drawing | `game/render/hud.lua` (`draw_touch_controls`) | drawn only when `play.touch.visible`, which becomes true on the first touch or immediately on mobile |
| LÖVE callbacks | `main.lua` | the only file that talks to `love.*` for input, window and save plumbing |
| Window/identity | `conf.lua` | `t.modules.touch = true` (required on mobile), `t.window.highdpi = true`, identity `gem-cultivation`, `appendidentity = false` |
| Launchers | `run.sh`, `run.bat`, the Linux bundle's `run.sh` | each searches for a runtime in the places that platform uses |
| Runtime fetch | `tools/setup-love.sh` | `--target linux|windows|macos|host|all`, downloads the correct LÖVE 11.5 asset for each platform |
| Packaging | `tools/build-release.sh`, `dist.sh`, `tools/Info.plist.in` | reproducible per-platform bundles |

Nothing in `game/world/`, `game/cultivation/`, the combat systems or the save
format contains platform code.

## Input on each platform

| Action | Desktop | Touch |
|---|---|---|
| Move | `W` `A` `S` `D` or arrow keys | on-screen d-pad (bottom left), slide between directions |
| Interact / talk / advance dialogue | `Space` / `Enter` | button **A** |
| Strike ability (ability 1) | `1` | button **B** |
| Cultivate | `C` | button **C** |
| Dodge | `K` | button **D** |
| Status panel | `Tab` | not bound to touch yet |
| Inventory | `I` | not bound to touch yet |
| Pause | `P` | not bound to touch yet |
| Menu / back / quit | `Escape` | **=** button (top right) |
| Quick save / quick load | `F5` / `F9` | not bound to touch yet |

Touch controls appear automatically on the first touch on a desktop with a
touchscreen and are always visible on mobile. Abilities 2-6 remain keyboard
only.

## Save locations

Writes go through `love.filesystem`, so the per-platform locations are handled
by LÖVE itself:

| Platform | Save file |
|---|---|
| Linux | `~/.local/share/love/gem-cultivation/save.json` (`$XDG_DATA_HOME/love/...` when set) |
| Windows | `%APPDATA%\LOVE\gem-cultivation\save.json` |
| macOS | `~/Library/Application Support/LOVE/gem-cultivation/save.json` |
| Android | app-internal storage (`/data/data/<bundle-id>/files/save.json`) |
| iOS | app sandbox `Documents`-side save directory |

The file name (`save.json`), the payload (`{version = 1, game = "...", ...}`) and
the loading rules are identical everywhere, and a fused `.love` still writes to
the save directory rather than into the archive — both verified on Linux.
Existing saves therefore keep loading on every platform.

`config.json` (optional overrides for `window_title`, `window_width`,
`window_height`, `ticks_per_second`, `log_level`, `seed`) is read from the game
directory first and then from the save directory. Mobile checks the save
directory first because the packaged game directory is read-only.

## Build commands

```bash
./tools/setup-love.sh                 # runtime for this host
./tools/setup-love.sh --target windows
./tools/setup-love.sh --target macos
./tools/setup-love.sh --all           # every desktop runtime

./tools/build-release.sh              # all targets (same as: ... all)
./tools/build-release.sh love         # builds/gem-cultivation.love only
./tools/build-release.sh linux        # ...-linux-x86_64.tar.gz
./tools/build-release.sh windows      # ...-windows-x86_64.zip
./tools/build-release.sh macos        # ...-macos.zip
./dist.sh                             # builds/gem-cultivation.zip (compatibility)
```

The version in every file name comes from the `VERSION` file. Builds are
reproducible: file lists are sorted, timestamps are normalised to
`2026-01-01 00:00`, archives are recreated from scratch, and two consecutive
runs produce byte-identical files (verified with `md5sum` for all four
artifacts).

### Linux bundle

`gem-cultivation-<version>-linux-x86_64.tar.gz` extracts to `Gem Cultivation/`
and contains the fused `gem-cultivation.love`, the unpacked LÖVE 11.5 runtime
under `love/squashfs-root/`, `run.sh`, `conf.lua`, the source tree and the
README. `./run.sh` from inside the folder starts the game with the bundled
runtime. If `tools/love/squashfs-root` was missing at build time the bundle is
still produced and the script prints a warning.

### Windows bundle

`gem-cultivation-<version>-windows-x86_64.zip` extracts to `Gem Cultivation/`
with `love.exe` plus the LÖVE DLLs, `gem-cultivation.love` and `run.bat`.
`run.bat` prefers a `love.exe` next to it and otherwise uses `love` from `PATH`.
The zip was verified to contain the complete runtime (18 files, 4.4 MB) but
**could not be launched** here.

### macOS bundle

`gem-cultivation-<version>-macos.zip` contains `Gem Cultivation.app`
(`Contents/Info.plist` from `tools/Info.plist.in` with the version substituted,
the universal `love` executable, the LÖVE frameworks and
`Contents/Resources/gem-cultivation.love`) plus an unpacked source folder for
`love .` runs. The bundle is complete but **could not be launched** here, so
Gatekeeper will still need to allow the unsigned app on first run.

## Mobile investigation

LÖVE 11.5 supports Android and iOS, but neither target can be produced or
verified on this machine. What was changed in the code and what still blocks a
build:

### Android

- Framework support: LÖVE is ported through `love2d/love-android` (11.x branch
  for LÖVE 11). The game ships as `game.love` inside `app/src/main/assets` and
  the APK is produced with `./gradlew assembleNormalRecord`. Release asset
  `love-11.5-android.apk` is the standalone LÖVE player, not a game build.
- Toolchain required (per the love-android README): JDK 17, CMake >= 3.21,
  Android SDK API 34, NDK 26.1.10909125, Gradle wrapper; CI equivalents exist
  (`love-actions/love-actions-android`).
- Blockers here: no JDK/Gradle/Android SDK/NDK installed, no emulator, and no
  device. Nothing about the game itself blocks an Android build.
- Code adaptations already in place: `t.modules.touch = true`; on-screen d-pad
  and action buttons driven by the shared input state; no keyboard API calls
  when `platform.has_keyboard()` is false; no `love.window.setMode` call (mobile
  is always full screen); config and saves read from the app-internal save
  directory; `t.window.highdpi` enabled; the payload is the same `.love`.

### iOS

- Framework support: LÖVE ships `love-11.5-ios-source.zip` (Xcode project
  `platform/xcode/love.xcodeproj`, target `love-ios`) and
  `love-11.5-apple-libraries.zip` for the prebuilt iOS frameworks. The game is
  added as a resource and built with `xcodebuild`.
- Toolchain required: macOS with Xcode and the iOS SDK, plus code signing (an
  Apple developer account for device or App Store builds).
- Blockers here: this is a Linux host — no macOS, no Xcode, no `xcodebuild`, no
  signing identity. An iOS build cannot even be attempted.
- The same code adaptations as Android apply, plus the existing macOS bundle
  shows the `Info.plist` shape the iOS `love-ios.plist` needs.

### What must not be claimed

No Android or iOS build exists, and neither has been started on a device, so
this project does not advertise mobile support. Treat mobile as "adapted in
code, unverified in packaging".

## Verification commands used

```bash
lua tests/run.lua                 # 296 tests
luajit tests/run.lua              # 296 tests on LÖVE's interpreter
GEM_LEGACY_SAVE=<file> lua tests/run.lua
SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy ./run.sh
SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy <love> builds/gem-cultivation.love
./tools/build-release.sh all && md5sum builds/*
```