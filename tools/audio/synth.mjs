// Makes the sound effects for the features added after the web game (Lucky Roll, Golden Keys,
// the Trading Post, the hourly Hub events, the Advent Calendar, the stunt park, Car Soccer,
// Motor Row, the weekly boss race, the reward bursts) and the Hub's crowd bed. They are all
// original, synthesised here from oscillators, filtered noise and a small reverb: no samples.
//
//   node tools/audio/synth.mjs <recordings folder>     writes <folder>/features/<name>.mp3
//
// Then `node tools/audio/build.mjs <folder>` packs them into one sprite (sprites/features.mp3),
// so they cost one upload a month, not forty. A name ending in "-loop" loops (the crowd bed).
// The same seed makes the same files, so a rebuild doesn't re-upload anything unchanged.

import { execFileSync } from 'node:child_process'
import { mkdirSync } from 'node:fs'
import { join, resolve } from 'node:path'

const SR = 44100
const TAU = Math.PI * 2

// ── Randomness that repeats ──────────────────────────────────────────────────────────────────
let seed = 1
const rand = () => {
  seed = (seed * 1664525 + 1013904223) >>> 0
  return seed / 4294967296
}
const rr = (a, b) => a + rand() * (b - a)

// ── Buffers: stereo, Float32 ─────────────────────────────────────────────────────────────────
const buf = (sec) => [new Float32Array(Math.ceil(sec * SR)), new Float32Array(Math.ceil(sec * SR))]
const len = (b) => b[0].length / SR
const midi = (n) => 440 * 2 ** ((n - 69) / 12)

// Adds mono samples m into b at time `at` (s), gain g, pan -1..1.
function mix(b, m, at = 0, g = 1, pan = 0) {
  const o = Math.round(at * SR)
  const l = g * Math.cos(((pan + 1) * Math.PI) / 4) * Math.SQRT2
  const r = g * Math.sin(((pan + 1) * Math.PI) / 4) * Math.SQRT2
  for (let i = 0; i < m.length && o + i < b[0].length; i++) {
    if (o + i < 0) continue
    b[0][o + i] += m[i] * l
    b[1][o + i] += m[i] * r
  }
}
function mixStereo(b, s, at = 0, g = 1) {
  const o = Math.round(at * SR)
  for (let i = 0; i < s[0].length && o + i < b[0].length; i++) {
    b[0][o + i] += s[0][i] * g
    b[1][o + i] += s[1][i] * g
  }
}

// ── Envelopes ────────────────────────────────────────────────────────────────────────────────
// Attack a (s), then exponential decay with time constant d (s).
const perc = (a, d) => (t) => (t < a ? t / a : Math.exp(-(t - a) / d))
// Attack, hold to `hold`, release r: a flat note.
const adsr = (a, hold, r) => (t) => (t < a ? t / a : t < hold ? 1 : Math.max(0, 1 - (t - hold) / r))
const swell = (up, hold, down) => (t) => (t < up ? (t / up) ** 2 : t < up + hold ? 1 : Math.max(0, 1 - (t - up - hold) / down))

// ── Voices (mono Float32Array) ───────────────────────────────────────────────────────────────
function tone(sec, freq, env, shape = 'sine', opts = {}) {
  const n = Math.ceil(sec * SR)
  const out = new Float32Array(n)
  let ph = 0
  const f = typeof freq === 'function' ? freq : () => freq
  const vib = opts.vib || 0
  const vibRate = opts.vibRate || 5.5
  for (let i = 0; i < n; i++) {
    const t = i / SR
    const fr = f(t) * (1 + vib * Math.sin(TAU * vibRate * t))
    ph += fr / SR
    ph -= Math.floor(ph)
    let v
    if (shape === 'sine') v = Math.sin(TAU * ph)
    else if (shape === 'tri') v = 1 - 4 * Math.abs(ph - 0.5)
    else if (shape === 'square') v = ph < 0.5 ? 1 : -1
    else if (shape === 'saw') v = 2 * ph - 1
    out[i] = v * env(t)
  }
  return out
}
// A bell or a mallet: FM with a decaying index (ratio 3.5 rings like a bell, 1 like a marimba).
function fm(sec, freq, { ratio = 3.5, index = 3, decay = 0.6, idx = 0.25, attack = 0.002 } = {}) {
  const n = Math.ceil(sec * SR)
  const out = new Float32Array(n)
  for (let i = 0; i < n; i++) {
    const t = i / SR
    const I = index * Math.exp(-t / idx)
    const m = Math.sin(TAU * freq * ratio * t)
    out[i] = Math.sin(TAU * freq * t + I * m) * (t < attack ? t / attack : Math.exp(-(t - attack) / decay))
  }
  return out
}
// Several detuned saws through a lowpass that opens and closes: brass or a choir pad.
function brass(sec, freq, env, { voices = 3, detune = 0.006, bright = 6, warm = 2, shape = 'saw' } = {}) {
  const n = Math.ceil(sec * SR)
  const out = new Float32Array(n)
  for (let v = 0; v < voices; v++) {
    const d = 1 + (v - (voices - 1) / 2) * detune
    const s = tone(sec, (t) => (typeof freq === 'function' ? freq(t) : freq) * d, () => 1, shape)
    for (let i = 0; i < n; i++) out[i] += s[i] / voices
  }
  // Lowpass that follows the envelope: brighter while loud.
  const f0 = typeof freq === 'function' ? freq(0) : freq
  return filter(out, (t) => f0 * (warm + bright * env(t)), 'lp', 0.9, env)
}
function noise(sec, env = () => 1, color = 'white') {
  const n = Math.ceil(sec * SR)
  const out = new Float32Array(n)
  let b0 = 0, b1 = 0, b2 = 0, brown = 0
  for (let i = 0; i < n; i++) {
    const w = rand() * 2 - 1
    let v = w
    if (color === 'pink') {
      b0 = 0.99765 * b0 + w * 0.099046
      b1 = 0.963 * b1 + w * 0.2965164
      b2 = 0.57 * b2 + w * 1.0526913
      v = (b0 + b1 + b2 + w * 0.1848) * 0.25
    } else if (color === 'brown') {
      brown = (brown + 0.02 * w) / 1.02
      v = brown * 3.5
    }
    out[i] = v * env(i / SR)
  }
  return out
}
// A biquad (RBJ) with a cutoff that may move over time; post: an envelope after it.
function filter(x, cutoff, type = 'lp', q = 0.707, post) {
  const out = new Float32Array(x.length)
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0
  const cf = typeof cutoff === 'function' ? cutoff : () => cutoff
  let b0, b1, b2, a1, a2
  for (let i = 0; i < x.length; i++) {
    if (i % 16 === 0) {
      const f = Math.min(Math.max(cf(i / SR), 20), SR * 0.45)
      const w = (TAU * f) / SR
      const cs = Math.cos(w), sn = Math.sin(w)
      const al = sn / (2 * q)
      let B0, B1, B2
      if (type === 'lp') { B0 = (1 - cs) / 2; B1 = 1 - cs; B2 = (1 - cs) / 2 }
      else if (type === 'hp') { B0 = (1 + cs) / 2; B1 = -(1 + cs); B2 = (1 + cs) / 2 }
      else { B0 = al; B1 = 0; B2 = -al }
      const A0 = 1 + al
      b0 = B0 / A0; b1 = B1 / A0; b2 = B2 / A0; a1 = (-2 * cs) / A0; a2 = (1 - al) / A0
    }
    const y = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
    x2 = x1; x1 = x[i]; y2 = y1; y1 = y
    out[i] = post ? y * post(i / SR) : y
  }
  return out
}
// A drum: a sine sweeping down (the body) and a click of noise (the hit).
function thump(sec, from, to, decay, click = 0.4, clickCut = 3000) {
  const body = tone(sec, (t) => to + (from - to) * Math.exp(-t / 0.03), perc(0.001, decay))
  const hit = filter(noise(0.03, perc(0.0005, 0.006)), clickCut, 'lp')
  for (let i = 0; i < hit.length; i++) body[i] += hit[i] * click
  return body
}
// Little bright glints scattered over sec seconds: sparkles.
function glints(b, at, sec, count, { lo = 84, hi = 108, g = 0.18, decay = 0.12 } = {}) {
  for (let i = 0; i < count; i++) {
    const n = Math.round(rr(lo, hi))
    mix(b, fm(decay * 4, midi(n), { ratio: 2.01, index: 1.2, decay, idx: 0.03 }), at + rand() * sec, g * rr(0.5, 1), rr(-0.8, 0.8))
  }
}
// A rising (or falling) whoosh of filtered noise.
function whoosh(sec, f0, f1, q = 1.2, env = swell(sec * 0.6, 0, sec * 0.4)) {
  return filter(noise(sec, () => 1, 'pink'), (t) => f0 * (f1 / f0) ** (t / sec), 'bp', q, env)
}
const scale = (m, g) => m.map((v) => v * g)

