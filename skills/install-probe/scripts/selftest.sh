#!/usr/bin/env sh
# install-probe — self-test / golden-fixture check (POSIX sh)
#
# Runs preflight.sh and asserts the INSTALLED skill satisfies its acceptance
# criteria, then diffs a normalized snapshot against the committed golden
# fixture. Env-drift robust: tool presence, host, and counts are normalized
# away, so the golden matches on any machine/OS where install-probe is placed.
#
# READ-ONLY. Exit 0 iff every acceptance criterion passes; non-zero otherwise.

set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)
[ -n "${SCRIPT_DIR:-}" ] || SCRIPT_DIR=$(pwd)
SKILL_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." 2>/dev/null && pwd)
[ -n "${SKILL_DIR:-}" ] || SKILL_DIR="$SCRIPT_DIR/.."
GOLDEN="$SKILL_DIR/tests/golden/preflight.golden.txt"

if [ -r "$SKILL_DIR/VERSION" ]; then
  VERSION=$(tr -d ' \t\r\n' < "$SKILL_DIR/VERSION")
else
  VERSION="unknown"
fi
[ -n "$VERSION" ] || VERSION="unknown"

# Capture the live preflight output + exit code (this is the unit under test).
OUT=$(sh "$SCRIPT_DIR/preflight.sh" 2>/dev/null)
RC=$?

fails=0
report() { # report <0|nonzero> <description>
  if [ "$1" -eq 0 ]; then echo "  [PASS] $2"; else echo "  [FAIL] $2"; fails=$((fails + 1)); fi
}
emit() { printf '%s\n' "$OUT"; }

# Normalize volatile fields (version, host, tool versions, found/missing,
# counts) so the skeleton is identical across machines. Keep OK vs FAIL.
normalize() {
  sed -E \
    -e 's/install-probe@[0-9A-Za-z.+_-]+/install-probe@<VERSION>/' \
    -e 's/^version:[[:space:]].*/version: <VERSION>/' \
    -e 's#^host/agent:[[:space:]].*#host/agent: <HOST>#' \
    -e 's/^\[found\][[:space:]]+([A-Za-z0-9_.-]+).*/[<S>] \1/' \
    -e 's/^\[missing\][[:space:]]+([A-Za-z0-9_.-]+).*/[<S>] \1/' \
    -e 's#^preflight:[[:space:]]+[0-9]+/[0-9]+ expected present; [0-9]+ required missing -> OK#preflight: <N>/<M> expected present; <R> required missing -> OK#' \
    | grep -v '^  note:'
}

echo "install-probe self-test (expected version ${VERSION})"

# AC1 — success marker present, version-pinned to VERSION (install correctness).
emit | grep -qx "INSTALL_PROBE_OK::install-probe@${VERSION}"
report $? "AC1  marker present and version-pinned (@${VERSION})"

# AC2 — output structure intact (all skeleton lines present).
struct=0
for pat in \
  '^=== install-probe ===$' \
  '^version:' \
  '^host/agent:' \
  '^--- preflight' \
  '^preflight:' \
  '^=== end install-probe ===$'
do
  emit | grep -q "$pat" || struct=1
done
report "$struct" "AC2  output structure intact (fences + version/host/preflight)"

# AC3 — completeness: number of tool rows equals the M in 'present N/M'.
M=$(emit | sed -n 's/^preflight:[[:space:]]*[0-9]*\/\([0-9]*\).*/\1/p' | head -n1)
rows=$(emit | grep -c '^\[\(found\|missing\)\]')
if [ -n "$M" ] && [ "$M" -gt 0 ] 2>/dev/null && [ "$rows" = "$M" ]; then report 0 "AC3  all $M expected tools reported ($rows rows)"; else report 1 "AC3  tool-row count matches (rows=$rows M=${M:-?})"; fi

# AC4 — exit code 0 in an environment with no missing REQUIRED tool.
[ "$RC" -eq 0 ]
report $? "AC4  preflight exit code 0 (no required tool missing) [rc=$RC]"

# AC5 — normalized output matches the committed golden fixture (env-drift proof).
if [ -f "$GOLDEN" ]; then
  if emit | normalize | diff -u "$GOLDEN" - >/dev/null 2>&1; then
    report 0 "AC5  normalized output matches golden fixture"
  else
    report 1 "AC5  normalized output matches golden fixture"
    echo "       --- diff (golden < vs > live) ---"
    emit | normalize | diff -u "$GOLDEN" - | sed 's/^/       /'
  fi
else
  report 1 "AC5  golden fixture present at tests/golden/preflight.golden.txt"
fi

echo ""
if [ "$fails" -eq 0 ]; then
  echo "SELF-TEST: PASS (all acceptance criteria met)"
  exit 0
else
  echo "SELF-TEST: FAIL (${fails} criterion/criteria failed)"
  exit 1
fi
