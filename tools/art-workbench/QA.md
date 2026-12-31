# Character art workbench, not production build

A new first-person hand candidate after rejection of the old static arm silhouette. Uses the independent, textured, articulated VR hand art by DigitalN8m4r3 (Miodrag Sejic), Godot XR Tools, CC0 1.0; license in `hands/LICENSE.txt`. Upstream revision `6c6189bdfcdf855052ef1aeb9f3e0ec4c7a7eb60`, https://github.com/GodotVR/godot-xr-tools/tree/6c6189bdfcdf855052ef1aeb9f3e0ec4c7a7eb60/addons/godot-xr-tools/hands. Only the pinned download manifest for hand models and three glove texture maps, and generic authored hand pose rotations (Cup, Hold, Rounded, Default pose, both hands) are included. The raw assets are downloaded on demand and hash-checked. No VR gameplay code or other assets imported. Each hand has 2,158 vertices and 3,490 triangles, a complete articulated hand skeleton; four studio renders confirmed finger articulation and textured surface.

## Run (Blender 4.3+; no Unity minutes)

```sh
python tools/art-workbench/download_hands.py
python tools/art-workbench/prepare_hands.py
blender -b -P tools/art-workbench/render_glove_study.py -- "$PWD/tools/art-workbench"
blender -b -P tools/art-workbench/scene_study.py -- "$PWD/tools/art-workbench"
```

Generated model variants, PNGs, and .blend files are local QA work, not included. `scene_study.py` uses our existing fictional decorative game object and an experimental original cloth sleeve meshes to assess silhouette. It does NOT integrate into Unity or model real-world behavior. The generated case still has areas of poor contact and insufficient sleeve realism; the full scene has not yet passed visual acceptance. No APK, no new Unity run, no production replacement. Keep this workbench separate from Unity until both the first-person camera and alternate-angle preview in context pass. Compare against user's Guns of Boom art reference without reproducing the game's assets.

## In-context verification

Re-created the project transfer from commit `360f148996b5119f0308dad71644052b31b62940`, no Unity Editor, with the original 15 exported models, 750 map meshes, 91 materials, 244 navigation nodes and 4x4 logic all passing static preflight. The new gloves are a separate alternative art input not covered by the baseline test. `arena_study.py` renders the actual map scene, existing model/material and new glove/experimental cloth sleeve. Actual map render still failed the visual gate because the first-person hand looks pinched against the decorative asset, and its casing is too bulky in that composition; do not treat it as ready. Further tests include generic hand poses from different viewing angles and `wardrobe_study.py`, which trims and reuses the actual original character sleeve atlas to avoid the featureless generated sleeve, with an in-context version in `arena_wardrobe.py`. These are still offline prototypes.

To render in the actual existing arena after preparing hand art, run the original no-Unity transfer script and then:

```sh
XDG_DATA_HOME=/tmp/copper-godot-data XDG_CACHE_HOME=/tmp/copper-godot-cache XDG_CONFIG_HOME=/tmp/copper-godot-config bash tools/unity-transfer/uba-prebuild.sh
blender -b -P tools/art-workbench/arena_study.py -- "$PWD/tools/art-workbench"
blender -b -P tools/art-workbench/wardrobe_study.py -- "$PWD/tools/art-workbench"
blender -b -P tools/art-workbench/arena_wardrobe.py -- "$PWD/tools/art-workbench"
```

## Daylight comparison (offline)
Run the same map, poses and camera with the optional lighting preset:
```sh
COPPER_ART_LIGHT=daylight blender -b -P tools/art-workbench/arena_wardrobe.py -- "$PWD/tools/art-workbench"
```
The standalone lighting experiment increases sky fill, uses a softer warmer key and modest exposure. Both renders are 1280x576. On the lower-left half of the same view (rows 37%-100%, columns 0%-50%), median display luma rose from 0.183 to 0.273; the fraction below 0.15 fell from 40.6% to 24.8%. Luma here is display-encoded RGB weighted by 0.2126/0.7152/0.0722, not a physical lighting measurement. The art test makes the street and blue character easier to read without changing geometry or poses. The hand silhouette still fails the visual acceptance gate; this is not a new game build or engine-level visual validation. Blender's local build lacks OpenImageDenoise, so the repeatable preset uses 32 CPU samples without denoising. No production settings, runtime files, or Unity quota changed.
