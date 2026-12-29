# Codex Starter

A portable, public-safe starter for OpenAI Codex CLI and desktop workflows.

The repository includes curated skills and custom agents, a conservative installer, example
configuration, and privacy gates. It intentionally excludes personal workflows, case material,
benefit or medical workflows, credentials, sessions, memories, browser state, and machine-local
configuration.

## New projects

[`start-project`](skills/start-project/SKILL.md) plans a new project before it is built: researched craft standards, success measures with a baseline, spiked assumptions, blind spots and gates, in a `PLAN.md` that [`plan_gate.py`](skills/start-project/scripts/plan_gate.py) checks.

## Install

```bash
./install.sh
```

The installer refuses to overwrite existing Codex configuration unless `--force` is supplied.
Restart Codex after changing skills, agents, or hooks.

## Private/public boundary

This public repository is generated from an explicit allowlist. Entire private skills are
excluded. Nested references, router catalogs, formulas, settings, examples, and documentation
are scanned as part of the same boundary.

Never add secrets or personal data. Keep credentials in your operating system's credential
store and reference them through environment-variable fields supported by Codex.
