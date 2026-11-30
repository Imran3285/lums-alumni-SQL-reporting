# Review of my data deliverables (Excel, CSV, Word)

I reviewed the Excel, CSV and Word files I sent and received in the Alumni Relations
mailbox (Jul–Nov 2026) to see what types of data I work with, how I format them, and
what I would standardise. **This page describes structure only.** No names, emails,
phone numbers, roll numbers or ID numbers are copied here.

## 1. What I deliver

| Type | Examples (file pattern) | Typical size | Who asked |
|---|---|---|---|
| **Targeted contact lists** | City visit lists (Karachi, Sialkot & Faisalabad), batch lists 1995–2006, Islamabad / UK / Tri-state lists | 60 – 600 rows, 13–15 columns | Development, VC Office, Alumni Chapters |
| **Segmented prospect lists** | Senior alumni at target companies (one tab per bank / auto company / platform), high-value alumni, mentor pool | 1 – 3,620 rows per file | Homecoming sponsorship, Development |
| **External-list matching** | Scholarship fund recipients → alumni master, award winners → master, gala guests → master | 76 – 163 rows | Planning Office (QS submission), Development |
| **Data-quality extracts** | Alumni with LinkedIn but missing job title / company / industry (3 tabs) | 759 – 2,686 rows per tab | Director, Alumni Relations |
| **Analytics workbooks** | USA country study (summary + industry + state tabs), database overview (completeness, gender, Pakistan vs abroad) | aggregates + reconciliation | VC Office, senior management |
| **Verification sheets** | Gala testimonial fact check, Direct-PhD shortlist (Selected / Verification / Alternates / Excluded) | 10 – 60 rows | Communications, VC Office |
| **Trackers** | Homecoming sponsorship tracker (priority, decision maker, potential, score, status) | 361 rows | Alumni team |
| **Word documents** | LUMS Connect portal Requirements Specification v2.1; alumni profile packs for visiting delegations | 10–40 pages | IST, VC Office |

Scale behind these files: an alumni master of **22,795 records** (18,934 with a LinkedIn
profile) inside a total alumni community of **44,000+**.

## 2. What already works well

- **Requester-first format.** When a department sends a template (OPE award format,
  Development's "Sheet 2 (New)"), I return it in their layout so it drops straight into
  their process.
- **Matching is transparent.** Every matched list carries a `matched_by` / `matched_on`
  column (Roll number → Name → Not found) and a free-text *Match Remarks* column that
  flags PROBABLE matches, name changes and grad-year conflicts for the requester to verify.
- **Reconciliation blocks.** Analytics workbooks end with a "Data base & reconciliation"
  section so totals can be traced back to the master.
- **Status + action columns.** Verification sheets say what to do next
  (`Status`, `Action required`), plus a short "How to read" legend.
- **Honest caveats in the email.** The database overview email states that career-stage
  and job data come from LinkedIn/self-report and should not be cited as official
  statistics without that caveat.
- **One tab per audience.** Sponsorship prospects are split by company so each
  relationship owner gets their own tab.

## 3. What I found and how I would improve it

| # | Finding (seen in real files) | Risk | Improvement | SQL in this repo |
|---|---|---|---|---|
| 1 | Blank values written as `0`, `.` or `-` in city, title and company columns | Fill-rate looks 100 % when it is not; filters miss rows | Store true NULLs; show blanks as empty cells | `08_data_standards/01_standardise_fields.sql` → `fn_clean_text` |
| 2 | Mobile numbers in three styles (`92300…`, `92 300…`, foreign numbers without `+`) | WhatsApp / SMS tools reject or mis-route | One format: E.164 (`+92300…`) | `fn_phone_e164` |
| 3 | Program codes vary (`BSc` / `BSC`, `BA-LLB` / `BA\LLB` / `BA-LLB (Hons)`) | Group-by splits one program into several rows | Map to one code list | `program_code_map` |
| 4 | Dual-degree alumni in one cell (`roll A / roll B`, `BSc / MBA`) | Can't join or count by degree | One row per degree, plus a person key | `vw_degree_long` |
| 5 | A "formatted roll no" column built from the grad year instead of the roll number, giving `-10-0285`-style values for unmatched rows | Wrong IDs passed back to the requester | Derive display format from the roll number itself; leave NULL when not found | `fn_roll_display` |
| 6 | Two location columns with overlapping meaning (`Location` vs `linkedinJobLocation`, `Current City` vs `City`) | Readers pick the wrong one | Keep `home_city/country` and `job_city/country`, named clearly | `vw_delivery_contact_list` |
| 7 | Award list and master values sit side by side, separated only by a blank column | Easy to submit the wrong block | Prefix columns `src_` / `master_` and colour the two blocks; note "delete before submission" in a README tab, not a header | `vw_external_match_review` |
| 8 | Profile pack (Word) and detail sheet (Excel) are linked only by "same order" | One re-sort breaks the link | Add a `profile_no` key to both files | `delivery_log` + key column |
| 9 | Columns that are almost always empty shipped anyway (official email 89 %, employment status 99 % blank) | Noise; looks unfinished | Drop columns under ~10 % fill unless requested | `02_deliverable_qa.sql` (fill-rate check) |
| 10 | File names like `alumni_details_final.xlsx`, `Requested File` | No date, version or owner | `YYYY-MM-DD_<requester>_<topic>_v01.xlsx` | `delivery_log.file_name` rule |
| 11 | National ID numbers sent in an email body for Smart Card printing | Personal data in plain text, forwarded and archived | Send a password-protected file or the request reference only; keep ID in the system | `vw_smartcard_print_queue` (no ID column) |
| 12 | Full personal emails and mobiles included where the request only needed names and roles (e.g. company prospect tabs) | More personal data shared than needed | Data minimisation: deliver contact fields only when outreach is the purpose | `@include_contact` flag |
| 13 | No README tab in most workbooks | Requester must ask what columns mean | First tab: purpose, source date, row count, filters, column notes, contact | `vw_deliverable_readme` |
| 14 | QA is manual | Duplicates and deceased alumni can slip into outreach lists | Run a fixed QA query before every send | `02_deliverable_qa.sql` |

## 4. The delivery standard I now follow

1. **README tab first** – purpose, requester, source extract date, filters, row count,
   column notes, "personal data – internal use only".
2. **Fixed column order** – ID · name · program · grad year · school · role · company ·
   sector · job location · home city/country · (contact fields only if needed) · match
   columns · notes.
3. **Formats** – ISO dates, E.164 phones, one program code list, true blanks, header row
   frozen, filters on, UTF-8 for CSV exports.
4. **QA before send** – no duplicates, no deceased in outreach lists, fill-rate per column,
   counts reconcile to the email body.
5. **Name and log it** – `YYYY-MM-DD_<requester>_<topic>_v01.xlsx`, one row in
   `delivery_log`.
6. **Protect it** – ID numbers never leave the system; contact lists go as protected
   files to named recipients.

These map directly to NHS/HSE data quality dimensions: completeness, validity,
consistency, uniqueness, timeliness and confidentiality.
