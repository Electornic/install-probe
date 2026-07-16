# install-probe — reference

On-demand detail for the `install-probe` skill. `SKILL.md` is the lean,
always-loaded core; this file is loaded only when deeper detail is needed.

## §scope — what "install" covers (and what it doesn't)

`install-probe` deliberately isolates **installation** from everything else:

| Concern | In scope? |
|---|---|
| **Install** — discovery (URL→found), correct placement, version pin, completeness, scope | ✅ yes |
| **Preflight** — *checking & reporting* whether expected runtimes/CLIs exist | 🟡 boundary — check + report only |
| **Runtime** — what a real skill *does* (payments, rides, service-down handling, spending caps) | ❌ no — the skill's own track |

The probe proves the first column and demonstrates the second. It never fixes,
installs, or operates anything — a missing dependency is **reported, then the
run stops** (Anthropic's "solve, don't punt": surface every gap at once rather
than silently degrading).

## Output contract

Both `scripts/preflight.sh` and `scripts/preflight.ps1` emit the same block:

```
=== install-probe ===
INSTALL_PROBE_OK::install-probe@<version>
version:    <version>
host/agent: <detected-host>
--- preflight (expected runtimes/CLIs) ---
[found]   <tool>    <version string>
[missing] <tool>    (not on PATH)
preflight:  <present>/<total> expected present; 0 required missing -> OK
=== end install-probe ===
```

Stable, machine-checkable parts (use these in golden fixtures / self-tests):

- The literal marker line `INSTALL_PROBE_OK::install-probe@<version>`.
- The `=== install-probe ===` / `=== end install-probe ===` fences.
- The line prefixes `version:`, `host/agent:`, `preflight:`, `[found]`, `[missing]`.

Volatile parts (do **not** pin): individual tool version strings, host value,
present/total counts — they vary by machine.

## Marker semantics — why "OK" can coexist with a preflight FAIL

`INSTALL_PROBE_OK` asserts one thing only: **the skill is installed and its
code executed correctly**. That is orthogonal to environment readiness.

- Marker present, `preflight … -> OK`  → install correct **and** env ready.
- Marker present, `preflight … FAIL`    → install correct, env **not** ready
  (a required tool is missing). Exit code is non-zero.
- Marker absent                          → install/discovery/placement failed;
  the skill never ran. This is the failure the install track cares about.

Keeping the two signals separate is what lets the measurement protocol record
*discovery success* vs *install success* vs *self-test pass* independently and
pinpoint the weak channel.

## Exit codes

| Exit | Meaning |
|---|---|
| `0` | Marker emitted; no `REQUIRED` tool missing (missing `EXPECTED` tools are non-fatal). |
| non-zero | A `REQUIRED` tool is missing. Marker is still emitted (install is fine); the report ends with `FAIL` and remediation text. |

## REQUIRED vs EXPECTED — how a real skill extends the probe

In `preflight.sh`, tool lists are set via **positional params** so iteration
word-splits identically in sh, bash, AND zsh (zsh does not split unquoted
`$var` — a real portability trap, caught by the Phase 3 cross-shell check):

```
set --                              # REQUIRED: absence => non-zero exit (none for the probe)
set -- git node python3 curl        # EXPECTED: demonstrative; absence => reported only
```

`install-probe` keeps REQUIRED empty because a probe has no hard dependency
beyond a shell. When this probe is swapped for the real skill, add that skill's
true dependencies to the REQUIRED `set --`; they then gate preflight properly.
The EXPECTED list stays as an at-a-glance readiness snapshot.

## Self-test & golden fixture

`scripts/selftest.sh` is the machine-checkable acceptance check. It runs
`preflight.sh` and asserts: AC1 marker present + version-pinned, AC2 output
structure intact, AC3 tool-report completeness, AC4 exit code, AC5 a
**normalized golden fixture** (`tests/golden/preflight.golden.txt`). The golden
normalizes away volatile fields (version, host, tool versions, found/missing,
counts), so it matches on any machine/OS — that is what makes it an env-drift
proof rather than a brittle byte-diff. Verified matching across sh/bash/zsh/dash
× normal/stripped environments.

Dependencies are declared in prose (there is no structured manifest in the
Agent Skills format) — see `SKILL.md` §Dependencies and this section.

## Host / agent detection (best-effort)

Detection reads environment variables and returns the first match, else
`unknown` (an acceptable result — the tag is for reporting, not control flow):

| Host | Signal |
|---|---|
| `claude-code` | `CLAUDECODE=1` or `CLAUDE_CODE_ENTRYPOINT` set |
| `codex` | `CODEX_HOME` / `CODEX_SANDBOX` |
| `openclaw` | `OPENCLAW_HOME` / `OPENCLAW_SESSION` |
| `hermes` | `HERMES_HOME` / `HERMES_SESSION` |
| `cursor` | `CURSOR_TRACE_ID` |
| `gemini-cli` | `GEMINI_CLI` |
| `shell:<name>` | falls back to `TERM_PROGRAM` |

Only the `claude-code` signal (`CLAUDECODE=1`) is confirmed; the rest are
best-effort guesses to be tightened as each agent's env is verified during the
cross-agent reproducibility runs.

## Tool constraints — portability note

- **`allowed-tools`** (agentskills.io open spec, space-separated string) is the
  portable least-privilege boundary and works across compliant agents. Only
  shell invocations of the preflight script and read-only `Read` are allowed.
- **`disallowed-tools`** is a **Claude Code extension**, absent from the open
  spec. Other agents ignore it. It is included purely as explicit,
  human-readable denial of `Write`/`Edit` on Claude Code; the allow-list
  already excludes them, so it is redundant-but-intentional.

## Version pin

`VERSION` (a single semver line) is the runtime source of truth: the scripts
read it and interpolate it into the marker, so the emitted `@<version>` always
matches the file. Keep `plugin.json.version` and `.claude-plugin/marketplace.json`
plugin `version` in sync with it when bumping. On Claude Code, an unbumped
version means installers keep the pinned commit — the skill cannot change under
users without a deliberate release.

## Cross-agent install directories (summary)

Full literal commands per agent are in `../../README.md`. The portable core is
one standard `SKILL.md`; only the target directory differs:

- Claude Code → `.claude/skills/` (project) or `~/.claude/skills/` (global), or via plugin.
- Shared convergence dir read by Codex / Cursor / Cline / others → `.agents/skills/`.
- Directory placement is best delegated to `npx skills`, which fans one skill
  file out to each agent's correct location.
