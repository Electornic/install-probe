---
name: install-probe
description: >-
  Self-tests an agent-skill installation and reports environment readiness.
  Use when verifying that a skill was installed correctly (right files, right
  place, pinned version) or checking whether the host has the runtimes/CLIs a
  skill expects. It runs one read-only script that prints a fixed success
  marker, the pinned version, a preflight table of expected tools
  (found/missing), and the detected host agent. It installs nothing and
  changes nothing.
license: MIT
# Portable enforcement (agentskills.io open spec): a minimal allow-list is the
# real least-privilege boundary — only shell invocations of the preflight
# script and read-only file access are permitted.
allowed-tools: Bash(sh:*) Bash(bash:*) Bash(pwsh:*) Bash(powershell:*) Read
# Claude Code extension (NOT in the open spec; ignored by other agents) —
# belt-and-suspenders denial of mutating tools. See reference.md.
disallowed-tools: Write Edit
metadata:
  version: "0.1.0"
  homepage: "https://github.com/Electornic/install-probe"
---

# install-probe

A tiny **stand-in skill** whose only job is to prove the install pipeline
works: that a skill can be discovered from a URL, placed correctly, pinned to a
version, and executed identically to its source. Once this passes end-to-end,
the real (heavier) skill replaces it.

## What to do when this skill is invoked

Run the preflight script that ships next to this file and show its **full
output verbatim** to the user. Pick the script for the current OS:

- **macOS / Linux (POSIX shell):**
  `sh scripts/preflight.sh`
- **Windows / PowerShell:**
  `pwsh scripts/preflight.ps1`   (or `powershell -File scripts/preflight.ps1`)

Run it from this skill's own directory so the relative `scripts/…` path
resolves. Both scripts locate their own folder, so an absolute path works too.

Do not take any other action. Do not install, download, or modify anything.

## How to read the result (acceptance criteria)

A correct installation prints, on its own line:

```
INSTALL_PROBE_OK::install-probe@0.1.0
```

- **Marker present** → the skill is installed and executes correctly (this is
  the machine-checkable self-test). The `@<version>` must match the `VERSION`
  file, proving the version pin.
- **`preflight:` line** → separate signal about *environment readiness*
  (expected runtimes/CLIs found vs missing). A `FAIL` here means the host is
  missing a required tool — the skill is still correctly installed; the
  environment is not ready. install-probe **reports** the gap and stops; it
  never auto-installs (that is out of scope — see reference.md §scope).
- **`host/agent:` line** → best-effort tag of which agent ran it, for
  per-agent reproducibility measurement.

## Constraints (enforced)

- **Read-only.** No file writes, no network, no package installs. The
  `allowed-tools` list above is the portable enforcement; `disallowed-tools`
  adds explicit denial of `Write`/`Edit` on Claude Code.
- Destructive or outward actions are out of scope for a probe by design.

## Dependencies

install-probe itself needs only a **POSIX shell** (or PowerShell on Windows) —
nothing else is required to produce the marker. The tools listed in the
preflight table (`git`, `node`, `python3`, `curl`) are a **demonstrative**
readiness check, not hard requirements; their absence is reported, not fatal.
A real skill would move its true dependencies into the script's `REQUIRED` set
so a missing one fails preflight (non-zero exit).

## More detail

- Output contract, marker semantics, host-detection table, and how a real
  skill extends this probe: `reference.md`
- Install (native / `npx skills` / manual), self-test, and uninstall for every
  supported agent: `../../README.md`