// ── Room: a small stereo Schroeder reverb ────────────────────────────────────────────────────
function reverb(b, wet = 0.25, size = 1, damp = 0.4) {
  const combs = [1557, 1617, 1491, 1422].map((d) => Math.round(d * size))
  const aps = [225, 556]
  const out = [new Float32Array(b[0].length), new Float32Array(b[0].length)]
  for (let ch = 0; ch < 2; ch++) {
    const x = b[ch]
    const acc = new Float32Array(x.length)
    for (const d0 of combs) {
      const d = d0 + ch * 23
      const line = new Float32Array(d)
      let p = 0, lp = 0
      for (let i = 0; i < x.length; i++) {
        const y = line[p]
        lp = y * (1 - damp) + lp * damp
        line[p] = x[i] + lp * 0.8
        acc[i] += y * 0.25
        p = (p + 1) % d
      }
    }
    let y = acc
    for (const d0 of aps) {
      const d = d0 + ch * 11
      const line = new Float32Array(d)
      const o = new Float32Array(y.length)
      let p = 0
      for (let i = 0; i < y.length; i++) {
        const bv = line[p]
        const v = y[i] + bv * 0.5
        line[p] = v
        o[i] = bv - v * 0.5
        p = (p + 1) % d
      }
      y = o
    }
    for (let i = 0; i < x.length; i++) out[ch][i] = x[i] * (1 - wet * 0.5) + y[i] * wet
  }
  return out
}

// Trims trailing silence, fades the very end, and sets the level: `loud` is the loudest 0.3 s
// stretch in dBFS (RMS), matched to the game's recorded effects (a coin is about -24, a crate's
// best reveal -19, the level-up -9), with the peaks kept under -3 dBFS.
function finish(b, loud) {
  let end = b[0].length
  while (end > SR * 0.05 && Math.abs(b[0][end - 1]) < 1e-4 && Math.abs(b[1][end - 1]) < 1e-4) end--
  end = Math.min(b[0].length, end + Math.round(SR * 0.02))
  const out = [b[0].slice(0, end), b[1].slice(0, end)]
  let peak = 1e-9
  for (const ch of out) for (const v of ch) peak = Math.max(peak, Math.abs(v))
  const w = Math.min(end, Math.round(SR * 0.3))
  let sum = 0, best = 0
  for (let i = 0; i < end; i++) {
    const m = (out[0][i] + out[1][i]) / 2
    sum += m * m
    if (i >= w) {
      const o = (out[0][i - w] + out[1][i - w]) / 2
      sum -= o * o
    }
    if (i >= w - 1) best = Math.max(best, sum / w)
  }
  const rms = Math.sqrt(Math.max(best, 1e-12))
  const gain = Math.min(10 ** ((loud - 3) / 20) / rms, 0.5 / peak)
  const fade = Math.min(Math.round(SR * 0.03), end)
  for (const ch of out) {
    for (let i = 0; i < ch.length; i++) ch[i] *= gain
    for (let i = 0; i < fade; i++) ch[end - 1 - i] *= i / fade
  }
  return out
}

// A chord or arpeggio of bells; notes are midi numbers, gap seconds apart.
function bells(b, at, notes, gap, { g = 0.3, ratio = 3.5, index = 2.5, decay = 0.5, spread = 0.5 } = {}) {
  notes.forEach((n, i) => mix(b, fm(decay * 5, midi(n), { ratio, index, decay, idx: 0.08 }), at + i * gap, g, notes.length > 1 ? -spread + (2 * spread * i) / (notes.length - 1) : 0))
}
function marimba(b, at, notes, gap, g = 0.35, decay = 0.25) {
  notes.forEach((n, i) => mix(b, fm(decay * 5, midi(n), { ratio: 4, index: 1.5, decay, idx: 0.015 }), at + i * gap, g, (i % 2 ? 0.25 : -0.25)))
}
// A soft cymbal swell (noise through highpass) up to `at + up`.
function cymbal(b, at, up, down, g = 0.2) {
  const env = swell(up, 0, down)
  const hiss = filter(filter(noise(up + down, env), 5000, 'hp'), 11000, 'lp')
  // A few clashing partials, so it shimmers like metal rather than hissing.
  for (const f of [3150, 4470, 5320, 6910]) {
    const p = tone(up + down, f, env, 'sine', { vib: 0.002, vibRate: 13 })
    for (let i = 0; i < hiss.length; i++) hiss[i] += p[i] * 0.04
  }
  mix(b, hiss, at, g * 0.5, 0)
}

// ── The sounds ───────────────────────────────────────────────────────────────────────────────
const S = {}

