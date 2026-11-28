# Protected-change approval policy

This file is the canonical policy for every AltCards agent, including external
Open WebUI orchestrators that create or triage GitHub Issues.

## Authoritative rule

Approval is determined from the **actual proposed source diff**, not from the
user-visible intention, the Issue's exclusions, or an agent's semantic estimate.
An agent must never promise that approval is unnecessary before the deterministic
patch guard has inspected the exact diff.

The current deterministic guard in `agent/patch_validator.py` protects:
- `start`, `grade`, `ans`, `undoAnswer`, and `saveSettings`;
- the `Sync` object (including `Sync.checkChangelog()`);
- `defaults`, `save`, and the central state declaration.

A change to any protected area without a verified per-Issue approval is rejected.
This remains true even when the requested behaviour sounds like a UI-only,
timing-only, or onboarding-only change.

## Required agent behaviour

1. Before implementation, report protected areas as **potential** risks only.
   Task text cannot prove that a change will or will not touch a protected area.
2. Generate the smallest patch and let `enforce_sensitive_guard()` inspect the
   actual before/after source.
3. If the guard rejects the patch, stop. Do not retry around the guard, split
   the same protected change into smaller edits, or enable global sensitive
   changes.
4. Report the exact protected area(s) from the guard output. Explain that
   approval is required because the actual diff touches those areas.
5. Approval must be explicitly provided by the repository owner for the exact
   canonical Issue task and exact scope. The `ai-sensitive-approved` label
   alone is not sufficient; the fingerprinted owner-authored approval record
   must verify successfully before the agent runs and again before PR creation.
6. If the Issue task or approved scope changes, the old approval is invalid.

## Example

An Issue about the changelog timer may appear to concern only when a dialog is
shown. If its implementation edits `Sync.checkChangelog()`, the actual diff
changes the protected `Sync` object and therefore requires explicit approval.
Do not infer otherwise from the intended user-visible behaviour.
