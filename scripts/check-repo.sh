#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# check-repo.sh — validate this repository's skill structure, links and portability.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
fails=0
ok() { printf 'ok   %s\n' "$*"; }
fail() { printf 'FAIL %s\n' "$*"; fails=$((fails + 1)); }

# 1. Required files
for f in README.md AGENT_SETUP.md templates/AGENTS.md skills/playos/SKILL.md scripts/bootstrap-workspace.sh scripts/install-skill.sh; do
    [ -f "$f" ] && ok "present $f" || fail "missing $f"
done

# 2. Router frontmatter and required references
skill="skills/playos/SKILL.md"
for key in name description whenToUse; do
    grep -qE "^${key}:" "$skill" && ok "skill frontmatter $key" || fail "skill missing frontmatter $key"
done
grep -q '^name: playos$' "$skill" && ok "skill name playos" || fail "skill name must be playos"

# 3. Every reference is linked from the router and exists; every relative reference link resolves
python3 - "$ROOT" <<'PY' || exit 1
import os, re, sys
root = sys.argv[1]
skill = os.path.join(root, 'skills/playos/SKILL.md')
text = open(skill, encoding='utf-8').read()
refs = sorted(os.listdir(os.path.join(root, 'skills/playos/references')))
missing = [r for r in refs if (r not in text)]
bad = []
if missing:
    bad.append('references not routed from SKILL.md: ' + ', '.join(missing))
# markdown relative links across all md files
for dirpath, _, files in os.walk(root):
    if '/.git' in dirpath:
        continue
    for fn in files:
        if not fn.endswith('.md'):
            continue
        p = os.path.join(dirpath, fn)
        s = open(p, encoding='utf-8').read()
        for m in re.finditer(r'\[[^\]]*\]\(([^)]+)\)', s):
            target = m.group(1).strip()
            if target.startswith(('http://', 'https://', 'mailto:', '#')):
                continue
            target = target.split('#', 1)[0]
            if not target:
                continue
            if not os.path.exists(os.path.join(dirpath, target)):
                bad.append(f'{os.path.relpath(p, root)}: broken link {target}')
if bad:
    print('\n'.join(bad))
    sys.exit(1)
print('ok   skill references present and relative links resolve')
PY
[ $? -eq 0 ] || fails=$((fails + 1))

# 4. Portability: no personal paths, private IPs, or absolute workspace paths
if grep -rnE '/home/nikmes|192\.168\.0\.115|/home/psp/' README.md AGENT_SETUP.md templates skills 2>/dev/null; then
    fail "personal/absolute paths found (use \$PLAYOS_WORKSPACE / <ally-ip>)"
else
    ok "no personal paths or example private IPs"
fi

# 5. Shell scripts are syntactically valid and executable
for s in scripts/*.sh; do
    if bash -n "$s"; then ok "bash -n $s"; else fail "bash syntax $s"; fi
    if [ -x "$s" ]; then ok "executable $s"; else fail "not executable $s"; fi
done

# 6. No trailing whitespace / CRLF surprises in references
if grep -rn $'\r' README.md AGENT_SETUP.md skills templates 2>/dev/null; then
    fail "CRLF found in markdown"
else
    ok "markdown is LF"
fi

printf '\nresult: %d failure(s)\n' "$fails"
[ "$fails" -eq 0 ]
