# Loading the data

The cleaned data (22,794 alumni) was converted into `INSERT` statements and loaded into
**Azure SQL Database** (free tier) through the Azure portal Query editor.

| Step | Script | Notes |
|---|---|---|
| 1 | `01_create_tables.sql` | Drops and recreates the 4 tables with primary and foreign keys |
| 2 | Insert batches made by `make_insert_batches.py` (the output is not in this repo – it contains personal data) | ~1.4 MB each, so each runs within the editor's 5-minute limit; parents (`alumni`) loaded before children so foreign keys are satisfied |
| 3 | `03_create_views.sql` | Reporting views – run each `CREATE VIEW` separately |
| 4 | `04_create_procedure.sql` | Parameterised report procedure |
| 5 | `../03_data_validation/` | Row counts, referential checks, data quality |

**Re-running a batch** gives a `PRIMARY KEY` violation ("duplicate key") – that is the
database protecting itself from loading the same person twice, not a data error.

## Re-creating the insert batches

```bash
python 02_database_setup/make_insert_batches.py path/to/master.xlsx --rows-per-file 4000
```

The script writes `data/load_batches/` (git-ignored) with one file per batch and a
`00_load_order.txt`. Each `INSERT` holds at most 1,000 rows (the T-SQL `VALUES` limit).
Placeholders such as `0`, `-` and `N/A` become `NULL`, and text is sent as `N'...'` so
names in any script survive. The script also prints any master column it did not load,
so nothing is dropped without notice.
