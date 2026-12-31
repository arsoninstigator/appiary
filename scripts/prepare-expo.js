#!/usr/bin/env node
/**
 * prepare an expo source for a native build: detect, stamp appiary identity
 * into app.json, prebuild the native project. exits 0 without doing anything
 * when the source is not expo, so the capacitor lane can continue.
 *
 * usage: node scripts/prepare-expo.js --dir webapp --platform android \
 *          --app-id com.example.app --app-name Example
 *
 * when GITHUB_OUTPUT is set, writes expo=true|false for later step gating.
 */
import { appendFileSync, existsSync, readFileSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { detectExpo, patchAppJson, prebuildPlan } from '../src/expo.js'

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`)
  return i >= 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback
}

const dir = arg('dir', 'webapp')
const platform = arg('platform', 'android')
const appId = arg('app-id', '')
const appName = arg('app-name', '')

function output(key, value) {
  if (process.env.GITHUB_OUTPUT) appendFileSync(process.env.GITHUB_OUTPUT, `${key}=${value}\n`)
  console.log(`${key}=${value}`)
}

const detection = detectExpo(dir, (p) => readFileSync(p, 'utf8'))
if (!detection.expo) {
  console.log(`not an expo project (${detection.reason}) - capacitor lane continues`)
  output('expo', 'false')
  process.exit(0)
}
console.log(`expo project detected (${detection.reason})`)

// stamp identity so prebuild generates the right package id / bundle id
const appJsonPath = `${dir}/app.json`
if (appId) {
  const patched = patchAppJson(existsSync(appJsonPath) ? readFileSync(appJsonPath, 'utf8') : null, { appId, appName })
  writeFileSync(appJsonPath, patched)
  console.log(`app.json stamped with ${appId}`)
}

for (const step of prebuildPlan(platform)) {
  console.log(`== ${step.note}: ${step.cmd} ${step.args.join(' ')}`)
  execFileSync(step.cmd, step.args, { cwd: dir, stdio: 'inherit' })
}

output('expo', 'true')
console.log(`native project generated for ${platform}`)
