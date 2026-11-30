# LUMS Alumni Analytics – SQL Project

An end-to-end data analyst project on the LUMS alumni database: from combining and
cleaning raw files, through designing and loading a relational database on
**Azure SQL Database**, to validating the data and answering real business requests
with **T-SQL**.

## What I do

As Associate, Alumni Relations at the LUMS Office of Advancement, I handle the team's data work. In this role I:

- **Take data requests from departments across LUMS.** These come from Alumni Relations and
  Development, the Vice Chancellor's Office, the planning office (QS Rankings submissions),
  the academic schools, Communications and IST. Typical requests are event and reunion lists,
  delegation briefings, sponsorship targets, award and ranking data, and checking facts
  before something is printed.
- **Write SQL queries (T-SQL on Azure SQL Database)** against the alumni database (44,000+
  records) to answer each question. Before anything is delivered I check that totals
  reconcile, explain every exclusion and flag records I am not sure of.
- **Answer the business question, not just send a list.** Each answer comes with a short
  summary in plain words, my definitions and the limits of the data.
- **Present findings to senior management**, including the Head of Alumni Relations, the
  Director of Advancement and the Vice Chancellor's Office. Examples: country analytics for
  the US and Canada, summary figures for an ambassador's visit to the VC, Homecoming sponsor
  targets and an alumni portal requirements document for IST. See
  [how I present findings](docs/presenting_to_management.md).

Between July and November 2026 I sent about **590 work emails in 88 working days** and handled
**100+ data requests**. Most emails answered data requests or alumni service questions. This repository shows that work as
SQL on a practice set of **22,794 records**.

## Work experience highlights

| Area | What I delivered |
|---|---|
| **Data management** | Own the alumni master behind a community of 44,000+ alumni (22,795 records in the working extract, 18,934 with LinkedIn). Matched external lists to the master by roll number, then name and year, with every match tier and doubt recorded for the requester. |
| **Analytics** | Country and city studies (USA, Canada, UK, tri-state), sector and seniority rollups, a database health check (87.7 % profile completeness; 1,680 records missing 3+ key fields flagged for enrichment). |
| **Reporting** | Analytics workbooks with summary, breakdown and reconciliation tabs; verification sheets with status and action columns; profile packs in Word for VC delegations. |
| **Segmentation & targeting** | High-value list (3,620 senior alumni), mentor pool (10,310), sponsorship prospects split by company, priority scoring on a 361-row tracker. |
| **Data quality** | Missing-data extracts (2,686 missing industry, 2,519 missing company, 759 missing title) so the team could fix the gaps at source. |
| **Requirements & systems** | Wrote the LUMS Connect alumni portal Requirements Specification v2.1 for IST (data upload, profiles, services, reporting). |
| **Stakeholders** | VC Office, Development, Planning (QS Rankings), Communications, IST, academic schools; findings presented to the Head of Alumni Relations and the Director of Advancement. |

I also reviewed my own Excel, CSV and Word deliverables and wrote a delivery standard
(README tab, fixed column order, E.164 phones, one program code list, QA before send,
no national IDs in email). See [data deliverables review](docs/data_deliverables_review.md)
and the SQL in [`08_data_standards/`](08_data_standards/).

## Request-to-answer workflow

```mermaid
flowchart LR
    R["Request from a<br/>department"] --> Q["Clarify the question<br/>and agree definitions"]
    Q --> S["Write SQL<br/>(Azure SQL, T-SQL)"]
    S --> V["Validate<br/>reconcile totals,<br/>log exclusions"]
    V --> P["Present<br/>summary + file to<br/>senior management"]
    P --> F["Follow-up questions<br/>and updates"]
```

## Data confidentiality

The alumni database holds personal data, so this repository is built to share **code and
method only**:

- **No personal data is stored here**: no names, emails, phone numbers, national ID (CNIC)
  numbers, addresses or real roll numbers. Example values are clearly fake placeholders.
- Data files (`.xlsx`, `.csv`, backups) are blocked by [`.gitignore`](.gitignore).
- The results in this README are **totals only**, never details about a single person.
- The service-request tables in `07_service_operations/` are filled with **synthetic** data.
- In daily work I share the minimum data needed and use a masked reporting view
  (`vw_alumni_reporting`). Outreach lists exclude deceased alumni, national ID numbers are
  never exported, and the alumni portal requirements I wrote restrict access to sensitive
  fields by role and keep an audit log.

