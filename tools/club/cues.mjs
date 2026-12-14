// The nightclub's light cues, from the web game's own club music (lib/clubSet.ts, clubGrooves.ts,
// ambience.ts playDeck). The Roblox club plays Kegan's recordings of the web's eighteen tracks
// (audio/club, made by the web's scripts/roblox/audio.ts: one pass of the 64-bar arrangement, from
// the start of night nightWith(track, 1000)). This works out every note those recordings play, as
// ambience.ts reports them to the club's lights (clubBeat.ts clubHit), and writes them to
// src/shared/ClubCues.luau, so the Roblox club's LED windows, dance floor and dancers land on the
// notes you hear, each track flashing the lights its own way (clubLeds.ts LOOKS).
//
//   node tools/club/cues.mjs <web repo>
//
// Run it again only if the club recordings are made again.

import { mkdtempSync, writeFileSync, readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const web = resolve(process.argv[2] ?? 'web')
const req = createRequire(join(web, 'package.json'))
const esbuild = req('esbuild')

// The web's modules, bundled for node.
const dir = mkdtempSync(join(tmpdir(), 'clubcues-'))
const entry = join(dir, 'entry.ts')
writeFileSync(entry, `
export { GROOVES } from ${JSON.stringify(join(web, 'src/lib/clubGrooves.ts'))}
export { deckAt, nightWith, sixteenthMs, CYCLE_BARS } from ${JSON.stringify(join(web, 'src/lib/clubSet.ts'))}
export { LOOKS, RAINBOW } from ${JSON.stringify(join(web, 'src/scene/clubLeds.ts'))}
`)
const out = join(dir, 'bundle.mjs')
await esbuild.build({
  entryPoints: [entry], bundle: true, format: 'esm', platform: 'node', outfile: out, logLevel: 'error',
  define: { 'import.meta.env': '{}' },
  // clubLeds.ts draws with three.js materials and canvas textures: only its LOOKS table is wanted.
  plugins: [{
    name: 'stubs', setup(b) {
      b.onResolve({ filter: /^three$|\/textures$|\/dayNight$|\/flashing$|\/clock$|\/clubBeat$/ }, (a) => {
        if (/clock$/.test(a.path) && a.importer.endsWith('clubSet.ts')) return { path: 'clock', namespace: 'stub' }
        if (/clubBeat$/.test(a.path)) return { path: 'clubBeat', namespace: 'stub' }
        return /clock$/.test(a.path) ? { path: 'clock', namespace: 'stub' } : { path: a.path.replace(/.*\//, ''), namespace: 'stub' }
      })
      b.onLoad({ filter: /.*/, namespace: 'stub' }, (a) => ({
        loader: 'js',
        contents: a.path === 'clock' ? 'export const DAY_MS = 1200000; export const isNight = () => true'
          : a.path === 'clubBeat' ? "export const CUES = ['kick','bass','stab','acid','clap','hat','open','lead','perc','beat']; export const clubPulse = () => ({})"
          : 'const S = new Proxy(function () { return S }, { get: (_, k) => (k === Symbol.toPrimitive ? () => 0 : S), construct: () => S, apply: () => S }); export default S; export const Color = S, MeshStandardMaterial = S, glowMats = S, nightAmount = S, dayPhase = S, ledGridTex = S, ledPaneTex = S, windowTex = S, calmFlashing = S',
      }))
    },
  }],
})
const { GROOVES, deckAt, nightWith, sixteenthMs, CYCLE_BARS, LOOKS, RAINBOW } = await import(pathToFileURL(out).href)

// When each kind of note is heard after it starts (ambience.ts SWELL and the cue() calls).
const SWELL = 0.027
const KINDS = ['kick', 'bass', 'stab', 'acid', 'clap', 'hat', 'open', 'lead', 'perc']

// ambience.ts playDeck's cue() calls, for one sixteenth: [kind, late (s), amount].
function cuesOf(d) {
  const g = GROOVES[d.groove]
  const k = d.k
  const sweep = (g.sweep ? 0.35 + 0.65 * (0.5 - 0.5 * Math.cos((((d.bar % 8) * 16 + k) / 128) * Math.PI * 2)) : 1) * d.bright
  const vol = d.highs
  const out = []
  const cue = (kind, late, amt = 1) => out.push([kind, late, amt])
  const kicks = g.kick ?? [0, 4, 8, 12]
  if (d.kick) cue('kick', SWELL)
  const note = g.bass[k] * (d.variant && k % 8 === 6 && g.bass[k] ? 2 : 1)
  if (d.bass && note && !kicks.includes(k)) cue('bass', SWELL, Math.min(1, note))
  const hits = g.stabs[d.bar % g.stabs.length]
  if (d.stabs && hits.includes(k)) cue('stab', g.tone === 'piano' ? 0.004 : g.tone === 'pad' ? 0.15 : 0.007, sweep * vol * (g.tone === 'pad' ? 0.5 : 1))
  const step = g.acid?.notes[k]
  if (g.acid && step !== null && step !== undefined) cue('acid', 0.004, (g.acid.accents.includes(k) ? 1 : 0.15 + 0.45 * sweep) * vol)
  const tune = g.lead
  const pitch = d.lead && tune ? tune.notes[(d.bar * 16 + k) % tune.notes.length] : null
  if (tune && pitch !== null && pitch !== undefined) cue('lead', 0.01, Math.max(0.3, sweep) * vol)
  if (d.lows && g.perc?.includes(k)) cue('perc', 0.005, vol)
  const clap = (d.claps && g.claps.includes(k)) || d.roll > 0
  const open = g.openHats.includes(k)
  const closed = d.closedHats && (g.closedHats === 'all' ? k % 4 !== 0 : g.closedHats === 'eighths' ? k % 2 === 0 : k % 2)
  if (clap) cue('clap', 0.023, d.roll || vol)
  if (open) cue('open', 0, vol)
  else if (closed) cue('hat', 0, 0.6 * vol)
  if (d.crash) cue('open', 0, 1)
  return out
}

// Amounts as one character each, 0-9 ("0": no note), a string of every sixteenth per kind.
const q = (a) => String(Math.max(1, Math.min(9, Math.round(a * 9))))
const lines = []
lines.push('-- GENERATED by tools/club/cues.mjs from the web game\'s club music. Don\'t edit by hand.')
lines.push('-- The notes each of the nightclub\'s recordings plays, as the web reports them to the club\'s')
lines.push('-- lights (ambience.ts playDeck, clubBeat.ts): per track (clubGrooves.ts order, the recordings\'')
lines.push('-- 01-deep ... 18-witch), its tempo, swing, and for each kind of note a string with one character')
lines.push('-- a sixteenth over the 64-bar recording: "0" no note, "1"-"9" how strongly (of 9). late: seconds')
lines.push('-- after its sixteenth the note is heard. LOOKS: how each track flashes the lights (clubLeds.ts).')
lines.push('return {')
lines.push(`\tCYCLE_BARS = ${CYCLE_BARS},`)
lines.push(`\tRAINBOW = { ${RAINBOW.map((c) => `"${c}"`).join(', ')} },`)
lines.push('\tLOOKS = {')
for (const l of LOOKS) {
  const t = (m) => `{ ${Object.entries(m).map(([k, v]) => `${k} = ${v}`).join(', ')} }`
  lines.push(`\t\t{ w = ${t(l.w)}, f = ${t(l.f)} },`)
}
lines.push('\t},')
lines.push('\tTRACKS = {')
for (let track = 0; track < GROOVES.length; track++) {
  const g = GROOVES[track]
  const night = nightWith(track, 1000)
  const total = CYCLE_BARS * 16
  const rows = Object.fromEntries(KINDS.map((k) => [k, Array(total).fill('0')]))
  const late = {}
  for (let n = 0; n < total; n++) {
    for (const [kind, l, amt] of cuesOf(deckAt(night, n))) {
      if (amt <= 0.001) continue
      rows[kind][n] = q(amt)
      late[kind] = l
    }
  }
  lines.push(`\t\t{ -- ${String(track + 1).padStart(2, '0')} ${g.name}`)
  lines.push(`\t\t\tname = "${g.name}", bpm = ${g.bpm}, swing = ${g.swing},`)
  lines.push(`\t\t\tlate = { ${Object.entries(late).map(([k, v]) => `${k} = ${v}`).join(', ')} },`)
  lines.push('\t\t\tnotes = {')
  for (const kind of KINDS) if (rows[kind].some((c) => c !== '0')) lines.push(`\t\t\t\t${kind} = "${rows[kind].join('')}",`)
  lines.push('\t\t\t},')
  lines.push('\t\t},')
}
lines.push('\t},')
lines.push('}')
writeFileSync(join(ROOT, 'src/shared/ClubCues.luau'), lines.join('\n') + '\n')
console.log(`wrote src/shared/ClubCues.luau (${GROOVES.length} tracks)`)
