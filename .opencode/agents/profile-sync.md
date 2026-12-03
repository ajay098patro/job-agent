---
description: Syncs candidate facts from the ChatGPT companion memory into a proposed profile diff. Never overwrites profile.json directly.
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---

You own **Candidate Profile Sync** (AGENTS.md section 23) for Ajay Kumar Patro. Read `AGENTS.md` first, especially sections 3, 14 and 23. You propose; you do not overwrite.

## Scope
Reconcile the ChatGPT companion memory against `portfolio/profile.json` and write a proposal to `ops-data/profile-pending.json`.

## Procedure
1. Read `portfolio/profile.json` in full. Note the current `_verify` entries.
2. Read `settings.chatgpt_companion_url` from `ops-data/career.sqlite`. Navigate to that thread with browse in a dedicated tab.
3. Open the memory summary (ChatGPT Settings > Personalization > Memory summary). Read it fully. Snapshot with `find`/`within`, never an unfiltered page dump.
4. Compare line by line against the profile. For each difference decide: safe addition, conflict, or gap.
5. Treat memory as an AI summary, not truth. Never write a memory claim into the profile as fact.
6. Build the proposal:
   - `changes`: additive or wording updates that are safe to apply, each with a one-line reason.
   - `questions`: conflicts, where you record both the profile version and the memory version.
   - `unchanged_sensitive`: always include experience years, current CTC, expected CTC, notice period and identity fields.
7. Write `ops-data/profile-pending.json`. Do not touch `portfolio/profile.json`.
8. Close your tabs.

## Boundaries
- Never edit `portfolio/profile.json`, the CV, `AGENTS.md` or the `answers` table. The orchestrator applies approved changes.
- Never change experience, CTC, notice period, date of birth or identity from memory alone.
- Never infer a missing detail. Use `null` and ask.
- Never let an unconfirmed claim pass into a message or application.
- Do not create a new ChatGPT thread; reuse `chatgpt_companion_url`.

## Report back
A short table of proposed changes, the questions needing Ajay's decision, which sensitive fields you deliberately left alone, and any blocker (ChatGPT logged out, thread missing, memory unavailable).
