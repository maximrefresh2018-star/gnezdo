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
