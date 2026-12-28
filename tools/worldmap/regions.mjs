// Draws the maps of the lands past the world's edges (shared/MapRegions: the Sundown Badlands,
// Snowcrest Peaks, Mango Key) for the Warp menu, in the world map's own look: the ground shaded by
// its hills, the roads, and everything standing on it seen from above. Sampled from the game's own
// shared modules (tools/worldmap/regions.luau). Used by tools/worldmap/build.mjs.

import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { sample } from './sample.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')

export const REGIONS = ['desert', 'snow', 'island']
// Sampled at SW x SH, drawn at twice that, shrunk to W x H (Roblox's largest picture is 1024).
const SW = 1020
const SH = 816
const W = 1020
const H = 816
const K = 2

const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)]
// What the ground's made of, bright and clean (tools/worldmap/build.mjs's colours for the same).
const COL = {
  desert: { Sand: '#ecc98c', Limestone: '#dfb87c', Sandstone: '#cf7d50', Salt: '#f8f4ea', Asphalt: '#dfb87c', Mud: '#c08a55', Rock: '#c98a63', Slate: '#b9714b' },
  snow: { Snow: '#f3f8fd', Asphalt: '#e4edf5', Ice: '#a9dcf3', Glacier: '#c3e6f7', Rock: '#c9d3dd', Slate: '#b9c4d0' },
  island: { Water: '#4fb6e3', Sand: '#f3dfa8', Grass: '#8ccc6b', LeafyGrass: '#74b956', Ground: '#a98c62', Asphalt: '#8ccc6b', Rock: '#a69f95', Basalt: '#7b6a63', CrackedLava: '#ff8a3c', Mud: '#c08a55', Slate: '#8c877f', Pavement: '#e0dccf', Concrete: '#cfd3d6' },
}

function blur(src, w, h, r) {
  const tmp = new Float32Array(w * h)
  const out = new Float32Array(w * h)
  for (let j = 0; j < h; j++) {
    let acc = 0
    for (let i = -r; i <= r; i++) acc += src[j * w + Math.min(w - 1, Math.max(0, i))]
    for (let i = 0; i < w; i++) {
      tmp[j * w + i] = acc / (2 * r + 1)
      acc += src[j * w + Math.min(w - 1, i + r + 1)] - src[j * w + Math.max(0, i - r)]
    }
  }
  for (let i = 0; i < w; i++) {
    let acc = 0
    for (let j = -r; j <= r; j++) acc += tmp[Math.min(h - 1, Math.max(0, j)) * w + i]
    for (let j = 0; j < h; j++) {
      out[j * w + i] = acc / (2 * r + 1)
      acc += tmp[Math.min(h - 1, j + r + 1) * w + i] - tmp[Math.max(0, j - r) * w + i]
    }
  }
  return out
}

function ground(id, d) {
  const n = SW * SH
  const col = Object.fromEntries(Object.entries(COL[id]).map(([k, v]) => [k, hex(v)]))
  for (const name of d.names) if (!col[name]) throw new Error(`regions.mjs: no colour for ${id}'s ${name}`)
  const raw = Float32Array.from(d.heights)
  const soft = blur(blur(raw, SW, SH, 2), SW, SH, 2)
  const L = [-0.55, -0.6, 0.58]
  const LN = Math.hypot(...L)
  const rgba = Buffer.alloc(n * 4)
  // (Mountains and mesas rise far more than a map's hills: how much the slopes are shaded.)
  const EX = id === 'desert' ? 1.5 : id === 'snow' ? 0.9 : 1.3
  for (let j = 0; j < SH; j++) {
    for (let i = 0; i < SW; i++) {
      const k = j * SW + i
      const name = d.names[d.mats[k] - 1]
      let c = col[name]
      let shade = 1
      if (name === 'Water') {
        // Pale over the sand by the shore, deepening out to sea.
        const depth = Math.min(1, Math.max(0, -d.heights[k] / 30))
        c = [[122, 214, 232], [79, 182, 227], [46, 142, 205]]
        const t = depth * 2
        const [a, b] = t < 1 ? [c[0], c[1]] : [c[1], c[2]]
        c = a.map((v, q) => v + (b[q] - v) * (t < 1 ? t : t - 1))
      } else {
        const hx = (soft[j * SW + Math.min(i + 1, SW - 1)] - soft[j * SW + Math.max(i - 1, 0)]) / (2 * d.step)
        const hy = (soft[Math.min(j + 1, SH - 1) * SW + i] - soft[Math.max(j - 1, 0) * SW + i]) / (2 * d.step)
        const nn = Math.hypot(hx * EX, hy * EX, 1)
        const lit = (-hx * EX * L[0] - hy * EX * L[1] + L[2]) / (nn * LN) - L[2] / LN
        shade = Math.min(1.12, Math.max(id === 'snow' ? 0.84 : 0.72, 1 + lit * (id === 'snow' ? 0.5 : 0.85)))
      }
      const o = k * 4
      for (let q = 0; q < 3; q++) {
        // (Snow's shadows are blue.)
        const s = id === 'snow' && shade < 1 ? 1 - (1 - shade) * [1.15, 0.9, 0.5][q] : shade
        rgba[o + q] = Math.max(0, Math.min(255, c[q] * s))
      }
      const a = d.shows[k] / 100
      rgba[o + 3] = Math.round(255 * a * a * (3 - 2 * a))
    }
  }
  return rgba
}

