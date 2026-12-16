# NYC Yellow Taxi Trip Analysis

## Goal
Analyze NYC yellow taxi trip records (NYC TLC monthly Parquet files) with Python
and DuckDB. Everything must be free and run locally on a laptop: no cloud
services, paid tools, or API keys.

The owner is learning data analysis. Explain each step and the reasoning behind
it, not just the result.

## Folder structure
```
taxi-analysis/
├── data/raw/        Original downloads (TLC Parquet files). READ-ONLY.
├── data/clean/      Cleaned/derived data produced by our code
├── scripts/         Python scripts (download_and_load.py; charts/ = chart scripts)
├── sql/             Saved .sql queries, one per reported result
├── notebooks/       Jupyter notebooks for exploration
├── reports/         Reports (.md); data/ = result CSVs, charts/ = PNGs
├── docs/            Notes, TLC data dictionary PDF, decisions.md, data_profile.md
├── .claude/         agents/ = subagents; agent-memory/ = their project memory
├── .venv/           Python 3.10 virtual environment (not in git)
└── requirements.txt Pinned package versions
```
`data/` contents, `*.parquet`, `*.csv` and `*.duckdb` files are git-ignored, except the
small result CSVs in `reports/data/`. Never commit data.

## Analysis workflow: data-analyst -> chart-maker -> report-writer
Use the project subagents in `.claude/agents/`, in this order:
1. **data-analyst**: queries the clean tables, saves `sql/NN_name.sql` + `reports/data/NN_name.csv`,
   checks row counts and totals.
2. **chart-maker**: charts only from `reports/data/*.csv` → `reports/charts/*.png`.
3. **report-writer**: writes `reports/*.md` only from those CSVs and charts, checking every number.
Each agent reads its memory in `.claude/agent-memory/<agent>/` before starting and updates it after.
Don't skip steps: a chart or report number with no CSV behind it is not allowed.

## How to run things
```bash
source .venv/bin/activate                 # always use the project venv
pip install -r requirements.txt           # rebuild env if needed
python scripts/download_and_load.py       # download newest 3 months + build data/taxi.duckdb
python scripts/build_clean.py             # build clean tables (sql/20) + export data/clean/
python -m pytest tests/ -v                # test the clean tables
jupyter lab                               # notebooks
python -c "import duckdb; print(duckdb.sql(open('sql/q.sql').read()).df())"  # run a saved query
```
- Use `.venv/bin/python` explicitly in scripts and commands if the venv may not be active.
- DuckDB reads Parquet directly: `SELECT * FROM 'data/raw/yellow_tripdata_2024-01.parquet'`.
  Prefer querying files in place over loading everything into pandas.
- If a new package is needed: `pip install <pkg>` then `pip freeze > requirements.txt`.

## Rules

### 1. Never modify files in data/raw
- Files in `data/raw/` are the source of truth. Never edit, overwrite, rename or delete them.
- All cleaning writes new files to `data/clean/` (e.g. via `COPY ... TO 'data/clean/x.parquet'`).
- Raw data should only be added by downloading new original files.

### 2. Save every query behind a reported number in sql/
- Any number that appears in a report, notebook conclusion or answer must come from a
  query saved in `sql/`.
- Name files descriptively with a numeric prefix: `sql/03_avg_fare_by_hour.sql`.
- Start each file with a comment: what it answers, input files, and date written.
- When reporting a number, cite the file that produced it.

### 3. State row counts before and after every filter
- Before and after each filter or cleaning step, report the row count and how many rows were
  removed, for example: `rows: 2,964,624 → 2,891,003 (−73,621, −2.5%) after dropping fare_amount <= 0`.
- Applies to notebooks, scripts and answers alike. Never filter silently.

### 4. Say when you are unsure; never invent a number
- Every number must come from running a query on the data. Never estimate, recall or
  guess figures and present them as results.
- If something has not been computed yet, say so and offer to compute it.
- Flag uncertainty explicitly, such as unclear column meanings, suspicious values or
  assumptions about TLC definitions. Check `docs/` or the TLC data dictionary first.

### 5. Log key findings and decisions in docs/decisions.md
- Record each cleaning choice (e.g. "dropped trips with distance > 100 miles"), its reason,
  rows affected, and the date.
- Record key findings with the `sql/` file that supports them.
- Append new entries; don't rewrite history. If a decision changes, add a new entry saying so.

### 6. Demand and trip counts include fact_trips AND fact_trips_flex
- Any demand or trip-count answer must cover both fact tables. Use the view `v_trips_demand`,
  which is `fact_trips` + `fact_trips_flex` minus Flex rows with `has_regular_twin = true`
  (about 328k probable duplicates of regular trips).
- Every answer states which table(s) or view it used, e.g. "Source: v_trips_demand (both tables)".
- Analyses of fields missing on Flex Fare rows (passenger_count, RatecodeID, congestion_surcharge,
  airport_fee, store_and_fwd_flag) may use `fact_trips` alone. Say so in the answer.
