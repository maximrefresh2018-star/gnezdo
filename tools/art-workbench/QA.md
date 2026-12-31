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

## Character-only wrist and sleeve correction
The user's 10:05 instruction freezes the map and lighting: this work touches character art only. Earlier authoring used guessed wrist locations instead of evaluated character wrist joints. A neutral character-only inspection from three angles exposed gaps and jagged garment ends; attached gloves moved independently. The correction preserves the original arm lengths, normalizes avatar centimeters to metres, trims sleeve ends on a plane without discarding UVs/weights, adds separate fitted fabric cuffs, places the independent gloved meshes at evaluated wrist joints and parents to the actual avatar joints. The character-only art study uses neutral hands, no map or prop. It still needs final artistic polish and an in-game presentation check.

```sh
python tools/art-workbench/download_hands.py
python tools/art-workbench/prepare_hands.py
python tools/art-workbench/generate_cuff_texture.py
blender -b -P tools/art-workbench/character_arm_study.py -- "$PWD/tools/art-workbench"
blender -b -P tools/art-workbench/finalize_character_arm.py -- "$PWD/tools/art-workbench"
blender -b -P tools/art-workbench/verify_character_arm.py -- "$PWD/tools/art-workbench"
```

The editable study saves a packed blend, the finalizer makes the displayed neutral pose the bind pose and exports a rigged GLB. This is necessary because direct export of the posed nested rig displaced the gloves on reimport (a mixed-scale and bind-pose mismatch); direct export is deliberately excluded. Reimport of the final 3-armature GLB passed 25 neutral-elbow motion samples, worst wrist joint separation 0.00000723 m, worst forearm length error 0.000000119 m. Both 26-bone glove rigs and cuffs remained parented to the intended joints. Reimported geometry was also visually rendered. This verifies wrist attachment, not final anatomy or contact with any prop, and not a Unity build. The current character art is not integrated into gameplay; no map, production source, APK, or Unity quota was changed. Do not treat the neutral render as a screenshot of gameplay.

## Character textile and engine verification (11:48)
The character-only art now uses baked original 512×512 color, normal and roughness maps for the knitted cuffs; the UVs wrap continuously around both wrists. Run the new texture generator before the three Blender steps above:
```sh
python tools/art-workbench/generate_cuff_texture.py
```
After finalizing the bind pose, `verify_character_arm.py` now also renders a neutral first-person view on an empty studio background. This is a character-only perspective check, not a match screenshot. The final GLB was imported by Godot's actual headless glTF runtime loader in a temporary empty project, which merged the 3 nested rigs into a 78-bone skeleton with both cuff attachments. The glove and cuff color/normal maps and cuff roughness survive engine import. To reproduce:
```sh
mkdir -p /tmp/copper-character-engine
printf 'config_version=5\n[application]\nconfig/name="Character Art Validation"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' >/tmp/copper-character-engine/project.godot
cp tools/art-workbench/check_character_engine.gd /tmp/copper-character-engine/check.gd
XDG_DATA_HOME=/tmp/copper-character-data XDG_CACHE_HOME=/tmp/copper-character-cache XDG_CONFIG_HOME=/tmp/copper-character-config godot --headless --path /tmp/copper-character-engine --script check.gd -- "$PWD/tools/art-workbench/character-arm-bind.glb"
```
Verified output: CHARACTER_ENGINE_PASS skeleton=78 samples=49 wrist_gap_m=0.00000720087064 cuff_gap_m=0.0 fingertip_motion_m=0.0202452596277. Finger movement is isolated from arm movement in the test. This is a compatibility check, not Unity gameplay or device FPS. No map, props, production settings, or APK changes. The neutral first-person render is improved anatomically, but no final character gameplay pose is yet approved.

## 12:07 character pose review
At the user's request, `character_prop_visual_study.py` combines the revised character art with the existing original fictional game-art prop in the empty studio. Run after generating cuff maps and the pinned hand variants and original transfer. No map loaded or changed; no new prop geometry or functionality, no Unity build. The new connection still passed 25 neutral-elbow samples (max wrist gap 0.00000458 m) prior to the studio composition. The rendered first-person and side views were delivered as work-in-progress on explicit request. The hands are now attached to the character's joints, but the right hand is still largely obscured and the composition has not passed the artistic gate. These are Blender art previews, not gameplay screenshots.

