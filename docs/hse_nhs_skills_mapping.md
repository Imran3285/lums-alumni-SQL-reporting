# From alumni data requests to HSE / NHS data analyst work

This page links my everyday work in the LUMS Office of Advancement to what
Irish (HSE) and UK (NHS) data analyst roles ask for. Every example is a real
request I answered between July and November 2026, and each one points to
the SQL file in this repository that does the same job on the practice
database. There are no personal details in this repository. The service
tables use made-up data.

## What the roles ask for

I read recent HSE and NHS adverts and job specifications (Grade VI/VII Data
Analyst, Regional Data, Analytics & AI Analyst, Data and Insights Engineer,
NHS Band 5/6 analysts). They ask for the same things again and again:

| Requirement | How often | Where I can show it |
|---|---|---|
| Writing SQL / T-SQL queries on relational databases | In almost every advert | All of `05_work_requests/`, `07_service_operations/` |
| Power BI reports and dashboards (DAX, data models) | Almost every advert | Power BI alumni dashboard (Jul 2026); `vw_alumni_reporting` feeds it |
| Data quality, validation, cleansing | Most | `03_data_validation/`, requests 11 and 12, import preview in `07/04` |
| Data pipelines: loading files, ETL, staging | Most | `07_service_operations/04_excel_import_merge.sql` |
| GDPR / data protection, governance | All HSE adverts | Masked view, "never export CNIC", consent-aware lists, RS section 5.8 |
| Performance / KPI reporting, waiting times, targets | Most health roles | `07_service_operations/03_service_kpis.sql` |
| Working with stakeholders, turning requests into outputs | All | 590 emails sent over 88 working days, below |
| Writing requirements and documentation | Many | LUMS Connect Requirements Specification for IST |
| Python / R for analysis | Many (desirable) | MSc Data Science for Business; Python and ML background |

## My requests, mapped to health-service work

| # | Real request (date) | What I did | Health-service equivalent | File |
|---|---|---|---|---|
| 08 | Alumni counts by school and country (12 Nov) | Two reconciled tables, a long tail folded into "Other (63)", total checked | Activity by hospital group / county, reconciled to a total | `05_work_requests/08_...sql` |
| 09 | Analytical study of US and Canada alumni (11–12 Nov) | One row per person, exclusions logged, country vs 5 metros, sector lookup | Catchment-population profile with a clear denominator | `09_...sql` |
| 10 | Direct-to-PhD pathway alumni for LUMS @ 40 (4 Nov) | Written definition, gap measured in years, excluded people kept with reasons | Pathway intervals (referral-to-treatment, readmission within 30 days) | `10_...sql` |
| 11 | NY Gala testimonials fact check (6 Nov) | 40 slides checked field by field: 10 need a fix, 10 need confirming, 20 verified | Audit of a submitted return against the source system | `11_...sql` |
| 12 | Canada WhatsApp group clean-up (6 Nov) | Phone numbers standardised, 3 sources compared, one action per person | Contact-data cleanse before SMS appointment reminders | `12_...sql` |
| 13 | Alumni linked to France for the Ambassador's visit (27 Oct) | 4 kinds of link tested, the evidence shown on every row | Patients linked to a service through several sources | `13_...sql` |
| 14 | Homecoming sponsorship priority list (Aug) | Points score (20–110) that anyone can check by hand | Risk stratification and prioritising a waiting list | `14_...sql` |
| 15 | ABF–LUMS session invitation list (Oct) | Top 3,000 Lahore alumni ranked by seniority, cut into 200 / 500 / 3,000 tiers | Inviting the highest-priority patients first when clinic slots are limited | `15_...sql` |
| 16 | NYC Gala guest validation (Nov) | Guests matched by email, then name + year, then unique name; ambiguous names flagged | Patient matching against the master patient index | `16_...sql` |
| 17 | Top alumni by discipline (19–21 Aug) | Ranked per major with one seniority rule; people without job data reported, not dropped | Ranking sites or clinicians within each specialty | `17_...sql` |
| 18 | MS programme placement (Aug) | Employer names cleaned; placement rate given on two denominators | Destination-on-discharge / workforce outcome reporting | `18_...sql` |
| 19 | Four-country outreach list (4 Aug) | Four location fields combined, strongest evidence kept, confidence label | Building a cohort when address data is incomplete | `19_...sql` |
| 20 | Database health check (30 Jul) | Completeness per field and per cohort; caveat on self-reported data | Data-quality assessment before a dataset is used | `20_...sql` |
| 21 | Missing job information extract (26 Oct) | Exact missing fields listed per person; overlaps checked | Data-quality feedback lists to source-system owners | `21_...sql` |
| 22 | High-value and mentor lists (30 Jul) | Career stage classified; broad pool narrowed with an agreed rule | Building a register, then shortlisting by criteria | `22_...sql` |
| 01–07 | Earlier requests (senior alumni per batch, cohort lists, record linkage, UK healthcare alumni, city visits, QS awards) | See README | Cohort extracts, record linkage, segmentation | `01–07` |
| S | Smart Card and car sticker service (daily) | Tables and KPIs: backlog, % within target, median and P90, reasons for holds, feedback | Waiting lists (NTPF), % within target, patient experience | `07_service_operations/` |