## Project structure

```mermaid
flowchart LR
    A["1. Prepare data<br/>merge 4 sources, clean,<br/>standardise, fill gaps"] --> B["2. Build database<br/>4 tables, keys,<br/>views, procedure"]
    B --> C["3. Validate<br/>row counts, links,<br/>quality checks"]
    C --> D["4. Analyse<br/>KPIs, trends,<br/>segmentation"]
    D --> E["5. Answer requests<br/>lists and reports<br/>for colleagues"]
```

| Step | Folder | What's inside |
|---|---|---|
| 1. Prepare data | [`01_data_preparation/`](01_data_preparation/) | How 4 sources were merged on Campus ID, cleaned and standardised, and how gaps were filled from LinkedIn without overwriting data |
| 2. Build database | [`02_database_setup/`](02_database_setup/) | `CREATE TABLE` with primary/foreign keys, a Python generator that turns the master file into Azure SQL `INSERT` batches, reporting views, a parameterised stored procedure, lookup tables (industry → sector, calendar with working days) |
| 3. Validate | [`03_data_validation/`](03_data_validation/) | Schema check, row counts and referential checks, completeness, duplicates, source conflicts |
| 4. Analyse | [`04_analysis/`](04_analysis/) | KPI summary, year-on-year trends, running totals, age bands, top employers per school, healthcare alumni |
| 5. Answer requests | [`05_work_requests/`](05_work_requests/) | 22 featured queries from 100+ requests ([catalogue](docs/request_catalogue.md)) – each file states the business question, approach, validation, output and the matching health-service task |
| 6. Run a service | [`07_service_operations/`](07_service_operations/) | Smart Card / car sticker request tables, working-day turnaround, backlog, % within target, median/P90, feedback, and a preview-confirm-log Excel import (`MERGE`) |
| 7. Standardise & QA deliverables | [`08_data_standards/`](08_data_standards/) | Placeholder-to-NULL, E.164 phones, program code map, dual-degree split, pre-send QA scorecard, delivery log, README-tab text, ID-free print queue |
| Continuous learning | [`06_learning_log/`](06_learning_log/) | Deliberate T-SQL practice alongside daily work, with the lesson from each session recorded |
| Reference | [`docs/`](docs/) | [Data model](docs/data_model.md), [data dictionary](docs/data_dictionary.md), [presenting to management](docs/presenting_to_management.md), [data deliverables review](docs/data_deliverables_review.md), [HSE / NHS skills mapping](docs/hse_nhs_skills_mapping.md) and the diagram code |

## Data model

Four tables linked by `roll_number`:

![Data model](docs/data_model.png)

| Table | Rows | Relationship to `alumni` |
|---|---|---|
| `alumni` | 22,794 | – |
| `education` | 22,794 | exactly one per person |
| `contact` | 22,794 | exactly one per person |
| `employment` | 20,196 | zero or one per person → use `LEFT JOIN` for all alumni |

## Data requests: 100+ handled, 22 featured

Between July and November 2026 I handled **100+ data requests** (about 195 emails with a
data file attached) for 10+ departments. The full list, grouped by type, is in the
[request catalogue](docs/request_catalogue.md). The 22 queries below are the ones that best
show the range: segmentation, record linkage, analytics, verification and scoring. Every output is
validated before delivery: duplicates removed, deceased alumni excluded, totals reconciled and
low-confidence matches flagged for review. Queries 05–07 were delivered on a single, ordinary day.

