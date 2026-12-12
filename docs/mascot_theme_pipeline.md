# Mascot theme pipeline (tool/theme_skin.py)

The mascot rig draws from `assets/mascot/` (default = blue bird). A theme is a
second folder of PNGs produced from those masters by `tool/theme_skin.py` and
selected at runtime by a theme id. Nothing is redrawn: the pass is a per-pixel
recolour plus ornament layers, so every frame keeps the master's silhouette and
alpha. After any skin pass, `alpha diff == 0` across all frames is the check that
the animation cannot jitter.

## Adding a theme (three things, in this order)

1. Run the palette pass for the theme into `assets/mascot_skins/<id>/mascot/`.
2. Add the id to the allow-list in `lib/mascot/mascot_skin.dart`:
   `static const Set<String> available = {'ramadan'};` — one id, one line.
3. Add its asset lines to `pubspec.yaml`. **This part is not a directory glob.**
   See below.

## The asset glob trap

A directory glob (`assets/mascot_skins/ramadan/`) silently bundled **nothing**:
`flutter build web --release` succeeded, `AssetManifest.json` had no entry for the
folder, and every image failed at runtime into the `errorBuilder` fallback. A
clean rebuild (`flutter clean`, wiped `build/`) did not change it. Explicit
per-file entries worked first time. So the pubspec lists every frame:

    - assets/mascot_skins/ramadan/mascot/frame_000.png
    - ... (60 entries per theme)

Generate those lines from the folder rather than hand-listing them, and after a
build confirm the count in `build/web/assets/` (`ls | wc -l`) matches the frame
count. Do not trust "the build succeeded" as proof the art is in the bundle.

## The web pref trap (cost me two capture attempts)

`shared_preferences` on web stores values JSON-encoded, so a skin id written as a
raw string reads back as nothing, the loader sees an unknown/empty id, and the app
**silently shows the default blue bird**. On a phone `MascotSkin.set` handles the
encoding itself and the app is fine, so this only bites a web build or a preview
harness. Any harness that sets the skin must write the quoted form:

    localStorage.setItem('flutter.shla_mascot_skin_v1', JSON.stringify('ramadan'))

The silent fallback is deliberate (a phone must never show an empty screen), which
is exactly why a wrong id looks like "the skin didn't work" rather than an error.

## Fallback chain

`theme id == ''` -> default blue. `theme id` unknown -> default blue (allow-list
rejects it, `load()` returns `''`). Known id with a missing frame -> that frame's
`errorBuilder` draws the default asset. Never an empty screen.

## Size

One skin is ~6.4 MB for 60 frames at 320px, added to an 8 KB default rig bundle.
Density was measured on real rendered sizes: the lobby mascot is 625 physical px
at 3x, where a 320 master is already soft; it holds at ~396 px (store tile, small
poses). Decision: themes stay at 100% scale, no downsampling. A 512 export is
parked — the 1254px files in `/downloads/shla_svg/frames/` are cream-background
renders with a cast shadow, not transparent masters, so 512 needs a new cut-out
pass over the rig, not a resize.