## HSE competencies with STAR examples

HSE Grade VI and VII job specifications score applicants on the same six
competencies. Each one has an example below.

**Professional knowledge and experience.** I work in T-SQL on Azure SQL
Database, with a 4-table model that has keys, views and a stored
procedure, and I report in Power BI. For the US study (Nov) I built one row
per person from 2,916 degree rows. I removed 3 exact duplicates, found
2,878 unique people and excluded 244 who live outside the US, leaving
2,634, and I showed each of these steps on the summary sheet.

**Planning and managing resources.** I often handled several data requests
on the same day, alongside a daily queue of service requests. On 24
September, for example, I delivered graduate-programme data, MS HMI
placement data, an assessment file and a stats sheet in a new format. I put
the urgent requests first, such as a card for an alumnus visiting the next
day.

**Managing and delivering results.** I wrote the LUMS Connect
Requirements Specification for IST (Oct 2026). It covers numbered Must and
Should requirements, KPIs, Excel upload rules and acceptance criteria. I
shared it for team review, updated it after the meeting and sent it to the
Head to pass on to IST.

**Evaluating information and judging situations.** For the PhD pathway list
I agreed a written definition of "direct entry" before choosing anyone. I
then excluded candidates whose LinkedIn dates disagreed with our records,
whose PhD was not finished, or who did a master's elsewhere in between. I
also flagged gender errors in the source data.

**Communications and interpersonal skills.** I explain the method in plain
words in the email: "Each metro is a subset of the USA", "The 'What to do'
column gives the exact step for each person". When a request is unclear I
confirm it first ("Is the data request the same as the attached? Kindly
confirm."). I also answer alumni service questions every day.

**Commitment to a quality service.** I never overwrite existing data when I
fill gaps. I exclude deceased alumni from outreach lists and never export
national ID numbers. I mark anything the database cannot confirm as
"confirm with alumnus" rather than "verified". When something goes wrong I
follow it up: a card that went missing at the gate was found and sent out
again the same day.

## How I deliver a data request

These are the habits I keep when I deliver a data request. I can explain
them in an interview.

1. **Confirm the question** before I build anything, and agree the
   definition (for example "direct entry", "in the US" or "senior").
2. **Use one source of truth**: the master alumni sheet, matched on the roll
   number.
3. **Reconcile.** Totals must add up, and every exclusion is counted and
   explained.
4. **Label confidence.** Each record is marked verified, needs confirming or
   needs a correction, and I list what the database cannot confirm.
5. **Explain the result briefly in plain words.** The email gives what is
   attached, what each tab means and which rule was used.
6. **Get it verified before it goes up.** A colleague checks the output
   before it is sent on to senior management.
7. **Protect personal data.** I share the smallest extract that does the
   job, mask what isn't needed and keep national IDs out of outputs.

## Gaps to close for Irish health roles

- **Health data standards:** HIPE (hospital inpatient data), NTPF waiting
  list definitions, ICD-10-AM and ACHI coding, and the HSE Performance
  Profile and KPI metadata.
- **Power BI depth:** DAX measures, star schemas, row-level security, and
  publishing to the Power BI Service.
- **Pipelines:** SSIS or Azure Data Factory, and scheduled refresh.
- **Governance:** Ireland's Data Protection Act 2018 and GDPR, the Health
  Information Bill, and data-sharing agreements.
- **Portfolio:** The Irish hospital waiting list project in my GitHub uses
  the same KPI patterns as `07_service_operations/03_service_kpis.sql`.
  Presenting the two together shows the same skill on health data.
