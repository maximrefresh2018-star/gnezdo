# Copper Crossing: Unity migration evaluation

Baseline: Arena 0.7.6, commit 939cdec730cf8012730ee849ae0e3f9d6a9f97c8. This is a separate evaluation, not an APK or a complete Unity game. The verified Godot branch remains unchanged.

## Portable transfer
Run `bash tools/unity-transfer/package.sh /absolute/path/to/transfer` with Godot 4.8 and Python 3. It reconstructs the existing map from the actual game generator, exports visible static geometry to a GLB with embedded materials and textures, and exports separate JSON with actual collider boxes, route graph, cover anchors, spawn points, sign text and lighting orientation. The terrain is the existing baked texture; the engine-specific halo shader is omitted and should be recreated natively. The transfer includes the existing rigged character GLBs with their animation data, team textures, props and environment originals, sound effects, and license documentation.

Local verification on the source game: 750 meshes / 150,480 triangles / 91 materials / 87 images; 124 collision boxes, 245 navigation nodes, 878 edges, 133 cover anchors. Independently reimported GLB with Blender 4.3.2 and verified the counts. `blender -b -P tools/unity-transfer/verify_transfer_blender.py -- /absolute/path/to/transfer/CopperCrossingWorld.glb` repeats the check. This is not a Unity render or performance test.

## Next engine check
Unity 6.3 LTS (6000.3.31f1), Universal 3D / URP, linear color space. Install official Unity glTFast package `com.unity.cloud.gltfast`, matching URP version from the editor, Animation Rigging and AI Navigation. Import the scene and character GLBs as native prefabs. Verify materials, normal orientation, true scale and transforms; glTFast inverts X for handedness, while exported metadata is Godot right-handed Y-up, so confirm the mapping against actual scene bounds before generating colliders. Add baked lighting, light probes, reflection probes, shadow quality tiers and real animation state machine. Batch static meshes spatially and generate appropriate LODs. Render a real camera, compare against the original concept and actual Godot screenshots, then port gameplay only if the comparison merits switching. No 60 FPS claim until the later physical-device benchmark.

Official Unity editor installed and version verified, but the currently available managed cloud executor rejects local sockets used by Unity Licensing Client; batchmode aborts before loading any project even with an approved local IPC check. Unity Personal also needs a valid account and license. No activation bypass or paid service is used. A licensed external runner or official Unity cloud build environment would be needed to run the editor. GameCI Personal requires activation and secure GitHub secrets; never commit credentials or license files. Unity Cloud free account and project are confirmed; 200 Windows, 100 Linux and 100 Mac free build minutes per month. Leave the organization on the free tier and never upgrade or add payment details. The Unity project and repeatable native texture transfer are now under unity/ and tools/unity-transfer/uba-prebuild.sh. See unity/README.md. Actual Unity compilation and rendering still require the first licensed cloud build.

Sources:
- https://unity.com/products/unity-personal
- https://unity.com/releases/editor/whats-new/6000.3.31f1
- https://github.com/Unity-Technologies/com.unity.cloud.gltfast/blob/main/Packages/com.unity.cloud.gltfast/Documentation~/ImportEditor.md
- https://game.ci/docs/github/activation/
- https://docs.unity.com/en-us/build-automation/pricing-and-usage
