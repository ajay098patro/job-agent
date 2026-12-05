PRAGMA journal_mode = WAL;
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
INSERT OR IGNORE INTO settings(key, value) VALUES
 ('paused','0'), ('cooldown_until',''), ('approval_mode','none'),
 ('fit_threshold','50'), ('apply_outside_india','0'), ('mail_account',''),
 ('cap_connect','200'), ('cap_message','50'), ('cap_reply','50'), ('cap_apply_naukri','35'),
  ('cap_apply_linkedin','25'), ('cap_apply_instahyre','0'),
  ('cap_apply_portal','40'), ('cap_apply_indeed','15'), ('cap_apply_iimjobs','0'),
  ('cap_apply_hirist','0'), ('cap_apply_foundit','0'), ('cap_apply_shine','0'),
  ('cap_apply_wellfound','0'), ('cap_email','25'),
  ('linkedin_discovery_checkpoint_name','Pruthvi Sonawane'),
  ('linkedin_discovery_checkpoint_url','https://www.linkedin.com/in/pruthvi-sonawane-856176186'),
  ('linkedin_discovery_checkpoint_company','Citi'),
  ('linkedin_discovery_checkpoint_title','Senior Data Engineer'),
  ('linkedin_discovery_checkpoint_connection_date','2026-11-28');

CREATE TABLE IF NOT EXISTS companies (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL UNIQUE,
  careers_url TEXT,
  careers_domain TEXT,
  hiring_system TEXT,
  country TEXT,
  priority INTEGER NOT NULL DEFAULT 3 CHECK (priority BETWEEN 1 AND 5),
  link_checked_at TEXT,
  active INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0,1)),
  notes TEXT
);

CREATE TABLE IF NOT EXISTS sources (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  domain TEXT NOT NULL UNIQUE,
  careers_url TEXT,
  source_type TEXT NOT NULL CHECK (source_type IN ('job_board', 'aggregator', 'direct_ats', 'community', 'referral_portal', 'specialized')),
  relevance_score INTEGER CHECK (relevance_score BETWEEN 0 AND 100),
  freshness_score INTEGER CHECK (freshness_score BETWEEN 0 AND 100),
  accessibility_score INTEGER CHECK (accessibility_score BETWEEN 0 AND 100),
  uniqueness_score INTEGER CHECK (uniqueness_score BETWEEN 0 AND 100),
  listing_quality_score INTEGER CHECK (listing_quality_score BETWEEN 0 AND 100),
  composite_score INTEGER CHECK (composite_score BETWEEN 0 AND 100),
  yield_status TEXT NOT NULL DEFAULT 'active' CHECK (yield_status IN ('promoted', 'active', 'deprioritized', 'evaluating', 'deprecated')),
  total_discovered INTEGER NOT NULL DEFAULT 0,
  total_shortlisted INTEGER NOT NULL DEFAULT 0,
  total_applied INTEGER NOT NULL DEFAULT 0,
  last_evaluated_at TEXT,
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);

CREATE INDEX IF NOT EXISTS ix_sources_domain ON sources(domain);
CREATE INDEX IF NOT EXISTS ix_sources_yield_status ON sources(yield_status);

CREATE TABLE IF NOT EXISTS source_evaluations (
  id INTEGER PRIMARY KEY,
  source_id INTEGER NOT NULL REFERENCES sources(id),
  relevance_score INTEGER NOT NULL,
  freshness_score INTEGER NOT NULL,
  accessibility_score INTEGER NOT NULL,
  uniqueness_score INTEGER NOT NULL,
  listing_quality_score INTEGER NOT NULL,
  composite_score INTEGER NOT NULL,
  yield_decision TEXT NOT NULL CHECK (yield_decision IN ('promote', 'maintain', 'deprioritize', 'deprecate')),
  findings TEXT NOT NULL,
  evaluated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);

CREATE INDEX IF NOT EXISTS ix_source_evaluations_source ON source_evaluations(source_id, evaluated_at);