// Lucky Roll
S['roll-tick'] = () => {
  const b = buf(0.08)
  mix(b, filter(noise(0.03, perc(0.0005, 0.004)), 2500, 'bp', 2), 0, 0.6)
  mix(b, tone(0.06, 1760, perc(0.001, 0.012), 'tri'), 0, 0.35)
  return finish(b, -40)
}
S['roll-pull'] = () => {
  const b = buf(0.9)
  // The lever: a clack and a heavier chunk, then the reel whirring up.
  mix(b, thump(0.2, 900, 300, 0.03, 0.8, 5000), 0, 0.5, -0.2)
  mix(b, thump(0.25, 220, 90, 0.06, 0.6), 0.12, 0.8, 0.1)
  mix(b, whoosh(0.7, 400, 3200, 2, swell(0.5, 0, 0.2)), 0.15, 0.5)
  return finish(reverb(b, 0.15, 0.6), -26)
}
// Rising tension before a big pull (plays under the reel's last stretch).
S['roll-riser'] = () => {
  const b = buf(1.6)
  mix(b, whoosh(1.5, 300, 6000, 1.5, (t) => (t / 1.5) ** 2), 0, 0.6)
  const sh = tone(1.5, (t) => midi(55) * 2 ** ((t / 1.5) * 1.5), (t) => (t / 1.5) ** 1.5, 'saw')
  mix(b, filter(sh, (t) => 400 + 3000 * (t / 1.5), 'lp', 2), 0, 0.25)
  return finish(reverb(b, 0.2), -24)
}
const REVEALS = {
  common: (b) => marimba(b, 0, [72, 76], 0.07, 0.4),
  uncommon: (b) => { marimba(b, 0, [72, 76, 79], 0.07, 0.4); glints(b, 0.15, 0.3, 4, { g: 0.08 }) },
  rare: (b) => { bells(b, 0, [76, 79, 84], 0.08, { g: 0.3, ratio: 2, index: 1.5 }); glints(b, 0.2, 0.5, 8, { g: 0.1 }) },
  epic: (b) => {
    bells(b, 0, [72, 76, 79, 84], 0.07, { g: 0.28, ratio: 2, index: 1.8, decay: 0.6 })
    const env = swell(0.05, 0.4, 0.8)
    for (const n of [60, 64, 67, 72]) mix(b, brass(1.3, midi(n), env, { bright: 3, warm: 1.5, voices: 3 }), 0.28, 0.12, (n - 66) / 12)
    glints(b, 0.3, 0.9, 14, { g: 0.1 })
  },
  legendary: (b) => {
    // A short brass fanfare: two pickups and a held chord, over a cymbal swell.
    const st = adsr(0.01, 0.1, 0.08)
    for (const [at, n] of [[0, 67], [0.14, 67]]) mix(b, brass(0.22, midi(n), st, { voices: 3 }), at, 0.28)
    const hold = swell(0.03, 0.7, 0.9)
    for (const n of [60, 64, 67, 72]) mix(b, brass(1.7, midi(n), hold, { voices: 4, detune: 0.004 }), 0.3, 0.18, (n - 66) / 14)
    mix(b, thump(0.6, 120, 45, 0.25, 0.3), 0.3, 0.6)
    cymbal(b, 0, 0.3, 1.2, 0.18)
    bells(b, 0.3, [84, 88, 91, 96], 0.06, { g: 0.12, ratio: 2, index: 1.5 })
    glints(b, 0.4, 1.3, 20, { g: 0.1 })
  },
  mythic: (b) => {
    // A deep boom and a choir-like pad climbing a fifth, with bells running up.
    mix(b, thump(1.5, 90, 32, 0.6, 0.5), 0, 0.9)
    const env = swell(0.4, 1.0, 1.0)
    for (const n of [57, 64, 69, 73, 76]) mix(b, brass(2.6, (t) => midi(n) * (t < 0.3 ? 2 ** ((-7 + 7 * t / 0.3) / 12) : 1), env, { voices: 4, detune: 0.008, shape: 'tri', bright: 2, warm: 2 }), 0.05, 0.16, (n - 67) / 12)
    bells(b, 0.35, [81, 85, 88, 93, 97], 0.07, { g: 0.13, ratio: 2, index: 1.2, decay: 0.5 })
    cymbal(b, 0, 0.4, 1.8, 0.15)
    glints(b, 0.5, 2, 26, { g: 0.09 })
  },
  celestial: (b) => {
    // Airy: a high glassy pad, a harp-like run, and a sky full of glints.
    const env = swell(0.6, 1.2, 1.3)
    for (const n of [64, 71, 76, 80, 83]) mix(b, tone(3.2, midi(n), env, 'sine', { vib: 0.004, vibRate: 4 + n / 40 }), 0, 0.12, (n - 74) / 12)
    for (let i = 0; i < 12; i++) mix(b, fm(1.2, midi([76, 80, 83, 88][i % 4] + 12 * Math.floor(i / 4)), { ratio: 1, index: 0.8, decay: 0.35, idx: 0.02 }), 0.1 + i * 0.045, 0.12, -0.7 + (1.4 * i) / 11)
    mix(b, thump(1.2, 80, 36, 0.5, 0.2), 0, 0.6)
    glints(b, 0.2, 2.6, 40, { lo: 90, hi: 112, g: 0.08 })
    mix(b, whoosh(2.5, 3000, 9000, 1, swell(1, 0, 1.5)), 0, 0.12)
  },
  divine: (b) => {
    // The biggest: sub boom, a gong, a rising run into a full major chord, then sparkles.
    mix(b, thump(2, 70, 28, 0.9, 0.6), 0, 1)
    mix(b, fm(4, midi(43), { ratio: 1.41, index: 4, decay: 1.4, idx: 0.6 }), 0, 0.35)
    for (let i = 0; i < 14; i++) mix(b, fm(1, midi([60, 64, 67, 72][i % 4] + 12 * Math.floor(i / 4)), { ratio: 1, index: 0.9, decay: 0.3, idx: 0.02 }), 0.15 + i * 0.04, 0.12, -0.8 + (1.6 * i) / 13)
    const env = swell(0.15, 1.6, 1.6)
    for (const n of [48, 60, 64, 67, 72, 76, 79]) mix(b, brass(3.4, midi(n), env, { voices: 4, detune: 0.005, bright: 4, warm: 1.5 }), 0.7, 0.12, (n - 66) / 16)
    for (const n of [72, 76, 79, 84]) mix(b, tone(3.4, midi(n), env, 'sine', { vib: 0.005 }), 0.7, 0.08, (n - 78) / 8)
    cymbal(b, 0.1, 0.6, 2.4, 0.2)
    bells(b, 0.75, [84, 88, 91, 96, 100], 0.05, { g: 0.12, ratio: 2, index: 1.5, decay: 0.7 })
    glints(b, 0.8, 3, 50, { lo: 88, hi: 112, g: 0.09 })
  },
}
const REVEAL_LEN = { common: 0.8, uncommon: 1, rare: 1.4, epic: 2, legendary: 2.8, mythic: 3.4, celestial: 3.8, divine: 4.8 }
const REVEAL_LOUD = { common: -23, uncommon: -22, rare: -20, epic: -19, legendary: -17, mythic: -15, celestial: -15, divine: -13 }
for (const tier of Object.keys(REVEALS)) {
  S[`roll-reveal-${tier}`] = () => {
    const b = buf(REVEAL_LEN[tier])
    REVEALS[tier](b)
    return finish(reverb(b, tier === 'common' ? 0.12 : 0.28, 1.1), REVEAL_LOUD[tier])
  }
}
// A shiny finish (gold, diamond, galaxy): a shimmer of glints over a glassy chord.
S['roll-shiny'] = () => {
  const b = buf(1.4)
  for (const n of [88, 92, 95]) mix(b, tone(1.2, midi(n), swell(0.05, 0.2, 0.9), 'sine', { vib: 0.01, vibRate: 7 }), 0, 0.08)
  glints(b, 0, 1, 24, { lo: 92, hi: 112, g: 0.14, decay: 0.08 })
  return finish(reverb(b, 0.3), -23)
}
// Drinking a luck potion: a cork, bubbles, a sparkly rise.
S['potion'] = () => {
  const b = buf(1.4)
  mix(b, thump(0.12, 1400, 600, 0.02, 0.2), 0, 0.4)
  for (let i = 0; i < 9; i++) {
    const f = rr(300, 700)
    mix(b, tone(0.06, (t) => f * (1 + t * 12), perc(0.003, 0.02)), 0.15 + i * 0.05 + rr(0, 0.02), 0.25, rr(-0.4, 0.4))
  }
  for (let i = 0; i < 6; i++) mix(b, fm(0.8, midi(72 + [0, 4, 7, 12, 16, 19][i]), { ratio: 2, index: 1, decay: 0.2, idx: 0.03 }), 0.6 + i * 0.05, 0.18, -0.5 + i * 0.2)
  glints(b, 0.7, 0.5, 8, { g: 0.08 })
  return finish(reverb(b, 0.25), -22)
}
// Luck going up for everyone (a big pull in the server, a hub event): a power-up sweep.
S['luck-up'] = () => {
  const b = buf(1.3)
  const sw = tone(0.6, (t) => 300 * 2 ** (t * 5), perc(0.01, 0.3), 'square')
  mix(b, filter(sw, 2500, 'lp'), 0, 0.15)
  marimba(b, 0.3, [72, 76, 79, 84, 88], 0.05, 0.3, 0.3)
  glints(b, 0.5, 0.6, 10, { g: 0.08 })
  return finish(reverb(b, 0.25), -21)
}
// Putting on an aura: a soft swirl and a shimmer.
S['aura'] = () => {
  const b = buf(1.2)
  mix(b, whoosh(0.8, 500, 4000, 3, swell(0.4, 0, 0.4)), 0, 0.5, -0.3)
  mix(b, whoosh(0.8, 700, 5000, 3, swell(0.45, 0, 0.35)), 0.05, 0.5, 0.3)
  for (const n of [79, 83, 86]) mix(b, tone(0.9, midi(n), swell(0.3, 0.1, 0.5), 'sine', { vib: 0.006 }), 0.25, 0.1)
  return finish(reverb(b, 0.3), -23)
}
// Someone else in the server pulled something huge: a three-chime "listen up".
S['shout'] = () => {
  const b = buf(1.4)
  bells(b, 0, [79, 84, 88], 0.12, { g: 0.3, ratio: 3.5, index: 2, decay: 0.45 })
  return finish(reverb(b, 0.3), -22)
}

// Golden Keys
S['key-found'] = () => {
  const b = buf(1.6)
  // A key ring jingling: short metallic clinks.
  for (let i = 0; i < 7; i++) mix(b, fm(0.3, rr(2600, 4200), { ratio: 1.47, index: 2.5, decay: 0.05, idx: 0.02 }), i * 0.03 + rr(0, 0.02), 0.15, rr(-0.6, 0.6))
  // And the bright "found it" climb.
  bells(b, 0.2, [76, 79, 84, 88], 0.08, { g: 0.3, ratio: 2, index: 1.6, decay: 0.5 })
  glints(b, 0.45, 0.6, 10, { g: 0.08 })
  return finish(reverb(b, 0.28), -20)
}
// A title earned (Key Master, Advent Champion, Boss Slayer): a proper little fanfare.
S['title'] = () => {
  const b = buf(2.6)
  const st = adsr(0.01, 0.09, 0.06)
  for (const [at, n] of [[0, 60], [0.12, 64], [0.24, 67]]) mix(b, brass(0.2, midi(n), st, { voices: 3 }), at, 0.25)
  const hold = swell(0.02, 0.8, 0.9)
  for (const n of [60, 65, 69, 72]) mix(b, brass(1.8, midi(n), hold, { voices: 4 }), 0.38, 0.16, (n - 66) / 12)
  for (const n of [62, 67, 71, 74]) mix(b, brass(1.2, midi(n), swell(0.02, 0.3, 0.8), { voices: 4 }), 0.9, 0.16, (n - 68) / 12)
  mix(b, thump(0.5, 140, 50, 0.2, 0.3), 0.38, 0.5)
  mix(b, thump(0.5, 140, 50, 0.2, 0.3), 0.9, 0.5)
  cymbal(b, 0.6, 0.3, 1.4, 0.15)
  glints(b, 1, 1.2, 14, { g: 0.08 })
  return finish(reverb(b, 0.25), -16)
}

