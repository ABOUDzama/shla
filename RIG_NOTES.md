

## The eye speckle: where it is, and what has been ruled out

Measured on `assets/mascot_rig/frames/fr_idle1.png` (blue master) against
`assets/mascot_skins/ramadan/rig/frames/fr_idle1.png`, same 100x75 crop at 4x:

- The blue master's eyes are clean.
- The theme output's sclera is salt-and-pepper green/white, and the bird in the
  same crop box is drawn smaller, so `form_frames` re-composites the frame at a
  different scale rather than recolouring it 1:1. That re-composite is where the
  sclera dithers.

Ruled out this run, each by a 4x crop of the same eye:
- `theme_skin.recolour`: it declared an `eye_zone` and never filled it, so the
  sclera went through the palette pass. Fixed (the zone is now built from the
  eye's own pixels), and the recolour output of `base.png` has clean eyes.
- the crest pass, the belly pass, the texture pass, and the value/saturation
  clamps in `form_frames`;
- three different eye masks in `form_frames` (dark-blob ellipses, near-white
  plus dark, and a head-rows colour rule). None of them moved the speckle,
  because the speckle is already in the frame `form_frames` starts from.

Next: the eye has to be a drawn sprite composited on top, the way the crest and
the crescent already are, not a mask over a re-composite. Do not spend another
round on masks.

## Stage-by-stage, same 100x75 crop at 5x (master | repaint | finish)

`assets/mascot_rig/frames/fr_idle1.png`, then `repaint()`, then `finish()`.
All three carry the master's own eye: large, white sclera, brown iris, only a
thin green rim on the eye edge from the body mask. So neither repaint nor finish
is where the shipped frame's shrunken, speckled eye comes from.

The shipped `assets/mascot_skins/ramadan/rig/frames/fr_idle1.png` has the same
silhouette bbox as the master (98,11)-(296,360), the same widest row (281, 190
px), and a face drawn about 25% smaller with a dithered sclera. Same silhouette,
smaller face means the shipped file did not come from the build path that runs
today: something scaled the head region on its way in.

Next: rebuild the 31 frames with today's build and compare the face against the
shipped file. If the face comes out at the master's size, the shipped set was
built from the 320 px `rig/idle.png` path and the whole set should be regenerated
from `assets/mascot_rig/frames/*` at 384. `eye_keep()` in repaint now keeps the
sclera and pupil out of the palette pass; it removes the green rim on the eye
edge but it cannot fix a face that arrived already resampled.

## القاعدة: الخانة مش متحطوطة غير لما تبان لابسة

اللبس اللي بيتلزق على الجسم بيتقري على طول على إنه ملزوق. عشان كده الخانة مش
بتتحسب متحطوطة غير لما تكون فيها التلاتة دول:

1. **مقياس بالنسبة للجسم** — لكل خانة `scale` في `outfits/anchors.json`،
   بتتقاس على عرض الجسم في الفريم نفسه، مش على عرض الخانة المخبوز.
2. **ظل تلامس** — `shadow: true` بيحط بيضاوي ناعم تحت الخانة عند المرساة.
   من غيره القبعة بتطير فوق الراس.
3. **تغطية صح** — اللي لازم يكون ورا الجسم يترسم وراه، والعرف اللي بتغطيه
   قبعة لازم يتشال من الفريم (`frames_nocrest`)، مش يعدي من وسط القماش.

الإزاحة اليدوية لكل خانة (`off`) موجودة كمان في نفس الملف، عشان الضبط يبقى
بيانات مش تخمين في الكود.

الترتيب اللي اتوصلنا ليه: المكان من المرساة، بعدين المقياس، بعدين الظل،
وبعدين التغطية. أي واحد ناقص، الطير بيبان لابس ملزوق.

## A dark form cannot be expressed by a dark target colour

Tried a charcoal theme ("دخان", body target 62,60,78). The build produced a
bright blue-violet bird: mean at 48px was rgb(121,100,188), hue 254, value 0.74,
which is 18 degrees from the violet form and 34 from the base blue. The reason
is that theme_skin rescales each pixel's value against the region's own median,
so a low target value is normalised back up to the source's brightness. The
palette says dark and the output is bright - the same class of bug as deriving
a value from its own output. A real dark form needs an explicit value floor or
a value multiplier in the palette, not a dark target colour. The form was
dropped rather than shipped.

## Two assumptions a real second character breaks

Both surfaced by pushing the artist's pigeon through form_frames. They are
latent in every existing form because every existing form is the blue bird
recoloured.

1. **Every bird has a crest.** form_frames cuts a crest sprite from the top of
   the art and places it at each frame's skull apex. The pigeon has no crest,
   so the sprite it cut was the pigeon's head, and every frame came out as a
   bird with a small pigeon head balanced above it. The crest is a property of
   the character, not of the pipeline: a form needs to be able to say "no crest"
   and get a frame set with no apex placement at all.

2. **Every bird splits into body / belly / beak / feet by hue.** The pigeon's
   grey breast classified as body, leaving 80 belly pixels for the whole art.
   The classifier assumes the blue bird's two-tone chest. A character whose
   breast is the same colour as its back has no belly region, and every belly
   dependent thing (the winter snowflake, the ornament pattern, the apron
   neckline) silently paints onto body.

Neither is fixable inside the current pipeline; both are cheap to state, which
is why they are written down before a second character exists rather than after.

## The pale-bird key: the decision, not the colour model

Three routes failed on the chick and the hen before one held. Recorded because the
failures were each plausible and each cost an hour.

1. Hue window (saturation + brightness + smoothness + edge connectivity) took the
   backdrop out cleanly on the pigeon and left a salmon smear across the chick's
   wing and a hole where its belly is. Measured: at the smear, the backdrop just
   outside the bird is rgb(252,162,139) and the "smear" inside is rgb(253,163,145).
   Six units apart. Colour cannot separate them, so no threshold ever would.
2. Global polynomial backdrop model: its own ring residual is 14 units at the
   median, 73 at the 99th. It cannot fit this multi-hue gradient, so half the
   backdrop came back as bird.
3. Seeding the backdrop as "smooth bright saturated pixels connected to the border"
   is the root fault: on the chick that set is 76% of the frame, because the cream
   belly is smooth, bright, saturated and reaches the border through the gap
   between the legs. The seed was the bird. Every model built on it was wrong in
   the middle, where the bird is.

What works (`tool/key_bird.py`): strong edges are barriers, so the backdrop cannot
flow into the belly across the bird's own outline; seeds are the smooth regions
that reach the border without crossing one. Then GrabCut decides the boundary, and
each enclosed region is judged by the colour of its nearest certainly-outside
pixel - a feather gap's nearest outside pixel is backdrop a few units away, a
belly's is the blue leg sixty units away. That test has to run before any closing,
because closing bridges a feather gap and a belly hole into the same shape.

Numbers on the five artist birds, at full resolution, backdrop-coloured pixels left
inside the silhouette: plume 0.0005, chick 0.0165, pigeon 0.0006, crane 0.0024,
hen 0.0021 of the mask. The chick's 1.6% is the bottom of its belly, which is
genuinely within 13 units of the warm glow behind it; it is inside the bird, so it
stays.

The shipped pigeon art was not re-keyed: the old key was already clean on that
bird, and re-cutting its parts would risk the rest-pose gate for no visible gain.

## Per-bird anchors: measured, and how much of the measure transfers

`tool/bird_anchors.py` measures a bird's own anchors off its rest frame: the eyes
via `eye_finder` (one finder, not two), the skull dome, the neck as the narrowest
row of the trunk, the waist as the widest row of the body band below the chest,
and the body width from a column profile.

The body width has to come from columns, not rows. On the pigeon the widest rows
in the picture are the wings - 371 px across a 384 canvas - and every rule that
looked at row widths returned the wingspan as the bird's body.

`python3 tool/bird_anchors.py --check` runs the same rule on the chick's own rest
frame, where the anchors are already known, and prints the error per field. First
run: eye 2.9, neck_y 5.0, waist_y 5.0, head_width 0.0 - and skull_top 57.0,
throat_y 29.7, chest 32.1, body_width 27.0. So four of eight fields transfer and
four do not. The four that do not are the four a garment actually hangs from, The two that resist are the
chest and the throat. The chick's chest landmark is the upper trunk at y=240, and
a centroid of the body band lands at 272 because the belly is big and low; the
throat is derived from the chest, so it inherits that error. That is a definition
mismatch, not a measurement bug, and it needs the landmark redefined before the
rule can be fixed. The pigeon's table is written but marked provisional in the
file, and no garment is placed with it until the check passes.
