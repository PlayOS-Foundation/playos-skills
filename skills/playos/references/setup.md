# Fresh Linux server setup for PlayOS work

This reference is for an AI agent (or human) starting from a **new Linux server** with no
PlayOS checkouts. The goal is a working multi-repository PlayOS workspace with host tests
passing, the SDK exported, and the consolidated `playos` skill available.

**Safety rules for setup**

- Use `sudo` only for dependency installation and Buildroot host dependencies; never
  `sudo` for normal git/CMake/ctest commands.
- Do not flash a device, repartition disks, change an external VPS/Keycloak, publish to the
  Store, or push git tags/releases unless the user explicitly asks. Set up locally first.
- Never commit or print secrets. The workspace contains only the **dev** manifest signing
  key (`playos-refdistro/keys/dev/manifest-key.sec`); production keys, VPS `.env`, and
  marketplace publisher tokens stay outside the workspace.
- The workspace root is **not** a git repository. Every `playos-*` directory is its own
  git repository; run `git -C <repo> ...` and commit per repository.

## 0. Host prerequisites

Recommended: **Ubuntu 22.04/24.04 LTS x86_64**, 4+ cores, 8 GB+ RAM, ~60–100 GB free disk
for Buildroot output/cache, internet access and a sudo-capable user. Buildroot and the SDK
toolchain target x86_64; an x86_64 host is the tested path. **WSL2 Ubuntu x86_64** is a
supported workflow (use Linux `~/` paths, WSLg for desktop windows, LAN SSH to a dev Ally).
Native Windows/macOS hosts are unsupported (`unsupported_host`; ADR-0026) — use WSL2 or a
Linux x86_64 VM.

The dependency installer lives in `playos-refdistro` and installs the compiler, CMake,
Meson, Ninja, Buildroot host tools, QEMU/OVMF, graphics/audio development libraries and
more:

```sh
export PLAYOS_WORKSPACE="${PLAYOS_WORKSPACE:-$HOME/playos}"
export PLAYOS_ORG="${PLAYOS_ORG:-PlayOS-Foundation}"
sudo bash "$PLAYOS_WORKSPACE/playos-refdistro/scripts/setup-ubuntu.sh"
```

It must be run on Ubuntu (the script checks `/etc/os-release`). If the user uses a
different Linux distribution, install the package equivalents from its `PACKAGES` list
manually; do not pretend the script supports non-Ubuntu hosts.

## 1. Clone the workspace

Clone this skills repository anywhere you can read it, then use its bootstrap script to
clone the PlayOS repositories into the workspace and create the build symlinks:

```sh
git clone https://github.com/PlayOS-Foundation/playos-skills.git "$HOME/playos-skills"
bash "$HOME/playos-skills/scripts/bootstrap-workspace.sh" \
  --workspace "${PLAYOS_WORKSPACE:-$HOME/playos}"
```

To fork/test against your own GitHub org, pass `--org <your-org>` or set `PLAYOS_ORG`. The
script clones any missing repository from `https://github.com/<org>/<repo>.git` and never
overwrites an existing clone:

`playos-spec`, `playos-init`, `playos-compositor`, `playos-shell`,
`playos-platform-api`, `playos-runtime`, `playos-refdistro`, `playos-samples`,
`playos-tools`, `playos-memorymap`, `playos-cloud`, `playos-marketplace`,
`playos-foundation`, `playos-reference-devices`.

It then creates the ignored working-tree symlinks in `playos-refdistro/src/` for the
component repositories (`playos-init`, `playos-compositor`, `playos-runtime`,
`playos-platform-api`, `playos-shell`, `playos-samples`, `playos-cloud`,
`playos-marketplace`, `playos-reference-devices`) so the image build consumes the sibling
working trees, and installs a workspace `AGENTS.md` from `templates/AGENTS.md` if absent.
The workspace has 14 independent repositories plus the workspace-level `AGENTS.md`; it is
not one git repo.

Set these for every shell (add them to `~/.bashrc`/profile if desired):

```sh
export PLAYOS_WORKSPACE="${PLAYOS_WORKSPACE:-$HOME/playos}"
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
```

## 2. Buildroot setup

From the refdistro repository, configure Buildroot at the pinned commit and verify component
pins. Because the sibling symlinks already exist, `make setup` skips cloning pinned copies
and keeps the working-tree symlinks; `versions.lock` remains the image contract:

```sh
cd "$PLAYOS_WORKSPACE/playos-refdistro"
make setup
```