// Trading Post
S['trade-request'] = () => {
  const b = buf(1.5)
  mix(b, fm(1.4, midi(76), { ratio: 3.01, index: 1.5, decay: 0.5, idx: 0.1 }), 0, 0.4, -0.2)
  mix(b, fm(1.4, midi(72), { ratio: 3.01, index: 1.5, decay: 0.6, idx: 0.1 }), 0.32, 0.4, 0.2)
  return finish(reverb(b, 0.25), -21)
}
S['trade-put'] = () => {
  const b = buf(0.15)
  mix(b, tone(0.1, (t) => 500 + 900 * Math.exp(-t / 0.02), perc(0.001, 0.025)), 0, 0.5)
  mix(b, filter(noise(0.02, perc(0.0005, 0.004)), 3000, 'bp', 1), 0, 0.3)
  return finish(b, -30)
}
S['trade-ready'] = () => {
  const b = buf(0.5)
  marimba(b, 0, [72, 79], 0.08, 0.4, 0.15)
  return finish(reverb(b, 0.12), -25)
}
S['trade-unready'] = () => {
  const b = buf(0.5)
  marimba(b, 0, [76, 69], 0.08, 0.4, 0.15)
  return finish(reverb(b, 0.12), -26)
}
S['trade-tick'] = () => {
  const b = buf(0.15)
  mix(b, fm(0.15, 1100, { ratio: 2.3, index: 1, decay: 0.03, idx: 0.01 }), 0, 0.6)
  return finish(b, -32)
}
// The swap going through: a register's ring, a chord, a little sparkle.
S['trade-done'] = () => {
  const b = buf(1.8)
  mix(b, thump(0.15, 700, 300, 0.03, 0.6, 6000), 0, 0.4)
  mix(b, fm(1.4, 2093, { ratio: 2.76, index: 2, decay: 0.45, idx: 0.05 }), 0.08, 0.3)
  marimba(b, 0.12, [67, 72, 76, 79, 84], 0.05, 0.3, 0.3)
  glints(b, 0.4, 0.6, 10, { g: 0.08 })
  return finish(reverb(b, 0.25), -20)
}
S['trade-cancel'] = () => {
  const b = buf(0.8)
  marimba(b, 0, [76, 72, 67], 0.09, 0.35, 0.2)
  return finish(reverb(b, 0.15), -26)
}

// Hub events
// The event bell: a cheerful five-note chime, like a fairground's.
S['event-bell'] = () => {
  const b = buf(2.2)
  bells(b, 0, [72, 76, 79, 76, 84], 0.16, { g: 0.32, ratio: 3.5, index: 2.2, decay: 0.55 })
  mix(b, thump(0.4, 160, 60, 0.15, 0.2), 0.64, 0.3)
  return finish(reverb(b, 0.3, 1.2), -19)
}
S['snow-throw'] = () => {
  const b = buf(0.45)
  mix(b, whoosh(0.35, 600, 2200, 1.4, swell(0.12, 0, 0.23)), 0, 0.7)
  return finish(b, -27)
}
S['snow-hit'] = () => {
  const b = buf(0.45)
  // A soft "pff" with crunchy bits: packed snow breaking up.
  mix(b, filter(noise(0.3, perc(0.002, 0.06), 'pink'), 1800, 'lp'), 0, 0.8)
  for (let i = 0; i < 14; i++) mix(b, filter(noise(0.01, perc(0.0005, 0.002)), rr(2000, 6000), 'bp', 2), rr(0, 0.12), rr(0.1, 0.3), rr(-0.5, 0.5))
  mix(b, thump(0.15, 160, 70, 0.04, 0), 0, 0.4)
  return finish(b, -24)
}

// Advent Calendar: paper tearing open, then sleigh bells and a bright chord.
S['advent-open'] = () => {
  const b = buf(1.8)
  const rip = noise(0.35, (t) => (0.5 + 0.5 * Math.sin(TAU * 38 * t) * rand()) * swell(0.03, 0.2, 0.12)(t))
  mix(b, filter(rip, (t) => 1500 + 3000 * t, 'bp', 0.8), 0, 0.7)
  for (let i = 0; i < 16; i++) {
    for (const f of [rr(5200, 7000), rr(7000, 9000)]) mix(b, fm(0.2, f, { ratio: 1.41, index: 1.5, decay: 0.04, idx: 0.01 }), 0.3 + i * 0.045 + rr(0, 0.01), 0.07, rr(-0.5, 0.5))
  }
  bells(b, 0.35, [74, 78, 81, 86], 0.06, { g: 0.25, ratio: 2, index: 1.5, decay: 0.6 })
  return finish(reverb(b, 0.28), -20)
}

// Stunt park: a flip or the loop (a whirling swish) and a perfect landing.
S['stunt-trick'] = () => {
  const b = buf(0.7)
  const env = swell(0.25, 0, 0.35)
  mix(b, filter(noise(0.6, env, 'pink'), (t) => 900 + 700 * Math.sin(TAU * 7 * t), 'bp', 2), 0, 0.8, -0.3)
  mix(b, whoosh(0.6, 500, 2500, 1.5), 0.02, 0.5, 0.3)
  return finish(b, -25)
}
S['stunt-perfect'] = () => {
  const b = buf(1.2)
  mix(b, thump(0.5, 180, 55, 0.15, 0.5), 0, 0.7)
  marimba(b, 0.02, [79, 84, 88], 0.05, 0.3, 0.25)
  cymbal(b, 0, 0.01, 0.6, 0.1)
  return finish(reverb(b, 0.2), -21)
}

// Car Soccer
S['ball-kick'] = () => {
  const b = buf(0.35)
  // A big rubbery ball: a low thump with a bit of boing.
  mix(b, tone(0.3, (t) => 180 * (1 + 0.6 * Math.exp(-t / 0.015)) * (1 + 0.04 * Math.sin(TAU * 18 * t)), perc(0.001, 0.07)), 0, 0.8)
  mix(b, filter(noise(0.04, perc(0.0005, 0.008)), 1200, 'lp'), 0, 0.6)
  return finish(b, -22)
}
// A goal: a stadium horn and a crowd's roar.
S['goal'] = () => {
  const b = buf(3)
  const env = adsr(0.04, 1.1, 0.25)
  for (const f of [233, 293.7]) mix(b, brass(1.4, (t) => f * (1 - 0.03 * Math.exp(-t / 0.05)), env, { voices: 2, detune: 0.01, bright: 3, warm: 2.5, shape: 'square' }), 0, 0.3)
  mix(b, crowd(2.8, swell(0.3, 0.9, 1.4), 1.8), 0.15, 0.6)
  return finish(reverb(b, 0.3, 1.4), -15)
}
// The final whistle (a match won): three blasts with the pea's warble.
S['whistle'] = () => {
  const b = buf(1.4)
  for (const [at, d] of [[0, 0.18], [0.28, 0.18], [0.56, 0.6]]) {
    const w = tone(d, (t) => 2900 * (1 + 0.03 * Math.sin(TAU * 38 * t)), adsr(0.01, d - 0.04, 0.03))
    mix(b, w, at, 0.4)
    mix(b, filter(noise(d, adsr(0.01, d - 0.04, 0.03)), 2900, 'bp', 6), at, 0.4)
  }
  return finish(reverb(b, 0.25, 1.3), -20)
}

// Motor Row
S['shop-bell'] = () => {
  const b = buf(1.3)
  for (let i = 0; i < 3; i++) mix(b, fm(1, midi(93 + (i % 2) * 3), { ratio: 2.76, index: 1.8, decay: 0.3, idx: 0.05 }), i * 0.07, 0.3, i % 2 ? 0.2 : -0.2)
  return finish(reverb(b, 0.2), -25)
}
S['car-wash'] = () => {
  const b = buf(2.6)
  // Spray jets and the big brushes going round.
  mix(b, filter(noise(2.5, swell(0.2, 1.8, 0.5)), 4500, 'hp'), 0, 0.35, -0.3)
  mix(b, filter(noise(2.5, (t) => swell(0.2, 1.8, 0.5)(t) * (0.6 + 0.4 * Math.sin(TAU * 3 * t))), 900, 'bp', 0.8), 0, 0.6, 0.3)
  for (let i = 0; i < 20; i++) mix(b, tone(0.05, rr(500, 1100), perc(0.002, 0.012)), rr(0.2, 2.2), 0.12, rr(-0.8, 0.8))
  return finish(b, -24)
}
S['paint-spray'] = () => {
  const b = buf(1.4)
  // The can's rattle, then the hiss.
  for (let i = 0; i < 4; i++) mix(b, fm(0.1, 2600, { ratio: 1.3, index: 2, decay: 0.02, idx: 0.01 }), i * 0.07, 0.3)
  mix(b, filter(noise(1, adsr(0.03, 0.85, 0.12)), 7000, 'hp'), 0.32, 0.6)
  return finish(b, -25)
}

// Boss race: drums, a dark brass stab and a rumble as the boss rolls up.
S['boss'] = () => {
  const b = buf(3)
  for (const at of [0, 0.32, 0.64]) mix(b, thump(0.7, 110, 38, 0.3, 0.5), at, 0.9)
  const stab = swell(0.02, 0.5, 1.4)
  for (const n of [38, 45, 50, 51]) mix(b, brass(2.2, midi(n), stab, { voices: 4, detune: 0.01, bright: 4, warm: 2 }), 0.96, 0.25, (n - 46) / 10)
  mix(b, filter(noise(2.6, swell(1, 0.6, 1), 'brown'), 160, 'lp'), 0.3, 0.8)
  cymbal(b, 0.96, 0.01, 1.6, 0.12)
  return finish(reverb(b, 0.3, 1.4), -14)
}

