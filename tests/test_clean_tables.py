"""Tests for the clean tables built by scripts/build_clean.py.

Run from the project root:
    .venv/bin/python -m pytest tests/ -v

Two kinds of tests:
  * Rule tests: properties that must ALWAYS hold (no Flex rows in fact_trips, every zone
    key exists in dim_zone, ...). These keep working when new months are downloaded.
  * Expected-count tests: pinned to the Aug-Oct 2026 build approved on 2026-12-16
    (numbers from sql/14 and sql/15). They will fail on purpose if the data or rules change:
    when that happens, check the new counts, then update EXPECTED and docs/decisions.md.
"""

from pathlib import Path

import duckdb
import pytest

PROJECT = Path(__file__).resolve().parent.parent
DB_PATH = PROJECT / "data" / "taxi.duckdb"

EXPECTED = {
    "raw_rows": 11_578_854,
    "fact_trips": 8_142_311,
    "fact_trips_flex": 3_436_031,
    "removed": 512,                 # 72 (R1) + 433 (R2) + 7 (R3)
    "dim_zone": 265,
    "dim_date": 92,                 # 2026-08-01 .. 2026-10-31
    "flex_regular_twins": 328_814,   # rule tightened 2026-12-16 (was 328,815)
    "v_trips_demand": 11_249_528,   # 8,142,311 + 3,436,031 - 328,814
}
EXPECTED_FLAGS = {  # (fact_trips, fact_trips_flex), from sql/15
    "is_negative_total": (45_508, 92),
    "is_zero_distance_with_fare": (107_809, 304_936),
    "is_duration_under_1min": (251_069, 5_530),
    "is_duration_over_24h": (88, 7),
    "is_dropoff_before_pickup": (2, 1),
    "is_fare_over_1000": (12, 0),
}
FACTS = ["fact_trips", "fact_trips_flex"]


@pytest.fixture(scope="module")
def con():
    if not DB_PATH.exists():
        pytest.fail("data/taxi.duckdb not found: run scripts/download_and_load.py and build_clean.py")
    c = duckdb.connect(str(DB_PATH), read_only=True)
    yield c
    c.close()


def one(con, sql):
    return con.sql(sql).fetchone()[0]


# ---------- Reconciliation ----------

def test_raw_equals_clean_plus_flex_plus_removed(con):
    raw = one(con, "SELECT count(*) FROM yellow_trips")
    main = one(con, "SELECT count(*) FROM fact_trips")
    flex = one(con, "SELECT count(*) FROM fact_trips_flex")
    removed = one(con, "SELECT sum(rows_removed) FROM cleaning_log")
    assert raw == main + flex + removed


def test_cleaning_log_chains(con):
    """Each step's rows_before equals the previous step's rows_after."""
    bad = one(con, """
        SELECT count(*) FROM (
            SELECT rows_before, lag(rows_after) OVER (PARTITION BY target_table ORDER BY step) AS prev
            FROM cleaning_log) WHERE rows_before IS DISTINCT FROM prev AND prev IS NOT NULL
    """)
    assert bad == 0


def test_removed_rows_independent_check(con):
    """Recount removed rows straight from raw, without using cleaning_log."""
    failing_filters = one(con, """
        SELECT count(*) FROM yellow_trips
        WHERE strftime(tpep_pickup_datetime, '%Y-%m') <> source_month OR trip_distance > 100
    """)
    passing = one(con, """
        SELECT count(*) FROM yellow_trips
        WHERE strftime(tpep_pickup_datetime, '%Y-%m') = source_month AND trip_distance <= 100
    """)
    passing_distinct = one(con, """
        SELECT count(*) FROM (SELECT DISTINCT * FROM yellow_trips
        WHERE strftime(tpep_pickup_datetime, '%Y-%m') = source_month AND trip_distance <= 100)
    """)
    removed = failing_filters + (passing - passing_distinct)
    assert removed == one(con, "SELECT sum(rows_removed) FROM cleaning_log")


# ---------- Rules applied ----------

def test_payment_type_split(con):
    assert one(con, "SELECT count(*) FROM fact_trips WHERE payment_type = 0") == 0
    assert one(con, "SELECT count(*) FROM fact_trips_flex WHERE payment_type <> 0") == 0


@pytest.mark.parametrize("table", FACTS)
def test_pickups_in_file_month(con, table):
    assert one(con, f"SELECT count(*) FROM {table} WHERE strftime(pickup_datetime, '%Y-%m') <> source_month") == 0


@pytest.mark.parametrize("table", FACTS)
def test_no_distance_over_100(con, table):
    assert one(con, f"SELECT count(*) FROM {table} WHERE trip_distance_mi > 100 OR trip_distance_mi IS NULL") == 0


@pytest.mark.parametrize("table", FACTS)
def test_no_exact_duplicates(con, table):
    total = one(con, f"SELECT count(*) FROM {table}")
    distinct = one(con, f"SELECT count(*) FROM (SELECT DISTINCT * EXCLUDE (trip_id) FROM {table})")
    assert total == distinct


def test_trip_id_unique_across_both_tables(con):
    total, distinct, nulls = con.sql("""
        SELECT count(*), count(DISTINCT trip_id), count(*) FILTER (trip_id IS NULL)
        FROM (SELECT trip_id FROM fact_trips UNION ALL SELECT trip_id FROM fact_trips_flex)
    """).fetchone()
    assert nulls == 0 and total == distinct


