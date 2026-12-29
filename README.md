# Arena: Harbor Shift — visual update 0.2.0
Original offline mobile arcade FPS, Godot 4.8, GDScript, GL Compatibility. 3v3 offline with five AI actors, 120-second rounds or first to 15 points. No online services or copied game content.

## Controls
Touch: left drag moves; right drag aims; crosshair button fires manually; circular arrow reloads; AUTO toggles automatic fire. Desktop: WASD, mouse, left click, R, Enter to start, Esc releases pointer.

## Art
The character is an original costume, geometry and animation over the CC0 Quaternius Universal Base Characters humanoid rig. Source: https://quaternius.com/packs/universalbasecharacters.html (license copied in assets/QUATERNIUS_LICENSE.txt). Face and proportions preserve the original base; team equipment and animations were authored for this project. The fictional pulse emitter, architecture and textures are original. The tools directory contains the procedural generation scripts.
Static geometry is merged by shared material after creation to reduce mobile draw calls.

## Test
Run bash tests/run-tests.sh. The Android CI also signs, installs and runs the APK on an isolated Android 14 emulator and captures lobby and match screenshots.

## v0.3 — Copper Crossing
Original frontier arena with covered storefronts, two walkable saloons,
mezzanines and stairs, real wood/sand materials and warm interior lighting.
Local co-op is not enabled; offline 3v3 bots remain the game mode.
External CC0 geometry and materials are documented in assets/FRONTIER_LICENSE.txt.

## v0.4 — control point
Offline 3v3, 5-minute matches or 150 points. Both teams contest a single point; a team scores for a capture, eliminations, and time held. Opposing presence blocks scoring, and a captured point can be neutralized and retaken. Bots move toward the objective and strafe when engaged. The HUD shows health, separate armor, capture state, reserve ammo, medkit charges and cooldown. Right-side controls add aim zoom and switching between two fictional emitter modes. All assets remain original or CC0.

## v0.5 — visual rebuild (in validation)
Copper Crossing is now an asymmetric plaza with detailed textured architecture and a central saloon, premium environment props, brick paving, new human character meshes reduced to 30k triangles with original action animations, recolored team clothing and occluded team contours. The prior 0.4 gameplay mechanics remain intact. All newly integrated environment and character source assets are CC0; see assets/FRONTIER_LICENSE.txt. The approved visual concept is a target, not a screenshot or claim of current visual parity.

## v0.6 — 4v4 movement, navigation and performance validation
Eight actors (one player, seven bots); 52×64m layout, independently navigable central and side lanes, traversable tavern, staggered cover. Bot paths use collision-checked navigation edges and intermittent visibility checks; roles distribute actors across the map. Movement uses acceleration, floor contact, and grounded speed-matched walk and stride clips. Each character has 14,099 triangles. Four original fictional emitter visuals and independent game-only magazine states. Mobile renders at an adaptive internal 3D resolution, targeting 60fps, with full-resolution HUD, live FPS indicator, and one-second profile logs. The software-rendered Android emulator is useful for functionality, not a guarantee of 60fps on physical devices. Visual acceptance requires real game screenshots against the approved concept, not asset previews.

## v0.6.1 — menu, settings and arsenal
A touch-operated lobby with play, armory and settings, plus in-match pause and resume. Four original fictional emitter choices, four independent cosmetic paint colors, persistent offline loadout, configurable look sensitivity, auto-fire, FPS display, adaptive/balanced/detail graphics presets. Preferences are stored locally, not uploaded. The environment uses offline-baked sky and terrain instead of expensive runtime procedural shaders; the main street's storefronts face the play area and paving is extended. Real Android screenshots and frame timing are required before delivery; these are still development iterations.

## v0.6.2 — hero plaza and profiling
The larger level retains distinct side routes and eight spawn points; the central hero saloon now faces the route with original weathered sign, draped balcony cloth, warm decorative window panes, lanterns and foliage. A detailed tiled/normal-mapped central road replaces the low-density atlas close to the camera. All cosmetic paint preserves surface wear. First-person framing is refined and viewmodel shadows are disabled; the adaptive mode can lower world shadow distance and use lightweight character contact patches. FPS is measured from real wall-clock frames, never initialized at a fictitious 60, and logs include draw calls, primitives, and physics timing. CI captures the actual plaza in both adaptive and full-detail modes.

## v0.6.3 — mobile draw-call/LOD pass
The distant perimeter now shows an original frontier streetscape and fencing rather than a solid flat wall, while leaving collision and navigation intact. Bot props use a single-material 1,095-triangle derivative of the original fictional carbine (first-person and menu assets remain full-detail). Adaptive LOD thresholds, cached obstacle steering, reduced animation sample rates only for distant actors, and a single baked ground-shadow fallback reduce CPU and GPU load without changing simulation cadence. Full-detail mode still uses dynamic shadows and original mesh LOD bias.