// Rewards
S['confetti'] = () => {
  const b = buf(1.1)
  // A party popper's crack, then paper fluttering down.
  mix(b, filter(noise(0.05, perc(0.0005, 0.01)), 1800, 'hp'), 0, 0.9)
  mix(b, thump(0.12, 500, 200, 0.02, 0), 0, 0.3)
  for (let i = 0; i < 40; i++) mix(b, filter(noise(0.02, perc(0.002, 0.006)), rr(3000, 8000), 'bp', 1.5), 0.05 + rand() * 0.9, rr(0.05, 0.15) * (1 - i / 50), rr(-0.9, 0.9))
  return finish(reverb(b, 0.15), -26)
}
S['sparkle'] = () => {
  const b = buf(0.8)
  glints(b, 0, 0.4, 7, { lo: 90, hi: 108, g: 0.2, decay: 0.1 })
  return finish(reverb(b, 0.3), -30)
}

// The Hub's crowd: lots of people talking far off (babble), for a loop.
function crowd(sec, env, energy = 1) {
  const out = new Float32Array(Math.ceil(sec * SR))
  const voices = 22
  for (let v = 0; v < voices; v++) {
    const f1 = rr(350, 800), f2 = rr(1000, 2200)
    const rate = rr(3, 6) * energy
    const ph = rand() * TAU
    const amp = rr(0.4, 1)
    // A voice: noise through two formants, gated into syllables.
    const syl = (t) => {
      const s = 0.5 + 0.5 * Math.sin(TAU * rate * t + ph + 2 * Math.sin(TAU * 0.3 * t + v))
      const phrase = 0.5 + 0.5 * Math.sin(TAU * rr(0.1, 0.2) * t + v)
      return amp * s * s * (0.3 + 0.7 * phrase) * env(t)
    }
    const src = noise(sec, syl, 'pink')
    const a = filter(src, (t) => f1 * (1 + 0.15 * Math.sin(TAU * rate * 0.5 * t + v)), 'bp', 4)
    const c = filter(src, f2, 'bp', 5)
    for (let i = 0; i < out.length; i++) out[i] += (a[i] + 0.5 * c[i]) / voices
  }
  return filter(out, 3500, 'lp')
}
// Seamless: built a bit long and cross-faded end into start.
S['hub-crowd-loop'] = () => {
  const L = 16, X = 2
  const b = buf(L + X)
  const env = () => 1
  mix(b, crowd(L + X, env), 0, 0.9, -0.25)
  mix(b, crowd(L + X, env), 0, 0.9, 0.25)
  // Now and then a laugh-ish burst or a far-off car horn.
  for (const at of [3.1, 9.4, 13.2]) mix(b, filter(noise(0.6, (t) => (0.5 + 0.5 * Math.sin(TAU * 7 * t)) * swell(0.05, 0.3, 0.25)(t), 'pink'), 900, 'bp', 3), at, 0.25, rr(-0.6, 0.6))
  mix(b, filter(tone(0.35, 415, adsr(0.02, 0.28, 0.05), 'square'), 1200, 'lp'), 6.5, 0.05, 0.7)
  const w = reverb(b, 0.35, 1.6, 0.6)
  const out = [new Float32Array(L * SR), new Float32Array(L * SR)]
  const XN = X * SR
  for (let ch = 0; ch < 2; ch++) {
    for (let i = 0; i < L * SR; i++) out[ch][i] = w[ch][i + XN]
    // The first X seconds of the loop blend in the tail past its end.
    for (let i = 0; i < XN; i++) {
      const k = i / XN
      out[ch][i] = w[ch][i + L * SR] * (1 - k) + w[ch][i + XN] * k
    }
  }
  let m = 1e-9
  for (const ch of out) for (const v of ch) m = Math.max(m, Math.abs(v))
  for (const ch of out) for (let i = 0; i < ch.length; i++) ch[i] = (ch[i] / m) * 0.1
  return out
}

// A loop of L seconds from w, L + X long: its last X seconds cross-faded into its start, so it runs
// round with no seam. Peak 0.1 (they sit well under everything).
function looped(w, L, X) {
  const out = [new Float32Array(L * SR), new Float32Array(L * SR)]
  const XN = X * SR
  // (out runs on from its last sample, w[L], into its first, which is w[L] fading into w[0].)
  for (let ch = 0; ch < 2; ch++) {
    for (let i = 0; i < L * SR; i++) out[ch][i] = w[ch][i]
    for (let i = 0; i < XN; i++) {
      const k = i / XN
      out[ch][i] = w[ch][i + L * SR] * (1 - k) + w[ch][i] * k
    }
  }
  let m = 1e-9
  for (const ch of out) for (const v of ch) m = Math.max(m, Math.abs(v))
  for (const ch of out) for (let i = 0; i < ch.length; i++) ch[i] = (ch[i] / m) * 0.1
  return out
}

// The Catacombs' Inferno Gate: a cavern over a lake of lava. A deep, slow rumble under
// everything, the lava's thick bubbles rising and popping now and then, and a soft crackle of
// cooling crust, all well down and warm (Kegan, 2026-12-14: soft, background, no harsh highs,
// nothing clicky). Seamless: built a bit long and cross-faded end into start, like the crowd.
S['inferno-loop'] = () => {
  const L = 24, X = 3
  const b = buf(L + X)
  // The rumble: brown noise kept low, breathing slowly.
  for (const pan of [-0.35, 0.35]) {
    const ph = rand() * TAU
    const r = filter(filter(noise(L + X, (t) => 0.75 + 0.25 * Math.sin(TAU * 0.07 * t + ph), 'brown'), 110, 'lp'), 30, 'hp')
    mix(b, r, 0, 1.2, pan)
  }
  // The roar of the heat: a little pink noise round 250 Hz, swelling and easing.
  mix(b, filter(noise(L + X, (t) => 0.5 + 0.5 * Math.sin(TAU * 0.045 * t), 'pink'), 260, 'bp', 0.8), 0, 0.22, 0)
  // Lava bubbles: a low, rounded blub rising in pitch, each eased in and out (no clicks).
  for (let i = 0; i < 11; i++) {
    const sec = rr(0.22, 0.4)
    const f0 = rr(55, 80)
    const blub = filter(tone(sec, (t) => f0 * (1 + 1.2 * (t / sec) ** 2), swell(sec * 0.25, sec * 0.25, sec * 0.5)), 420, 'lp')
    mix(b, blub, rr(0.5, L + X - 1), rr(0.18, 0.3), rr(-0.7, 0.7))
  }
  // Cooling crust: sparse, soft ticks of band-limited noise, rounded off and kept quiet.
  for (let i = 0; i < 60; i++) {
    const tick = filter(filter(noise(0.05, swell(0.004, 0, 0.04), 'pink'), rr(900, 1800), 'bp', 1.2), 2400, 'lp')
    mix(b, tick, rr(0, L + X - 0.1), rr(0.025, 0.06), rr(-0.9, 0.9))
  }
  return looped(reverb(b, 0.4, 1.8, 0.7), L, X)
}

// The tornado (client/Storms): the far-off freight train people tell of. A deep roar that turns
// over slowly as it spins, a soft rush of wind on top and now and then a low moan in it, all dulled
// and warm (Kegan: soft, in the background, clean).
S['tornado-loop'] = () => {
  const L = 20, X = 3
  const b = buf(L + X)
  // The roar: brown noise, each side turning over at its own pace.
  for (const [pan, rate] of [[-0.4, 0.5], [0.4, 0.35]]) {
    const ph = rand() * TAU
    mix(b, filter(filter(noise(L + X, (t) => 0.8 + 0.2 * Math.sin(TAU * rate * t + ph), 'brown'), 170, 'lp'), 35, 'hp'), 0, 1, pan)
  }
  // The body, so small speakers carry it: pink noise round 300 Hz.
  mix(b, filter(noise(L + X, (t) => 0.7 + 0.3 * Math.sin(TAU * 0.2 * t), 'pink'), 300, 'bp', 0.7), 0, 0.5, 0)
  // The rush of the wind, sweeping gently up and down.
  for (const [pan, rate, f0] of [[-0.6, 0.1, 520], [0.6, 0.15, 640]]) {
    const ph = rand() * TAU
    const rush = filter(noise(L + X, (t) => 0.55 + 0.45 * Math.sin(TAU * rate * t + ph), 'pink'), (t) => f0 * (1 + 0.3 * Math.sin(TAU * rate * t + ph)), 'bp', 1.1)
    mix(b, filter(rush, 1400, 'lp'), 0, 0.28, pan)
  }
  // The moan: a low, slow note, barely there.
  mix(b, filter(noise(L + X, (t) => Math.max(0, Math.sin(TAU * 0.1 * t)) ** 2, 'pink'), (t) => 190 + 30 * Math.sin(TAU * 0.05 * t), 'bp', 6), 0, 0.3, 0.1)
  return looped(reverb(b, 0.3, 1.6, 0.7), L, X)
}

