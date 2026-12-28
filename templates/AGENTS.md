# PlayOS workspace — agent orientation

This workspace is a set of independent Git repositories for **PlayOS**, a controller-first
Linux gaming console OS for handhelds (primary reference device: ASUS ROG Ally). The
workspace root is **not** a git repository; each `playos-*` directory is its own repo.

The consolidated agent skill lives separately in `playos-skills` (installed at
`~/.kimi-code/skills/playos/SKILL.md` or available wherever you cloned it). Read its
`SKILL.md` router and the relevant `references/` file for your task.

## Start here

1. Read the task-specific reference from the consolidated `playos` skill router:
   - fresh server/workspace/SDK setup → `skills/playos/references/setup.md`
   - SDK/raw graphics/SDL3/cloud → `references/sdk.md`
   - raylib game/sample builds → `references/raylib.md`
   - PlayOS Store/marketplace publishing/Store UI → `references/marketplace.md`
   - Buildroot/kernel/image builds/releases → `references/build-release.md`
   - Ally USB images/flashing (authorization required) → `references/ally-images.md`
   - Ally SSH/deploy/hot-swap/logs → `references/device-debug.md`
   - shell UI/Stitch screens → `references/stitch-screen.md`
2. Read `playos-memorymap/AGENTS.md` (workspace router) and `playos-memorymap/STATUS.md`
   (the only current status), plus `playos-spec/src/sprints/roadmap.md`.
3. Read the `AGENTS.md` in every repo you will edit (some older notes overstate/understate
   implementation state; verify against code/spec).
4. Read the relevant spec in `playos-spec/src/` (architecture, contracts, ADRs, sprint).

## Ground rules

- **Spec first / source of truth:** `playos-spec` > `playos-refdistro/versions.lock` >
  code > `playos-memorymap` > repo status headers. Update spec and tests in the same change
  set as code; update `STATUS.md` when state or pins change.
- **One repo at a time:** run `git -C <repo>`; commit per repository with
  `subsystem: imperative summary`. Never commit from the workspace root.
- **C components:** C99, musl-compatible, zero new warnings, one mutable state struct per
  process, no dynamic allocation in hot paths, tests via CMake/CTest.
- **Pins:** if a component consumed by the image changes, update
  `playos-refdistro/versions.lock` and commit it in `playos-refdistro`.
- **Secrets and safety:** never commit/print `.env`, tokens, private keys, Wi-Fi
  credentials or production signing keys. Dev keys under `playos-refdistro/keys/dev/` are
  development-only. Never flash/repartition devices, publish to the Store, push tags/
  releases, or modify a VPS/Keycloak without explicit user authorization.
- **Verification:** run the owning repo's real build and tests; host/QEMU success is not
  on-device proof. Record parked checks honestly.
- **Device dev loop:** prefer `playos-dev`/`playos deploy`/`playos logs`; read
  `references/device-debug.md` first. Never kill games by PID.
- **Build outputs:** `build/`, `output/`, `buildroot/`, `book/`, generated SDK payload
  (`playos-tools/sdk/{toolchain,include,lib,desktop,frameworks,share}`) are ignored; never
  commit them.

## Workspace layout (14 repositories)

`playos-spec` · `playos-init` · `playos-compositor` · `playos-shell` ·
`playos-platform-api` · `playos-runtime` · `playos-refdistro` · `playos-samples` ·
`playos-tools` · `playos-memorymap` · `playos-cloud` · `playos-marketplace` ·
`playos-foundation` · `playos-reference-devices`

`playos-refdistro/src/playos-*` symlinks point at the sibling repositories for image
builds; `versions.lock` remains the reproducibility contract for fresh clones/CI.

## Environment

```sh
export PLAYOS_WORKSPACE="${PLAYOS_WORKSPACE:-$HOME/playos}"
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
```
