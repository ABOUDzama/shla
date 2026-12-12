# Cutting the 18 new characters into puppet parts (2026-12-12)

`tool/bird_parts.py --art <delivered png> --id <name>` cuts one standing pose into
head, two wings and body so the rig can move it. It ends with a partition assert:
every silhouette pixel must land in exactly one part. That assert is what stops a
bird from being cut with a hole or a double-drawn seam.

Ran on all 18 delivered characters:

| result | characters | count |
| --- | --- | --- |
| cut cleanly | parrot, hoopoe, goat | 3 |
| cut, but a joint was guessed: no beak found | flamingo, toucan, crocodile | 3 |
| cut, but a joint was guessed: no wing edge found | jerboa, pelican, chameleon | 3 |
| failed the partition assert | owl, rooster, peacock, penguin, duck, hummingbird, fennec, donkey, hedgehog | 9 |

So 9 of 18 cannot be puppeted by the current cutter at all, and 6 more were cut
with a joint the cutter admitted it could not find (its own warning), which is the
same as a guess until the seam is looked at.

## What that means for "the 18 are playable"

Playable needs, per character: a rig-framed rest pose, a measured anchor table
(done: `tool/new_bird_anchors.json`), a clean part cut, and the frames the rig
draws. The cut is the step that is not a batch operation: the assert fails on half
the delivery, and each failure is a body plan the wing-band search does not fit
(wings merged into the body, no gap, or a silhouette that overlaps itself).

Next step is to make the wing cut work on a merged body (a bird whose wings are not
separated from the body in the art), then re-run this audit. Do not count a
character as playable because its art was imported or because it has an anchor row.

Generated part folders from this audit were not kept: they are reproducible with
the same command once the cut is fixed, and an unverified cut is worse than none.

## Whole-body motion instead of a cut (the plan that replaced the cut)

`tool/body_motion.py` builds the rig's 30 frame names out of whole-body transforms of
a character's own art: bob, tilt, squash and hop about the body, feet kept on the
base bird's feet line. No repaint and no cut, so what moves is the artist's drawing.
All 18 characters have their frames on disk (`assets/mascot_skins/<id>/rig/frames`,
31 files each) and the frames are declared in pubspec.

Open bug, not yet fixed: `?s=worn-single&skin=owl` comes up blank while the same URL
with no skin renders. That is not the new characters' fault: the same URL with
`skin=ember`, a skin that has shipped for weeks, is blank too. So the capture path for
any non-default skin is what is broken, and nothing about the 18 can be judged from it
until it renders. `MascotSkin.available` now lists the 18 ids, which any selection
needs, but the store picker entries are still out: an entry that draws nothing is
worse than a missing one. Next step is to make one non-default skin render in a
capture (start with ember, not a new character), then re-add the picker.