// New Year's Eve fireworks (shared/Fireworks, client/Fireworks). Kegan's sound rules: soft, in the
// background, warm and clean, never the focus; so booms are far-off, low and rounded (no click
// on the front), crackle is quiet and dulled, and the launch is a hush rather than a whistle.
S['firework-boom'] = () => {
  const b = buf(4)
  // The body: a low sine falling away, with no click on the front (each voice runs until it has
  // died right away, so nothing is cut off with a click).
  mix(b, tone(3, (t) => 38 + 70 * Math.exp(-t / 0.06), perc(0.006, 0.42)), 0, 0.9)
  // The air: a soft brown-noise puff and a long low rumble rolling off.
  mix(b, filter(noise(1.6, perc(0.008, 0.18), 'brown'), 700, 'lp'), 0, 0.7, -0.1)
  mix(b, filter(noise(3.9, perc(0.08, 0.6), 'brown'), 240, 'lp'), 0.04, 0.8, 0.1)
  return finish(reverb(b, 0.35, 1.6, 0.6), -24)
}
S['firework-crackle'] = () => {
  const b = buf(2)
  // Tiny pops thinning out, each with a soft front, dulled so none of them is sharp.
  for (let i = 0; i < 70; i++) {
    const at = 1.5 * Math.pow(rand(), 1.6)
    const pop = filter(noise(0.05, perc(0.0025, 0.005)), rr(1200, 2600), 'bp', 1.4)
    mix(b, pop, at, rr(0.25, 0.6) * (1 - at / 1.8), rr(-0.7, 0.7))
  }
  const warm = [filter(filter(b[0], 3000, 'lp'), 3000, 'lp'), filter(filter(b[1], 3000, 'lp'), 3000, 'lp')]
  return finish(reverb(warm, 0.3, 1.3, 0.5), -33)
}
S['firework-launch'] = () => {
  const b = buf(1.4)
  // A soft "thoomp" from the tube, then a hush rising away.
  mix(b, tone(0.35, (t) => 55 + 60 * Math.exp(-t / 0.04), perc(0.005, 0.09)), 0, 0.6)
  mix(b, whoosh(1.1, 300, 1300, 1.6, swell(0.25, 0.1, 0.75)), 0.05, 0.5)
  const warm = [filter(b[0], 3000, 'lp'), filter(b[1], 3000, 'lp')]
  return finish(reverb(warm, 0.25, 1.2), -34)
}
S['newyear-tick'] = () => {
  const b = buf(0.7)
  // The countdown's beat: a warm wooden knock with a little ring.
  mix(b, fm(0.6, midi(67), { ratio: 4, index: 1.2, decay: 0.12, idx: 0.012, attack: 0.003 }), 0, 0.5)
  mix(b, thump(0.25, 140, 70, 0.06, 0), 0, 0.35)
  return finish(reverb(b, 0.2), -27)
}
S['newyear-cheer'] = () => {
  const b = buf(3.4)
  // Midnight: a bright bell arpeggio over a warm chord and a soft cymbal swell.
  cymbal(b, 0, 0.3, 2, 0.1)
  bells(b, 0, [72, 76, 79, 84, 88], 0.09, { g: 0.26, ratio: 3.5, index: 2, decay: 0.6 })
  for (const n of [60, 64, 67, 72]) mix(b, brass(2.6, midi(n), adsr(0.08, 1.4, 1.1), { voices: 3, bright: 3, warm: 1.5 }), 0.05, 0.1, (n - 66) / 12)
  glints(b, 0.3, 1.8, 18, { g: 0.08, hi: 100 })
  // Warm, lo-fi: no hiss up top.
  const warm = [filter(filter(b[0], 6500, 'lp'), 6500, 'lp'), filter(filter(b[1], 6500, 'lp'), 6500, 'lp')]
  return finish(reverb(warm, 0.35, 1.4), -21)
}

// Fishing (client/Fishing): soft and watery, under the music, never sharp.
// A water bubble: a sine gliding up fast as it fades (the "bloop" of a plop).
function bubble(sec, f0, rise, decay) {
  return tone(sec, (t) => f0 * (1 + rise * Math.min(t, sec) / sec), perc(0.003, decay))
}
S['fish-cast'] = () => {
  const b = buf(0.7)
  // The rod's swish, then the line paying out (a soft, fast purr of the reel).
  mix(b, filter(whoosh(0.32, 500, 1800, 1.1, swell(0.1, 0, 0.22)), 3000, 'lp'), 0, 0.8, -0.1)
  const purr = filter(noise(0.4, adsr(0.03, 0.25, 0.12), 'pink'), (t) => 900 + 300 * Math.sin(TAU * 38 * t), 'bp', 1.6)
  mix(b, purr, 0.12, 0.35, 0.1)
  return finish(reverb(b, 0.18, 0.8), -30)
}
S['fish-plop'] = () => {
  const b = buf(0.6)
  // The bobber landing: a round plop and a few little drips after it.
  mix(b, bubble(0.18, 260, 1.6, 0.05), 0, 0.7)
  mix(b, filter(noise(0.12, perc(0.002, 0.03), 'pink'), 1400, 'lp'), 0, 0.35)
  for (let i = 0; i < 3; i++) mix(b, bubble(0.08, rr(700, 1000), 0.8, 0.02), 0.1 + i * rr(0.05, 0.08), 0.18, rr(-0.4, 0.4))
  return finish(reverb(b, 0.2, 0.7), -28)
}
S['fish-bite'] = () => {
  const b = buf(0.8)
  // A tug on the bobber: two quick bloops and a soft wooden blip, so you look up.
  mix(b, bubble(0.14, 330, 1.3, 0.04), 0, 0.7, -0.15)
  mix(b, bubble(0.14, 390, 1.3, 0.04), 0.13, 0.7, 0.15)
  marimba(b, 0.02, [79, 84], 0.13, 0.22, 0.18)
  const warm = [filter(b[0], 5000, 'lp'), filter(b[1], 5000, 'lp')]
  return finish(reverb(warm, 0.22, 0.8), -24)
}
S['fish-hook'] = () => {
  const b = buf(0.6)
  // Hooked: a short soft ratchet of the reel and a low pluck of the taut line.
  for (let i = 0; i < 9; i++) mix(b, filter(noise(0.012, perc(0.0008, 0.003)), rr(1600, 2200), 'bp', 2.2), i * 0.03, 0.32 * (1 - i / 12), 0.1)
  mix(b, fm(0.5, midi(50), { ratio: 1, index: 1.2, decay: 0.15, idx: 0.03 }), 0, 0.35, -0.1)
  const warm = [filter(b[0], 4500, 'lp'), filter(b[1], 4500, 'lp')]
  return finish(reverb(warm, 0.15, 0.7), -27)
}
S['fish-splash'] = () => {
  const b = buf(1.0)
  // The fish out of the water: a soft splash, then drips falling back.
  mix(b, filter(noise(0.4, perc(0.004, 0.09), 'pink'), (t) => 2600 - 1800 * Math.min(1, t / 0.3), 'lp', 0.8), 0, 0.8)
  mix(b, bubble(0.16, 180, 1.4, 0.05), 0, 0.4)
  for (let i = 0; i < 7; i++) mix(b, bubble(0.07, rr(650, 1200), 0.9, 0.018), 0.15 + rand() * 0.5, rr(0.08, 0.18), rr(-0.6, 0.6))
  const warm = [filter(b[0], 5000, 'lp'), filter(b[1], 5000, 'lp')]
  return finish(reverb(warm, 0.25, 0.9), -25)
}

