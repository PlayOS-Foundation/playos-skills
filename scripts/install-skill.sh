#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# install-skill.sh — install the consolidated `playos` skill into an agent skill directory.
#
# Usage:
#   ./scripts/install-skill.sh [--target DIR] [--link] [--clean-legacy]
#
# Default target: ~/.kimi-code/skills/playos (Kimi Code user skills).
# --link          symlink instead of copying (for developing this repository).
# --clean-legacy  remove the older separate PlayOS user-skill shims from TARGET
#                 (playos-sdk.md, playos-raylib.md, playos-build-release.md,
#                 ally-images.md, rogallydeveloper.md, playos-stitch-screen/).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGET="${HOME}/.kimi-code/skills"
MODE="copy"
CLEAN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --target) [ $# -ge 2 ] || { echo "--target needs a directory" >&2; exit 2; }; TARGET="$2"; shift 2 ;;
        --link) MODE="link"; shift ;;
        --clean-legacy) CLEAN=1; shift ;;
        -h|--help) awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$0"; exit 0 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done

[ -f "$REPO_ROOT/skills/playos/SKILL.md" ] || { echo "missing skills/playos/SKILL.md" >&2; exit 1; }
mkdir -p "$TARGET"
DEST="$TARGET/playos"
rm -rf "$DEST"
if [ "$MODE" = "link" ]; then
    ln -s "$REPO_ROOT/skills/playos" "$DEST"
    echo "linked  $DEST -> $REPO_ROOT/skills/playos"
else
    cp -a "$REPO_ROOT/skills/playos" "$DEST"
    echo "copied  $DEST"
fi

if [ "$CLEAN" -eq 1 ]; then
    for old in playos-sdk.md playos-raylib.md playos-build-release.md ally-images.md rogallydeveloper.md; do
        if [ -e "$TARGET/$old" ] || [ -L "$TARGET/$old" ]; then
            rm -f "$TARGET/$old"
            echo "removed $TARGET/$old"
        fi
    done
    if [ -d "$TARGET/playos-stitch-screen" ] || [ -L "$TARGET/playos-stitch-screen" ]; then
        rm -rf "$TARGET/playos-stitch-screen"
        echo "removed $TARGET/playos-stitch-screen"
    fi
fi

echo "Installed. For other agents, point them at $DEST/SKILL.md or copy that directory into their skill location."
