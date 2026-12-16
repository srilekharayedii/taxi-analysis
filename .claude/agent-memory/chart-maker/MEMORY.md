# chart-maker memory

## Style preferences
(None stated yet. Record the user's preferences for colors, sizes and chart types here.)

## Chart choices the user liked or rejected
(None yet.)

## Chart choices made (not user preferences; user has not reacted yet)
- 2026-12-16, charts 28_weekday_rush_top_zones_{trips,fare}: horizontal bars; borough color
  (Manhattan #257de0 blue, Queens #f47230 orange) + legend; dashed reference line for
  "Rest of city" read from CSV. Fare chart sorted by fare and value labels placed inside bar
  ends (white) so they don't cross the reference line. Titles via fig.suptitle(x=0.01,
  ha="left") because ax.set_title(loc="left") clipped long titles at 9x5.5 in.