// Blackgull Prison (client/Prison*): iron, brick and the sea, all soft and a room away.
S['foghorn'] = () => {
  const b = buf(8.4)
  // Two deep notes a fifth apart leaning into each other, breath in the pipe, and the cliffs giving it back.
  const env = swell(0.9, 4.6, 1.7)
  const glide = (f) => (t) => f * (1 - 0.05 * Math.exp(-t / 0.35) - 0.035 * Math.max(0, t - 5.2) / 2)
  for (const [f, g, pan] of [[73.4, 0.5, -0.1], [110.4, 0.34, 0.12], [146.6, 0.16, 0], [55, 0.3, 0]]) {
    mix(b, filter(tone(7.4, glide(f), env, 'saw', { vib: 0.002, vibRate: 3.1 }), 380, 'lp', 0.7), 0, g, pan)
    mix(b, tone(7.4, glide(f * 1.004), env, 'sine'), 0, g * 0.6, -pan)
  }
  mix(b, filter(noise(7.2, env, 'pink'), 420, 'lp'), 0, 0.1)
  const warm = [filter(b[0], 1100, 'lp'), filter(b[1], 1100, 'lp')]
  return finish(reverb(warm, 0.42, 1.8), -25)
}
S['pipe-knock'] = () => {
  const b = buf(0.75)
  // A spoon's back on an old iron pipe, through a wall.
  mix(b, fm(0.6, 392, { ratio: 2.76, index: 1.3, decay: 0.11, idx: 0.03, attack: 0.002 }), 0, 0.5)
  mix(b, tone(0.5, 214, perc(0.002, 0.13)), 0, 0.42)
  mix(b, thump(0.14, 170, 95, 0.03, 0), 0, 0.4)
  const warm = [filter(b[0], 2600, 'lp'), filter(b[1], 2600, 'lp')]
  return finish(reverb(warm, 0.26, 1), -25)
}
S['prison-spoon'] = () => {
  const b = buf(1)
  // Two scrapes of a spoon in old mortar, and the crumbs falling.
  for (const [at, g] of [[0, 1], [0.34, 0.85]]) {
    mix(b, filter(noise(0.26, swell(0.07, 0.03, 0.14), 'pink'), (t) => 1100 + 900 * Math.min(1, t / 0.2), 'bp', 1.3), at, 0.7 * g, at ? 0.15 : -0.15)
  }
  for (let i = 0; i < 9; i++) mix(b, thump(0.05, rr(260, 420), rr(150, 220), 0.012, 0), 0.3 + rand() * 0.5, rr(0.05, 0.14), rr(-0.5, 0.5))
  const warm = [filter(b[0], 3000, 'lp'), filter(b[1], 3000, 'lp')]
  return finish(reverb(warm, 0.16, 0.7), -28)
}
S['prison-gate'] = () => {
  const b = buf(1.3)
  // A steel shutter running in its rails, then home.
  for (let i = 0; i < 9; i++) mix(b, fm(0.12, 180 + i * 6, { ratio: 1.8, index: 0.9, decay: 0.03, idx: 0.02, attack: 0.002 }), i * 0.042, 0.16, rr(-0.2, 0.2))
  mix(b, filter(noise(0.45, swell(0.08, 0.2, 0.17), 'pink'), 620, 'lp'), 0, 0.4)
  mix(b, thump(0.4, 105, 52, 0.1, 0), 0.4, 0.75)
  mix(b, fm(0.7, 146, { ratio: 2.4, index: 1, decay: 0.16, idx: 0.03, attack: 0.002 }), 0.4, 0.22)
  const warm = [filter(b[0], 2200, 'lp'), filter(b[1], 2200, 'lp')]
  return finish(reverb(warm, 0.3, 1.2), -26)
}
S['prison-ratchet'] = () => {
  const b = buf(0.9)
  // Seven clicks of a ratchet, and the bolt biting.
  for (let i = 0; i < 7; i++) mix(b, filter(noise(0.018, perc(0.001, 0.004)), 1500 + i * 40, 'bp', 2), i * 0.055, 0.42, 0.1)
  mix(b, thump(0.2, 190, 95, 0.05, 0), 0.42, 0.55)
  mix(b, fm(0.4, 330, { ratio: 2, index: 0.8, decay: 0.09, idx: 0.02, attack: 0.002 }), 0.42, 0.2)
  const warm = [filter(b[0], 3200, 'lp'), filter(b[1], 3200, 'lp')]
  return finish(reverb(warm, 0.18, 0.7), -27)
}
S['prison-start'] = () => {
  const b = buf(3)
  // The starter turns over, she catches, and settles to a low idle.
  for (let i = 0; i < 5; i++) mix(b, filter(noise(0.1, swell(0.03, 0.02, 0.05), 'pink'), 480, 'bp', 1.2), i * 0.13, 0.5)
  const hum = (t) => (t < 0.25 ? 48 + 190 * t : 95.5 - 40 * Math.min(1, (t - 0.25) / 0.8))
  const env = swell(0.12, 1.1, 1.1)
  mix(b, filter(tone(2.3, hum, env, 'saw', { vib: 0.012, vibRate: 11 }), 340, 'lp', 0.8), 0.62, 0.55, -0.05)
  mix(b, tone(2.3, (t) => hum(t) * 2, env, 'sine', { vib: 0.012, vibRate: 11 }), 0.62, 0.22, 0.05)
  const warm = [filter(b[0], 1500, 'lp'), filter(b[1], 1500, 'lp')]
  return finish(reverb(warm, 0.16, 0.9), -25)
}