CREATE TABLE IF NOT EXISTS execution_state (
  id INTEGER PRIMARY KEY,
  task_name TEXT NOT NULL UNIQUE,
  is_running INTEGER NOT NULL DEFAULT 0 CHECK (is_running IN (0,1)),
  locked_at TEXT,
  locked_by TEXT,
  last_started_at TEXT,
  last_completed_at TEXT,
  last_status TEXT CHECK (last_status IN ('success', 'failed', 'halted', 'interrupted')),
  checkpoint_data TEXT
);

CREATE TABLE IF NOT EXISTS jobs (
  id INTEGER PRIMARY KEY,
  company_id INTEGER REFERENCES companies(id),
  company_name TEXT NOT NULL,
  company_key TEXT NOT NULL,
  title TEXT NOT NULL,
  dedupe_key TEXT NOT NULL UNIQUE,
  location TEXT,
  remote INTEGER NOT NULL DEFAULT 0 CHECK (remote IN (0,1)),
  source_board TEXT NOT NULL CHECK (source_board IN ('naukri','linkedin','instahyre','google_jobs','company_portal')),
  apply_route TEXT CHECK (apply_route IN ('naukri','linkedin','instahyre','company_portal')),
  apply_url TEXT,
  fit_score INTEGER CHECK (fit_score BETWEEN 0 AND 100),
  fit_reason TEXT,
  status TEXT NOT NULL DEFAULT 'discovered' CHECK (status IN ('discovered','shortlisted','skipped','applying','applied','needs_input','failed','interview','rejected','closed')),
  skip_reason TEXT,
  cv_file TEXT,
  discovered_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  applied_at TEXT,
  last_checked_at TEXT,
  granular_status TEXT,
  submission_evidence TEXT,
  source_id INTEGER REFERENCES sources(id)
);

CREATE TABLE IF NOT EXISTS contacts (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  first_name TEXT,
  profile_url TEXT NOT NULL UNIQUE,
  company_id INTEGER REFERENCES companies(id),
  company_name TEXT,
  company_key TEXT,
  headline TEXT,
  location TEXT,
  in_india INTEGER CHECK (in_india IN (0,1)),
  stage TEXT NOT NULL DEFAULT 'discovered' CHECK (stage IN ('discovered','requested','connected','approached','careers_redirect','second_ask_sent','agreed_to_refer','links_sent','referred','closed')),
  closed_reason TEXT,
  research_notes TEXT,
  connected_at TEXT,
  last_inbound_at TEXT,
  last_outbound_at TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);

CREATE TABLE IF NOT EXISTS messages (
  id INTEGER PRIMARY KEY,
  contact_id INTEGER NOT NULL REFERENCES contacts(id),
  direction TEXT NOT NULL CHECK (direction IN ('inbound','outbound')),
  kind TEXT NOT NULL CHECK (kind IN ('connect_note','first','second_ask','third_links','reply','follow_up','other')),
  body TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('draft','approved','pending','sent','failed','cancelled','received')),
  cv_file TEXT,
  cv_attached INTEGER DEFAULT 0 CHECK (cv_attached IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  sent_at TEXT
);

CREATE TABLE IF NOT EXISTS leads (
  id INTEGER PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  recruiter_name TEXT,
  company_name TEXT,
  source_url TEXT,
  post_snippet TEXT,
  job_id INTEGER REFERENCES jobs(id),
  status TEXT NOT NULL DEFAULT 'new' CHECK (status IN ('new','draft','approved','sending','sent','replied','bounced','skipped')),
  cv_file TEXT,
  sent_at TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);

