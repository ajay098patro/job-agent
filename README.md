# Job Search & Outreach Automation Engine

Autonomous multi-platform job application and recruitment outreach pipeline tailored for Data Engineering, Database Engineering, and Python Backend roles across India and Remote.

The engine operates on a **Pure AI Agent Architecture** (Zero Hardcoded Scraping Scripts). It automates candidate discovery, board applications, ATS source-first research and personalized recruiter outreach, intent-driven conversational classification, and referrer circle-back re-engagement, strictly adhering to candidate truth, Markdown operational protocols, and database integrity triggers. Browser interaction uses browse against your real Brave session; local build and validation utilities are permitted.

`AGENTS.md` is the canonical behavioral policy and the only instruction source. This README documents the workflow and must remain consistent with it. `portfolio/profile.json` is the candidate-facts source, and database settings define action ceilings rather than required activity targets.

---

## Unified 8-Topic Architecture

All operations are organized into 8 distinct operational topics:

1. **Topic 1: Job Boards**: Native applications across high-speed platforms (Naukri: 35/day, LinkedIn Easy Apply: 25/day, Indeed: 15/day).
2. **Topic 2: ATS Source-First Research**: Official ATS discovery, full-JD inspection, up to 10 shortlisted roles, contact grading and personalized drafts. It never applies during research; an exact role may proceed to ATS application only after the candidate explicitly approves it.
3. **Topic 3: Post-Based Job Mail**: Relevant email applications from live hiring posts, subject to configured caps and approval rules.
4. **Topic 4: HR Cold Mail**: Relevant cold emails to HR and Talent Acquisition leads via Outlook, subject to configured caps.
5. **Topic 5: Connect People**: LinkedIn connection requests to eligible senior engineering decision-makers using the mandatory `titleFreeText` filter; configured daily caps are maximums.
6. **Topic 6: Inbound Communications (Top Priority Always)**: Sweeps LinkedIn messages, incoming connection notes, and Outlook. Processes all inbound items; candidate approval is only needed before sending a specific role suggestion in the two defined referral cases.
7. **Topic 7: New Connection Outreach Dispatch**: Appropriate capabilities notes to eligible, newly connected LinkedIn members from the database boundary, subject to configured caps.
8. **Topic 8: Circle Back**: Continuous monitoring and re-engagement of contacts who explicitly agreed to refer the candidate, auditing company career pages without visiting LinkedIn profiles during periodic background sweeps.

---

## User Invocation Commands

Setup is `init`. After that, the engine is triggered using these conversational
commands:

| Command | Operational Topics Executed | Scope & Purpose |
| :--- | :--- | :--- |
| `init` (or `/init`) | **Setup** | First-chat bootstrap: environment check, short interview, then `portfolio/profile.json` and the master CV. Must finish before any topic runs. |
| `Handle inbound communications` | **Topic 6** | Processes inbound messages, chats, connection notes, and recruiter emails across LinkedIn and Outlook. Candidate approval is only needed before sending a specific role suggestion in the two defined referral cases. |
| `run job apply` | **Topic 1** | Naukri, LinkedIn Easy Apply and Indeed. ATS research is handled by `run research`. |
| `run connet` (or `run connect`) | **Topic 5** | Eligible LinkedIn connection requests to senior engineering decision-makers with `titleFreeText` filter, within configured caps. |
| `run dispath messages and email` | **Topic 3 -> Topic 4 -> Topic 7** | Post-based job emails, then HR cold emails, then introductions to newly connected members, within configured caps and approval rules. |
| `circle back` | **Topic 8** | Willing referrers monitoring on company career pages; checks for fresh 0–6 yr openings without touching LinkedIn profiles. |
| `run research` (or `run shortlist`) | **Section 22 pre-stage** | Source-first shortlist: fresh roles on employer ATS domains, graded contact per role, and personalized drafts. No application occurs until the candidate approves an exact role. |
| `sync profile` | **Section 23** | Fetches the ChatGPT memory summary, diffs it against `portfolio/profile.json`, and proposes changes plus questions. Never overwrites the profile. |
| `complete all topic` (or `run all`) | **Topics 6 -> 1 -> 2 -> 5 -> 7 -> 3 -> 4** | Runs continuously toward 100% of each daily target and clears actionable inbound items. Topic 8 (Circle Back) is excluded and runs only with `circle back`. If a target is blocked or eligible work is exhausted before the target, continue other channels and report the run incomplete with actual/target counts. |
| `status` | **Monitoring** | Reports daily action counts, circle back referrers, active queues, and system state. |

---

