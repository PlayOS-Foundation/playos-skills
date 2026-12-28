# AI-agent runbook — set up PlayOS on a new Linux server

Paste this file (or the prompt in the code block below) to an AI agent that has shell access
to a fresh Linux server. The detailed reference is
[`skills/playos/references/setup.md`](skills/playos/references/setup.md); this runbook is the
operational sequence and completion contract.

## Paste-ready prompt

```text
You are an AI agent setting up a complete PlayOS development workspace on a fresh Linux
server. Work carefully, verify each phase, and report results honestly.

GOAL: A fork-ready PlayOS workspace at $PLAYOS_WORKSPACE (default $HOME/playos) containing
all 14 PlayOS repositories, working refdistro component symlinks, host dependencies
installed, Buildroot set up at its pinned commit, fast host tests passing, an installed
`playos` skill, and clear next steps for building an image/exporting the SDK.

READ FIRST (after cloning playos-skills):
  ~/playos-skills/AGENT_SETUP.md
  ~/playos-skills/skills/playos/SKILL.md
  ~/playos-skills/skills/playos/references/setup.md

SAFETY: Use sudo only for the provided Ubuntu dependency script (and optional host deps).
Never flash/repartition a device, publish to the PlayOS Store, push tags/releases, or
modify a VPS/Keycloak. Never print or commit secrets. The workspace root is not a git repo;
commit only inside individual repos if the user asks.

HOST CHECK:
  - Confirm Linux, architecture (`uname -m`; x86_64 is the tested Buildroot/SDK path).
  - Confirm Ubuntu 22.04/24.04 if using setup-ubuntu.sh; otherwise report the distro and ask
    how to map dependencies rather than assuming apt works.
  - Check free disk (recommend >=60 GB if the user also wants a Buildroot image build),
    RAM, CPU count, network access, and git/curl tools.

SETUP SEQUENCE:
  1. Clone playos-skills:
       git clone https://github.com/PlayOS-Foundation/playos-skills.git "$HOME/playos-skills"
     (If the user provides a fork URL, use that.)
  2. Run the bootstrap:
       bash "$HOME/playos-skills/scripts/bootstrap-workspace.sh" \
         --workspace "$HOME/playos" --deps --setup --install-skill
     Pass --org <org> only if the user wants forks from another GitHub org.
  3. Export variables in the shell:
       export PLAYOS_WORKSPACE="$HOME/playos"
       export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
  4. Verify host tests (follow references/setup.md for exact commands):
       playos-init (BUILD_TESTS=ON), playos-runtime, playos-platform-api (stub),
       playos-spec/tools/check-sprints.sh, playos-tools/tools/check-sdk-docs.sh.
     Note: playos-memorymap/tools/check-map.sh may have known pre-existing oversized-file
     token-cap failures; report structural vs budget results separately.
  5. Confirm the workspace has 14 git repos plus $PLAYOS_WORKSPACE/AGENTS.md, and the
     playos-refdistro/src/playos-* symlinks resolve to sibling repos.
  6. Do NOT run a full image build unless asked. Explain that the next step to populate the
     SDK is:
       cd "$PLAYOS_WORKSPACE/playos-refdistro" && make ally-build
       scripts/export-sdk.sh output/ally "$PLAYOS_WORKSPACE/playos-tools"
     and note it is slow (40+ minutes first time) and needs disk.
  7. Confirm the skill is installed at ~/.kimi-code/skills/playos/SKILL.md (or report the
     --target path for another agent).

FINISH WITH a concise report: distro/arch/disk, each phase result (pass/fail + output
excerpts), test counts, any skipped/blocked item, and the exact next command the user
should run (e.g. `make ally-build` + export-sdk, or the `playos` skill reference for their
task). Do not claim image building/device flashing/SDK smoke unless you actually ran it.
```

## Manual phase summary

1. **Clone skills repo** — `git clone https://github.com/PlayOS-Foundation/playos-skills.git ~/playos-skills`
2. **Bootstrap workspace** — `bash ~/playos-skills/scripts/bootstrap-workspace.sh --workspace ~/playos --deps --setup --install-skill`
   - clones the 14 PlayOS repos,
   - creates `playos-refdistro/src/playos-*` symlinks to sibling repos,
   - installs `templates/AGENTS.md` at the workspace root if absent,
   - `--deps` runs `playos-refdistro/scripts/setup-ubuntu.sh`,
   - `--setup` runs `make setup` in refdistro (clones/verifies pinned Buildroot),
   - `--install-skill` copies `skills/playos` to `~/.kimi-code/skills/playos`.
3. **Environment** — `export PLAYOS_WORKSPACE=~/playos` and `export PLAYOS_SDK=~/playos/playos-tools/sdk`.
4. **Host verification** — build/test `playos-init`, `playos-runtime`,
   `playos-platform-api` (stub); run spec/sdk doc checks as listed in
   `skills/playos/references/setup.md`.
5. **Optional image/SDK** — `cd $PLAYOS_WORKSPACE/playos-refdistro && make ally-build`, then
   `scripts/export-sdk.sh output/ally $PLAYOS_WORKSPACE/playos-tools`. This is the slow step
   and is required before device/game SDK builds (`PLAYOS_SDK/scripts/build-device.sh`).
6. **Next steps** — give the user/agent the relevant skill reference (`sdk.md`, `raylib.md`,
   `marketplace.md`, `device-debug.md`, `build-release.md`, `ally-images.md`,
   `stitch-screen.md`).

## Forking

To work from your own forks, fork the 14 PlayOS repos into your GitHub org and run the
bootstrap with `--org <your-org>` (or clone your forks into `$PLAYOS_WORKSPACE` before
running it; existing repos are left untouched). The skill references remain valid because
they use `$PLAYOS_WORKSPACE` and repo names, not hardcoded account paths.
