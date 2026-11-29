# How I present findings to senior management

Every data request ends with something a busy manager can read in two
minutes. That is a short email or one-page summary, with the detailed file
attached. The structure is always the same:

1. **The answer first.** The headline number or list, in one or two lines.
2. **Three to five key points.** What stands out, as plain sentences.
3. **What it means and a suggestion.** What I would do with the result.
4. **Method and limits.** Where the data came from, which rules I used,
   what was excluded, and what the data cannot tell us.
5. **Attachments, each explained in one line.** For example, the raw file
   and the summary workbook.

Below is a real example rewritten with **totals only**, without any
person's details. The figures come from the workbook I delivered, and the
wording follows the structure above. It is the analytical study of alumni in the United
States, prepared for the Head of Alumni Relations in November 2026. The SQL
is [`05_work_requests/09_country_analytics_study.sql`](../05_work_requests/09_country_analytics_study.sql).

---

### Example: LUMS alumni in the USA – key figures (Nov 2026)

**Answer.** We have **2,634 alumni living in the US**. Of these, 44%
(1,169) are in five metro areas: New York 354, SF Bay Area 303, Washington
DC 200, Seattle 197 and Chicago 115.

**Key points**
- **Mostly early-career undergraduates.** 83% hold a LUMS undergraduate
  degree, and 81% graduated after 2008, so most are early to mid-career.
- **Technology leads.** Technology & Telecom is the largest sector (30%),
  rising to 64% in the SF Bay Area and 69% in Seattle.
- **Each city has its own profile.** Washington DC is policy-led:
  Government, Non-profit & Public Sector is 30% of DC alumni. New York has
  the most finance alumni (20%).
- **Senior leaders are a small group.** About 4% (95) are founders or
  business owners, and 44 are CEOs. They are the obvious first contacts
  for mentoring and giving.
- **Many alumni are at universities.** Education & Research is the second
  largest sector (24%), which helps with academic partnerships and PhD
  outreach.

**What it means and my suggestion.** Hold chapter events in New York and
the Bay Area first, because they have the most alumni and the most senior
ones. For DC, use a policy-themed event. Start with the 95 founders and
44 CEOs for the next fundraising and mentoring drive.

**Method and limits**
- Source: the verified US list built from the alumni master sheet, with
  current location and job details from LinkedIn.
- Reconciliation: 2,916 degree rows → 3 exact duplicates removed → 2,878
  unique people (alumni with two LUMS degrees counted once) → 244 excluded
  because their current location is outside the US → 2,634 counted.
- Metro areas use the LinkedIn home location only. Each metro is part of
  the US total, so the five metro figures do not add up to the total.
- 7% of alumni have no industry listed. They are shown as "Not specified"
  and not guessed.

**Attachments**
1. Alumni in the US: the raw data file (restricted, contains contact
   details).
2. Alumni analytics: a summary workbook covering the whole country, the top
   five metros, states, industries and senior leaders.

---

## Other findings presented this way

| Audience | Request | What I presented |
|---|---|---|
| Vice Chancellor's Office | Ambassador's visit (France) | 49 alumni in France (6 studying or interning), plus alumni at French companies, for the VC's slides |
| Vice Chancellor's Office | Canada data | 1,310 verified alumni in Canada, plus a Canada and Toronto analytics workbook |
| Head of Alumni Relations | Alumni base | 22,794 alumni by school and by country, each table reconciled to the total |
| Head of Alumni Relations / Development | Homecoming sponsorship | A scored list of sponsor contacts with the contact method for each, plus slides for the sponsors' presentation |
| Head of Alumni Relations / IST | Alumni portal | Requirements Specification: numbered must/should requirements, KPIs, Excel upload rules and acceptance criteria |
| Communications / Gala team | LUMS at 40 Gala | Fact check of 40 testimonial slides: 10 need correcting, 10 need confirming, 20 verified |

## Interview summary

> "I take data requests from departments across LUMS, including the VC's
> Office, Development, the planning office and the schools. First I confirm
> the question and the definitions. Then I write the SQL against our alumni
> database, reconcile the totals and present the answer to senior
> management. That means a one-page summary with the key numbers, what they
> mean, a suggestion and the limits of the data, with the detailed file
> attached and shared only with the people who need it."
