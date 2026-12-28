# Google Stitch screens in the PlayOS shell

Apply this workflow to the requested screen. Read the canonical sources before editing
(all under `$PLAYOS_WORKSPACE`):

- `$PLAYOS_WORKSPACE/playos-shell/docs/stitch-screen-contract.md` — canonical Stitch ↔
  shell screen map, token/component mapping, copy-paste screen skeleton and gap register.
- `$PLAYOS_WORKSPACE/playos-memorymap/RECIPES/18-stitch-to-shell.md` — the six-field
  operational procedure and copy-paste verification commands.
- `$PLAYOS_WORKSPACE/playos-shell/AGENTS.md` and
  `$PLAYOS_WORKSPACE/playos-spec/src/playos-shell-spec.md`.
- Stitch project: `projects/7127596099266794835` (“Raylib OpenGL Console Shell”), screen
  labels aligned with shell names: **Boot Splash, Login, Home, Game Library, Media, Store,
  Network, Cloud & Remote, Wi-Fi, Downloads, Settings** plus three alternate Login concepts.

## Request handling

Use the screen name and request from the user prompt; map it to the canonical screen map and
token contract before editing.

## Workflow

1. **Fetch the design via Stitch MCP** (`mcp__stitch__list_screens` / `get_screen` /
   `download_file`; project `projects/7127596099266794835`). If the requested Stitch screen
   is not in the canonical map, add it to the gap register in the contract instead of
   inventing a non-navigable screen. The Store family is implemented (Sprint 119:
   `SCREEN_STORE`, `SCREEN_STORE_DETAIL`, `SCREEN_STORE_SOURCES`, `SCREEN_STORE_DOWNLOADS`)
   and Network/Store Downloads share the persisted queue; Cloud & Remote, standalone Wi-Fi,
   full Media and Login variants are future-only unless the request explicitly brings their
   backend/navigation. Store package icons are S121 (worker-cached catalog icons via
   `playos_store_icon_path()` with installed Library → Lucide fallback; rows use the existing
   56u tile and Store Detail the 132u tile).
2. **Map tokens/components**: use `shell_tokens.h` / `shell_theme` (do not paste CSS px or
   Tailwind classes); `u = H / 720`; Stitch colors → `XMB_*` (`#06142E`→`XMB_BG_DEEP_*`,
   `#0B2550`→`XMB_BG_MID_*`, `#0D2448`→`XMB_GLASS_PILL_*`, `#38B6FF`→`XMB_GLOW_CYAN_*`,
   `#E6F2FF`→`XMB_FOCUS_*`, `#90CFFF`→`XMB_PRIMARY_*`); Space Grotesk/Ubuntu/Space Mono →
   `RENDER_FONT_*`; layout uses 1920×1080 with `XMB_SAFE_X/Y * u`; SVGs under `assets/xmb/`
   through `shell_svg`, icons through `shell_icons`/`icon_registry`; primitives through
   `render_draw_*` (S75 SDF). Use `xmb_draw_home_backdrop`/`xmb_draw_topbar`/
   `xmb_draw_hint_row` for OpenXMB screens; classic `ui_chrome`/`shell_background` only for
   the classic utility family.
3. **Implement the screen module** `src/screen_<name>.c` with
   `screen_<name>_enter/update/draw` (+ `busy`/`hud_owns` when needed), add
   `SCREEN_<NAME>` to `include/shell.h`, prototypes, `shell_switch_screen` enter case, main
   update/draw switches, `shell_perf_scene` (`"store"` is an existing example), explicit
   debug route/aliases, and state/reset in `shell_screen_state` if mutable. B/EAST returns to
   the logical parent; controller-only navigation; no blocking I/O or network/IPC in
   placeholders. Preserve labels/values/keys/persistence on migrated screens (Settings keeps
   all five tabs, L1/R1 cycling, palette/accent/toggles).
4. **Run the contract checks** from `$PLAYOS_WORKSPACE/playos-shell`:

   ```sh
   bash tools/check-screen-wiring.sh .
   cmake -B build -DBUILD_TESTS=ON && cmake --build build -j"$(nproc)"
   ctest --test-dir build --output-on-failure
   ```

   Expected: `OK: 23 enum screens wired and state resets present`, zero shell-source
   warnings, full ctest green (28 suites at S119, including `screen_wiring`). If touching the checker, prove it
   fails on a deliberately removed case, then restore.
5. **Build/verify on the Ally** (shell-only hot-swap; never flash/repartition):

   ```sh
   cd $PLAYOS_WORKSPACE/playos-refdistro
   make -C buildroot BR2_EXTERNAL="$PWD/br2-external" O="$PWD/output/ally" playos-shell-rebuild
   python3 $PLAYOS_WORKSPACE/playos-tools/tools/playos-dev/playos_dev.py \
     --host <ally-ip> deploy output/ally/target/usr/bin/playos-shell \
     --assets output/ally/target/usr/share/playos-shell/assets
   ssh root@<ally-ip> 'echo <debug-name> > /data/config/shell-debug-screen'
   python3 $PLAYOS_WORKSPACE/playos-tools/tools/playos-dev/playos_dev.py \
     --host <ally-ip> restart shell
   sleep 4
   python3 $PLAYOS_WORKSPACE/playos-tools/tools/playos-dev/playos_dev.py \
     --host <ally-ip> shot --out /tmp/stitch-<name>.png
   tesseract /tmp/stitch-<name>.png stdout | sed '/^$/d'
   ```

   Debug names: existing `users/home/library/network/system/settings/time/store/about/
   gallery/detail/recovery/installer` plus `store-detail`, `store-sources`,
   `store-downloads`, `account`, `trophies`, `leaderboard` and aliases `login`,
   `game-library`, `media`, tab aliases `display/audio/power/input/appearance`; unknown names
   log and leave the initial screen.
   Boot Splash is an overlay skipped by debug overrides: remove the debug file, restart the
   shell, wait for `entering main loop` + ~0.25 s, trigger `shot`/`SIGUSR1` during the 1.8 s
   hold, then let it fade to the picker.
6. **Restore and record**: remove `/data/config/shell-debug-screen`, destroy any virtual pad
   (`input destroy` then shell restart), confirm the normal picker/physical controller; run
   `shell-scenes` or a perf check; update `playos-shell/AGENTS.md`, the contract/gap
   register, `playos-spec` sprint/Result, memory-map recipe/status and `versions.lock` pins;
   commit per repository.

## Pitfalls

- `tools/check-screen-wiring.sh` failing usually means a missing main switch, PERF scene,
  debug route or state reset — fix wiring, do not weaken the checker.
- Multi-character footer badges (`D-PAD`, `L/R`, `L1/R1`) need `pill=1` in
  `xmb_hint_item`; `pill=0` draws a single-character circle and clips.
- Store must be opened from **both** Home Store paths: tile A in `screen_home_update()` and
  `home_activate_sub()` kind 0. Store Detail/Sources/Downloads return to their logical
  parent; B never logs the user out.
- Always deploy with `--assets` when adding/changing SVG assets; otherwise the device keeps
  the old bind-mounted asset tree and the logo/icon raster falls back.
- Do not add NanoVG/PlutoVG primitives or new dependencies; S75 SDF + S76 SVG are the
  adopted rendering path (ADR-0021/0022).
