# Request catalogue – 100+ data requests, July–November 2026

The 22 queries in [`05_work_requests/`](../05_work_requests/) are a **selection**. Between
July and November 2026 I sent about 195 emails with a data file attached. After removing
duplicates, forwards and non-data items, that is **100+ distinct data requests** from
departments across LUMS. This page groups them by type. Names of alumni are not shown.

| Category | Typical requests (examples) | Requesters | Featured query |
|---|---|---|---|
| **Events & visits** | City-visit lists (Karachi, Sialkot & Faisalabad, Islamabad); reunion lists for New York, UK and San Francisco; ABF Thought Leadership invitations; university lunch profile packs; class-champion lists | Development, Alumni Relations, VC Office | [05](../05_work_requests/05_city_visit_alumni_list.sql), [15](../05_work_requests/15_abf_event_guest_list.sql), [01](../05_work_requests/01_top3_senior_alumni_per_batch.sql) |
| **Gala & LUMS at 40** | Guest-list validation for a 500+ guest New York gala (several rounds); testimonial fact-checks; Direct-PhD pathway stories | VC Office, Communications | [16](../05_work_requests/16_gala_guest_alumni_validation.sql), [11](../05_work_requests/11_testimonial_fact_verification.sql), [10](../05_work_requests/10_direct_phd_pathway.sql) |
| **International & delegations** | Alumni linked to France for an ambassador's visit; outreach lists for Kenya, Bangladesh, Sri Lanka and Azerbaijan; USA, Canada, UK and tri-state studies | VC Office, Alumni Relations | [19](../05_work_requests/19_multi_country_outreach.sql), [13](../05_work_requests/13_delegation_country_links.sql), [09](../05_work_requests/09_country_analytics_study.sql), [04](../05_work_requests/04_uk_healthcare_alumni.sql) |
| **Fundraising & sponsorship** | Homecoming target companies by sector; senior alumni at banks and auto companies; donors who gave in USD; sponsorship tracker scoring; high-value alumni list (3,620) | Development, Alumni Relations | [14](../05_work_requests/14_sponsorship_priority_scoring.sql), [22](../05_work_requests/22_high_value_and_mentor_pools.sql) |
| **Scholarship & donor reporting** | Employment and higher-education outcomes for scholarship-fund recipients (bank, cement, energy and FMCG funds); Tetra Pak beneficiaries | Development | [06](../05_work_requests/06_match_external_list_roll_or_name.sql) |
| **Rankings & awards** | QS Rankings nominations list; Vice Chancellor's Alumni Achievement Awards 2018–2025 in the planning office's format; 2025 nominees; nominee CV packs | Planning Office (QS), VC Office | [07](../05_work_requests/07_award_winners_for_qs_rankings.sql) |
| **Schools & programmes** | Top Computer Science, Electrical Engineering and Biology alumni; MS programme placement (organisations) for MS SCRM, MS HMI and others; School of Education alumni data; graduate-programme alumni | Academic schools, programme offices | [17](../05_work_requests/17_top_alumni_by_major.sql), [18](../05_work_requests/18_programme_placement_report.sql), [08](../05_work_requests/08_alumni_counts_school_country.sql) |
| **Communications** | Contact details for the alumni magazine; ALUMS Chat speaker details; reunion WhatsApp messages; WhatsApp group clean-up | Communications, Alumni Relations | [12](../05_work_requests/12_whatsapp_number_cleanup.sql) |
| **Data quality & strategy** | Database health check (87.7 % completeness; 1,680 records missing 3+ key fields); alumni with LinkedIn but missing job data (3 tabs); alumni council statistics; corporate-sector list; mentor pool (10,310) | Director, Alumni Relations; Alumni Council | [20](../05_work_requests/20_database_health_check.sql), [21](../05_work_requests/21_missing_job_info_extract.sql), [22](../05_work_requests/22_high_value_and_mentor_pools.sql) |
| **Campaign lists** | 1995–2006 cohorts for an admissions campaign; matching external contact lists to the database | Alumni Relations | [02](../05_work_requests/02_alumni_list_1995_2006.sql), [03](../05_work_requests/03_match_contact_list_to_alumni.sql) |
| **Services & systems** | Smart Card and car-sticker requests; LUMS Connect portal Requirements Specification for IST; CRM access | Alumni, IST | [`07_service_operations/`](../07_service_operations/) |

## Patterns across the 100+ requests
- **Three patterns repeat:** *filter and segment* (who is in city X, sector Y or seniority Z),
  *match an outside list to the master* (awards, guests, scholarships), and *summarise and
  reconcile* (counts by school, country and sector for senior management).
- **Turnaround:** routine lists often went out the same day (queries 05–07 were all delivered
  on one ordinary day). The larger studies, such as the USA analytics and the gala
  validation, ran over several rounds with the requester.
- **Re-use:** the featured queries are written as templates. Change the city, sector, year
  or list and the same validation steps run again.
