# The shared landmark rule and its gate

`tool/bird_anchors.py` measures a character's anchors off its own art, so garments
can be sized to that body. Two checks decide whether the numbers may be used:

    python3 tool/bird_anchors.py --check        # the chick, the one hand-made table
    python3 tool/bird_anchors.py --check-all    # every delivered character

## The chick gate (2026-12-12)

8 of 8 fields, worst error 6.0 px.

| field | want | got | error |
| --- | --- | --- | --- |
| eye | [193, 121] | [190.7, 123.9] | 2.9 |
| skull_top | [183, 66] | [185.0, 66.0] | 2.0 |
| neck_y | 190 | 185 | 5.0 |
| throat_y | 175 | 171.6 | 3.4 |
| chest | [187, 240] | [188.0, 240.0] | 1.0 |
| waist_y | 268 | 262 | 6.0 |
| body_width | 179 | 174 | 5.0 |
| head_width | 135 | 135 | 0.0 |

## What each of the four failures turned out to be

- `skull_top`: a width threshold cannot separate the crest from the dome on this
  bird (the crest runs 62-82 px, the half-head width is 67.5). What separates them
  is order: the crest sits above a pinch. The dome top is the row under the lowest
  row narrower than half the head, and its x is the head's centre line at the eye
  row, not the mean of the dome row.
- `throat_y`: the constant, not the inputs. The hand table is eye + 0.78 * (neck -
  eye); the code used 0.35.
- `chest`: the trunk band ran to the feet, and the feet are wide, so the centroid
  sat 32 px low. The trunk now ends at the first row below the belly that drops
  under 60% of the body width, and the chest is 45% of the way down that trunk.
- `body_width`: the column-height threshold was 0.45 of the peak and trimmed the
  belly; 0.35 holds it.

`waist_y` moved as a side effect: the widest row of a round body is a plateau, so
the waist is the middle of that plateau rather than its first row.

## The 18-character check

`--check-all` fails a character whose landmarks do not run skull, eye, neck, chest,
waist in order, whose body width does not fit inside its art, or whose head roll is
past 45 degrees. 18 of 18 pass. The roll is the bird's own drawn head tilt, from
-8.3 to +25.5 degrees, and it is what a garment has to follow on that body.

`tool/new_bird_anchors.json` holds the 18 tables, marked `trusted: true` because the
chick gate passed. Re-run both checks after any change to the rule; a rule that
passes on one bird and produces nonsense on another is not fixed.
