# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

`pushedpoop` is a portrait-only Android game written in Flutter with Flame. The player throws a poop that has random stats at a target character. The view is a pseudo-3D golf-style view from behind the thrower, and each round is one throw. The target's face can be an image the player uploads; it is stored only in the app's documents directory and the app makes no network calls. Every visual is drawn with Canvas code; the project has no image assets.

Code comments are in Japanese. Keep writing them in Japanese.

## Commands

```sh
flutter pub get
flutter run                                   # Android emulator: flutter emulators --launch Medium_Phone_API_36.1
flutter analyze                               # must stay at 0 issues
flutter test                                  # all tests
flutter test test/physics_test.dart           # one file
flutter test --plain-name "レベル1はクリア可能"   # one group or test by name
flutter build apk --debug
```

On Windows the first `flutter build apk` can fail in `:jni:configureCMakeDebug` (the jni package, pulled in by path_provider_android). Running it again succeeds.

## Rule for config and build files

Before you change `pubspec.yaml`, `AndroidManifest.xml`, `build.gradle(.kts)` or any other config or build file, tell the user what you will change and why. Never change them silently.

## Architecture

- **Physics and scoring are pure Dart** with no Flutter dependency: [lib/game/physics.dart](lib/game/physics.dart), [lib/models/](lib/models/) and [lib/game/vec3.dart](lib/game/vec3.dart).
  - `simulateThrow()` runs a whole throw, and the tests use it.
  - The game calls the same `stepPoop()` and `checkTargetHit()` one fixed `kPhysicsDt` step at a time, using an accumulator. Keep those two code paths identical.
  - Stats in the 0–1 range become physics coefficients through `PoopParams.fromStats`.
- **World coordinates:**
  - x is left/right, y is up (ground at y = 0) and z is depth. The throw starts at z = 0 and the target stands at z = `distance`.
  - [lib/game/projection.dart](lib/game/projection.dart) projects 3D points to the screen with a simple perspective divide (`focal / (z - camZ)`).
  - The camera has no rotation, so it can't look down. During flight it follows only part of the poop's height so that the ground shadow stays on screen.
- **Rendering:**
  - `PushedPoopGame.render` ([lib/game/pushed_poop_game.dart](lib/game/pushed_poop_game.dart)) calls the static painters in [lib/game/components/](lib/game/components/). These are not Flame components.
  - 3D objects are sorted from far to near by z before they are drawn.
  - The arm, HUD and gauge are drawn in screen space.
  - To swap in image assets, change only the painter you need.
- **Flow:**
  - `GamePhase` goes aiming (swipe) → power (tap the gauge) → throwing (arm animation; the poop is released at `kReleaseAt`) → flying → finished.
  - When the round ends, the game adds the Flutter overlay `result` ([lib/screens/result_overlay.dart](lib/screens/result_overlay.dart)). Tapping もう一回 there calls `game.retry()`.
- **Tuning:**
  - Physics coefficients: [lib/config/physics_constants.dart](lib/config/physics_constants.dart)
  - Per-level table: [lib/config/difficulty_config.dart](lib/config/difficulty_config.dart). This includes `maxThrowSpeed`, the launch speed at 100% power. It grows with the target distance so that every level is reachable. `launchVelocity()` and `simulateThrow()` take it as the `maxSpeed` argument. The test group 全レベルで的まで届く checks that every level can still be reached at 100% power against the strongest headwind.
  - Debug flags for the hitbox and the predicted path: [lib/config/debug_config.dart](lib/config/debug_config.dart)
- **Level 1 guarantee:** at 40–70% power, a straight throw at level 1 must always hit the body or the head. `test/physics_test.dart` checks this with every extreme stat combination and wind direction. It depends on three things:
  - level 1 poop is hard, so it rolls a long way, and rolling friction is quadratic in hardness
  - `kShapeDeadZone`, so a clean shape flies straight
  - a low wind speed at level 1

  After changing physics constants or the level 1 settings, run that test.
- **Scoring:** fixed priority, head > body > miss.
  - Head: always 530,000
  - Body: 10,000–99,999, higher the closer the hit is to the shoulders
  - Miss: 0–9,999, based on the distance from the target's feet