| # | Business question | Approach | Output |
|---|---|---|---|
| [01](05_work_requests/01_top3_senior_alumni_per_batch.sql) | Rank the 3 most senior alumni in each graduating cohort, for an alumni event | Rule-based seniority scoring (`CASE`) and window ranking (`ROW_NUMBER` per cohort) | 63 alumni across 21 cohorts |
| [02](05_work_requests/02_alumni_list_1995_2006.sql) | Extract the 1995–2006 cohorts for an admissions email campaign | Cohort filter with de-duplication of dual-degree records | 2,221 records; 39 dual-degree duplicates flagged |
| [03](05_work_requests/03_match_contact_list_to_alumni.sql) | Match an external contact list to the alumni database | Record linkage on email and phone, with name as a flagged fallback | 7 of 12 matched (6 exact, 1 by name) |
| [04](05_work_requests/04_uk_healthcare_alumni.sql) | Identify alumni working in UK healthcare, including the NHS | Segmentation by industry and employer, with a geographic filter | 31 alumni (19 healthcare, 12 pharma and life sciences) |
| [05](05_work_requests/05_city_visit_alumni_list.sql) | Geo-segment alumni in Sialkot and Faisalabad for a team visit | Location matching across four fields, with a confidence label per record | 567 alumni; 221 with a high-confidence current location |
| [06](05_work_requests/06_match_external_list_roll_or_name.sql) | Enrich 163 scholarship recipients with employment and higher-education data | Record linkage: ID first, then a unique-name fallback (`OUTER APPLY`) | 148 of 163 matched (140 by ID, 8 by name, flagged) |
| [07](05_work_requests/07_award_winners_for_qs_rankings.sql) | Compile Alumni Achievement Award winners for the QS Rankings submission | External list matched on name and cohort year, returned in the requester's schema | 64 of 66 winners matched |
| [08](05_work_requests/08_alumni_counts_school_country.sql) | Alumni counts by school and current country for the Head of Alumni Relations | Standardised country text, top 10 + "Other (n)" fold, reconciled total | 22,794 alumni; 11,065 in Pakistan, 2,612 in the US |
| [09](05_work_requests/09_country_analytics_study.sql) | Analytical study of alumni in the US (and Canada) – country vs top 5 metros | One row per person, logged exclusions, sector lookup, `CROSS APPLY` pivot | 2,916 rows → 2,878 people → 244 excluded → 2,634 counted |
| [10](05_work_requests/10_direct_phd_pathway.sql) | LUMS @ 40: alumni who went straight from a LUMS bachelor's to a PhD | Written definition, year parsing from text, exclusion reasons, `ROW_NUMBER` per cohort and gender | 8 selected, 8 reserves, 3 excluded with reasons |
| [11](05_work_requests/11_testimonial_fact_verification.sql) | Fact-check 40 gala testimonial slides against the database | Field-by-field comparison, one status per slide, `CONCAT_WS` action message | 10 correction needed, 10 confirm, 20 verified |
| [12](05_work_requests/12_whatsapp_number_cleanup.sql) | Clean up a country WhatsApp group: who to add, ask or remove | Phone normalisation, 3-source comparison, decision table | 95 responses → 5 actions + no action; nobody removed unconfirmed |
| [13](05_work_requests/13_delegation_country_links.sql) | Alumni linked to France for an ambassador's visit | 4 link types tested with `EXISTS`, evidence column | 49 living in France, 6 studying or interning |
| [14](05_work_requests/14_sponsorship_priority_scoring.sql) | Homecoming sponsorship: who to contact first and how | Transparent points score (20–110), contact method by priority, `NTILE` call lists | Score rule reproduces all 361 tracker rows |
| [15](05_work_requests/15_abf_event_guest_list.sql) | ABF–LUMS Thought Leadership Session: alumni invitation list | Seniority levels from job titles, ranking by level and sector, tiers by rank | Top 3,000 Lahore alumni, top-500 and top-200 lists |
| [16](05_work_requests/16_gala_guest_alumni_validation.sql) | LUMS at 40 Gala, New York: which guests are alumni? | Tiered record linkage (email → name + year → unique name), ambiguity flagged | Several rounds for a 500+ guest event; 3 not found flagged |
| [17](05_work_requests/17_top_alumni_by_major.sql) | Top alumni by discipline (Computer Science, Biology, Electrical Engineering) for a school | Majors as a parameter table, 5-level seniority rule, `ROW_NUMBER` per major, gaps reported | Ranked lists for 3 disciplines in 3 days |
| [18](05_work_requests/18_programme_placement_report.sql) | Which organisations employ our MS graduates? (MS SCRM, MS HMI and others) | Employer-name cleaning, `STRING_AGG` of cohorts, placement rate on two denominators, `GROUPING SETS` | Organisation lists for 3 programme requests |
| [19](05_work_requests/19_multi_country_outreach.sql) | Alumni in Kenya, Bangladesh, Sri Lanka and Azerbaijan for international outreach | Country aliases and city names, 4-field evidence via `CROSS APPLY (VALUES …)`, strongest evidence wins | One file, confidence label per person |
| [20](05_work_requests/20_database_health_check.sql) | How healthy is the alumni database? | Completeness score over 5 key fields, fill rate per field, enrichment target by decade (`ROLLUP`) | 87.7 % average completeness; 1,680 records missing 3+ key fields |
| [21](05_work_requests/21_missing_job_info_extract.sql) | Alumni with LinkedIn but no job details, for an update drive | `CONCAT_WS` "Missing Fields" column, overlap check with `EXCEPT`, three sheets | 2,686 / 759 / 2,519 missing industry / title / company, out of 18,934 |
| [22](05_work_requests/22_high_value_and_mentor_pools.sql) | High-value alumni and a mentor pool for engagement planning | Career-stage classification, tenure filter, funnel to a workable shortlist | 3,620 high-value; 10,310 mentor pool with a Manager+ narrowing |