## 12:16 full character instead of detached arm silhouettes
The user rejected the cut-off shoulders and overlapping hand art in the studio previews. `character_full_study.py` preserves the full original skinned torso and shoulders; the only geometry removed is the original hand region at both distal sleeve ends, using bmesh deform weights rather than stale vertex indices. The first attempt failed to trim the right original hand; fixed the selection after the left cut, and both cuts now report intersections (118, 111). The full character rendered from front, side and close-up, no detached shoulders or duplicate original hand visible. Cuffs remain separate fabric surfaces, with minor shaping polish still needed.
```sh
blender -b -P tools/art-workbench/character_full_study.py -- "$PWD/tools/art-workbench"
COPPER_CHARACTER_VARIANT=full blender -b -P tools/art-workbench/finalize_character_arm.py -- "$PWD/tools/art-workbench"
```
The resulting full character bind-pose GLB passed the same Godot loader/motion test: 78 joints, 49 samples, max wrist gap 0.000004522 m, cuff gap 0, independent fingertip motion 0.020245 m. Neutral art, not a Unity gameplay-ready animation or APK.
The user also rejected the chunky original decorative game-art shape. All four existing variants were viewed and rejected as too similar. `frontier_art_concept.py` is an alternative exterior-only original digital game prop experiment with baked surface maps and a distinct rear silhouette. Both studio variants remained too simple compared with the supplied Guns of Boom visual reference; don't treat as the approved design. No map changes, no gameplay logic changes, no Unity build or quota consumed.

## 12:31 artist-authored alternative and combined pose review
A promising licensed original fictional game-art exterior was located: **SciFi Weapon**, SatySaty, OpenGameArt, CC0 1.0, https://opengameart.org/content/scifi-weapon. The original author listing and precise license were verified before downloading only the BLEND and 1K raster-map archive. The pinned source hashes and attribution are in `licensed_art/source_manifest.json`. No protected soundtrack or other audio, no source-asset script execution, and no functional-device design. Two paint palettes are original adaptations of the author's worn texture atlas. The darker steel version is visually more detailed than the rejected chunky originals. Decimation reduced the visual mesh from 64,078 to 14,672 triangles while preserving the original PBR maps and silhouette; no device FPS result has been obtained.

```sh
ROOT="$PWD/tools/art-workbench"
OUT="$ROOT/licensed-inputs"
python "$ROOT/licensed_art/download_art.py" "$OUT"
python "$ROOT/licensed_art/unpack_art_maps.py" "$OUT/texture_1k.7z" "$OUT/maps"
python "$ROOT/licensed_art/recolor_art.py" "$OUT"
blender --disable-autoexec -b "$OUT/scifi_weapon.blend" -P "$ROOT/licensed_art/prepare_studio.py" -- "$OUT" steel
blender -b -P "$ROOT/licensed_art/optimize_visual_art.py" -- "$OUT"
blender -b -P "$ROOT/character_combined_study.py" -- "$OUT/candidate-steel-mobile.glb" "$ROOT"
blender -b -P "$ROOT/character_viewmodel_candidate.py" -- "$OUT/candidate-steel-mobile.glb" "$ROOT"
```

`character_combined_study.py` privately stages the complete avatar and the licensed art mesh together, retaining the corrected shoulders/torso; the same full-body art pose was reviewed from both three-quarter angles and 60°/47° camera projections. The rest-pose wrist checks passed, but the equal-geometry first-person presentation suffered clipping and arm occlusion. Repeated camera-layer variants failed the visible-cut acceptance gate. The separate first-person viewmodel art study closes the visible silhouette by moving shoulder trim off-screen and renders both 60° and 47° projection. It still needs improved hand silhouette and pose before sending to the user. No new preview has been shared after the user's 12:17 instruction. No map changes, Unity build, device FPS test or Unity production branch changes.
