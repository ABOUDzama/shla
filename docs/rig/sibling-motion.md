# Sibling motion acceptance

The original gradient art was keyed before these experiments. Only the existing
pigeon is a rig-ready directory; none of the new forms in `assets/mascot_source`
are enabled in the picker. Do not copy Farfoush landmarks into distinct bodies.

In a temporary experiment on the plume, hen and crane, giving head pixels first
claim and preventing the wing masks from overlapping allowed a pixel-exact zero
pose. It did not yield usable wing motion. The plume beak finder selected a yellow
wing highlight; the hen finder selected a broad face patch. Both neck discs then
covered all the wing roots. The crane's selected beak was its tail plumage and
the wings-down pose rotated part of a foot. These demonstrate why the zero-pose
check must stay, but cannot by itself approve any form.

A second temporary pass used image-local neck and shoulder guides on plume and
hen, then bounded the head mask to its own connected region. Both zero poses
matched exactly, but even a 12-degree wing deflection exposed reconstructed
feather/shoulder patches in the 152 px captures. The hen still needs a head mask
that includes the entire crest. No test parts were bundled. Next measurable
step: replace the wide under-wing fill with a flank patch bounded by the traced
shoulder mask, inspect wing extremes, then wire pose assets and character states.

A third approach avoids rigid-cut seams entirely: `tool/sibling_preview.py`
uses a continuous wing displacement, fixed in the torso and tapered out at the
wing roots. The present three preview poses have no duplicate wing tips or flank
holes at the reviewed sizes. The hen lift and plume drop were inspected from
fresh-profile runs of web harness bundle c10c684b84ce. This is a wing-motion
preview only. It is not a picker entry, a full pose cycle or an expression rig.