# ---------- Dimensions and keys ----------

@pytest.mark.parametrize("table", FACTS)
@pytest.mark.parametrize("col", ["pu_location_id", "do_location_id"])
def test_zone_keys_exist(con, table, col):
    assert one(con, f"SELECT count(*) FROM {table} t ANTI JOIN dim_zone z ON t.{col} = z.location_id") == 0


@pytest.mark.parametrize("table", FACTS)
def test_date_keys_exist(con, table):
    assert one(con, f"SELECT count(*) FROM {table} t ANTI JOIN dim_date d ON t.pickup_date = d.date_key") == 0


def test_dim_zone_unique(con):
    n, d = con.sql("SELECT count(*), count(DISTINCT location_id) FROM dim_zone").fetchone()
    assert n == d


def test_dim_date_continuous(con):
    n, d, span = con.sql("""
        SELECT count(*), count(DISTINCT date_key), date_diff('day', min(date_key), max(date_key)) + 1
        FROM dim_date
    """).fetchone()
    assert n == d == span  # unique and no gaps


def test_dim_date_weekend(con):
    assert one(con, "SELECT count(*) FROM dim_date WHERE is_weekend <> (day_name IN ('Saturday', 'Sunday'))") == 0


# ---------- Flex twins and demand view ----------

def test_demand_view_counts(con):
    main = one(con, "SELECT count(*) FROM fact_trips")
    flex_no_twin = one(con, "SELECT count(*) FROM fact_trips_flex WHERE NOT has_regular_twin")
    assert one(con, "SELECT count(*) FROM v_trips_demand") == main + flex_no_twin


def test_twins_really_match_a_regular_trip(con):
    """Every has_regular_twin row has a fact_trips row with the same trip key, distance and fare."""
    assert one(con, """
        SELECT count(*) FROM fact_trips_flex f
        WHERE f.has_regular_twin AND NOT EXISTS (
            SELECT 1 FROM fact_trips m
            WHERE (m.vendor_id, m.pickup_datetime, m.dropoff_datetime, m.pu_location_id, m.do_location_id)
                = (f.vendor_id, f.pickup_datetime, f.dropoff_datetime, f.pu_location_id, f.do_location_id)
              AND m.trip_distance_mi = f.trip_distance_mi AND m.fare_amount = f.fare_amount)
    """) == 0


def test_non_twins_have_no_exact_twin(con):
    """No Flex row with has_regular_twin = false matches a fact_trips row on key + distance + fare."""
    assert one(con, """
        SELECT count(*) FROM fact_trips_flex f
        WHERE NOT f.has_regular_twin AND EXISTS (
            SELECT 1 FROM fact_trips m
            WHERE (m.vendor_id, m.pickup_datetime, m.dropoff_datetime, m.pu_location_id, m.do_location_id,
                   m.trip_distance_mi, m.fare_amount)
                = (f.vendor_id, f.pickup_datetime, f.dropoff_datetime, f.pu_location_id, f.do_location_id,
                   f.trip_distance_mi, f.fare_amount))
    """) == 0


# ---------- Raw data untouched ----------

def test_raw_table_matches_raw_files(con):
    """yellow_trips still has exactly the rows in the data/raw Parquet files."""
    files = sorted((PROJECT / "data" / "raw").glob("yellow_tripdata_*.parquet"))
    file_list = ", ".join(f"'{p}'" for p in files)
    from_files = one(con, f"SELECT count(*) FROM read_parquet([{file_list}])")
    assert from_files == one(con, "SELECT count(*) FROM yellow_trips")


# ---------- Exports ----------

@pytest.mark.parametrize("table", ["fact_trips", "fact_trips_flex", "dim_zone", "dim_date"])
def test_parquet_export_matches_table(con, table):
    path = PROJECT / "data" / "clean" / f"{table}.parquet"
    assert path.exists()
    assert one(con, f"SELECT count(*) FROM '{path}'") == one(con, f"SELECT count(*) FROM {table}")


# ---------- Expected counts (pinned to the approved Aug-Oct 2026 build) ----------

def test_expected_counts(con):
    actual = {
        "raw_rows": one(con, "SELECT count(*) FROM yellow_trips"),
        "fact_trips": one(con, "SELECT count(*) FROM fact_trips"),
        "fact_trips_flex": one(con, "SELECT count(*) FROM fact_trips_flex"),
        "removed": one(con, "SELECT sum(rows_removed) FROM cleaning_log"),
        "dim_zone": one(con, "SELECT count(*) FROM dim_zone"),
        "dim_date": one(con, "SELECT count(*) FROM dim_date"),
        "flex_regular_twins": one(con, "SELECT count(*) FROM fact_trips_flex WHERE has_regular_twin"),
        "v_trips_demand": one(con, "SELECT count(*) FROM v_trips_demand"),
    }
    assert actual == EXPECTED


@pytest.mark.parametrize("flag", EXPECTED_FLAGS)
def test_expected_flag_counts(con, flag):
    main = one(con, f"SELECT count(*) FROM fact_trips WHERE {flag}")
    flex = one(con, f"SELECT count(*) FROM fact_trips_flex WHERE {flag}")
    assert (main, flex) == EXPECTED_FLAGS[flag]
