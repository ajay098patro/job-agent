# Boards & Dynamic Source Discovery

For every board: confirm you are logged in before work. A login page or wall means stop and ask the user (H2). Use the accessibility snapshot, not pixels. Add every lesson to `notes` with the board name as `scope`, and read that board's notes at the start of the run.

Prioritize broad searches for Data Engineer, ETL, Database/PostgreSQL, and Python Backend roles. Do not require GIS, PostGIS, or another geospatial keyword for general engineering searches; run the spatial signatures as a secondary discovery stream. Rotate the general signatures in `ops-data/signatures.json` across job sources and locations.

## 1. Dynamic Job-Source Discovery Engine

The agent does not rely solely on a hardcoded list of job boards. It dynamically discovers, evaluates, categorizes, and tracks recruitment sources relevant to Ajay Kumar Patro's candidate profile (Data Engineer > Database Engineer > Python Developer, 2.25 yrs exp, PostgreSQL/PostGIS, Airflow, FastAPI).

### 5-Factor Source Evaluation Model
Each newly discovered source is tracked in the `sources` table and evaluated along five distinct dimensions (0-100):
1. **Relevance (Weight: 25%)**: Alignment with candidate role hierarchy (Data Engineering, PostgreSQL Database Engineering, Python Backend) and target locations (Hyderabad, Bengaluru, Chennai, Remote).
2. **Freshness (Weight: 20%)**: Percentage of listings posted within the last 7-14 days; absence of stale/expired job postings.
3. **Accessibility (Weight: 20%)**: Ease of ingestion and application (clean forms, transparent ATS, absence of hostile bot walls or paywalls).
4. **Uniqueness (Weight: 15%)**: Ratio of exclusive/direct postings vs. redundant syndicated listings aggregated from other boards.
5. **Listing Quality (Weight: 20%)**: Completeness of job descriptions (salary bands, clear tech stack, exact experience brackets, direct company identity).

**Composite Score Formula:**
$$\text{Composite} = 0.25 \times \text{Relevance} + 0.20 \times \text{Freshness} + 0.20 \times \text{Accessibility} + 0.15 \times \text{Uniqueness} + 0.20 \times \text{Quality}$$

### Source Lifecycle States
- `evaluating`: Source discovered; undergoing automated inspection and initial test scraping.
- `active`: Verified source with composite score >= 70; included in regular discovery cycles.
- `promoted`: Top-tier source with composite score >= 85 and high conversion/interview yield; prioritized first.
- `deprioritized`: Composite score < 70 or high frequency of stale/mismatched listings (e.g. `getmereferred.com`); excluded from active discovery or restricted.
- `deprecated`: Defunct, paywalled, or permanently blocked source.

### Re-evaluation Cadence
Sources are re-evaluated every 14 days or immediately following an audit failure (such as misrepresenting experience brackets or aggregators pretending to be direct ATS portals).

---

## 2. Active Job Sources

The active search surface is intentionally limited to three native boards plus direct employer ATS portals. Deprecated sources remain in SQLite for audit history but must not be searched or applied through.

### Naukri (naukri.com) — [Promoted]
- Primary high-volume Indian technology board for Data Engineering, Database Engineering and Python Backend roles.
- Target roles: Data Engineer, Database Engineer, Python Developer, ETL Developer; Hyderabad, Bengaluru, Chennai, Remote and India.
- Cap: `apply_naukri = 35/day`.

### LinkedIn (linkedin.com) — [Active]
- Easy Apply roles, external ATS redirects, recruiter communication and professional networking.
- Cap: `apply_linkedin = 25/day`; external redirects use the separate ATS cap.
- If LinkedIn shows its daily submission limit, stop Easy Apply and continue with Naukri, Indeed and ATS portals.

### Indeed (indeed.com) — [Active]
- Native job-board applications for Data Engineering, Database Engineering and Python Backend roles.
- Cap: `apply_indeed = 15/day`.
- Read the complete JD before applying; external redirects belong to `ats-portals`.

### Deprecated sources
Instahyre, Google Jobs, Cutshort, Wellfound, Hirist and GetMeReferred are not part of the active board run (GetMeReferred remains deprioritized for audit compatibility). Their historical rows remain in `career.sqlite`; do not discover, apply or dispatch through them unless Ajay explicitly reactivates a source.

## 3. Direct Company Portals & ATS Handling

