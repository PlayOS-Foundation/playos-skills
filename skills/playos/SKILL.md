---
name: playos
description: PlayOS workspace guide and routing for AI agents — new-server setup, SDK and game development (raylib/SDL3/raw GL/Vulkan), PlayOSUniverse cloud services in games (leaderboards, achievements, cloud saves), PlayOS Store/marketplace publishing, device debugging, shell/Stitch screens, and Buildroot image builds/releases
whenToUse: When working on PlayOS — setting up a fresh Linux server/workspace, exporting or using the PlayOS SDK, building/debugging games or samples, adding leaderboards/achievements/cloud saves or account-linked cloud calls to a game, publishing to the PlayOS Store/marketplace, SSH/hot-swapping/testing on a ROG Ally, changing playos-shell screens/Stitch designs, or building/validating/releasing PlayOS OS images
---

# PlayOS — agent router

This is the single entry point for PlayOS work. Read this file, then **open only the
reference file for the task at hand** under `references/`. The references are self-contained
and replace the older separate `playos-sdk`, `playos-raylib`, `playos-build-release`,
`ally-images`, `rogallydeveloper` and `playos-stitch-screen` skills.

## Workspace convention

The standard workspace is `PLAYOS_WORKSPACE` (default `$HOME/playos`) with one git
repository per component; the workspace root itself is **not** a git repository.

```sh
export PLAYOS_WORKSPACE="${PLAYOS_WORKSPACE:-$HOME/playos}"
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
```

References use `$PLAYOS_WORKSPACE` for workspace paths and `<ally-ip>` / `$ALLY` for a
device address. If the workspace is missing or not set up, start with the setup reference
before running any project commands.

## Route by task

| Task | Read |
|---|---|
| Fresh Linux server / workspace bootstrap / SDK export / host-test setup | [`references/setup.md`](references/setup.md) |
| PlayOS SDK layout, profiles (device/desktop/emulator/session), raw GL/Vulkan, SDL3/Meson, `playos_sdl`, cloud services, manifest validation, desktop-hosted PlayOS session (`playos session`), agent surface (`context`, `explain`, `AGENTS.md`, `playos mcp`, `--screenshot`), game recipes (`raylib-recipe`, `game-recipe-v1`, `playos asset generate`), acceptance verdict (`playos test --acceptance`) | [`references/sdk.md`](references/sdk.md) |
| Add cloud features to a game: leaderboards, achievements, cloud saves, manifest definitions, provisioning, offline/online testing | [`references/cloud.md`](references/cloud.md) |
| Build/fix a raylib game, sample or tool; assets/audio/shaders; device/desktop/emulator/session builds | [`references/raylib.md`](references/raylib.md) |
| Publish a game to the PlayOS Store; `.gpk`; marketplace endpoints/roles; Store UI, queue, icons and uninstall | [`references/marketplace.md`](references/marketplace.md) |
| Build/validate/pin/release OS images; Buildroot, kernel, QEMU, Ally image targets, `versions.lock` | [`references/build-release.md`](references/build-release.md) |
| Produce/flash ROG Ally dev or production USB images (flashing needs explicit authorization) | [`references/ally-images.md`](references/ally-images.md) |
| SSH to the Ally, hot-swap shell/assets, deploy an SDK game, read logs, diagnose network, rollback | [`references/device-debug.md`](references/device-debug.md) |
| Implement/restyle/verify a Google Stitch screen in `playos-shell`; wiring guard, tokens, Ally screenshots | [`references/stitch-screen.md`](references/stitch-screen.md) |

## Golden rules across all PlayOS work

1. **Spec is the source of truth.** Read `$PLAYOS_WORKSPACE/playos-spec/src/` (roadmap,
   relevant contract/sprint/ADR) and `$PLAYOS_WORKSPACE/playos-memorymap/AGENTS.md` +
   `STATUS.md` before editing. Fix stale docs when you touch them.
2. **One repo at a time.** Each `playos-*` directory is an independent git repository. Run
   `git -C <repo> status` / `commit` per repo with `subsystem: imperative summary`
   messages; never commit from the workspace root. Update `playos-refdistro/versions.lock`
   when a consumed component moves, and `playos-memorymap/STATUS.md` when state changes.
3. **Read the owning repo's `AGENTS.md`** as well; several are older than the code and may
   overstate or understate status.
4. **C99, zero new warnings, musl-compatible** for C components; tests and spec updates
   belong in the same change set as code. Run the repository's real build/test commands.
5. **Safety gates:** never flash/repartition devices, publish to the Store, push tags/
   releases, or change a VPS/Keycloak without explicit user authorization. Never commit or
   print secrets (`.env`, tokens, private keys, Wi-Fi credentials); dev keys in
   `playos-refdistro/keys/dev/` are development-only.
6. **Verify before claiming done.** Repo-level host tests + spec/memory-map checks must pass;
   device acceptance requires real Ally/QEMU evidence and a hash match. Record parked checks
   honestly rather than presenting unverified work as complete.
7. **Workspace basics:** device keys/state and build outputs (`build/`, `output/`, `book/`,
   generated SDK payload) are gitignored; the memory map (`playos-memorymap/`) routes
   architecture/gotchas/recipes. Start setup instructions at `references/setup.md`.

## Common first commands

```sh
cd "$PLAYOS_WORKSPACE" && for d in playos-*; do
  git -C "$d" status -sb && git -C "$d" log --oneline -3
done

cd "$PLAYOS_WORKSPACE/playos-memorymap" && sed -n '1,120p' AGENTS.md && sed -n '1,120p' STATUS.md
cd "$PLAYOS_WORKSPACE/playos-spec" && sed -n '1,160p' src/sprints/roadmap.md
```