// Canary Deep, the mine (client/Mine*): old iron, timber and stone, warm and far down.
// A canary three rooms away: short warbles, a rising call and a slow trill, rounded off so nothing's shrill.
S['canary-song'] = () => {
  const b = buf(3)
  const note = (at, dur, f0, f1, g, vib = 0, rate = 0) => mix(b, tone(dur, (t) => f0 + (f1 - f0) * (t / dur) + vib * Math.sin(TAU * rate * t), swell(dur * 0.25, dur * 0.35, dur * 0.4)), at, g, 0.1)
  note(0.05, 0.16, 1500, 1850, 0.3)
  note(0.26, 0.14, 1850, 1600, 0.26)
  note(0.44, 0.2, 1600, 2050, 0.3)
  for (let i = 0; i < 7; i++) note(0.74 + i * 0.085, 0.075, 1950 - i * 22, 1780 - i * 22, 0.24 - i * 0.012)
  note(1.44, 0.42, 1500, 1690, 0.24, 26, 13)
  const warm = [filter(b[0], 2700, 'lp'), filter(b[1], 2700, 'lp')]
  return finish(reverb(warm, 0.42, 1.8), -28)
}
// Iron wheels on old rails, under the cart: a low roll, the timbers' hum and a soft double knock over each joint.
S['cart-roll-loop'] = () => {
  const L = 8, X = 2
  const b = buf(L + X)
  for (const pan of [-0.4, 0.4]) {
    const ph = rand() * TAU
    mix(b, filter(filter(noise(L + X, (t) => 0.8 + 0.2 * Math.sin(TAU * 0.5 * t + ph), 'brown'), 260, 'lp'), 45, 'hp'), 0, 0.95, pan)
  }
  mix(b, filter(noise(L + X, (t) => 0.75 + 0.25 * Math.sin(TAU * 0.25 * t), 'pink'), 420, 'bp', 0.8), 0, 0.3, 0)
  for (let i = 0; i < (L + X) * 2 - 1; i++) {
    const at = i * 0.5 + 0.04
    mix(b, thump(0.16, 135, 78, 0.032, 0), at, 0.34, -0.15)
    mix(b, thump(0.16, 122, 72, 0.032, 0), at + 0.13, 0.26, 0.15)
  }
  const warm = [filter(b[0], 1500, 'lp'), filter(b[1], 1500, 'lp')]
  return looped(reverb(warm, 0.2, 1.1, 0.6), L, X)
}
// The tipped cart set rolling: a shove, the wheels gathering, on down to the boards.
S['cart-roll'] = () => {
  const b = buf(2.6)
  mix(b, thump(0.3, 110, 60, 0.07, 0), 0, 0.5)
  mix(b, filter(noise(2.2, swell(1.1, 0.7, 0.4), 'brown'), (t) => 180 + 130 * Math.min(1, t / 1.8), 'lp'), 0, 0.9)
  let at = 0.3, gap = 0.42
  while (at < 2) {
    mix(b, thump(0.14, 135, 78, 0.03, 0), at, 0.3, -0.1)
    at += gap
    gap = Math.max(0.16, gap * 0.8)
  }
  const warm = [filter(b[0], 1500, 'lp'), filter(b[1], 1500, 'lp')]
  return finish(reverb(warm, 0.2, 1), -26)
}
// A points lever thrown: the handle over, the rail home.
S['mine-switch'] = () => {
  const b = buf(0.8)
  mix(b, filter(noise(0.09, swell(0.03, 0.01, 0.05), 'pink'), 900, 'bp', 1.2), 0, 0.35)
  mix(b, thump(0.24, 175, 92, 0.05, 0), 0.08, 0.6)
  mix(b, fm(0.5, 294, { ratio: 2.4, index: 0.9, decay: 0.1, idx: 0.03, attack: 0.002 }), 0.08, 0.24)
  const warm = [filter(b[0], 2400, 'lp'), filter(b[1], 2400, 'lp')]
  return finish(reverb(warm, 0.26, 1.1), -27)
}
// Gems shaken out of the rock: crumbs, then soft glassy notes.
S['mine-gems'] = () => {
  const b = buf(1.9)
  for (let i = 0; i < 8; i++) mix(b, thump(0.06, rr(240, 380), rr(130, 200), 0.014, 0), rand() * 0.3, rr(0.08, 0.2), rr(-0.5, 0.5))
  bells(b, 0.12, [76, 79, 83, 88, 91], 0.085, { g: 0.26, ratio: 2.01, index: 0.9, decay: 0.26, spread: 0.4 })
  glints(b, 0.4, 0.7, 6, { lo: 84, hi: 96, g: 0.07, decay: 0.12 })
  const warm = [filter(b[0], 3800, 'lp'), filter(b[1], 3800, 'lp')]
  return finish(reverb(warm, 0.3, 1.3), -26)
}
// A lantern lit: the match's breath, the flame taking, the glass set down.
S['mine-lantern'] = () => {
  const b = buf(0.9)
  mix(b, filter(noise(0.4, swell(0.07, 0.05, 0.27), 'pink'), (t) => 700 + 900 * Math.exp(-t / 0.12), 'bp', 0.9), 0, 0.55)
  mix(b, tone(0.6, (t) => 150 + 50 * Math.min(1, t / 0.2), swell(0.12, 0.06, 0.35)), 0.06, 0.28)
  mix(b, fm(0.4, 698, { ratio: 2.01, index: 0.6, decay: 0.09, idx: 0.03, attack: 0.002 }), 0.3, 0.12)
  const warm = [filter(b[0], 2800, 'lp'), filter(b[1], 2800, 'lp')]
  return finish(reverb(warm, 0.22, 0.9), -28)
}
// The cart hopped over a gap: up on its springs, and back on the rails.
S['mine-hop'] = () => {
  const b = buf(0.9)
  mix(b, whoosh(0.34, 320, 760, 1), 0, 0.3)
  mix(b, tone(0.3, (t) => 130 + 190 * (t / 0.3), swell(0.08, 0.05, 0.16)), 0, 0.22)
  mix(b, thump(0.28, 125, 62, 0.07, 0), 0.4, 0.6)
  mix(b, thump(0.2, 140, 80, 0.04, 0), 0.47, 0.35)
  const warm = [filter(b[0], 2200, 'lp'), filter(b[1], 2200, 'lp')]
  return finish(reverb(warm, 0.18, 0.9), -27)
}
// Steam let go: a long soft breath.
S['mine-hiss'] = () => {
  const b = buf(1.5)
  mix(b, filter(noise(1.3, swell(0.12, 0.2, 0.95), 'pink'), (t) => 2100 - 900 * Math.min(1, t / 1), 'bp', 0.7), 0, 0.6, -0.15)
  mix(b, filter(noise(1.3, swell(0.18, 0.2, 0.9), 'pink'), 620, 'lp'), 0, 0.4, 0.15)
  const warm = [filter(b[0], 3200, 'lp'), filter(b[1], 3200, 'lp')]
  return finish(reverb(warm, 0.22, 1), -29)
}
// A winch taking up its chain: soft ratchet clicks over a low turning.
S['mine-winch'] = () => {
  const b = buf(1.6)
  for (let i = 0; i < 10; i++) {
    mix(b, thump(0.09, 230, 140, 0.018, 0), i * 0.115 + 0.02, 0.32, i % 2 ? 0.12 : -0.12)
    mix(b, fm(0.12, 330 + (i % 3) * 14, { ratio: 1.9, index: 0.6, decay: 0.022, idx: 0.02, attack: 0.002 }), i * 0.115 + 0.02, 0.08)
  }
  mix(b, filter(noise(1.35, swell(0.2, 0.7, 0.45), 'brown'), 300, 'lp'), 0, 0.6)
  const warm = [filter(b[0], 2000, 'lp'), filter(b[1], 2000, 'lp')]
  return finish(reverb(warm, 0.22, 1), -28)
}
// Boards giving way, or a cart into sand: timber, then rubble settling. No crack on the front.
S['mine-crash'] = () => {
  const b = buf(2)
  mix(b, thump(0.6, 98, 44, 0.15, 0), 0, 0.85)
  mix(b, filter(noise(0.5, perc(0.008, 0.1), 'pink'), 820, 'lp'), 0, 0.6)
  for (let i = 0; i < 5; i++) mix(b, thump(0.18, rr(170, 260), rr(90, 130), 0.035, 0), 0.04 + i * 0.06 + rand() * 0.03, 0.34, rr(-0.5, 0.5))
  for (let i = 0; i < 16; i++) mix(b, thump(0.07, rr(180, 340), rr(100, 180), 0.016, 0), 0.35 + rand() ** 1.5 * 1.1, rr(0.05, 0.15), rr(-0.7, 0.7))
  const warm = [filter(b[0], 1900, 'lp'), filter(b[1], 1900, 'lp')]
  return finish(reverb(warm, 0.3, 1.3), -25)
}
// A stamp hammer coming down on its block.
S['mine-stamp'] = () => {
  const b = buf(0.9)
  mix(b, thump(0.45, 92, 46, 0.12, 0), 0, 0.9)
  mix(b, fm(0.5, 164, { ratio: 2.4, index: 0.8, decay: 0.1, idx: 0.02, attack: 0.003 }), 0, 0.2)
  const warm = [filter(b[0], 1500, 'lp'), filter(b[1], 1500, 'lp')]
  return finish(reverb(warm, 0.26, 1.2), -26)
}
// Bats off a ceiling: a crowd of soft wings going over, left to right.
S['mine-bats'] = () => {
  const b = buf(2.4)
  for (let k = 0; k < 9; k++) {
    const at = rand() * 0.7, rate = rr(0.07, 0.1), n = 10
    for (let i = 0; i < n; i++) mix(b, filter(noise(0.07, swell(0.02, 0.005, 0.045), 'pink'), rr(420, 760), 'bp', 1.1), at + i * rate, 0.2 * Math.sin((Math.PI * (i + 0.5)) / n), -0.7 + (1.4 * (at + i * rate)) / 1.7)
  }
  const warm = [filter(b[0], 1800, 'lp'), filter(b[1], 1800, 'lp')]
  return finish(reverb(warm, 0.3, 1.3), -28)
}
// The roof working behind you: a long low roll with stones in it.
S['mine-rumble'] = () => {
  const b = buf(3)
  mix(b, filter(noise(2.7, swell(0.7, 0.7, 1.3), 'brown'), 190, 'lp'), 0, 1, -0.15)
  mix(b, filter(noise(2.7, swell(0.8, 0.6, 1.3), 'pink'), 330, 'bp', 0.8), 0, 0.25, 0.2)
  for (let i = 0; i < 10; i++) mix(b, thump(0.2, rr(110, 180), rr(60, 90), 0.04, 0), 0.4 + rand() * 1.6, rr(0.08, 0.2), rr(-0.7, 0.7))
  const warm = [filter(b[0], 1000, 'lp'), filter(b[1], 1000, 'lp')]
  return finish(reverb(warm, 0.3, 1.5), -26)
}

// ── Write ────────────────────────────────────────────────────────────────────────────────────
function write(b, file) {
  const n = b[0].length
  const pcm = Buffer.alloc(n * 8)
  for (let i = 0; i < n; i++) {
    pcm.writeFloatLE(Math.max(-1, Math.min(1, b[0][i])), i * 8)
    pcm.writeFloatLE(Math.max(-1, Math.min(1, b[1][i])), i * 8 + 4)
  }
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ac', '2', '-ar', String(SR), '-i', '-', '-map_metadata', '-1', '-c:a', 'libmp3lame', '-b:a', '192k', file], { input: pcm, maxBuffer: 1 << 30 })
}

const arg = process.argv[2]
if (!arg) {
  console.error('usage: node tools/audio/synth.mjs <recordings folder> [name...]')
  process.exit(1)
}
const only = process.argv.slice(3)
// (Those in STORM, PRISON and MINE go to storm/, prison/ and mine/, sprites of their own: a new sound in features/ re-uploads all of it,
// and while that upload waits every feature is silent.)
const STORM = new Set(['tornado-loop'])
const PRISON = new Set(['foghorn', 'pipe-knock', 'prison-spoon', 'prison-gate', 'prison-ratchet', 'prison-start'])
const MINE = new Set(['canary-song', 'cart-roll-loop', 'cart-roll', 'mine-switch', 'mine-gems', 'mine-lantern', 'mine-hop', 'mine-hiss', 'mine-winch', 'mine-crash', 'mine-stamp', 'mine-bats', 'mine-rumble'])
const folder = (name) => join(resolve(arg), MINE.has(name) ? 'mine' : STORM.has(name) ? 'storm' : PRISON.has(name) ? 'prison' : 'features')
for (const [name, make] of Object.entries(S)) {
  if (only.length && !only.includes(name)) continue
  // Each sound has its own seed, so changing one doesn't change the others.
  seed = [...name].reduce((h, c) => (h * 31 + c.charCodeAt(0)) >>> 0, 7)
  const b = make()
  mkdirSync(folder(name), { recursive: true })
  write(b, join(folder(name), `${name}.mp3`))
  console.log(`${name}  ${len(b).toFixed(2)} s`)
}
