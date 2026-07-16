# install-probe

A minimal, **read-only** demo skill that proves the *install pipeline* works:
that an agent skill can be discovered, placed correctly, pinned to a version,
and executed identically to its source — across coding agents.

When invoked it runs one script that prints:

```
INSTALL_PROBE_OK::install-probe@0.1.0     ← fixed success marker (self-test AC)
version:    0.1.0                          ← version pin proof
host/agent: claude-code                    ← best-effort host tag
--- preflight (expected runtimes/CLIs) --- ← environment readiness (found/missing)
preflight:  4/4 expected present ... -> OK
```

`install-probe` is a **stand-in**: once discovery → install → self-test passes
end-to-end, the real (heavier) skill drops into the same package unchanged.

- **Skill repo:** `Electornic/install-probe` (this repo, public)
- **Standard:** [Agent Skills](https://agentskills.io/specification) — one
  portable `SKILL.md`; only the install directory differs per agent.

---

## Install

Three layers, most-native first. Pick the one your agent supports.

### 1. Agent-native commands

**Claude Code** (plugin marketplace):

```
/plugin marketplace add Electornic/install-probe
/plugin install install-probe@install-probe
```

**Codex:**

```
codex plugin marketplace add https://github.com/Electornic/install-probe
codex plugin add install-probe
```

**OpenClaw:**

```
openclaw skills install git:Electornic/install-probe
```

**Gemini CLI:**

```
gemini skills install https://github.com/Electornic/install-probe --consent
```

### 2. Universal installer — `npx skills` (any agent)

[`npx skills`](https://github.com/vercel-labs/skills) reads this repo and places
the skill in the correct directory for your agent (project scope by default,
`-g` for global):

```
npx skills add Electornic/install-probe
```

This is the practical "install from URL" path for agents without a native skill
command (Cline, Windsurf, Aider, …).

### 3. Manual fallback

Clone and copy the skill directory into your agent's skills folder:

```
git clone https://github.com/Electornic/install-probe
# Claude Code (global):
cp -R install-probe/skills/install-probe ~/.claude/skills/install-probe
# Cross-agent shared convergence dir (project):
mkdir -p .agents/skills && cp -R install-probe/skills/install-probe .agents/skills/install-probe
```

Copy the **whole `skills/install-probe/` directory** — `SKILL.md` depends on the
sibling `scripts/` and `VERSION` files.

> **Hermes note:** Hermes' documented path installs a *single* `SKILL.md` by
> URL, which does **not** bring the `scripts/`+`VERSION` siblings. Use the
> manual/`npx skills` path for a complete install on Hermes. (Tracked as a known
> limitation; single-file robustness is a later hardening step.)

---

## Self-test

After installing, invoke the skill (ask your agent to *"run install-probe"*), or
run the script directly:

```
sh skills/install-probe/scripts/preflight.sh        # macOS / Linux
pwsh skills/install-probe/scripts/preflight.ps1      # Windows / PowerShell
```

**Pass criteria:** the output contains the exact line

```
INSTALL_PROBE_OK::install-probe@0.1.0
```

and the `@version` matches [`skills/install-probe/VERSION`](skills/install-probe/VERSION).

The canonical acceptance check is the bundled **self-test**, which asserts the
marker + version pin, output structure, tool-report completeness, exit code, and
a normalized **golden fixture** (env-drift robust — it matches on any machine
because tool versions, host, and counts are normalized out):

```
sh skills/install-probe/scripts/selftest.sh
```

It prints one `[PASS]`/`[FAIL]` per criterion and exits non-zero on any failure.
Quick one-liner alternative:

```
sh skills/install-probe/scripts/preflight.sh | grep -qx "INSTALL_PROBE_OK::install-probe@$(cat skills/install-probe/VERSION)" \
  && echo "SELF-TEST PASS" || echo "SELF-TEST FAIL"
```

Exit code is `0` when no **required** tool is missing. Missing *expected*
(demonstrative) tools are reported but non-fatal. The golden fixture lives at
`skills/install-probe/tests/golden/preflight.golden.txt`.

---

## Uninstall (one step)

- **Claude Code (plugin):** `/plugin uninstall install-probe@install-probe`
  then `/plugin marketplace remove install-probe`
- **npx skills:** `npx skills remove install-probe`
- **Manual:** delete the copied directory, e.g.
  `rm -rf ~/.claude/skills/install-probe` (or `.agents/skills/install-probe`)

---

## What this skill does *not* do

install-probe is scoped to **installation only**. It never installs
dependencies, makes network calls, handles payments, or performs any outward or
destructive action — those belong to a real skill's runtime, not to install.
It **reports** a missing dependency and stops; it does not fix it.
See [`skills/install-probe/reference.md`](skills/install-probe/reference.md) for
the full scope boundary and output contract.

## Provenance

- Author / owner: `Electornic`
- License: MIT
- Version: `0.1.0` (see `VERSION`; Claude Code pins to the released commit until
  the version is bumped)