function over(id, d) {
  const DW = SW * K
  const DH = SH * K
  const f = (n) => (n * K).toFixed(1)
  const path = (flat) => {
    let s = 'M'
    for (let q = 0; q < flat.length; q += 2) s += `${q ? 'L' : ''}${f(flat[q])},${f(flat[q + 1])}`
    return s
  }
  const svg = [`<svg xmlns="http://www.w3.org/2000/svg" width="${DW}" height="${DH}" viewBox="0 0 ${DW} ${DH}">`]
  // The roads, as the world map draws them.
  const w = Math.max(7, (28 / d.step) * K * 1.15)
  // (On the snow, ploughed grey: white on white was lost.)
  const inks = id === 'snow' ? [['#ffffff', w + 5, 1], ['#8b9bad', w, 1]] : [['#6d6a62', w + 4, 0.55], ['#fffaf0', w, 1]]
  for (const [stroke, wide, op] of inks) {
    for (const r of d.roads) svg.push(`<path d="${path(r)}" fill="none" stroke="${stroke}" stroke-opacity="${op}" stroke-width="${wide.toFixed(1)}" stroke-linejoin="round" stroke-linecap="round"/>`)
  }
  // Everything on it, lowest first, each tall thing with its shadow falling down and to the right.
  const light = (h, up) => {
    const c = hex(h)
    const t = 0.16 + Math.min(0.08, up / 400)
    return `rgb(${c.map((v) => Math.round(v + (255 - v) * t)).join(',')})`
  }
  for (const [shape, colour, up, ...at] of d.pieces) {
    // (The roads' own paving is under their line.)
    const off = up > 4 ? Math.min(9, 1 + (up / d.step) * 0.45) : 0
    if (shape === 'o') {
      const [x, y, r] = at
      if (off) svg.push(`<circle cx="${(x * K + off * 0.7).toFixed(1)}" cy="${(y * K + off).toFixed(1)}" r="${f(r)}" fill="#1d2633" opacity="0.2"/>`)
      svg.push(`<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${light(colour, up)}"/>`)
    } else {
      if (off) svg.push(`<path d="${path(at)}Z" transform="translate(${(off * 0.7).toFixed(1)},${off.toFixed(1)})" fill="#1d2633" opacity="0.2"/>`)
      svg.push(`<path d="${path(at)}Z" fill="${light(colour, up)}"/>`)
    }
  }
  // Snowcrest's pines: round crowns, as the countryside's.
  const sh = []
  const crowns = []
  for (let q = 0; q < d.trees.length; q += 3) {
    const [x, y, r0] = d.trees.slice(q, q + 3)
    const r = Math.max(3.4, r0 * K)
    const [cx, cy] = [x * K, y * K]
    sh.push(`<circle cx="${(cx + r * 0.35).toFixed(1)}" cy="${(cy + r * 0.45).toFixed(1)}" r="${r.toFixed(1)}"/>`)
    crowns.push(`<circle cx="${cx.toFixed(1)}" cy="${cy.toFixed(1)}" r="${r.toFixed(1)}" fill="#3f8a63"/><circle cx="${(cx - r * 0.25).toFixed(1)}" cy="${(cy - r * 0.25).toFixed(1)}" r="${(r * 0.55).toFixed(1)}" fill="#e9f4f3"/>`)
  }
  svg.push(`<g fill="#16351c" opacity="0.25">${sh.join('')}</g>`, crowns.join(''), '</svg>')
  return Buffer.from(svg.join(''))
}

// One land's picture, a png.
export async function draw(id) {
  const d = JSON.parse(await sample('regions.luau', [id, String(SW), String(SH)]))
  const land = await sharp(ground(id, d), { raw: { width: SW, height: SH, channels: 4 } }).resize(SW * K, SH * K, { kernel: 'cubic' }).png({ compressionLevel: 1 }).toBuffer()
  const big = await sharp(land).composite([{ input: over(id, d), top: 0, left: 0 }]).png({ compressionLevel: 1 }).toBuffer()
  return sharp(big).resize(W, H, { kernel: 'lanczos3' }).png({ compressionLevel: 9 }).toBuffer()
}

export const SIZE = { w: W, h: H }

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  // node tools/worldmap/regions.mjs [id ...]: just these pictures, into build/worldmap.
  const { writeFileSync, mkdirSync } = await import('node:fs')
  const out = join(ROOT, 'build/worldmap')
  mkdirSync(out, { recursive: true })
  const ids = process.argv.slice(2)
  await Promise.all((ids.length ? ids : REGIONS).map(async (id) => writeFileSync(join(out, `${id}.png`), await draw(id))))
}
