# Rig notes: how the 31 frames are built

Measured 2026-12-11 while rigging the شتا (winter) body.

## The 31 frames are two sets

- 20 standing expression frames (`fr_*.png`): silhouette 197-284 px wide, 343-357 tall.
- 11 flying frames (`fl_*.png`): 235-355 px wide, 279-316 tall, because the wings are out.

They are not two drawings at two scales. The head is the same size in both:

| set | silhouette height | head band width |
| --- | --- | --- |
| standing | 343-357 | 64-66 |
| flying | 279-316 | 64-71 |

The flying frames differ by wing spread and body tilt, not by head scale.

## What that buys

One crest drawn once can be placed on all 31 frames with a translate plus a small
rotation. The head's roll can be read per frame from the angle of the line
between the two eye centres, so the rotation does not have to be guessed.

Do not redraw a crest 31 times. Draw it once, then place it.

## Region repaint cost

Classifying and repainting the body, belly, beak and feet regions on all 31
frames takes 1.29 s wall clock, fully scripted. The frame set is not where a
character's cost lives. The cost is the shape work that defines the character:
crest silhouette, beak shape, feet, belly material.

## Landmarks are per body

Anchors measured on the base body do not transfer. The شتا master, scaled so its
silhouette is the same height as `base.png` on the same 384 canvas, puts its eye
line at y 144.6 against the base's 110.1, a 34.5 px drop, because its crest is
taller and its body rounder. Every face-level item and every hat is 34.5 px off
if it uses the base anchors. Each new body needs its own deltas in
`tool/outfit_anchors.json`.

## A new body changes which items can exist on it

A delta table is necessary but not sufficient. A body can lack the anatomy an
item category is built on.

شتا has no neck. The narrowest row between its head and body is 171 px against
the base's 78, because the head sits straight on the body. Every closed-loop
neck item fails on it, at every scale:

- 1.0x rings the beak like a ring through the face.
- 1.15x and 1.25x frame the belly snowflake like a locket, and the pendant
  hangs at the bottom of the belly instead of the chest.
- 1.55x covers the snowflake, which is the mark that identifies the form at
  48 px.

So the rule is: an item anchored to the narrowest row between head and body
needs a body-shape test before it needs a delta. Each body declares the
categories it cannot carry in `tool/outfit_anchors.json` under
`forms.<id>.unsupported`, and the renderer skips those items rather than
placing them badly. Round bodies will keep hitting this: a duck and an owl have
no neck either.

## رمضان: the exact command and what is still wrong

He keeps the base body, so his frames come from the base rig with two assets
swapped in, and zero image generations:

    python3 tool/form_frames.py \
      --art assets/mascot_skins/ramadan/rig/frames/fr_idle1.png \
      --crest-asset tool/assets/crescent_crest.png \
      --belly-material tool/assets/belly_ramadan.png \
      --finish --out /tmp/ramadan_frames

Four defects on the 6-frame sample, in the order they should be fixed:

1. The crest floats. It is placed with its bottom 4 px above the skull apex and
   the base crest is erased, so a gap shows. Place its bottom at apex + 12.
2. The belly material's crescent is invisible. The material is stretched to the
   belly's box, which is taller than it is wide, so a 1:1 crescent is squashed
   and the indigo reads flat. Crop the material to a 1:1 square before fitting,
   and raise the crescent's contrast against the indigo.
3. The belly edge is hard. The material is blended through the soft mask, but
   its own dark indigo against green body is a visible cut. Fade the material
   into the body colour over 6 px at the belly's edge.
4. One frame carries a white smudge on the belly, cause not yet found. It is the
   second frame of the sample (fr_idle1). Check the shade term there.

## The hat rule: a head-covering item suppresses the crest

A form with a crest cannot wear a hat that sits on the skull apex. The crest
comes out through the hat and reads as the hat growing the horn.

The rule is: while a head-covering item is worn, the form's crest is switched
off. The crest is already a layer placed per frame, so this is `--no-crest` in
tool/form_frames.py plus a list of covering items in the wardrobe. Raising the
hat by the crest's height instead gives a hat floating above a horn, which is
worse than either.

Covering items as they stand in the registry: tophat, cap, gradcap, wizard,
partyhat, propbeanie, earmuffs. Face items (sunglasses, moustache) and neck
items do not suppress it.

The finish pass must still run when the crest is suppressed, otherwise the belly
mark disappears with the crest. That bug was real and is fixed.

## A wardrobe layer is baked for one body

Every outfit layer is placed against measured landmarks on the 384 canvas, and
each body has its own landmarks. So one layer.png is right on one body and
wrong on the others: on شتا the eye line sits 34.6 px lower than on the base
bird, which is a hat hanging over the eyes.