## Quick Start

Clone the repository, open the folder in OpenCode, and type:

```text
init
```

That is the whole setup. The agent then:

1. Runs `./init.sh` to check OpenCode, browse, SQLite, python3 and LaTeX, and to
   create `ops-data/career.sqlite` if it is missing.
2. Asks you a short set of questions in small batches: identity and contact,
   work and compensation, target roles and locations, skills and evidence, and
   optionally an existing CV or profile file.
3. Writes `portfolio/profile.json` from `portfolio/profile.template.json`.
4. Writes `portfolio/cv/master.tex` from `portfolio/cv/master.template.tex`.
5. Builds and verifies your master CV PDF.
6. Shows what it recorded and asks you to correct anything wrong.

You can run `./init.sh` by itself at any time; it only checks the environment
and never edits your profile or CV. The same setup is available as the
`/init` command.

Nothing personal is committed. `portfolio/profile.json`,
`portfolio/cv/master.tex`, the CV PDFs, `ops-data/career.sqlite` and
`ops-data/companion-chat.md` are all ignored by Git, so a clone starts empty
and stays private.

### Browser automation (single MCP config)

Browser work runs through **browse**, which drives your real Brave browser over its extension. Logins, extensions and tabs are already present, so no separate automation profile is needed. Browse is configured globally in `~/.config/opencode/opencode.json`; the workspace `opencode.json` only sets `default_agent`. Reads are deliberately narrow (`compact`, `find`, `maxItems`, `delta`, `eval`) because a full page snapshot is the largest token cost in a run.

### Optional: Build the Master CV
```bash
python3 portfolio/cv/build_cv.py
```
Compiles the master resume from `portfolio/cv/master.tex` into the master CV (`profile.json` → `cv.master_pdf`). The master PDF is the default for applications and outreach. A reviewed role-specific ATS draft may be used only after the candidate approves the exact role and exact draft path.

### Optional: Run Validation Suite
```bash
bash ./ops-data/test_validation.sh
```

Runs the validation suite against a temporary copy of the career database (or a temporary schema-initialized database if the production database is absent). Checks SQLite availability, database integrity triggers, deduplication, source scoring, granular application state, and execution locking without writing test records to the production database.

---

## Directory Architecture

```text
job-search/
├── .gitattributes              # Cross-platform line-ending rules
├── .gitignore                  # Git exclusion rules (databases, logs, personal assets)
├── .opencode/
│   ├── agents/                 # Orchestrator + 8 specialized topic agents
│   └── commands/init.md        # The `init` setup interview
├── AGENTS.md                   # Single instruction source: policy and hard rules
├── init.sh                     # Environment check only; never edits profile or CV
├── opencode.json               # Workspace config (default_agent = orchestrator)
├── README.md                   # Project documentation
├── ops-data/                   # Operational state and references
│   ├── career.sqlite           # Local SQLite production database (ignored)
│   ├── schema.sql              # Complete schema & integrity triggers
│   ├── signatures.json         # Role search query signatures
│   ├── boards.md               # Platform notes and source catalog
│   ├── companion-chat.md       # ChatGPT companion thread + sync protocol (ignored)
│   └── test_validation.sh      # Validation suite (runs on a temp copy)
└── portfolio/                  # Candidate truth assets
    ├── profile.template.json   # Pristine schema template (tracked)
    ├── profile.json            # Your profile, created by `init` (ignored)
    └── cv/
        ├── master.template.tex # LaTeX CV layout template (tracked)
        ├── master.tex          # Your filled CV source, created by `init` (ignored)
        ├── build_cv.py         # Compiles the master PDF
        └── <Name>_CV.pdf       # The only CV ever attached (ignored)
```

---

## Agent Architecture

A new session starts as the **orchestrator** (`default_agent` in `opencode.json`). It reads state, picks the right specialist, and spawns them one at a time.

| Agent | Mode | Owns |
| :--- | :--- | :--- |
| `orchestrator` | primary | Startup checks, dispatch order, verification, approvals, final report |
| `inbound` | subagent | Topic 6 - LinkedIn chats, invitation notes, Outlook replies |
| `job-boards` | subagent | Topic 1 - Naukri, LinkedIn Easy Apply, Indeed |
| `ats-portals` | subagent | Topic 2 - ATS source-first research, contact grading and drafts; applies only when the orchestrator supplies the candidate's exact-role authorization |
| `connect` | subagent | Topic 5 - connection requests to senior decision-makers |
| `dispatch` | subagent | Topics 3 -> 4 -> 7 - post mail, HR cold mail, new-connection intros |
| `circle-back` | subagent | Topic 8 - willing-referrer portal audits |
| `sourcer` | subagent | Section 22 - source-first shortlist, contact grading, drafts |
| `profile-sync` | subagent | Section 23 - companion-memory reconciliation, proposes a diff only |

