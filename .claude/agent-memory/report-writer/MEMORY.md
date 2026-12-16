# report-writer memory

## Report format and tone preferences
- User is learning data analysis: plain wording, briefly explain terms (e.g. trip-weighted, reversal rows, Flex Fare).
- "One-page" request = ~400-600 words + charts; use a compact table instead of long bullet lists.
- User wants the Method section to state explicitly which tables/view were used for trip counts and for fares.

## Lessons
- Rule 3 asks for "rows removed" per filter step, but a removed count not in a CSV must not be computed:
  show before/after counts only and list the deltas under Missing numbers (ask data-analyst to add them).
- Grep may be unavailable in this session; verify numbers by Reading the CSVs.

## Reports written
- 2026-12-16 `reports/2026-12-16_weekday_rush_top_zones.md`: top 10 weekday 4-7 PM pickup zones vs rest of city (CSVs 28-30).