The rule: a layer that has to work on another body gets its own file.
`anchor_place.py --name <item> --form <body> --out-suffix <body>` writes
`layer_<body>.png` beside `layer.png`, the app asks `Outfit.layerFor(form)` and
falls back to the base layer when the file is missing, and pubspec.yaml lists
every one of those files by hand. A file that exists but is not listed in
pubspec is a red box in the wardrobe, so it is not a silent failure.

An item a body cannot wear at all is listed twice: `forms.<body>.unsupported`
in outfit_anchors.json for the tools, and `Outfit.unsupported` in
lib/mascot/outfit_registry.dart for the app. The app drops that tile for that
body instead of leaving a tile that does nothing when tapped.

## Every form is the base's body recoloured (measured 2026-12-11)

This is the biggest defect in the form system and it is not a scale bug.

`tool/form_frames.py` globs `assets/mascot_rig/frames/*.png` and recolours those
frames. The form's own art is only sampled for colour, never used for geometry.
So every form's outline IS the base's outline, and no amount of scaling work
changes it:

| form | frame silhouette | alpha overlap with the base frame |
| --- | --- | --- |
| فرفوش (base) | 199 x 349 | 1.000 |
| رمضان | 199 x 350 | 0.932 |
| شتا | 199 x 348 | 0.984 |

At 48 px, the size of a catalog tile, all three measure 25 x 44 with 692, 660 and
664 opaque pixels. A form cannot be told apart in a picker by its shape, because
it has no shape of its own.

The fix, which is the first job after the image cap resets, is to build each pose
from the form's own art placed by the fit rule (canvas less an 8 px margin, aspect
kept, bottom-aligned on the base's floor) instead of recolouring a base frame.
شتا has 320 px art for its 20 standing poses; its 11 flying poses have no art and
must be generated properly rather than derived by warping the standing art, which
would make the bird change shape when it takes off.

The crest cannot paper over this. The base frame leaves 11 px of headroom above
the silhouette on the 384 canvas, which is 1.4 px at 48: a raised crest measures
the same 25 x 44 and gets clipped at the canvas edge. Tried, measured, reverted.

## Check every stage at 48 and at 152 before the next one runs

Three times now a stage has silently normalised something away: the eye (a belly
pass repainting the sclera), the beak (the same pass painting snow white through
it), and the whole body (this one). Each time the frame looked right at 5x and the
character had disappeared at 48. So a stage is not done when it looks correct
zoomed in. It is done when the 48 px silhouette and the 152 px card have both been
looked at, and those two numbers are in the report.

## A pale beak on a pale chest has no edge to find (measured 2026-12-11)

شتا's beak is (172,196,214) and its chest is (236,248,255). They are one connected
pale blob in the art: the beak's lower edge does not exist as a value step, so a
rim can only be drawn along its top edge, where it lands as a grey band across the
beak rather than an outline. Tried at 3, 5 and 6 px and at three darkening
strengths, all read as a stripe. Darkening the chest 14% instead changes nothing
at 152 px, because the chest is mostly the snowflake's own white.

The rule for the next pale form: before planning a rim, check whether the beak has
a lower edge at all. If it does not, the beak is an asset problem, not a rim
problem. The fix is the eye's fix: cut the base bird's beak as a sprite (it has a
real outline and a defined lower edge), recolour it to the form's beak colour, and
place it at that form's beak anchor.

## The chest anchor must follow the body's motion

Measured on the wing-up frames, the chest and throat landmarks under-track the
body by 20-43 px: on fl_glide the body rises 63 px and the chest landmark rises
20. That is why a body garment slides off the torso on the flying frames - 54 of
3,120 outfit-and-frame combinations - and it is a landmark error, not an anchor
or a renderer error. The fix belongs in landmark detection.

Two traps on the way, both tried on 12 Dec and both wrong:

- Anchoring the garment to the body mask's centroid does raise the overlap
  (hoodie on fl_glide 0.60 -> 0.91) but it puts the hoodie on the belly and legs.
  The number goes up because the garment lands on *a* part of the body, just the
  wrong part. Bands of 45-80% and 40-70% of the silhouette behave the same.
- So an overlap fraction cannot be the only check: it rewards sliding a garment
  down. The matrix needs a chest-coverage check next to it before this is fixed,
  or the fix will look better and be worse.

The right shape of the fix: keep the anchor point (the chest), and take the
delta from the body mask's motion measured on the lower band of the silhouette,
where the wings are not, so the garment follows the body instead of a remembered
point. That needs the app-side WornLayer as well as the matrix.
## ImageDraw writes alpha, it does not blend it

