#!/usr/bin/env sh
# install-probe — preflight + self-test (POSIX sh)
#
# Purpose: prove the skill is installed and executable, report expected
# runtime/CLI readiness (found/missing), and detect the host agent.
#
# Contract (see reference.md):
#   - Emits the fixed marker  INSTALL_PROBE_OK::install-probe@<version>
#   - Prints version (from ../VERSION), detected host/agent, preflight table
#   - READ-ONLY: performs no mutations, no network, no installs.
#   - Exit 0 normally; non-zero only if a REQUIRED tool is missing
#     (demonstrates "solve, don't punt": report every gap at once, then fail).

set -u

# --- resolve skill dir (parent of scripts/) so we work from any CWD ---
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)
if [ -z "${SCRIPT_DIR:-}" ]; then
  SCRIPT_DIR=$(pwd)
fi
SKILL_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." 2>/dev/null && pwd)
if [ -z "${SKILL_DIR:-}" ]; then
  SKILL_DIR="$SCRIPT_DIR/.."
fi

# --- version: single source of truth (../VERSION) ---
if [ -r "$SKILL_DIR/VERSION" ]; then
  VERSION=$(tr -d ' \t\r\n' < "$SKILL_DIR/VERSION")
else
  VERSION="unknown"
fi
[ -n "$VERSION" ] || VERSION="unknown"

# --- expected/required tool lists ---
# Lists are assigned via positional params (set --) at point of use below, so
# iteration word-splits identically in sh, bash, AND zsh. (zsh does NOT split
# unquoted $var, so `for t in $LIST` would run once with the whole string —
# a portability trap this script deliberately avoids.)
# REQUIRED: absence => non-zero exit (the probe has none).
# EXPECTED: demonstrative readiness check; absence is REPORTED, not fatal.

# --- host/agent detection (best-effort; "unknown" is an acceptable result) ---
detect_host() {
  if [ "${CLAUDECODE:-}" = "1" ] || [ -n "${CLAUDE_CODE_ENTRYPOINT:-}" ]; then
    echo "claude-code"; return
  fi
  if [ -n "${CODEX_HOME:-}${CODEX_SANDBOX:-}" ]; then echo "codex"; return; fi
  if [ -n "${OPENCLAW_HOME:-}${OPENCLAW_SESSION:-}" ]; then echo "openclaw"; return; fi
  if [ -n "${HERMES_HOME:-}${HERMES_SESSION:-}" ]; then echo "hermes"; return; fi
  if [ -n "${CURSOR_TRACE_ID:-}" ]; then echo "cursor"; return; fi
  if [ -n "${GEMINI_CLI:-}" ]; then echo "gemini-cli"; return; fi
  if [ -n "${TERM_PROGRAM:-}" ]; then echo "shell:${TERM_PROGRAM}"; return; fi
  echo "unknown"
}
HOST=$(detect_host)

# --- tool check helper (no set -e: a missing tool must not abort the script) ---
present=0
total=0
missing_expected=""
report_rows=""

add_row() {
  # accumulate rows so the table prints as one deterministic block
  report_rows="${report_rows}$1
"
}

check_tool() {
  name="$1"
  total=$((total + 1))
  if command -v "$name" >/dev/null 2>&1; then
    ver=$("$name" --version 2>&1 | head -n1)
    [ -n "$ver" ] || ver="(version unknown)"
    add_row "$(printf '[found]   %-9s %s' "$name" "$ver")"
    present=$((present + 1))
  else
    add_row "$(printf '[missing] %-9s %s' "$name" "(not on PATH)")"
    missing_expected="${missing_expected} ${name}"
  fi
}

set -- git node python3 curl        # EXPECTED tools
for t in "$@"; do
  check_tool "$t"
done

# --- required-tool gate ---
set --                              # REQUIRED tools (none; e.g.: set -- node git)
missing_required=""
for t in "$@"; do
  if ! command -v "$t" >/dev/null 2>&1; then
    missing_required="${missing_required} ${t}"
  fi
done

# --- emit report (deterministic structure; the marker is the machine AC) ---
echo "=== install-probe ==="
echo "INSTALL_PROBE_OK::install-probe@${VERSION}"
echo "version:    ${VERSION}"
echo "host/agent: ${HOST}"
echo "--- preflight (expected runtimes/CLIs) ---"
printf '%s' "$report_rows"

if [ -n "$missing_required" ]; then
  echo "preflight:  FAIL — missing required:${missing_required}"
  echo "  fix: install the tool(s) above, then re-run."
  echo "  note: install-probe reports gaps; it does NOT auto-install (install is out of scope)."
  echo "=== end install-probe ==="
  exit 1
fi

echo "preflight:  ${present}/${total} expected present; 0 required missing -> OK"
if [ -n "$missing_expected" ]; then
  echo "  note: missing expected tool(s):${missing_expected} — non-fatal (demonstrative check)."
fi
echo "=== end install-probe ==="
exit 0