CREATE TABLE IF NOT EXISTS answers (
  id INTEGER PRIMARY KEY,
  question_key TEXT NOT NULL,
  patterns TEXT,
  field_type TEXT CHECK (field_type IN ('text','number','radio','select','checkbox','date','file')),
  value TEXT,
  scope TEXT NOT NULL DEFAULT 'always' CHECK (scope IN ('always','company')),
  company_name TEXT,
  locked INTEGER NOT NULL DEFAULT 0 CHECK (locked IN (0,1)),
  source TEXT NOT NULL CHECK (source IN ('profile','user','derived')),
  options_seen TEXT,
  context_job_id INTEGER REFERENCES jobs(id),
  notes TEXT,
  asked_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  answered_at TEXT
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_answers ON answers(question_key, scope, COALESCE(company_name,''));

CREATE TABLE IF NOT EXISTS actions (
  id INTEGER PRIMARY KEY,
  type TEXT NOT NULL CHECK (type IN (
    'connect','message','reply','email',
    'apply_naukri','apply_linkedin','apply_instahyre',
    'apply_indeed','apply_iimjobs','apply_hirist',
    'apply_foundit','apply_shine','apply_wellfound',
    'apply_portal'
  )),
  ref_table TEXT,
  ref_id INTEGER,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);

CREATE TABLE IF NOT EXISTS blocklist (
  id INTEGER PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('company','person','email','domain')),
  value_key TEXT NOT NULL,
  reason TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  UNIQUE(kind, value_key)
);

CREATE TABLE IF NOT EXISTS notes (
  id INTEGER PRIMARY KEY,
  scope TEXT NOT NULL,
  note TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);

CREATE TABLE IF NOT EXISTS runs (
  id INTEGER PRIMARY KEY,
  pillar TEXT NOT NULL,
  started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  ended_at TEXT,
  outcome TEXT NOT NULL DEFAULT 'running' CHECK (outcome IN ('running','completed','halted','crashed')),
  summary TEXT
);

CREATE INDEX IF NOT EXISTS ix_jobs_status ON jobs(status);
CREATE INDEX IF NOT EXISTS ix_contacts_stage ON contacts(stage);
CREATE INDEX IF NOT EXISTS ix_messages_contact ON messages(contact_id, created_at);
CREATE INDEX IF NOT EXISTS ix_actions_type_time ON actions(type, created_at);
CREATE INDEX IF NOT EXISTS ix_leads_status ON leads(status);

-- One outbound message of each one-time kind per contact (cancelled/failed rows do not count).
CREATE UNIQUE INDEX IF NOT EXISTS ux_msg_once ON messages(contact_id, kind)
WHERE direction='outbound'
  AND kind IN ('connect_note','first','second_ask','third_links','follow_up')
  AND status IN ('draft','approved','pending','sent');

-- Walls: pause, cooldown, daily cap (IST day), unknown action types fail closed.
CREATE TRIGGER IF NOT EXISTS trg_actions_paused BEFORE INSERT ON actions
BEGIN
  SELECT RAISE(ABORT,'paused')
  WHERE (SELECT value FROM settings WHERE key='paused') = '1';
  SELECT RAISE(ABORT,'cooldown active')
  WHERE (SELECT value FROM settings WHERE key='cooldown_until') <> ''
    AND (SELECT value FROM settings WHERE key='cooldown_until') > strftime('%Y-%m-%dT%H:%M:%SZ','now');
END;

CREATE TRIGGER IF NOT EXISTS trg_actions_cap BEFORE INSERT ON actions
BEGIN
  SELECT RAISE(ABORT,'daily cap reached')
  WHERE (SELECT COUNT(*) FROM actions
         WHERE type = NEW.type
           AND date(created_at,'+330 minutes') = date('now','+330 minutes'))
        >= COALESCE((SELECT CAST(value AS INTEGER) FROM settings WHERE key = 'cap_' || NEW.type), 0);
END;

-- Walls: blocklist and closed contacts.
CREATE TRIGGER IF NOT EXISTS trg_jobs_blocked BEFORE INSERT ON jobs
WHEN EXISTS (SELECT 1 FROM blocklist WHERE kind='company' AND value_key = NEW.company_key)
BEGIN SELECT RAISE(ABORT,'company is blocklisted'); END;

CREATE TRIGGER IF NOT EXISTS trg_contacts_blocked BEFORE INSERT ON contacts
WHEN EXISTS (SELECT 1 FROM blocklist
             WHERE (kind='company' AND value_key = NEW.company_key)
                OR (kind='person' AND value_key = NEW.profile_url))
BEGIN SELECT RAISE(ABORT,'contact is blocklisted'); END;

