---
description: Set up this workspace for a new candidate (profile + master CV)
subagent: false
---

Set up this workspace for the person using it. You are running the first-chat
bootstrap from `AGENTS.md` section 14 and `H35`. Read `AGENTS.md` first if you
have not already.

Extra input, if any: $ARGUMENTS

## Rules for this whole flow

- Ask questions in **small batches** and wait for the answers. Never dump the
  full questionnaire in one message.
- Accept "skip" or "not sure" for any field. Store `null`, never a guess.
- Never invent an employer, date, degree, skill or number.
- Never ask for a password, OTP or verification code.
- Do not browse LinkedIn or any job board during setup.
- `portfolio/profile.json` is **append-only**. If it already exists, merge: add
  new evidence, never delete or rewrite existing facts.
- Ask before overwriting anything that already exists.

## Step 1 — Environment check

Run `./init.sh` and read the output. If `sqlite3` or `python3` is missing, stop
and tell the person what to install. Otherwise continue.

Then check whether `portfolio/profile.json` exists and contains a real
`identity.full_name`.

- **New setup**: no usable profile. Continue with Step 2.
- **Re-run**: a profile already exists. Read it in full, print a short summary
  of what is already known, and ask only for the missing or outdated fields.
  Do not repeat questions that are already answered.

## Step 2 — Interview, one batch at a time

Ask each batch as a numbered list, then stop and wait.

**Batch A — Identity and contact**
1. Full name (as it should appear on a CV)
2. Preferred first name
3. Email address
4. Phone number, with country code
5. Best time to call, if any
6. Current city and country
7. LinkedIn profile URL
8. GitHub or portfolio URL, if any

**Batch B — Work and compensation**
1. Current job title
2. Current employer
3. Total years of professional experience
4. Notice period, in days
5. Current CTC (annual, in LPA)
6. Expected CTC range: minimum and target
7. Willing to relocate? If yes, which cities or regions?
8. Work authorization: which countries can you work in without sponsorship?

**Batch C — Targets**
1. Target role families, in priority order (for example Data Engineer,
   Database Engineer, Python Backend, SDE Backend)
2. Preferred work locations, in priority order
3. Remote, hybrid or on-site preference
4. Any companies or domains to avoid

**Batch D — Skills and evidence**
1. Core skills, in your own words (the ones you would lead with)
2. Languages, frameworks, databases and tools you actually use
3. Two to four concrete achievements, each with a measurable result
4. Projects worth showing, with what you built and the outcome
5. Highest education: degree, institution, location, dates
6. Certifications, with issuer and year

**Batch E — Existing assets (optional)**
1. Path to an existing CV you want used as evidence (PDF, DOCX or TXT), or skip
2. Path to an existing profile text or JSON file, or skip

If the person supplied a path in the command arguments, use it here instead of
asking again.

## Step 3 — Read any supplied evidence

For each supplied path, read it and extract only what it actually states:

- `.pdf` → `pdftotext -layout "<path>" -`
- `.docx` → `unzip -p "<path>" word/document.xml | sed 's/<[^>]*>/ /g'`
- `.json` → read the file and parse it
- `.txt` or `.md` → read it directly

Compare it with the interview answers. Where they conflict, show both versions
and ask which is correct. Never silently prefer one.

## Step 4 — Write `portfolio/profile.json`

Start from `portfolio/profile.template.json` and fill it from confirmed answers
only. Keep the template's structure and key names.

- Unknown or skipped values stay `null`. Empty lists stay `[]`.
- Set `_meta.created_at` and `_meta.updated_at` to the current UTC ISO time.
- Add a dated entry to `_meta.notes` for each evidence source you read.
- Set `cv.master_tex` to `portfolio/cv/master.tex`.
- Set `cv.master_pdf` to `portfolio/cv/<First>_<Last>_CV.pdf`.
- Set `cv.output_dir` to `portfolio/cv`.
- Populate `templates` from the answers (`connect_note`, `reply_notice`,
  `reply_ctc`, `reply_location`), keeping the placeholders in `{}`.

If the file already exists, merge instead of replacing: keep every existing key
and every existing array entry, and add the new material.

## Step 5 — Write `portfolio/cv/master.tex`

Copy `portfolio/cv/master.template.tex` to `portfolio/cv/master.tex`, then
replace every `<<TOKEN>>` with real profile content:

- Header: name, phone, email, LinkedIn, GitHub, headline roles and skills.
  Remove the LinkedIn or GitHub part of the header line when the profile has no
  URL for it, so no empty link is printed.
- Technical skills: one line per group, using `skills_technical` and
  `skills_core`.
- Experience: repeat the `\job{...}` block once per `previous_employment` entry,
  newest first, with 2–4 bullets each taken from that role.
- Projects: repeat the project block for the most relevant `projects` entries.
- Education and certifications from their profile arrays.
- Delete any section that has no evidence.
- Keep it to one page. Shorten bullets rather than dropping true facts.

If `portfolio/cv/master.tex` already exists, show the person a short summary of
what would change and ask before overwriting.

## Step 6 — Sync the screening answers

Keep `ops-data/career.sqlite` consistent with the profile so screening forms are
answered the same way everywhere. Use `sqlite3` and run, with the real values:

```sql
UPDATE answers SET value='<current_ctc_lpa>', answered_at=strftime('%Y-%m-%dT%H:%M:%SZ','now'), locked=1
  WHERE question_key='current ctc' AND scope='always';
UPDATE answers SET value='<expected_ctc_min>', notes='Range <min>-<max> LPA', answered_at=strftime('%Y-%m-%dT%H:%M:%SZ','now'), locked=1
  WHERE question_key='expected ctc' AND scope='always';
UPDATE answers SET value='<notice_period_days> days', answered_at=strftime('%Y-%m-%dT%H:%M:%SZ','now'), locked=1
  WHERE question_key='notice period' AND scope='always';
UPDATE answers SET value='<total_experience_years>', answered_at=strftime('%Y-%m-%dT%H:%M:%SZ','now'), locked=1
  WHERE question_key='total experience' AND scope='always';
```

If a row is already locked and matches the profile, leave it alone. If it is
locked and differs, tell the person the answer is locked and ask before
unlocking it (`UPDATE answers SET locked=0 ...` is allowed; the lock trigger
only guards `value`).

## Step 7 — Build and verify

1. Run `python3 portfolio/cv/build_cv.py`.
2. If `pdflatex` is missing, keep `master.tex`, report that the PDF could not be
   built, and say which package to install.
3. Verify the PDF exists at the path in `cv.master_pdf` and that
   `pdftotext -f 1 -l 1 "<pdf>" -` returns the person's name.
4. Verify `portfolio/profile.json` parses with `python3 -m json.tool`.

## Step 8 — Report

Print a short summary:

- Profile path and the name, email, phone, experience, notice and target roles
  that were recorded.
- CV path and whether the PDF built and was verified.
- Every field still `null`, as a short list, so the person can fill them later.
- Any conflict you found between the supplied CV and the interview answers.

Then ask: "Anything wrong or missing? Tell me and I will correct it."

Do not start any job-search topic until the person confirms the profile and CV
are correct.