## v0.6.4 — mobile Vulkan feasibility check
Android selects Godot's Mobile renderer with Vulkan and the built-in OpenGL fallback. Desktop/headless keep Compatibility. The actual runtime renderer/driver/adapter are recorded in CI, rather than assuming a supported graphics path. Mobile mode uses mild filmic color grading and detail-mode multisample antialiasing. This is a feasibility comparison, not a guarantee of 60fps on hardware; an Android device with a physical GPU is still required to prove the target.
The Settings page now also provides a local 65-second FPS benchmark (five-second warm-up plus sixty seconds of actual frame intervals). An automated player traverses the real match with seven bots, and the result reports mean FPS plus average of the slowest 1% of frame intervals. The test can be cancelled via the pause icon. No data are uploaded by the app. A Firebase Test Lab Robo script (tests/firebase-robo-benchmark.json) can launch it on physical hardware using percentage-based taps; use the no-cost Spark quota only with account owner approval.

## v0.7.0 — visual and gameplay redevelopment (candidate)
All six hero environment models are original geometry with authored textured surfaces: teal saloon, trade post, hotel, covered wagon, crates and barrels. The plaza uses tiled textured sand and brick, with grass clusters and decorative architectural details; physical geometry and three navigable lanes are retained. The male and female rigs gain distinct teal/copper outfits and field gear while preserving their grounded clips. Four fictional first-person emitter props and sculpted gloves are replaced, with separate low-detail bot props. The HUD, animated weapon presentation, inspectable arsenal, settings, match countdown, hit feedback, positional effects and end-round stats are refined. Bots periodically reposition and recover from blocked paths rather than simply standing at the objective. Gameplay remains fully offline 4v4.

The approved image is an art direction reference, not a game screenshot. Visual QA now records actual Godot rendered lobby, armory, settings, and live gameplay, plus separately labeled staged comparison views. Software-rendered tests do not certify physical Android frame rates. Physical testing is temporarily deferred at the owner's request.

## v0.7.1 — scene-depth and locomotion polish (candidate)
Layered original sandstone mesas replace the oversized arch backdrop, with water towers, windmill and a revised sky. Lighting, color grading and plaza brick scale are refined. Distant buildings use single-material baked albedo/contact-shading derivatives, leaving nearby premium assets intact. The bots' newly baked 1,265-triangle decorative held prop follows actual animated wrist positions during movement; role-specific flank movement and short-lived cover choices reduce bunching. An inexpensive soft capture-zone effect, narrower first-person framing, and a real simulated touch approach in visual QA complete this pass. Physical-device frame rates remain unverified.

## v0.7.2 — surface depth and streetscape (candidate)
Local ambient-occlusion UV atlases preserve the original hero architecture, canvas wagon, all four fictional view props and gloves while adding contact depth without real-time SSAO. The bot prop now uses the correct baked atlas UVs (validated by actual mesh renders): the ivory, copper and blue decorative surfaces are visible, with 1,358 triangles and one material. A new original red-brick masonry wall, textile banner, depot posters and curved dry grass provide close-range scene detail. The SDK download stage retries corrupt emulator system-image archives. The prior 0.7.1 CI completed logic, desktop visuals and APK signing, but its Android system-image download failed before game launch; this is not a successful Android smoke result.

## v0.7.3 — playable hero saloon and lean mobile package (candidate)
The central Copper Saloon now has actual front and rear pass-throughs, a furnished ground-floor room with volumetric shelves, a bar, tables, chandeliers and warm local light, plus an exterior stair and upper balcony. Simple wall/cover/ramp colliders match the visible original geometry; navigation includes the new interior. A real CharacterBody3D traversal test climbs the staircase and crosses onto the balcony. The other existing tavern and its three-lane map remain available. Softened baked local occlusion avoids the harsh near-black mip seams visible in 0.7.2. Static geometry is combined into larger spatial sectors while preserving collision and occlusion, and adaptive mode begins with cheaper animated contact shadows. Android export selects runtime resources rather than every unused source asset or diagnostic screenshot. This reduces unnecessary packaging; physical-device performance is still unverified.

The selected Android resource pack was also exported and launched from an empty directory in headless Godot: all 42 self-tests passed from the packed assets, with no source-tree fallback. The PCK was 89,256,804 bytes (before APK archive compression or native engine libraries). CI repeats this package-only test before signing.