`make setup` clones Buildroot (pinned by `versions.lock`), applies the `br2-external` tree
and checks host dependencies. It is safe to re-run. `scripts/verify-versions.sh` is also
run by `make setup`; `make verify-pins` checks the lock file alone.

## 3. Install the `playos` skill

For Kimi Code (or any agent reading `~/.kimi-code/skills/<name>/SKILL.md`):

```sh
bash "$HOME/playos-skills/scripts/install-skill.sh"
# copies skills/playos -> ~/.kimi-code/skills/playos
```

Use `--target <dir>` for another agent's skill directory, or `--link` to symlink the skill
during development of this repository. Other agents can be pointed at
`$HOME/playos-skills/skills/playos/SKILL.md` and its `references/` directory directly.
See the root `AGENT_SETUP.md` for a paste-ready prompt and `README.md` for repository
layout.

## 4. Fast host builds and tests

These run without a full image build and are the first verification gate. Run from each
repository directory:

```sh
cd "$PLAYOS_WORKSPACE/playos-init"
cmake -B build -DBUILD_TESTS=ON && cmake --build build -j"$(nproc)"
ctest --test-dir build --output-on-failure

cd "$PLAYOS_WORKSPACE/playos-runtime"
cmake -B build && cmake --build build -j"$(nproc)"
ctest --test-dir build --output-on-failure

cd "$PLAYOS_WORKSPACE/playos-platform-api"
cmake -B build -DPLAYOS_BACKEND=stub && cmake --build build -j"$(nproc)"
ctest --test-dir build --output-on-failure

cd "$PLAYOS_WORKSPACE/playos-spec"
bash tools/check-sprints.sh
# mdbook is optional for the checker; install it separately if rendering the book
# and run `mdbook build` (outputs ignored book/).

cd "$PLAYOS_WORKSPACE/playos-tools"
bash tools/check-sdk-docs.sh
```

The `security` test in `playos-init` skips seccomp if the outer environment refuses
`prctl(PR_SET_SECCOMP)`; that path belongs on device/QEMU. Platform API stub tests require
ALSA development headers even in stub mode (installed by `setup-ubuntu.sh`).

### Optional: compositor/shell host builds

Ubuntu 24.04 ships wlroots older than 0.20. Build the pinned host dependency stack into an
isolated prefix:

```sh
cd "$PLAYOS_WORKSPACE/playos-refdistro"
sudo bash scripts/build-host-deps.sh          # default prefix /opt/playos-deps
source /opt/playos-deps/env.sh

cd "$PLAYOS_WORKSPACE/playos-compositor"
export PKG_CONFIG_PATH=/opt/playos-deps/lib/x86_64-linux-gnu/pkgconfig:/opt/playos-deps/share/pkgconfig
cmake -B build && cmake --build build -j"$(nproc)"
ctest --test-dir build --output-on-failure
```

`playos-shell` host build also needs `libplayos` and the trusted IPC/runtime libraries
discoverable; build `playos-platform-api` (above) and `playos-runtime` first, then:

```sh
cd "$PLAYOS_WORKSPACE/playos-shell"
cmake -B build -DBUILD_TESTS=ON \
  -DPLAYOS_LIB="$PLAYOS_WORKSPACE/playos-platform-api/build/libplayos.so" \
  -DPLAYOS_INCLUDE_DIR="$PLAYOS_WORKSPACE/playos-platform-api/include"
cmake --build build -j"$(nproc)"
ctest --test-dir build --output-on-failure
```

## 5. Build an image and export the SDK

The SDK payload is generated, not committed. To populate `playos-tools/sdk` for device/game
development, build one target first and export from its Buildroot output. The Ally target is
the normal choice; the first full build is slow (~40+ minutes) and needs disk/network:

```sh
cd "$PLAYOS_WORKSPACE/playos-refdistro"
make ally-build                  # output/ally; use make qemu-build for QEMU instead
scripts/export-sdk.sh output/ally "$PLAYOS_WORKSPACE/playos-tools"
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
test -x "$PLAYOS_SDK/toolchain/bin/x86_64-buildroot-linux-musl-gcc"
"$PLAYOS_SDK/scripts/smoke.sh"   # optional SDK self-check
```

`scripts/export-sdk.sh output/<target>` can be re-run whenever the image output changes.
Generated SDK directories (`toolchain/`, `include/`, `lib/`, `desktop/`, `session/`,
`frameworks/`, `share/`, generated core `pkgconfig/*.pc`) are gitignored; never commit
them.