CREATE TRIGGER IF NOT EXISTS trg_leads_blocked BEFORE INSERT ON leads
WHEN EXISTS (SELECT 1 FROM blocklist
             WHERE (kind='email' AND value_key = NEW.email)
                OR (kind='domain' AND NEW.email LIKE '%@' || value_key))
BEGIN SELECT RAISE(ABORT,'lead is blocklisted'); END;

CREATE TRIGGER IF NOT EXISTS trg_msg_closed BEFORE INSERT ON messages
WHEN NEW.direction='outbound'
 AND (SELECT stage FROM contacts WHERE id = NEW.contact_id) = 'closed'
BEGIN SELECT RAISE(ABORT,'contact is closed'); END;

-- Walls: locked answers and no deletes on history.
CREATE TRIGGER IF NOT EXISTS trg_answers_locked BEFORE UPDATE OF value, patterns, question_key ON answers
WHEN OLD.locked = 1
BEGIN SELECT RAISE(ABORT,'locked answer'); END;

CREATE TRIGGER IF NOT EXISTS trg_answers_nodelete BEFORE DELETE ON answers
WHEN OLD.locked = 1
BEGIN SELECT RAISE(ABORT,'locked answer'); END;

CREATE TRIGGER IF NOT EXISTS trg_nodelete_jobs BEFORE DELETE ON jobs BEGIN SELECT RAISE(ABORT,'no deletes'); END;
CREATE TRIGGER IF NOT EXISTS trg_nodelete_contacts BEFORE DELETE ON contacts BEGIN SELECT RAISE(ABORT,'no deletes'); END;
CREATE TRIGGER IF NOT EXISTS trg_nodelete_messages BEFORE DELETE ON messages BEGIN SELECT RAISE(ABORT,'no deletes'); END;
CREATE TRIGGER IF NOT EXISTS trg_nodelete_actions BEFORE DELETE ON actions BEGIN SELECT RAISE(ABORT,'no deletes'); END;
CREATE TRIGGER IF NOT EXISTS trg_nodelete_leads BEFORE DELETE ON leads BEGIN SELECT RAISE(ABORT,'no deletes'); END;

-- Seeds: answer slots. Values stay NULL until `init` fills them from the candidate profile,
-- then the row is locked so a later run cannot silently change a confirmed answer.
INSERT OR IGNORE INTO answers(question_key, patterns, field_type, value, scope, locked, source, notes, answered_at) VALUES
 ('current ctc','["current ctc","present ctc","current salary","existing ctc","current compensation"]','number',NULL,'always',0,'profile','Lakhs per annum. Set during init from work_facts.current_ctc_lpa. Convert if the field asks for rupees or monthly.',NULL),
 ('expected ctc','["expected ctc","desired salary","expected salary","salary expectation"]','number',NULL,'always',0,'profile','Lakhs per annum. Set during init from work_facts.expected_ctc_lpa. Convert units as the field needs.',NULL),
 ('notice period','["notice period","how soon can you join","joining time"]','text',NULL,'always',0,'profile','Set during init from work_facts.notice_period_days, as "<n> days".',NULL),
 ('total experience','["total experience","years of experience","overall experience"]','number',NULL,'always',0,'profile','Years. Set during init from work_facts.total_experience_years.',NULL);

-- Seeds: starter target companies (careers URLs are filled and verified by the agent in Discover).
INSERT OR IGNORE INTO companies(name, name_key, priority) VALUES
 ('Esri','esri',2), ('Hexagon','hexagon',2), ('Trimble','trimble',2), ('Bentley Systems','bentley systems',2),
 ('Autodesk','autodesk',3), ('HERE Technologies','here technologies',2), ('TomTom','tomtom',2),
 ('Mapbox','mapbox',2), ('CARTO','carto',2), ('MapmyIndia','mapmyindia',2), ('Ola Maps','ola maps',2),
 ('Genesys International','genesys international',2), ('RMSI','rmsi',2), ('SatSure','satsure',2), ('Pixxel','pixxel',2),
 ('WSP','wsp',3), ('AECOM','aecom',3), ('Arcadis','arcadis',3), ('Stantec','stantec',3), ('Jacobs','jacobs',3),
 ('Mott MacDonald','mott macdonald',3), ('Google','google',3), ('Microsoft','microsoft',3), ('Amazon','amazon',3), ('Uber','uber',3);

