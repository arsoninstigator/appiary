/**
 * expo lane.
 *
 * appiary accepts ai-builder sources (rork, a0.dev) that export react native
 * (expo) projects, not web apps. those cannot be wrapped by capacitor - they
 * are already native. so they get their own lane: prebuild the native
 * projects from app.json, then build them exactly like any other app. the
 * resulting apk/.app streams on the same emulator preview as a capacitor
 * build, because the preview only cares about the artifact.
 *
 * everything here is pure or injectable so the self-tests run without
 * network, npm, or an expo toolchain.
 */

/** package.json deps that mark a project as expo-managed. */
const EXPO_DEPS = ['expo', 'expo-router', 'react-native']

/**
 * true when the project looks like an expo app: package.json depends on
 * expo (or react-native without a bare native folder), or an expo config
 * file exists. readFile is injectable for tests.
 */
export function detectExpo(dir, readFile) {
  const read = (p) => {
    try {
      return readFile(p)
    } catch {
      return null
    }
  }
  const pkgRaw = read(`${dir}/package.json`)
  let pkg = null
  if (pkgRaw) {
    try {
      pkg = JSON.parse(pkgRaw)
    } catch {
      return { expo: false, reason: 'package.json is not valid json' }
    }
  }
  const deps = { ...(pkg?.dependencies ?? {}), ...(pkg?.devDependencies ?? {}) }
  const hasExpo = Object.keys(deps).some((d) => EXPO_DEPS.includes(d))
  const hasConfig = !!(read(`${dir}/app.json`) || read(`${dir}/app.config.js`) || read(`${dir}/app.config.ts`))
  const hasBareNative = !!(read(`${dir}/android/build.gradle`) || read(`${dir}/ios/Podfile`))
  if (!pkg) return { expo: false, reason: 'no package.json' }
  if (!hasExpo) return { expo: false, reason: 'no expo dependency' }
  if (hasBareNative && !hasConfig) {
    return { expo: false, reason: 'bare react-native project (has native folders, no expo config)' }
  }
  return { expo: true, reason: 'expo dependency' + (hasConfig ? ' + expo config' : '') }
}

/**
 * write appiary's identity into the expo config so the generated native
 * projects carry the right package id and display name. returns the new
 * app.json text. keeps every other key untouched.
 */
export function patchAppJson(appJsonText, { appId, appName }) {
  const cfg = appJsonText ? JSON.parse(appJsonText) : {}
  const expo = cfg.expo ?? {}
  const next = {
    ...cfg,
    expo: {
      ...expo,
      name: appName ?? expo.name,
      ...(appId
        ? {
            slug: expo.slug ?? appId.split('.').pop(),
            android: { ...(expo.android ?? {}), package: appId },
            ios: { ...(expo.ios ?? {}), bundleIdentifier: appId },
          }
        : {}),
    },
  }
  return JSON.stringify(next, null, 2) + '\n'
}

/**
 * the commands to run inside the project directory, in order. platform is
 * 'android' or 'ios'. --no-install keeps npm install as its own step so a
 * failure is attributable.
 */
export function prebuildPlan(platform) {
  if (platform !== 'android' && platform !== 'ios') {
    throw new Error(`expo prebuild supports android or ios, got "${platform}"`)
  }
  return [
    { cmd: 'npm', args: ['install', '--no-audit', '--no-fund'], note: 'install expo deps' },
    { cmd: 'npx', args: ['expo', 'prebuild', '--platform', platform, '--no-install'], note: 'generate native project' },
  ]
}

/** where the built artifact lands, relative to the project dir. */
export function artifactPath(platform) {
  return platform === 'android'
    ? 'android/app/build/outputs/apk/debug/app-debug.apk'
    : 'ios/build/Build/Products/Debug-iphonesimulator'
}