Desktop-hosted PlayOS session (Sprint 135): requires the host dependency stack
`scripts/build-host-deps.sh` (`/opt/playos-deps`, wlroots 0.20 etc.) and a Wayland
desktop (`WAYLAND_DISPLAY`) or WSL2/WSLg. `export-sdk.sh` builds `sdk/session/` when
`/opt/playos-deps` is present or `PLAYOS_EXPORT_SESSION=1`; to build it separately run
`playos-refdistro/scripts/build-host-session.sh` (re-run after changing compositor,
shell, overlay, session or libplayos). Verify with
`"$PLAYOS_SDK/bin/playos" doctor --json` (`session_runtime`, `session_display`) and a
smoke: `"$PLAYOS_SDK/bin/playos" session <project> --launch --timeout 15 --json`.

If you are not building an image, install a verified release SDK bundle instead:

```sh
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
"$PLAYOS_SDK/bin/playos" sdk install 0.3.52   # cache under XDG_CACHE_HOME/playos/sdk
"$PLAYOS_SDK/bin/playos" sdk use 0.3.52
"$PLAYOS_SDK/bin/playos" sdk list
# PLAYOS_SDK overrides the active cache; `sdk use --unset` returns to the launcher SDK.
```

For QEMU/emulator development, `make qemu-build` (and `make qemu-run`) or
`make emulator-build` are also available; see `build-release.md`. Building an Ally USB
image or flashing a device (`make ally-dev-usb-image`, `make ally-dev-flash`, etc.) is
destructive/outward-facing and requires explicit user authorization. Never flash a disk
automatically.

## 6. Device development (ROG Ally)

Put the Ally on the LAN, find its IP in Settings → Network or the router, and read
`device-debug.md`. Verify devd/SSH before deploying:

```sh
DEV="$PLAYOS_WORKSPACE/playos-tools/tools/playos-dev/playos_dev.py"
python3 "$DEV" --host <ally-ip> doctor
python3 "$DEV" --host <ally-ip> status
```

A dev image with `playos-devd` supports atomic `playos deploy` / `playos run --profile
device` / `playos logs --profile device`; older images need the manual ustar fallback in
`device-debug.md`. Never kill games by PID; use `games terminate` or `--replace-running`.

## 7. Verification checklist (setup is done when)

- [ ] All 14 repositories exist under `$PLAYOS_WORKSPACE` and show clean `git status`
      (or only intentional changes).
- [ ] `ls -la $PLAYOS_WORKSPACE/playos-refdistro/src/playos-*` shows the component symlinks
      resolving to sibling repos, and `make setup`/`make verify-pins` in refdistro succeed.
- [ ] Host tests pass in `playos-init`, `playos-runtime`, `playos-platform-api` (stub);
      `playos-spec/tools/check-sprints.sh` and `playos-tools/tools/check-sdk-docs.sh`
      report zero failures.
- [ ] Optional: `playos-compositor`/`playos-shell` host builds pass after
      `scripts/build-host-deps.sh`.
- [ ] `PLAYOS_SDK` points at `$PLAYOS_WORKSPACE/playos-tools/sdk`; the musl toolchain
      exists and `scripts/export-sdk.sh` has been run after an image build.
- [ ] `~/.kimi-code/skills/playos/SKILL.md` exists (or the agent has read
      `skills/playos/SKILL.md` and its `references/`).
- [ ] No build outputs, generated SDK payload, `book/`, or secrets are staged in git.

## 8. Common setup traps

- **Don't clone into `playos-refdistro/src/` as separate copies if you want multi-repo
  editing**: use sibling repos plus the `playos-refdistro/src/playos-*` symlinks that
  `bootstrap-workspace.sh` creates. `make setup` skips existing symlink targets.
- **No root git**: the workspace root has no `.git`; run `git -C <repo>`.
- **Stale Buildroot packages**: local PlayOS packages may need `<pkg>-rebuild` after a
  source edit; verify the binary inside the image/rootfs.
- **`check-map.sh` token budget**: `playos-memorymap/tools/check-map.sh` may report
  pre-existing oversized-file token-cap failures in `STATUS.md`/`08-gotchas.md`; structural
  checks should still be clean. Don't weaken checks to silence them.
- **`mdbook`** is not installed by `setup-ubuntu.sh`; only install it if you need to render
  the spec book. `tools/check-sprints.sh` works without it.
- **Generated SDK payload** (`playos-tools/sdk/{toolchain,include,lib,desktop,frameworks,share}`)
  and `playos-spec/book/` are gitignored; never commit them.
- **Marketplace tokens/VPS secrets** are not part of workspace setup; publishing and
  infrastructure changes are separate, explicit operations (see `marketplace.md`).