Two constraints shape this design and are enforced by the orchestrator's instructions:

1. **One agent at a time.** All agents drive the same real Brave browser through browse and write the same `ops-data/career.sqlite`. Parallel browser agents would fight over tabs and split the daily caps.
2. **Caps are global.** Specialists reserve actions in the same `actions` table, so the daily ceilings apply across the whole run, not per agent.

Children start with fresh context, so the orchestrator gives each one a self-contained brief (command, topic, date, caps, DB path, report format). Two things come back for the candidate's approval: a role suggestion in the two H8 referral cases, and **any message to a contact at `stage = 'agreed_to_refer'`** (H33). Everything else dispatches under `approval_mode = none`.

## Voice and the Agreed Referrer Gate

Outreach speaks as an honest peer. The candidate is open about upskilling and wanting a better package; it is stated plainly, never hidden or apologised for. Conversation comes first and the referral ask comes only when a specific relevant opening exists.

Once a contact says yes to a referral they move to `agreed_to_refer` and become long-term network, not a queue:

- They are starred on LinkedIn and tracked in Circle Back.
- **Every** future message to them needs the candidate's approval first, including replies and acknowledgements. This overrides `approval_mode = none`.
- They are never messaged to keep the thread warm. Only a specific, JD-verified role justifies contact.

## Source-First Research & Draft

An additional capability, adapted from a public AI job-search playbook. It runs before the application topics and never applies or sends.

- **Search at the source.** Query employer-hosted ATS domains directly (Greenhouse, Lever, Ashby, Workday, Workable, SmartRecruiters, iCIMS, Jobvite, Recruitee, JazzHR) instead of aggregators. The ready-made `site:` queries are in `ops-data/signatures.json` under `ats_source_signatures`.
- **Freshness tiers.** Posted in the last 24-72 hours ranks first, 3-7 days next, anything older or undated is labelled `posted date unknown`. Defaults: `freshness_window_hours = 72`, `shortlist_size = 10`.
- **Contact grades.** Each role gets one contact graded `confirmed`, `likely` or `unknown`. Only the first two may enter outreach; `unknown` keeps the job in manual review. Addresses are never guessed.
- **Draft mode.** `settings.dispatch_mode` is `auto` by default. Set it to `draft` to write message rows without creating anything external: no send, no message, no CV attachment. Switching modes is a candidate decision.
- **Email shape.** 80-120 words, exact job title, one evidence-backed achievement, one short answerable ask.
- **Failure playbook.** No jobs means widen titles and dates, never the non-negotiables. No contact means apply directly. Duplicates stop the run until the database boundary is fixed.

Run it with `run research`, or schedule it daily. It writes `jobs` (shortlisted), `leads` (draft) and `companies` only.

## Candidate Truth & Operational Guardrails

- **Candidate facts**: Loaded only from the local `portfolio/profile.json` created by `init`.
- **Experience, compensation, notice and identity**: Never infer or hardcode; use the local profile and approved evidence.
- **Authorized experience bracket**: Read from the local profile and current project policy.
- **CV Standard**: Use the master CV by default. A role-specific ATS draft requires explicit approval of both the exact role and exact reviewed draft path.
- **Zero-Emoji Professional Standard**: Strict prohibition of emojis across all outreach messages, connection notes, emails, and database records.
- **Direct Message Dispatch Mode (`approval_mode = 'none'`)**: Outbound messages may generally be sent directly. Candidate approval is required only before sending an agent-selected role suggestion in exactly two situations: a contact explicitly asks the candidate to find/share a role for referral, or the role is a newly found matching-role follow-up to an agreed Circle Back.
- **Narrow Referral Safeguard**: Inspect the full JD and show the candidate the exact opening, fit assessment, and proposed message before sending that role suggestion. After approval, send that exact draft directly without another confirmation. The approval gate applies only to that role suggestion; asking permission to circle back and all other messages follow `approval_mode`.
- **Mandatory Historical Inspection**: Every conversation thread is inspected from Turn 1 to the end before formulating any response.
- **Strict CV De-Duplication**: If the master CV was already shared anywhere in the previous thread history, it is never re-attached.
- **Queued Job Prefill Protocol**: All jobs queued for manual candidate completion (`awaiting_user_info`) are actively opened and 100% prefilled by the agent before handoff.