PIL's `ImageDraw` replaces the pixel it is given. Draw a polygon with
`fill=(40,24,12,128)` onto an RGBA layer and the result is not a darkened band,
it is a band with alpha 128 - a hole. The first leather belt came out 33% opaque
where it should have been solid, and the loose end showed the leg through it,
because every "50% shade" overlay was punching alpha out of the layer.

Draw overlays onto a separate transparent layer and composite it with
`Image.alpha_composite`, one overlay at a time, when the shading has to blend.
`tool/belt_art.py` does it through a two-line `over()` helper.

The same trap caught the first belt a second way: drawing one 1-px column per
3 px of a 3x canvas leaves a comb, and the LANCZOS downsample turns the comb into
a third-transparent band. Draw a shape wide enough to survive the downsample, or
fill the polygon as one path.

## A new bird is a puppet, not a repaint

`tool/form_frames.py` repaints the base rig's shapes with a palette. Run on a
new bird that gives the blue chick wearing pigeon colours, which is the failure
we keep hitting: something derived from the wrong source looking plausible. A
bird that is its own character cannot go through it.

So a new bird is cut into parts and driven rigidly. Every pixel in every frame
stays the artist's own; the joints are the only thing that moves.

**Measured joints, pigeon, from `/downloads/shla_bird_3_pigeon.png` (1254 px,
keyed to 1211x1138).** Numbers are art pixels, y down:

| joint | value | how it was measured |
| --- | --- | --- |
| wing L inner edge | (434, 501) to (367, 761) | luminance ridge walked row by row from a seeded row, +-9 px window |
| wing R inner edge | (815, 531) to (835, 780) | same, mirrored |
| wing L pivot | (378, 513) | 56 px in from the crease's top, at the shoulder row |
| wing R pivot | (854, 543) | same |
| neck cut | y = 302 | the beak's bbox bottom + 18 px |
| neck pivot | (596, 328) | row centre of the cut, 26 px below it |
| neck disc | r = 141 | 1.3x the cut row's half width |
| beak bbox | (559, 228)-(664, 284) | orange blob, largest inside 20-62% of the height |

`python3 tool/bird_parts.py --art ... --id ...` writes these to
`assets/mascot_birds/<id>/manifest.json`. Nothing reads a pivot that was typed
by hand.

Three traps, all of them paid for:

- **The disc tab.** A root disc centred on a pivot that sits *on* the body's edge
  straddles the edge, so half of it is body pixels; rotating the wing carries
  them out over the background as a pale tab. A disc only works for a joint whose
  pivot is well inside the silhouette (the neck, not the shoulder).
- **The hole behind the wing.** The artist painted the wings in front of the
  body, so the flank behind them does not exist. Lift a wing and the body has no
  pixels there. The body part therefore carries a reflected strip of its own
  edge, `FILL = 150` px, under each wing. It is hidden at rest and only shows
  where a wing has swung away. The source pixel must be fully opaque
  (alpha > 250): the outermost body pixel on a row is often an antialiased edge
  carrying the backdrop's orange, and reflecting that painted an orange blob on
  the flank that was visible at 152 px.
- **The rim light on the wing's inner edge.** Past about 30 degrees of lift the
  artist's warm rim along the wing's inner edge crosses the chest as a bright
  line. The pivot is right; the edge needs a soft treatment that exists only in
  rotated frames. Poses stay within +-30 degrees until that is built.

Checks that must stay green, both in `tool/bird_frame.py`:

- `--check` composes the zero pose and compares it with the artist's own image.
  It must report 0 differing pixels. Any drift means a mask, a z-order or an
  alpha went wrong.
- a hole test counts originally-inside pixels that a pose leaves transparent.
  It is 0 for every part-level pose up to +-60 degrees of wing lift; it reads
  non-zero on any pose that moves the whole bird, which is a move, not a hole.

## A character that moves is not a character that reacts

The pigeon puppet has one face. It can be posed, lifted, tilted and flown, and it
cannot blink, wink, frown, or throw its head back laughing - the artist drew one
expression and a rigid head cannot make another. The 11 flying frames are
reachable today; the 20 expression frames are not.

That gap is the difference between a character that moves and a character that
reacts, and it is visible in a party game within one round: four birds standing
still with the same open smile read as dead, however well they are posed. The
face system has to come from this one face - lids, brow angle, beak - and it has
to be built once on the reference bird and inherited, not rebuilt per bird.

## The rest-pose gate

`python3 tool/bird_check.py` composes every bird in `assets/mascot_birds/` with
no rotation and compares it with the artist's own image. It must report 0
differing pixels, and `tool/build_web.sh` runs it. It is the only check in the
bird pipeline that catches a wrong mask, a wrong z-order or a punched-out alpha
before a human eye has to, so it runs on every bird, not once.