## Selected findings
- **Job data completeness** varies by program: only 3.5% of MBA alumni have no job record, versus about 25% of MSc and PhD alumni – a clear target for the next data-update campaign.
- **SBASSE sends the highest share of alumni abroad (42%)**, while MGSHSS has the most alumni abroad in absolute numbers (2,779).
- Graduating classes dipped in 2020 (−73) and jumped in 2021 (+258), consistent with delayed graduations.

## Quality practices
- Test filters against real values before trusting them – e.g. `LIKE '%Wales%'` also matched *New South Wales*, and the industry value is `Medical Device` (singular).
- Reconcile totals and state exclusions (e.g. *"excludes 5 undeclared programs and 1,323 records with no gender"*).
- Never overwrite existing data when filling gaps; keep a change log.
- Exclude deceased alumni from all outreach lists; never export national ID numbers.
- Run the same pre-send QA on every list: duplicates, deceased, phone/email validity, fill rate, counts that match the email.

## Skills
`JOIN` (INNER / LEFT / FULL / anti-join) · `GROUP BY` / `HAVING` · `CASE` · `COALESCE` / `NULLIF` · `LIKE` patterns ·
CTEs · window functions (`ROW_NUMBER`, `DENSE_RANK`, `NTILE`, `LAG`, `LEAD`, `PERCENTILE_CONT`, running totals) ·
`CROSS APPLY` / `OUTER APPLY` · `MERGE` with `OUTPUT` · transactions with `TRY...CATCH` · calendar table and working days ·
constraints and computed columns · views · stored procedures · temp tables · text parsing (`PATINDEX`, `TRANSLATE`, `PARSENAME`) ·
data validation · data cleaning · GDPR-conscious reporting

**Tools:** Azure SQL Database (T-SQL) · Excel · CRM · Power BI · Python · Git / GitHub

## Continuous learning
I started learning SQL in June 2026 and keep building on it alongside the day-to-day requests above. Each practice file below revisits one stage on this database (written in November 2026) and records what it taught me.

| Learned | Session | Topics |
|---|---|---|
| Jun–Jul 2026 | [Session 1 – basics](06_learning_log/session1_basics.sql) | COUNT, WHERE, BETWEEN, HAVING, first JOIN |
| Aug–Sep 2026 | [Session 2 – GROUP BY](06_learning_log/session2_group_by.sql) | GROUP BY, HAVING, TOP vs LIMIT |
| Sep–Oct 2026 | [Session 3 – JOINs](06_learning_log/session3_joins.sql) | INNER vs LEFT JOIN, anti-join, NOT EXISTS, 3-table joins |
| Oct–Nov 2026 | [Session 4 – JOIN + CASE](06_learning_log/session4_joins_and_case.sql) | CASE labels, CTEs, SUM(CASE) pivots |
| Nov 2026 | [Session 5 – interview drill](06_learning_log/session5_interview_practice.sql) | 12 of my requests retold as HSE/NHS questions: anti-join, LAG, calendar table, % within target, percentiles, GDPR-safe view |

## Why this maps to health-service analytics
Each request file ends with a **HEALTH** note naming the equivalent HSE / NHS task
(waiting lists, % within target, record linkage, audit of a return, contact-data
cleanse, risk stratification). The full mapping to job requirements and the six
HSE competencies is in [docs/hse_nhs_skills_mapping.md](docs/hse_nhs_skills_mapping.md).
