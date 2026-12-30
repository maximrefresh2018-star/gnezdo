# Copper Crossing: mobile production approach

The approved concept is an art direction target, not a render from our game. Preserve original models and gameplay design; no Guns of Boom assets are used. Build #4's verified Editor camera frames show noticeable progress in baked surface materials, warm windows, shaded geometry and human silhouettes, but are still flatter and less detailed. No APK from a visual lab is a release candidate.

## Reference practices from developers and Unity

- [Fantasy Kingdom on Unity 6](https://unity.com/demos/fantasy-kingdom): use URP on mobile and balance quality with device constraints. Our project keeps URP, original textured geometry, non-shadowing local lamps and a single main shadow source. Develop indirect lighting and lightmaps in incremental scene steps rather than raising all light counts.
- [Big Farm Homestead, New Moon Production](https://unity.com/blog/new-moon-production-big-farm-homestead): lightweight shading, simplified shadow/collision geometry, SRP batching and asset audits. Our scene has 124 collision volumes separate from 750 art meshes; SRP Batcher and Android ASTC compression are already enabled. Group static geometry by room/sector, keep detail in nearby art and use lower-detail distant meshes; profile before deciding whether extra detail is affordable.
- [Unity animation blend trees](https://docs.unity.com/en-us/engine/6000.6/manual/animation-section/animation-mecanim/animation-animator-controller/animation-state-machines/animation-blend-trees/class-blend-tree): match foot-contact phase between walking and running. The first native gameplay pass uses the existing grounded Ready/Walk/Stride rig clips, velocity-based blend weights and a shared normalized stride phase driven by *measured* world displacement, not the requested speed. Validate stairs, lateral transitions and stationary feet in motion before release.
- [Jam City mobile production](https://unity.com/resources/jam-city-disney-magic-match-3d): staged content and budgets; profile CPU/GPU across device tiers; bake lighting where possible. Keep low/balanced/high options, cap shadow distance and render scale by tier. A 60 FPS target is 16.67 ms/frame, not a verified phone measurement. Real physical phone testing is deferred at the owner's request.

## Gates
1. Windows and Linux source transfer and graph validation; compile native Unity scripts and reject missing rigs/map/scene.
2. Compare real rendered scene views with concept. Inspect wagon cover, saloon interior and trim, armored character clothing, HUD readability and contact shadows. Produce original art improvements, never fake a render with an image mock-up.
3. Native offline 4v4 rules, health/armor/respawns, point control and team match, collision-based movement, route-based bots (244 connected nodes; an orphan waypoint excluded), settings and original color skins. Validate actual play and touch controls before delivery. No claim that compilation alone proves gameplay.
4. Free Android virtual testing when an authorized APK download is available; real device profiling later. Do not send the owner a visual lab or untested intermediate APK.

5. [Unity Build Automation integrated Play Mode tests](https://docs.unity.com/en-us/build-automation/reference/unit-tests) run the native scene before the Android export; verify boot, roster, actual movement, boundary/floor, pause, shield, respawn and two match modes. Test runner evidence is still a desktop Editor run, not Android touch performance.
