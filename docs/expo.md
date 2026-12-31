# the expo lane

ai-builder sources (rork, a0.dev) often export **react native / expo**
projects, not web apps. those are already native, so capacitor wrapping is
the wrong tool. they get their own lane instead.

## how it works

1. **detect** (`src/expo.js`, `detectExpo`): package.json depends on `expo`
   (or `expo-router`), or an `app.json` / `app.config.*` exists. a bare
   react-native project with committed `android/`/`ios/` folders and no expo
   config is *not* treated as expo - there is nothing to prebuild.
2. **stamp identity** (`patchAppJson`): appiary's `appId` becomes
   `expo.android.package` and `expo.ios.bundleIdentifier`, `appName` becomes
   the display name. unrelated config keys are preserved.
3. **prebuild** (`prebuildPlan`): `npm install`, then
   `npx expo prebuild --platform <p> --no-install`. this generates a real
   `android/` or `ios/` project.
4. **build**: gradle `assembleDebug` (android) or `xcodebuild` for the
   simulator (ios) - the same steps the capacitor lane runs, on the
   generated project.
5. **preview**: the debug apk streams on the same emulator preview as any
   other build, because the preview only cares about the artifact.

in the workflow, the expo step sets `expo=true|false`; every capacitor step
is gated on `!= 'true'`, and the artifact step switches to the expo apk
path. a non-expo source logs why and the capacitor lane continues untouched.

## verified

run against a real `create-expo-app` scaffold (2026-12-31): detected,
stamped `com.demo.expoapp`, installed 467 packages, and `expo prebuild`
generated `android/` with `applicationId 'com.demo.expoapp'` in
`android/app/build.gradle`. the gradle/xcodebuild compile of that generated
project has not been run here (no android sdk in this sandbox); it is the
same command the capacitor lane already uses on the runner.

## device clouds (research, for a future preview provider)

the preview today is an appetize iframe: right for a human watching a build.
the services below are programmatic device clouds, aimed at agents and ci.
they matter if appiary ever runs *flows* on the app, not just streams it.

| service | what it offers | pricing signal |
| --- | --- | --- |
| revyl | ios simulators, android emulators, web browsers, macos workspaces; revyl-cli; agent verification | ~1200 free device-min/mo, then paid |
| limrun | single-tenant cloud android emulators (14-17) + ios simulators on real macs, rest control plane | per active minute |
| run cloud | ios simulators + android emulators + linux sandboxes, free xcode builds | ~$0.02/active minute |
| autosana | natural-language e2e flows, self-healing, cloud + local devices | self-serve plans, real phones on team tier |

none are integrated. appetize stays the embedded preview; these are noted as
the candidate providers if appiary adds scripted flows later.
