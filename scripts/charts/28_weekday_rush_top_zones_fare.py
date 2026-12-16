"""Chart: average fare of the top 10 weekday 4-7 PM pickup zones vs rest of city.

Input:  reports/data/28_weekday_rush_top_zones.csv
        (avg_fare_usd = main definition: fact_trips + Flex rows via v_trips_demand)
Output: reports/charts/28_weekday_rush_top_zones_fare.png
Zones are sorted by average fare (highest at top) so the comparison with the
rest-of-city reference line reads directly.
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.patches import Patch
from matplotlib.ticker import FuncFormatter
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
CSV = ROOT / "reports/data/28_weekday_rush_top_zones.csv"
OUT = ROOT / "reports/charts/28_weekday_rush_top_zones_fare.png"
COLORS = {"Manhattan": "#257de0", "Queens": "#f47230"}
OTHER = "#999999"

df = pd.read_csv(CSV)
top = df[df["group"] == "top10"].copy()
rest = df[df["group"] == "rest_of_city"]
assert len(top) == 10 and len(rest) == 1, "unexpected CSV shape"
rest_fare = float(rest["avg_fare_usd"].iloc[0])
top = top.sort_values("avg_fare_usd", ascending=True)

manh = top[top["borough"] == "Manhattan"]
n_below = int((manh["avg_fare_usd"] < rest_fare).sum())
non_manh = top[top["borough"] != "Manhattan"]

fig, ax = plt.subplots(figsize=(9, 5.5))
colors = [COLORS.get(b, OTHER) for b in top["borough"]]
bars = ax.barh(top["zone"], top["avg_fare_usd"], color=colors, height=0.7)
xmax = top["avg_fare_usd"].max()
for bar, v in zip(bars, top["avg_fare_usd"]):
    # value labels inside the bar end, so they never cross the reference line
    ax.text(bar.get_width() - xmax * 0.01, bar.get_y() + bar.get_height() / 2,
            f"${v:,.2f}", va="center", ha="right", fontsize=9, color="white", fontweight="bold")

ax.axvline(rest_fare, color="#191919", linestyle="--", linewidth=1.2)
ax.text(rest_fare + xmax * 0.01, 2.0, f"Rest of city\n${rest_fare:,.2f}",
        fontsize=9, color="#191919", va="center")

ax.set_xlim(0, xmax * 1.12)
ax.xaxis.set_major_formatter(FuncFormatter(lambda x, _: f"${x:,.0f}"))
ax.set_xlabel("Average fare (USD, fare_amount)")
ax.set_ylabel("Pickup zone")
title = f"All {n_below} Manhattan zones average below the rest of the city"
if len(non_manh):
    title += f"\n{', '.join(non_manh['zone'])} is far above"
fig.suptitle(title, x=0.01, ha="left", fontsize=12, fontweight="bold")
ax.grid(axis="x", color="#e5e5e5", linewidth=0.8)
ax.set_axisbelow(True)
for s in ("top", "right"):
    ax.spines[s].set_visible(False)
present = [b for b in COLORS if b in set(top["borough"])]
handles = [Patch(color=COLORS[b], label=b) for b in present]
handles.append(Line2D([0], [0], color="#191919", linestyle="--", label="Rest of city average"))
ax.legend(handles=handles, loc="lower right", frameon=False)
fig.text(0.01, 0.01, "Weekdays 4–7 PM. Fares: fact_trips + fact_trips_flex via v_trips_demand (main definition)\n"
         "Source: NYC TLC yellow taxi, Aug–Oct 2026 · reports/data/28_weekday_rush_top_zones.csv",
         fontsize=8, color="#666666", va="bottom")
fig.tight_layout(rect=(0, 0.06, 1, 1))
fig.savefig(OUT, dpi=150)
print(f"saved {OUT}")
