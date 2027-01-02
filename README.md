# playos-skills

Consolidated **AI-agent skill and workspace bootstrap** for [PlayOS](https://github.com/PlayOS-Foundation) —
a controller-first Linux gaming OS for handhelds (ASUS ROG Ally reference) and Intel PCs.

Fork this repository to give coding agents one maintained entry point for working on
PlayOS: setup on a fresh Linux server, SDK usage, game development, PlayOSUniverse cloud
services in games (leaderboards, achievements, cloud saves), PlayOS Store publishing,
ROG Ally device debugging, shell screens and OS image builds/releases.

## Repository layout

```text
skills/playos/SKILL.md              # router skill: task -> one reference
skills/playos/references/
  setup.md                          # fresh Linux server/workspace/SDK setup
  sdk.md                            # SDK layout, profiles, SDL3/Meson, cloud services summary
  cloud.md                          # PlayOSUniverse cloud in games: leaderboards, achievements, saves
  raylib.md                         # raylib 6.0 game development + ally builds
  marketplace.md                    # PlayOS Store/marketplace publish + device Store
  build-release.md                  # Buildroot/kernel/QEMU/Ally images, pins, releases
  ally-images.md                    # Ally dev/prod USB image build + flash rules
  device-debug.md                   # SSH, hot-swap, deploy, logs, network triage
  stitch-screen.md                  # Google Stitch -> playos-shell workflow
scripts/bootstrap-workspace.sh      # clone 14 repos, link refdistro src, optional deps/setup/skill
scripts/install-skill.sh            # install skills/playos into ~/.kimi-code/skills/playos
scripts/check-repo.sh               # local validation (links, paths, scripts)
templates/AGENTS.md                 # workspace-level AGENTS.md installed at workspace root
AGENT_SETUP.md                      # paste-ready prompt/runbook for a fresh Linux server
```

Each `references/*.md` is self-contained and replaces one of the old separate PlayOS skills
(`playos-sdk`, `playos-raylib`, `playos-build-release`, `ally-images`, `rogallydeveloper`,
`playos-stitch-screen`). Paths use `$PLAYOS_WORKSPACE` (default `$HOME/playos`) and
`<ally-ip>`/`$ALLY` placeholders.

## Quick start: fresh Linux server

```sh
# 1. Clone this repository
git clone https://github.com/PlayOS-Foundation/playos-skills.git ~/playos-skills

# 2. Clone the PlayOS workspace, install Ubuntu deps, pin Buildroot and install the skill
bash ~/playos-skills/scripts/bootstrap-workspace.sh \
  --workspace "$HOME/playos" --deps --setup --install-skill

# 3. Set the environment and run fast host checks
export PLAYOS_WORKSPACE="$HOME/playos"
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
cd "$PLAYOS_WORKSPACE/playos-spec" && bash tools/check-sprints.sh
cd "$PLAYOS_WORKSPACE/playos-tools" && bash tools/check-sdk-docs.sh
```

`--deps` requires Ubuntu 22.04/24.04 with sudo (it runs
`playos-refdistro/scripts/setup-ubuntu.sh`). `--setup` runs `make setup` to clone the pinned
Buildroot. See [`AGENT_SETUP.md`](AGENT_SETUP.md) for the full agent runbook, and
[`skills/playos/references/setup.md`](skills/playos/references/setup.md) for host builds,
image builds, SDK export and verification.

To develop against a fork of the PlayOS repositories, pass `--org <your-org>` (all 14 repos
must exist under that org) or clone existing forks yourself before running the script.
`bootstrap-workspace.sh` never overwrites an existing clone.

## Using the skill

**Kimi Code** (and any agent using `~/.kimi-code/skills/<name>/SKILL.md`):

```sh
bash scripts/install-skill.sh                 # copies skills/playos -> ~/.kimi-code/skills/playos
# optional: bash scripts/install-skill.sh --clean-legacy   # removes old per-skill shims
```

**Other agents:** point the agent at `skills/playos/SKILL.md` and its `references/`
directory, or copy `skills/playos/` into that agent's skill/rules location. The skill is
plain Markdown with a routing table and on-demand reference files.

## What PlayOS consists of

Fourteen independent repositories: `playos-spec` (source of truth), `playos-init` (PID 1),
`playos-compositor` (wlroots Wayland), `playos-shell` (Raylib OpenXMB UI),
`playos-platform-api` (`libplayos`), `playos-runtime` (IPCs/trusted client/verify),
`playos-refdistro` (Buildroot image), `playos-samples`, `playos-tools` (SDK/CLI/packaging),
`playos-memorymap` (state/recipes/gotchas), `playos-cloud` (accounts/cloud services),
`playos-marketplace` (Store API/worker), `playos-foundation` (website/governance), and
`playos-reference-devices`.

## Contributing

- Keep references aligned with the canonical docs in `playos-tools/docs/`,
  `playos-marketplace/docs/`, `playos-spec/src/` and `playos-memorymap/RECIPES/`; update
  the reference when a workflow or status changes.
- Do not add production secrets, personal paths/IPs, build outputs or device-specific
  credentials. Use `$PLAYOS_WORKSPACE`/`<ally-ip>` placeholders.
- Run `scripts/check-repo.sh` before opening a PR. The GitHub workflow runs the same check.
- Keep the router (`SKILL.md`) short; put detailed procedures in a focused reference file.
  Prefer one fact in one reference and link to it from the router.

## Safety

The skill and setup scripts are documentation/local tooling: they do not flash devices,
publish packages, push tags or modify external services. Device flashing, Store publishing
and VPS/Keycloak changes require explicit user authorization and the operator runbooks.

## License

Licensed under **MIT** — see [`LICENSE`](LICENSE): No third-party code is bundled; see NOTICE.
