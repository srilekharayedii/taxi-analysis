"""Download the latest NYC TLC yellow taxi data and load it into DuckDB.

What it does:
  1. Reads the official TLC trip record page and finds the 3 newest yellow taxi months.
  2. Downloads those Parquet files + the taxi zone lookup CSV into data/raw/,
     and the yellow taxi data dictionary PDF into docs/.
     Files that already exist are skipped, never overwritten (data/raw is read-only).
  3. Builds data/taxi.duckdb with two tables: yellow_trips and taxi_zones.
  4. Prints row counts and date ranges using the saved queries in sql/.

Run from the project root:
    .venv/bin/python scripts/download_and_load.py
"""

import re
import urllib.request
from pathlib import Path

import duckdb

PROJECT = Path(__file__).resolve().parent.parent
RAW = PROJECT / "data" / "raw"
DOCS = PROJECT / "docs"
DB_PATH = PROJECT / "data" / "taxi.duckdb"
SQL = PROJECT / "sql"

TLC_PAGE = "https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page"
ZONES_URL = "https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv"
DICT_URL = "https://www.nyc.gov/assets/tlc/downloads/pdf/data_dictionary_trip_records_yellow.pdf"
N_MONTHS = 3

# nyc.gov rejects requests without a browser-like User-Agent.
HEADERS = {"User-Agent": "Mozilla/5.0 (taxi-analysis learning project)"}


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def latest_yellow_urls(n: int) -> list[str]:
    """Scrape the TLC page for yellow taxi Parquet links and return the n newest."""
    html = fetch(TLC_PAGE).decode("utf-8", errors="replace")
    urls = set(re.findall(r'https://[^"\s]+/yellow_tripdata_\d{4}-\d{2}\.parquet', html))
    if len(urls) < n:
        raise RuntimeError(f"Expected at least {n} yellow taxi links on the TLC page, found {len(urls)}")
    # File names end in YYYY-MM, so sorting the URLs sorts by month.
    return sorted(urls)[-n:]


def download(url: str, dest_dir: Path) -> Path:
    """Download url into dest_dir. Skip if the file already exists (never overwrite)."""
    dest = dest_dir / url.rsplit("/", 1)[-1]
    if dest.exists():
        print(f"  skip (already have) {dest.relative_to(PROJECT)}")
        return dest
    print(f"  downloading {url} ...", flush=True)
    tmp = dest.with_name(dest.name + ".part")  # write to a temp name so a failed
    tmp.write_bytes(fetch(url))                 # download never looks like a real file
    tmp.rename(dest)
    print(f"  saved {dest.relative_to(PROJECT)} ({dest.stat().st_size / 1e6:.1f} MB)")
    return dest


def run_sql_file(con: duckdb.DuckDBPyConnection, name: str) -> None:
    print(f"\n=== {name} ===")
    print(con.sql((SQL / name).read_text()).df().to_string(index=False))


def main() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    DOCS.mkdir(parents=True, exist_ok=True)

    print("1. Finding the latest months on the TLC page")
    month_urls = latest_yellow_urls(N_MONTHS)
    for u in month_urls:
        print(f"  {u.rsplit('/', 1)[-1]}")

    print("\n2. Downloading")
    trip_files = [download(u, RAW) for u in month_urls]
    zones_file = download(ZONES_URL, RAW)
    download(DICT_URL, DOCS)

    print(f"\n3. Loading into {DB_PATH.relative_to(PROJECT)}")
    con = duckdb.connect(str(DB_PATH))
    file_list = ", ".join(f"'{p}'" for p in trip_files)
    # union_by_name: tolerate small schema differences between months.
    # source_month: which monthly file each row came from (useful for checks).
    con.sql(f"""
        CREATE OR REPLACE TABLE yellow_trips AS
        SELECT
            * EXCLUDE (filename),
            regexp_extract(filename, 'yellow_tripdata_(\\d{{4}}-\\d{{2}})', 1) AS source_month
        FROM read_parquet([{file_list}], union_by_name = true, filename = true)
    """)
    con.sql(f"CREATE OR REPLACE TABLE taxi_zones AS SELECT * FROM read_csv_auto('{zones_file}')")
    print("  tables: yellow_trips, taxi_zones")

    print("\n4. Results")
    run_sql_file(con, "01_row_counts.sql")
    run_sql_file(con, "02_pickup_date_ranges.sql")
    con.close()


if __name__ == "__main__":
    main()