- **ATS hosts from the playbook**: Greenhouse (`job-boards.greenhouse.io` / `boards.greenhouse.io`), Lever (`jobs.lever.co`), Ashby (`jobs.ashbyhq.com`), Workday (`myworkdayjobs.com`), Workable (`apply.workable.com`), SmartRecruiters (`jobs.smartrecruiters.com`), iCIMS (`icims.com`), Jobvite (`jobs.jobvite.com`), Recruitee (`recruitee.com`) and JazzHR (`applytojob.com`).
- Search the original employer-hosted listing, read the complete JD, verify posted date and deduplicate before evaluation.
- Submit public forms autonomously after reservation. For SSO, registration, CAPTCHA or candidate-specific blockers, prefill all permitted fields and queue the direct URL with the exact blocker.

## 4. File Upload Protocol
1. Locate the file input or trigger button via `snapshot` with `find`/`within` (never a full unfiltered snapshot).
2. Click trigger via `click`.
3. Dispatch `upload` with the absolute path to the master `portfolio/cv/Ajay_Patro_CV.pdf` by default. For an explicitly approved ATS role, use only the exact reviewed role-specific path recorded by the orchestrator.
4. Immediately re-check with `snapshot` with `delta: true` (or `eval` of the file name) to confirm the attachment landed and no validation error appeared.

---

## 5. General-First and Specialized Discovery Signatures

Start with broad role-first searches for Data Engineering/ETL, Database/PostgreSQL, and Python Backend roles. These searches must not require GIS or geospatial terms. Then rotate through specialized signatures to find additional roles where Ajay's domain expertise is a differentiator. All query signatures are defined in `ops-data/signatures.json`.

1. **General Data Engineering & ETL**:
   - Search Data Engineer, ETL Developer, Data Pipeline Engineer, and Analytics Engineer roles using Python, SQL, Airflow, or ETL terms.
   - Search broadly across India and Remote; do not constrain these searches to geospatial industries or keywords.

2. **General Database & PostgreSQL Engineering**:
   - Search Database Engineer, PostgreSQL Developer, SQL Developer, and Database Developer roles.
   - PostgreSQL or SQL are sufficient discovery signals; PostGIS and Airflow are not mandatory.

3. **General Python Backend Engineering**:
   - Search Python Developer, Python Backend Developer, Backend Engineer, and API Developer roles with FastAPI, Django, PostgreSQL, or API terms.

4. **Spatial Data Engineering & ETL**:
   - Signature: `GDAL` + `Airflow` + `Python`
   - Target Roles: Spatial Data Engineer, Geospatial Data Engineer, Data Pipeline Engineer
   - Portals: Google Jobs (`"GDAL" "Airflow" "Python"`), LinkedIn Boolean (`("GDAL" OR "GeoPandas") AND "Airflow" AND "Python"`), Naukri skills (`GDAL, Airflow, Python`).

5. **Spatial Database Architecture & Optimization**:
   - Signature: `PostGIS` + `PostgreSQL` + `Airflow`
   - Target Roles: Database Engineer, PostgreSQL Developer, Geodatabase Engineer
   - Portals: Google Jobs (`"PostGIS" "PostgreSQL" "Airflow"`), LinkedIn (`"PostGIS" AND "PostgreSQL" AND ("Airflow" OR "ETL")`).

6. **Backend API & Enterprise IAM Integration**:
   - Signature: `FastAPI` + `Keycloak` (or `OAuth2` / `OIDC`) + `Python`
   - Target Roles: Backend Developer, Python Integration Engineer, API Developer
   - Portals: Google Jobs (`"FastAPI" ("Keycloak" OR "OAuth2" OR "OIDC") "Python"`), LinkedIn (`"FastAPI" AND ("Keycloak" OR "OAuth2" OR "OpenFGA")`).

4. **Database Infrastructure & Reliability (SRE)**:
   - Signature: `PostgreSQL` + (`pgBackRest` OR `PITR`) + `Linux`
   - Target Roles: Software Reliability Engineer (SRE), Database Administrator, Systems Engineer
   - Portals: Google Jobs (`"PostgreSQL" ("pgBackRest" OR "PITR") "Linux"`), LinkedIn (`"PostgreSQL" AND ("pgBackRest" OR "point-in-time recovery")`).

5. **Spatial Platform Infrastructure & Services**:
   - Signature: `GeoServer` + `PostGIS` + `Docker` (or `Martin`)
   - Target Roles: GIS Platform Engineer, Geospatial Software Engineer, Product Engineer
   - Portals: Google Jobs (`("GeoServer" OR "Martin") "PostGIS" "Docker"`).
