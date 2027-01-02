#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# bootstrap-workspace.sh — clone the PlayOS workspace and prepare a fresh Linux server.
#
# Default action: clone missing PlayOS repositories into WORKSPACE, create the
# refdistro working-tree symlinks, and install templates/AGENTS.md at the workspace root.
# Optional flags:
#   --deps          run playos-refdistro/scripts/setup-ubuntu.sh (needs sudo)
#   --setup         run `make setup` in playos-refdistro (clones pinned Buildroot)
#   --install-skill install skills/playos into the user skill directory
#   --clean-legacy  with --install-skill, remove the old per-skill PlayOS shims first
#   --no-symlinks   do not create playos-refdistro/src symlinks
#   --workspace DIR default $PLAYOS_WORKSPACE or $HOME/playos
#   --org ORG       GitHub org to clone from (default PlayOS-Foundation)
#
# Never flashes devices, publishes, or changes external services.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_REPO="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE="${PLAYOS_WORKSPACE:-$HOME/playos}"
ORG="${PLAYOS_ORG:-PlayOS-Foundation}"
DO_DEPS=0
DO_SETUP=0
DO_SKILL=0
CLEAN_LEGACY=0
DO_SYMLINKS=1

usage() {
    awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$0"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --workspace) [ $# -ge 2 ] || { echo "--workspace needs a directory" >&2; exit 2; }; WORKSPACE="$2"; shift 2 ;;
        --org) [ $# -ge 2 ] || { echo "--org needs a name" >&2; exit 2; }; ORG="$2"; shift 2 ;;
        --deps) DO_DEPS=1; shift ;;
        --setup) DO_SETUP=1; shift ;;
        --install-skill) DO_SKILL=1; shift ;;
        --clean-legacy) CLEAN_LEGACY=1; shift ;;
        --no-symlinks) DO_SYMLINKS=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

REPOS=(
    playos-spec playos-init playos-compositor playos-shell
    playos-platform-api playos-runtime playos-refdistro playos-samples
    playos-tools playos-memorymap playos-cloud playos-marketplace
    playos-foundation playos-reference-devices
)
COMPONENTS=(
    playos-init playos-compositor playos-runtime playos-platform-api
    playos-shell playos-samples playos-cloud playos-marketplace
    playos-reference-devices
)

mkdir -p "$WORKSPACE"
echo "==> PlayOS workspace: $WORKSPACE (org: $ORG)"

for repo in "${REPOS[@]}"; do
    dest="$WORKSPACE/$repo"
    if [ -d "$dest/.git" ]; then
        echo "  exists  $repo"
    elif [ -e "$dest" ]; then
        echo "  skip    $repo (exists but is not a git checkout)"
    else
        echo "  clone   $repo"
        git clone "https://github.com/$ORG/$repo.git" "$dest"
    fi
done

if [ "$DO_SYMLINKS" -eq 1 ]; then
    src_dir="$WORKSPACE/playos-refdistro/src"
    mkdir -p "$src_dir"
    for comp in "${COMPONENTS[@]}"; do
        link="$src_dir/$comp"
        target="../../$comp"
        if [ -d "$WORKSPACE/$comp" ] && [ ! -e "$link" ] && [ ! -L "$link" ]; then
            ln -s "$target" "$link"
            echo "  link    playos-refdistro/src/$comp -> $target"
        fi
    done
fi

if [ ! -f "$WORKSPACE/AGENTS.md" ] && [ -f "$SKILLS_REPO/templates/AGENTS.md" ]; then
    cp "$SKILLS_REPO/templates/AGENTS.md" "$WORKSPACE/AGENTS.md"
    echo "  install $WORKSPACE/AGENTS.md (from playos-skills/templates)"
fi

if [ "$DO_DEPS" -eq 1 ]; then
    echo "==> Installing host packages (Ubuntu setup script)"
    bash "$WORKSPACE/playos-refdistro/scripts/setup-ubuntu.sh"
fi

if [ "$DO_SETUP" -eq 1 ]; then
    echo "==> Running playos-refdistro make setup (pinned Buildroot)"
    (cd "$WORKSPACE/playos-refdistro" && make setup)
fi

if [ "$DO_SKILL" -eq 1 ]; then
    args=()
    [ "$CLEAN_LEGACY" -eq 1 ] && args+=(--clean-legacy)
    bash "$SKILLS_REPO/scripts/install-skill.sh" "${args[@]}"
fi

cat <<EOF

Workspace ready at: $WORKSPACE

Next steps (run from a shell):
  export PLAYOS_WORKSPACE="$WORKSPACE"
  export PLAYOS_SDK="\$PLAYOS_WORKSPACE/playos-tools/sdk"

  # If not run with --deps / --setup:
  sudo bash "\$PLAYOS_WORKSPACE/playos-refdistro/scripts/setup-ubuntu.sh"
  cd "\$PLAYOS_WORKSPACE/playos-refdistro" && make setup

  # Fast host verification:
  cd "\$PLAYOS_WORKSPACE/playos-init" && cmake -B build -DBUILD_TESTS=ON && cmake --build build -j\$(nproc) && ctest --test-dir build --output-on-failure
  cd "\$PLAYOS_WORKSPACE/playos-spec" && bash tools/check-sprints.sh
  cd "\$PLAYOS_WORKSPACE/playos-tools" && bash tools/check-sdk-docs.sh

  # Full instructions: $SKILLS_REPO/AGENT_SETUP.md or
  #                     $SKILLS_REPO/skills/playos/references/setup.md

No device was flashed, no image was built, and nothing was published.
EOF