-- Seeds: execution state tasks
INSERT OR IGNORE INTO execution_state (task_name, is_running, last_status, checkpoint_data) VALUES
 ('vacancy_discovery', 0, 'success', '{"last_query_index": 0, "queries_total": 9}'),
 ('application_pipeline', 0, 'success', '{"pending_queue_count": 0}'),
 ('inbox_monitor', 0, 'success', '{"last_sweep_at": null}'),
 ('source_evaluator', 0, 'success', '{"sources_evaluated": 0}');

-- Seeds: dynamic sources catalog
INSERT OR IGNORE INTO sources (name, domain, careers_url, source_type, relevance_score, freshness_score, accessibility_score, uniqueness_score, listing_quality_score, composite_score, yield_status, notes) VALUES
 ('Naukri', 'naukri.com', 'https://www.naukri.com', 'job_board', 92, 90, 95, 85, 88, 90, 'promoted', 'Primary high-volume Indian tech portal. Exceptional for Data Engineer and Python roles.'),
 ('LinkedIn', 'linkedin.com', 'https://www.linkedin.com/jobs', 'job_board', 95, 95, 70, 90, 90, 88, 'active', 'High signal senior listings; strict rate limits and auth boundaries require manual queue execution.'),
 ('Instahyre', 'instahyre.com', 'https://www.instahyre.com', 'job_board', 88, 82, 85, 75, 85, 83, 'active', 'Curated mid-to-senior tech opportunities with direct recruiter outreach.'),
 ('Google Jobs', 'google.com/jobs', 'https://www.google.com/search?ibp=htl;jobs', 'aggregator', 80, 85, 80, 90, 75, 82, 'active', 'Aggregator targeting direct employer portal links. Requires filtering out aggregator intermediaries.'),
 ('Cutshort', 'cutshort.io', 'https://cutshort.io', 'job_board', 86, 84, 88, 80, 86, 85, 'active', 'AI-driven tech recruitment platform popular with Indian product companies and funded startups.'),
 ('Wellfound', 'wellfound.com', 'https://wellfound.com/jobs', 'specialized', 82, 80, 80, 85, 84, 82, 'active', 'Specialized for tech startups, high-growth engineering teams, and remote Python/ETL roles.'),
 ('Hirist', 'hirist.tech', 'https://www.hirist.tech', 'job_board', 85, 80, 82, 78, 82, 81, 'active', 'Dedicated tech portal for analytics, database, and backend software engineering across India.'),
 ('GetMeReferred', 'getmereferred.com', 'https://getmereferred.com', 'referral_portal', 65, 60, 65, 50, 45, 57, 'deprioritized', 'Aggregator with frequent outdated listings and inflated senior requirements. Evaluated and deprioritized.');

-- Seeds: source evaluations history
INSERT OR IGNORE INTO source_evaluations (id, source_id, relevance_score, freshness_score, accessibility_score, uniqueness_score, listing_quality_score, composite_score, yield_decision, findings) VALUES
 (1, 1, 92, 90, 95, 85, 88, 90, 'promote', 'Consistently yields fresh, accessible listings for Python and Data Engineering in India with verified recruiter contacts.'),
 (2, 2, 95, 95, 70, 90, 90, 88, 'maintain', 'High quality listings, but account security limits require manual queue workflow for connections and applications.'),
 (3, 8, 65, 60, 65, 50, 45, 57, 'deprioritize', 'Audit of Tekion listing 310 confirmed aggregator re-posts with mismatched senior experience brackets (5-8 yrs) and missing direct ATS links.');

-- Seeds: initial blocklist
INSERT OR IGNORE INTO blocklist (kind, value_key, reason) VALUES
 ('company', 'skylarkdrones', 'CAPTCHA on Keka portal, cannot automate');
