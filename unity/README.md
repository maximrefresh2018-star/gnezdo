# Copper Crossing — native Unity URP evaluation (internal)
This branch is **not a released game or an APK**. It checks the real existing 3D scene, textures, rigged actors and lighting in Unity 6.3 LTS before deciding on porting the match simulation. No free build minutes are spent automatically.

Project configuration: Unity's Universal 3D blank template for 6000.3 (Unity Companion License, see TEMPLATE-LICENSE.md), modified for the offline scene, mobile quality tier, Unity glTFast 6.22 and Unity URP 17.3. Settings and source are under unity/. No analytics/ads/cloud runtime services. Generated assets and library are ignored.

## Reproducible preflight
- From the repository root run `bash tools/unity-transfer/uba-prebuild.sh`. With Godot 4.8 available this reproduces the earlier portable transfer, verifies its geometry and map metadata and writes unity/Assets/Transfer. Externalizes all 13 GLBs into byte-identical image files and separate geometry buffers, so Unity imports native mipmapped ASTC textures rather than uncompressed RGBA. No cloud Unity minutes used.
- Unity Build Automation project path: `unity`, branch: `arena-unity-eval`, editor version: 6000.3.31f1, pre-build script: `tools/unity-transfer/uba-prebuild.sh`, pre-export method: `CopperCrossingScene.PreExport`. Use manual builds only. The first target should be Android APK, not AAB; free-tier machine, no paid plan or payment method.
- In the editor, use Copper Crossing > Rebuild visual lab; the same method is used immediately before cloud export. A valid import generates a scene containing the existing 750 mesh world surfaces, 124 real collision boxes, original rigged actors and first-person art. It fails loudly if asset/animation references or import counts are incomplete. Three camera positions enable an honest side-by-side comparison against the Godot reference and generated visual target.
- Only a successful editor/build log and actual rendered captures establish Unity validation. The first camera lab is not the gameplay port and contains no AI or multiplayer. Do not send it as a finished APK.
- Verify cloud free allowance before each attempt; leave auto build off. Use the existing Godot branch as working backup. Physical-device FPS benchmark remains deferred until the user asks.

License for the base project template: Unity Companion License (TEMPLATE-LICENSE.md).
