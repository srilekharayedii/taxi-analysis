"""Chart: top 10 pickup zones by trips, weekdays 16:00-18:59, Aug-Oct 2026.

Input:  reports/data/28_weekday_rush_top_zones.csv (trips from v_trips_demand, both tables)
Output: reports/charts/28_weekday_rush_top_zones_trips.png
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch
from matplotlib.ticker import FuncFormatter
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
CSV = ROOT / "reports/data/28_weekday_rush_top_zones.csv"
OUT = ROOT / "reports/charts/28_weekday_rush_top_zones_trips.png"
COLORS = {"Manhattan": "#257de0", "Queens": "#f47230"}
OTHER = "#999999"

df = pd.read_csv(CSV)
top = df[df["group"] == "top10"].copy()
assert len(top) == 10, f"expected 10 top zones, got {len(top)}"
top = top.sort_values("trips", ascending=True)  # busiest ends at top
n_manh = int((top["borough"] == "Manhattan").sum())

fig, ax = plt.subplots(figsize=(9, 5.5))
colors = [COLORS.get(b, OTHER) for b in top["borough"]]
bars = ax.barh(top["zone"], top["trips"], color=colors, height=0.7)
for bar, v in zip(bars, top["trips"]):
    ax.text(bar.get_width() + top["trips"].max() * 0.01, bar.get_y() + bar.get_height() / 2,
            f"{v:,.0f}", va="center", fontsize=9, color="#191919")

ax.set_xlim(0, top["trips"].max() * 1.12)
ax.xaxis.set_major_formatter(FuncFormatter(lambda x, _: f"{x:,.0f}"))
ax.set_xlabel("Trips (weekdays 4–7 PM, Aug–Oct 2026)")
ax.set_ylabel("Pickup zone")
fig.suptitle(f"{n_manh} of the 10 busiest weekday 4–7 PM pickup zones are in Manhattan",
             x=0.01, ha="left", fontsize=13, fontweight="bold")
ax.grid(axis="x", color="#e5e5e5", linewidth=0.8)
ax.set_axisbelow(True)
for s in ("top", "right"):
    ax.spines[s].set_visible(False)
present = [b for b in COLORS if b in set(top["borough"])]
ax.legend(handles=[Patch(color=COLORS[b], label=b) for b in present],
          loc="lower right", frameon=False, title="Borough")
fig.text(0.01, 0.01, "Trips: v_trips_demand (fact_trips + fact_trips_flex, deduplicated)\n"
         "Source: NYC TLC yellow taxi, Aug–Oct 2026 · reports/data/28_weekday_rush_top_zones.csv",
         fontsize=8, color="#666666", va="bottom")
fig.tight_layout(rect=(0, 0.06, 1, 1))
fig.savefig(OUT, dpi=150)
print(f"saved {OUT}")
