"""Build the clean tables from raw yellow_trips and export them to data/clean/.

Steps:
  1. Run sql/20_build_clean_tables.sql: builds fact_trips, fact_trips_flex, dim_zone,
     dim_date, the v_trips_demand view and cleaning_log inside data/taxi.duckdb.
  2. Print row counts before/after every cleaning rule (CLAUDE.md rule 3).
  3. Run sql/21_clean_reconciliation.sql: raw = clean + flex + removed.
  4. Export each table to data/clean/<table>.parquet.

Raw data (data/raw/ and the yellow_trips table) is only read, never changed.

Run from the project root (after scripts/download_and_load.py):
    .venv/bin/python scripts/build_clean.py
"""

from pathlib import Path

import duckdb

PROJECT = Path(__file__).resolve().parent.parent
DB_PATH = PROJECT / "data" / "taxi.duckdb"
CLEAN = PROJECT / "data" / "clean"
SQL = PROJECT / "sql"
EXPORT_TABLES = ["fact_trips", "fact_trips_flex", "dim_zone", "dim_date"]


def run_script(con: duckdb.DuckDBPyConnection, path: Path) -> None:
    """Run a .sql file statement by statement (split on ';')."""
    for stmt in path.read_text().split(";"):
        # skip chunks that are only comments/whitespace
        code = "\n".join(l for l in stmt.splitlines() if not l.strip().startswith("--")).strip()
        if code:
            con.execute(stmt)


def show(con: duckdb.DuckDBPyConnection, sql: str) -> None:
    print(con.sql(sql).df().to_string(index=False))


def main() -> None:
    con = duckdb.connect(str(DB_PATH))

    print("1. Building clean tables (sql/20_build_clean_tables.sql)")
    run_script(con, SQL / "20_build_clean_tables.sql")

    print("\n2. Row counts before/after each rule")
    show(con, """
        SELECT target_table, step, rule, rows_before, rows_after, rows_removed,
               round(100.0 * rows_removed / rows_before, 4) AS pct_removed
        FROM cleaning_log ORDER BY target_table, step
    """)

    print("\n3. Reconciliation (sql/21_clean_reconciliation.sql)")
    rec = con.sql((SQL / "21_clean_reconciliation.sql").read_text()).df()
    print(rec.T.to_string(header=False))
    if not bool(rec["reconciles"].iloc[0]):
        raise SystemExit("ERROR: raw rows != clean + flex + removed")

    print("\n4. Exporting to data/clean/")
    CLEAN.mkdir(parents=True, exist_ok=True)
    for t in EXPORT_TABLES:
        out = CLEAN / f"{t}.parquet"
        con.execute(f"COPY {t} TO '{out}' (FORMAT parquet)")
        n = con.sql(f"SELECT count(*) FROM '{out}'").fetchone()[0]
        print(f"  {out.relative_to(PROJECT)}: {n:,} rows ({out.stat().st_size / 1e6:.1f} MB)")

    con.close()
    print("\nDone.")


if __name__ == "__main__":
    main()
