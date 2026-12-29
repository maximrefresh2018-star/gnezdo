# Arena: Harbor Shift — first technical prototype (0.1.0)

Verified in Godot 4.8 headless:
- 10 checks in self-test: actors, camera/floor, initialization, raycast, damage, score, respawn, reload start, score end, restart.
- 6 checks in simulation test: touch movement and release, bot movement, touch camera, reload completion, time limit.
- Both suites passed (ARENA_SELF_TEST PASS and ARENA_SIM_TEST PASS).

Android export was successful using matching Godot templates, Android API 36 toolchain, debug signing and Godot's APK verification. APK ZIP integrity passed and manifest package/architectures were inspected: com.arenafps.harborshift, arm64-v8a and x86_64, min SDK 24, target SDK 36.

NOT VERIFIED: launch/rendering/input on a real Android device or Android emulator; visual quality and performance. The cloud computer does not expose a working local ADB daemon or KVM device. No Firebase project is configured. The GitHub Actions workflow is prepared but not executed; it includes an Android 14 emulator smoke test and only uploads the APK if the job succeeds. It requires a repository and Actions quota. The current APK is a build candidate, not an Android-tested release.
