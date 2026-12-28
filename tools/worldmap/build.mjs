// Draws the Warp menu's world map (client/Popups/Warp) as one picture: the land shaded by its
// hills, the lake, the forests tree by tree, the farmland's patchwork of fields, the farmsteads,
// the cliffs round the world's edge, every road, the towns round the hub, Downtown Highvale and
// Velora City with their streets and parks. Sampled from the game's own shared modules
// (tools/worldmap/dump.luau, so it follows the world when it changes), drawn at twice the size and
// shrunk so every edge is smooth.
// Writes build/worldmap/map.png and build/worldmap/list.json for tools/models/upload.mjs
// ("worldmap:map-<hash>"), and src/shared/WorldMapArt.luau with the uploaded id from
// tools/models/assets.json. Until it's uploaded (id 0) the Warp menu draws its plain map.
//
//   node tools/worldmap/build.mjs          (needs luau on PATH)
//   node tools/worldmap/build.mjs --preview <out.png>   (also writes a copy there)

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import { REGIONS, draw } from './regions.mjs'
import { sample } from './sample.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const OUT = join(ROOT, 'build/worldmap')
mkdirSync(OUT, { recursive: true })

// The map's frame, read from client/Popups/Warp so the picture always lines up with its pins.
const warp = readFileSync(join(ROOT, 'src/client/Popups/Warp.luau'), 'utf8')
const num = (name) => Number(warp.match(new RegExp(`local ${name} = ([0-9.]+)`))[1])
// --plots: the plot picker's map instead (client/Popups/Claim, Kegan 2026-12-21): the towns' plain
// and the land just round it, the same art zoomed in, every plot an empty lawn (the picker lays a
// town picture, town.png, over the ones that are taken). Run by the whole map's run below.
const PLOTS = process.argv.includes('--plots')
const PLOT_EXT = 10400 // studs across (and down): the plain's diamond with a band of land round it
const EXT_X = PLOTS ? PLOT_EXT : num('MAP_EXT_X')
const CX = PLOTS ? 0 : num('MAP_CX')
const ASPECT = PLOTS ? 1 : num('MAP_ASPECT')
// The whole map as one picture Roblox gets (its largest, 1024 across), and the same map in
// COLS x ROWS tiles for the big map zoomed in (Kegan, 2026-12-18: drag and zoom). Drawn once at
// DW x DH: the one picture is that shrunk, each tile a 1020 x 816 piece of it with a BLEED-pixel rim
// of its neighbours (the game cuts the rim off, so no seam shows between tiles).
const W = 1024
const H = Math.round(W / ASPECT)
const COLS = 2
const ROWS = 2
const BLEED = 2
const TW = 1024 - BLEED * 2
const TH = Math.round(TW / ASPECT)
const DW = TW * COLS
const DH = TH * ROWS

// (Sampling is most of the work: the plot picker's map and the lands' are drawn alongside.)
const plots = PLOTS ? null : new Promise((done, fail) => {
  const run = spawn(process.execPath, [fileURLToPath(import.meta.url), '--plots'], { stdio: 'inherit' })
  run.on('error', fail)
  run.on('exit', (code) => (code === 0 ? done() : fail(new Error(`--plots: exit ${code}`))))
})
const lands = PLOTS ? null : Promise.all(REGIONS.map(async (id) => ({ id, png: await draw(id) })))
const dump = JSON.parse(await sample('dump.luau', [String(DW), String(DH), String(EXT_X), String(CX)]))

// ---- The ground ------------------------------------------------------------------------------
const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)]
// By dump.luau's codes. Bright and clean, like a game's map; roads come later as lines, so the
// ground under them is the land beside them.
const COL = {
  0: null, // past the world's edge: see-through (the card shows)
  1: hex('#a8d88a'), // the towns' plain
  2: hex('#4fb6e3'), // water
  3: hex('#9dcf7d'), // asphalt (drawn as roads over it)
  4: hex('#9dcf7d'), // verges
  5: hex('#a69f95'), // rock
  6: hex('#8c877f'), // slate (the rim's strata)
  7: hex('#f4f8fc'), // snow
  8: hex('#ead9a6'), // sand
  9: hex('#6f9a52'), // forest floor / yards
  10: hex('#97cd73'), // grass, pasture
  11: hex('#e2c75e'), // crops
  12: hex('#b88c5e'), // ploughed
  13: hex('#d3d7dc'), // Velora's blocks (sidewalks; buildings drawn over)
  14: hex('#f6f7f9'), // its streets
  15: hex('#c3c9d1'), // Downtown Highvale
  16: hex('#cfd3d6'), // concrete
  17: hex('#c49a84'), // brick
}
const { heights, kinds, fields } = dump
const H0 = (k) => heights[k] ?? 0
const rgba = Buffer.alloc(DW * DH * 4)
const step = dump.step // studs per pixel
// The heights softened (a box blur, twice) for the shading, so it reads as smooth hills rather
// than the ground's every bump (no hard lines: Kegan, 2026-12-11).
const blur = (src, r) => {
  const tmp = new Float32Array(DW * DH)
  const out = new Float32Array(DW * DH)
  for (let j = 0; j < DH; j++) {
    let acc = 0
    for (let i = -r; i <= r; i++) acc += src[j * DW + Math.min(DW - 1, Math.max(0, i))]
    for (let i = 0; i < DW; i++) {
      tmp[j * DW + i] = acc / (2 * r + 1)
      acc += src[j * DW + Math.min(DW - 1, i + r + 1)] - src[j * DW + Math.max(0, i - r)]
    }
  }
  for (let i = 0; i < DW; i++) {
    let acc = 0
    for (let j = -r; j <= r; j++) acc += tmp[Math.min(DH - 1, Math.max(0, j)) * DW + i]
    for (let j = 0; j < DH; j++) {
      out[j * DW + i] = acc / (2 * r + 1)
      acc += tmp[Math.min(DH - 1, j + r + 1) * DW + i] - tmp[Math.max(0, j - r) * DW + i]
    }
  }
  return out
}
const raw = new Float32Array(DW * DH)
for (let k = 0; k < raw.length; k++) raw[k] = H0(k)
const soft = blur(blur(raw, 3), 3)
// Light from the top left.
const L = [-0.55, -0.6, 0.58]
const LN = Math.hypot(...L)
const FLAT = L[2] / LN
const ROCK = hex('#a39684')
const ROCK_HI = hex('#d8d0c4')
for (let j = 0; j < DH; j++) {
  for (let i = 0; i < DW; i++) {
    const k = j * DW + i
    const kind = kinds[k]
    const o = k * 4
    if (kind === 0) continue
    let c = COL[kind] ?? COL[10]
    const f = fields[k]
    const h = H0(k)
    // Each field its own shade of its crop.
    let tint = 1
    if (f && kind !== 13 && kind !== 14) tint = 0.94 + ((f * 37) % 13) / 100
    // The rim's rock and strata as one stone, paler up high.
    if (kind === 5 || kind === 6) {
      const t = Math.min(1, Math.max(0, (soft[k] - 40) / 220))
      c = ROCK.map((v, q) => v + (ROCK_HI[q] - v) * t)
    }
    // Shading by the (softened) slope, gently, and not on the flat city or towns.
    let shade = 1
    if (kind !== 13 && kind !== 14 && kind !== 1 && kind !== 2) {
      const hx = (soft[j * DW + Math.min(i + 1, DW - 1)] - soft[j * DW + Math.max(i - 1, 0)]) / (2 * step)
      const hy = (soft[Math.min(j + 1, DH - 1) * DW + i] - soft[Math.max(j - 1, 0) * DW + i]) / (2 * step)
      const ex = 2
      const nn = Math.hypot(hx * ex, hy * ex, 1)
      const d = (-hx * ex * L[0] - hy * ex * L[1] + L[2]) / (nn * LN)
      shade = Math.min(1.14, Math.max(0.8, 1 + (d - FLAT) * 0.9))
    }
    if (kind === 2) {
      // Deeper water darker.
      const depth = Math.min(1, Math.max(0, (-2 - h) / 18))
      c = c.map((v, q) => v * (1 - 0.28 * depth) + [20, 60, 110][q] * 0.28 * depth)
    }
    rgba[o] = Math.max(0, Math.min(255, c[0] * tint * shade))
    rgba[o + 1] = Math.max(0, Math.min(255, c[1] * tint * shade))
    rgba[o + 2] = Math.max(0, Math.min(255, c[2] * tint * shade))
    rgba[o + 3] = 255
  }
}

// ---- What's drawn over it --------------------------------------------------------------------
const S = 1 / step // pixels per stud
const pt = (p) => `${p[0].toFixed(1)},${p[1].toFixed(1)}`
const poly = (flat) => {
  const out = []
  for (let q = 0; q < flat.length; q += 2) out.push([flat[q], flat[q + 1]])
  return out
}
const svg = []
svg.push(`<svg xmlns="http://www.w3.org/2000/svg" width="${DW}" height="${DH}" viewBox="0 0 ${DW} ${DH}">`)
svg.push('<defs><filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="1.6"/></filter></defs>')

// The lake's shore: a pale sandy rim round the water.
// (Drawn by the ground; nothing here.)

// The towns' plain: each plot a town (a pale square of streets and roofs), the hub's plaza.
const plotW = dump.pitch * 0.62
const townAt = (x, y, town) => {
  // A diamond (the map is turned 45 degrees): the town's square.
  const r = plotW / 2
  town.push(`<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) rotate(45)">`)
  town.push(`<rect x="${-r + 3}" y="${-r + 5}" width="${2 * r}" height="${2 * r}" rx="${r * 0.16}" fill="#000" opacity="0.16" filter="url(#sh)"/>`)
  town.push(`<rect x="${-r}" y="${-r}" width="${2 * r}" height="${2 * r}" rx="${r * 0.16}" fill="#efe6cf" stroke="#ffffff" stroke-width="3"/>`)
  // Its streets.
  for (const f of [-0.33, 0.33]) {
    town.push(`<rect x="${-r}" y="${f * r - 2.5}" width="${2 * r}" height="5" fill="#cfc6b0"/>`)
    town.push(`<rect x="${f * r - 2.5}" y="${-r}" width="5" height="${2 * r}" fill="#cfc6b0"/>`)
  }
  // Its roofs, a few to each block.
  const roofs = ['#e57368', '#5c8fd6', '#f0a94b', '#7fb069', '#a77dc2', '#e8d36a']
  let seed = Math.floor(x * 13 + y * 7)
  const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
  for (const bx of [-0.66, 0, 0.66]) for (const by of [-0.66, 0, 0.66]) {
    if (bx === 0 && by === 0) continue
    for (let n = 0; n < 2; n++) {
      const cx = bx * r + (rnd() - 0.5) * r * 0.3
      const cy = by * r + (rnd() - 0.5) * r * 0.3
      const s = r * (0.12 + rnd() * 0.08)
      town.push(`<rect x="${(cx - s / 2).toFixed(1)}" y="${(cy - s / 2).toFixed(1)}" width="${s.toFixed(1)}" height="${s.toFixed(1)}" rx="1.5" fill="${roofs[Math.floor(rnd() * roofs.length)]}" stroke="#00000033" stroke-width="1"/>`)
    }
  }
  // Its green square in the middle.
  town.push(`<circle r="${r * 0.14}" fill="#8fcf72" stroke="#ffffff" stroke-width="2"/>`)
  town.push('</g>')
}
if (PLOTS) {
  // Empty lawns, each with a soft dashed rim where its town would stand.
  const r = plotW / 2
  for (let q = 0; q < dump.plots.length; q += 2) {
    svg.push(`<g transform="translate(${dump.plots[q].toFixed(1)},${dump.plots[q + 1].toFixed(1)}) rotate(45)"><rect x="${-r}" y="${-r}" width="${2 * r}" height="${2 * r}" rx="${r * 0.16}" fill="#b4de96" stroke="#ffffff" stroke-opacity="0.7" stroke-width="3" stroke-dasharray="10 8"/></g>`)
  }
} else {
  const town = []
  for (let q = 0; q < dump.plots.length; q += 2) townAt(dump.plots[q], dump.plots[q + 1], town)
  svg.push(town.join(''))
}

// The roads: a soft dark casing, then the road. Towns' grid and rings, then the country roads.
const road = (pts, w, fill = '#fffaf0', casing = '#6d6a62') => {
  const d = 'M' + pts.map(pt).join('L')
  return `<path d="${d}" fill="none" stroke="${casing}" stroke-opacity="0.55" stroke-width="${(w + 3).toFixed(1)}" stroke-linejoin="round" stroke-linecap="round"/>` +
    `<path d="${d}" fill="none" stroke="${fill}" stroke-width="${w.toFixed(1)}" stroke-linejoin="round" stroke-linecap="round"/>`
}
const roadW = Math.max(3.2, 28 * S * 2.2)
for (const g of dump.grid) svg.push(road([[g[0], g[1]], [g[2], g[3]]], roadW))
for (const r of dump.rings) {
  const p = poly(r)
  p.push(p[0])
  svg.push(road(p, roadW))
}
// Landscape's roads: the loops, the roads out to them, the gorge, Highvale's streets, the camps'
// tracks (narrow, dirt-coloured: a polyline of few points with a short span is a track).
for (const r of dump.roads) {
  const p = poly(r)
  svg.push(road(p, roadW))
}

// The highway out to Velora, a little wider and greyer.
svg.push(road(poly(dump.highway), roadW * 1.5, '#e9edf2', '#4d5560'))

// The hub: a round plaza with its fountain.
{
  const p = poly(dump.plots.slice(0, 2))[0]
  // (The hub is the plots' middle.)
  let sx = 0
  let sy = 0
  for (let q = 0; q < dump.plots.length; q += 2) {
    sx += dump.plots[q]
    sy += dump.plots[q + 1]
  }
  const n = dump.plots.length / 2
  const hx = sx / n
  const hy = sy / n
  const r = Math.max(dump.hub * 0.9, 16)
  svg.push(`<g transform="translate(${hx.toFixed(1)},${hy.toFixed(1)}) rotate(45)">`)
  svg.push(`<rect x="${-r + 3}" y="${-r + 5}" width="${2 * r}" height="${2 * r}" rx="${r * 0.3}" fill="#000" opacity="0.16" filter="url(#sh)"/>`)
  svg.push(`<rect x="${-r}" y="${-r}" width="${2 * r}" height="${2 * r}" rx="${r * 0.3}" fill="#f3ede0" stroke="#ffffff" stroke-width="3"/>`)
  svg.push(`<circle r="${r * 0.42}" fill="#6cc7ee" stroke="#ffffff" stroke-width="3"/>`)
  svg.push('</g>')
  void p
}

// The Hub's venues and its corner cells (dump.venues): the soccer pitch, the stunt park's pad, the
// Dragway (strip, launch pad, grandstand, car park, pits) and the Hub Circuit's lap.
if (dump.venues) {
  const V = dump.venues
  const quad = (flat, fill, stroke = '#ffffff', sw = 2, extra = '') => `<path d="M${poly(flat).map(pt).join('L')}Z" fill="${fill}" stroke="${stroke}" stroke-width="${sw}" stroke-linejoin="round" ${extra}/>`
  const drop = (flat) => `<path d="M${poly(flat).map((p) => pt([p[0] + 2, p[1] + 4])).join('L')}Z" fill="#000" opacity="0.18" filter="url(#sh)"/>`
  // The soccer pitch: stripes of two greens, a white halfway line.
  svg.push(drop(V.soccer), quad(V.soccer, '#4fae4c', '#ffffff', 2.5))
  {
    const q = poly(V.soccer)
    const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]
    const m0 = mid(q[0], q[1])
    const m1 = mid(q[3], q[2])
    svg.push(`<path d="M${pt(m0)}L${pt(m1)}" stroke="#ffffff" stroke-width="2"/>`)
    const c = mid(m0, m1)
    const r = Math.hypot(q[1][0] - q[0][0], q[1][1] - q[0][1]) * 0.12
    svg.push(`<circle cx="${c[0].toFixed(1)}" cy="${c[1].toFixed(1)}" r="${r.toFixed(1)}" fill="none" stroke="#ffffff" stroke-width="2"/>`)
  }
  // The stunt park: a concrete pad with its loop and a ramp.
  svg.push(drop(V.stunt), quad(V.stunt, '#d9dde2', '#ffffff', 2.5))
  {
    const q = poly(V.stunt)
    const c = [(q[0][0] + q[2][0]) / 2, (q[0][1] + q[2][1]) / 2]
    const r = Math.hypot(q[1][0] - q[0][0], q[1][1] - q[0][1]) * 0.2
    svg.push(`<circle cx="${c[0].toFixed(1)}" cy="${c[1].toFixed(1)}" r="${r.toFixed(1)}" fill="none" stroke="#ff7a3d" stroke-width="${(r * 0.32).toFixed(1)}"/>`)
  }
  // The Dragway: car park, pits, grandstand, then the strip with its launch pad and start line.
  svg.push(drop(V.dragPark), quad(V.dragPark, '#8d96a2', '#ffffff', 1.5))
  svg.push(drop(V.dragPits), quad(V.dragPits, '#b9c0c8', '#ffffff', 1.5))
  svg.push(drop(V.dragStand), quad(V.dragStand, '#3f8ae0', '#ffffff', 2))
  svg.push(drop(V.dragStrip), quad(V.dragStrip, '#4b525b', '#ffffff', 2))
  svg.push(quad(V.dragPad, '#c9ccd1', 'none', 0))
  svg.push(quad(V.dragLine, '#ffffff', 'none', 0))
  // The Hub Circuit: a soft shadow, a white edge, the asphalt, then the start line.
  {
    const d = 'M' + poly(V.lap).map(pt).join('L') + 'Z'
    const w = Math.max(4, V.lapHalf * 2)
    svg.push(`<path d="${d}" fill="none" stroke="#000" stroke-opacity="0.2" stroke-width="${(w + 6).toFixed(1)}" stroke-linejoin="round" transform="translate(2,4)" filter="url(#sh)"/>`)
    svg.push(`<path d="${d}" fill="none" stroke="#ffffff" stroke-width="${(w + 4).toFixed(1)}" stroke-linejoin="round"/>`)
    svg.push(`<path d="${d}" fill="none" stroke="#4b525b" stroke-width="${w.toFixed(1)}" stroke-linejoin="round"/>`)
    const s0 = V.lapStart
    svg.push(`<path d="M${s0[0]},${s0[1]}L${s0[2]},${s0[3]}" stroke="#ffffff" stroke-width="${Math.max(3, w * 0.35).toFixed(1)}"/>`)
  }
}

// Velora: its parks, the Raceway's arena, the harbour, then every building with its shadow.
for (const pk of dump.parks) svg.push(`<path d="M${poly(pk).map(pt).join('L')}Z" fill="#86c96a" stroke="#ffffff" stroke-width="2"/>`)
{
  const path = (flat) => `M${poly(flat).map(pt).join('L')}Z`
  if (dump.basin.length) svg.push(`<path d="${path(dump.basin)}" fill="#4fb6e3" stroke="#ffffff" stroke-width="2"/>`)
  if (dump.arena.length) {
    // The stadium: its stands round the edge, the track, the green infield.
    const p = poly(dump.arena)
    const cx = (p[0][0] + p[2][0]) / 2
    const cy = (p[0][1] + p[2][1]) / 2
    const w = Math.abs(p[2][0] - p[0][0])
    const h = Math.abs(p[2][1] - p[0][1])
    const r = Math.min(w, h) / 2
    svg.push(`<rect x="${cx - w / 2 + 2}" y="${cy - h / 2 + 4}" width="${w}" height="${h}" rx="${r}" fill="#000" opacity="0.22" filter="url(#sh)"/>`)
    svg.push(`<rect x="${cx - w / 2}" y="${cy - h / 2}" width="${w}" height="${h}" rx="${r}" fill="#7f8a99" stroke="#ffffff" stroke-width="2"/>`)
    const t = r * 0.22
    svg.push(`<rect x="${cx - w / 2 + t}" y="${cy - h / 2 + t}" width="${w - 2 * t}" height="${h - 2 * t}" rx="${r - t}" fill="#4a4f57"/>`)
    const g = r * 0.42
    svg.push(`<rect x="${cx - w / 2 + g}" y="${cy - h / 2 + g}" width="${w - 2 * g}" height="${h - 2 * g}" rx="${Math.max(1, r - g)}" fill="#7fc45f" stroke="#ffffff" stroke-width="1.5"/>`)
  }
  const [ux, uy, vx, vy] = dump.cityAxes
  // A shadow falls down and to the right, longer for a taller building.
  const shadows = []
  const roofs = []
  const mix = (c, k) => hex(c).map((v, q) => Math.round(v * (1 - k) + [226, 230, 236][q] * k))
  for (const l of dump.lots) {
    const pts = poly(l.slice(0, 8))
    const h = l[8]
    const off = Math.min(14, 1.2 + h * S * 0.32)
    shadows.push(`<path d="M${pts.map((p) => pt([p[0] + off * 0.7, p[1] + off])).join('L')}Z"/>`)
    const c = mix(l[9], 0.12)
    const lit = c.map((v) => Math.min(255, Math.round(v * 1.08)))
    roofs.push(`<path d="M${pts.map(pt).join('L')}Z" fill="rgb(${lit.join(',')})" stroke="rgb(${c.map((v) => Math.round(v * 0.62)).join(',')})" stroke-width="1"/>`)
    void ux; void uy; void vx; void vy
  }
  svg.push(`<g fill="#1d2633" opacity="0.36">${shadows.join('')}</g>`)
  svg.push(roofs.join(''))
}

// The farmsteads: a red barn and a white house in a tan yard.
for (let q = 0; q < dump.farms.length; q += 4) {
  const x = dump.farms[q]
  const y = dump.farms[q + 1]
  const ang = (Math.atan2(dump.farms[q + 3], dump.farms[q + 2]) * 180) / Math.PI
  const s = Math.max(9, 130 * S * 1.7)
  svg.push(`<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) rotate(${ang.toFixed(1)})">`)
  svg.push(`<rect x="${-s * 0.55}" y="${-s * 0.42}" width="${s * 1.1}" height="${s * 0.84}" rx="${s * 0.12}" fill="#d8c79c" stroke="#ffffff" stroke-width="1.5"/>`)
  svg.push(`<rect x="${-s * 0.42 + 1.5}" y="${-s * 0.28 + 2}" width="${s * 0.42}" height="${s * 0.5}" rx="1.5" fill="#000" opacity="0.2" filter="url(#sh)"/>`)
  svg.push(`<rect x="${-s * 0.42}" y="${-s * 0.28}" width="${s * 0.42}" height="${s * 0.5}" rx="1.5" fill="#c9453b" stroke="#7d2a24" stroke-width="1"/>`)
  svg.push(`<rect x="${s * 0.08}" y="${-s * 0.18}" width="${s * 0.3}" height="${s * 0.3}" rx="1.5" fill="#f6f2ea" stroke="#8a8478" stroke-width="1"/>`)
  svg.push('</g>')
}

// The trees: round crowns, a soft shadow down-right, a highlight up-left. Pines darker.
const sh = []
const crowns = []
for (let q = 0; q < dump.trees.length; q += 4) {
  const x = dump.trees[q]
  const y = dump.trees[q + 1]
  const r = Math.max(2.4, dump.trees[q + 2] * 1.6)
  const oak = dump.trees[q + 3] === 1
  sh.push(`<circle cx="${(x + r * 0.35).toFixed(1)}" cy="${(y + r * 0.45).toFixed(1)}" r="${r.toFixed(1)}"/>`)
  crowns.push(`<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${r.toFixed(1)}" fill="${oak ? '#4f9a3e' : '#2f7a46'}"/>`)
  crowns.push(`<circle cx="${(x - r * 0.3).toFixed(1)}" cy="${(y - r * 0.3).toFixed(1)}" r="${(r * 0.45).toFixed(1)}" fill="${oak ? '#79c25a' : '#4f9e62'}"/>`)
}
svg.push(`<g fill="#16351c" opacity="0.32">${sh.join('')}</g>`)
svg.push(crowns.join(''))
svg.push('</svg>')

// ---- Put together ----------------------------------------------------------------------------
const base = sharp(rgba, { raw: { width: DW, height: DH, channels: 4 } })
// A soft line round the world's edge, so the land ends cleanly on the card.
const big = await base.composite([{ input: Buffer.from(svg.join('')), top: 0, left: 0 }]).png().toBuffer()
const png = await sharp(big).resize(W, H, { kernel: 'lanczos3' }).png({ compressionLevel: 9 }).toBuffer()
const pi = process.argv.indexOf('--preview')
const hashOf = (b) => createHash('sha1').update(b).digest('hex').slice(0, 8)

if (PLOTS) {
  // The plot picker's map, and one town (the same drawing, on its own, at the same scale) to lay
  // over each taken plot.
  const k = W / DW
  const r = plotW / 2
  const T = Math.ceil(r * Math.SQRT2 * 2 + 16)
  const one = []
  townAt(T / 2, T / 2, one)
  const townSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="${T}" height="${T}" viewBox="0 0 ${T} ${T}"><defs><filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="1.6"/></filter></defs>${one.join('')}</svg>`
  const townPng = await sharp(Buffer.from(townSvg)).resize(Math.round(T * k), Math.round(T * k), { kernel: 'lanczos3' }).png({ compressionLevel: 9 }).toBuffer()
  writeFileSync(join(OUT, 'plots.png'), png)
  writeFileSync(join(OUT, 'town.png'), townPng)
  const pl = [
    { key: 'plots', name: `plots-${hashOf(png)}`, file: 'plots.png' },
    { key: 'town', name: `town-${hashOf(townPng)}`, file: 'town.png' },
  ]
  writeFileSync(join(OUT, 'list-plots.json'), JSON.stringify(pl, null, 1))
  if (pi > 0) writeFileSync(process.argv[pi + 1], png)
  const assetsFile = join(ROOT, 'tools/models/assets.json')
  const assets = existsSync(assetsFile) ? JSON.parse(readFileSync(assetsFile, 'utf8')) : {}
  const IMAGES = join(ROOT, 'tools/models/images.json')
  const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
  const idOf = (n) => {
    const decal = assets[`worldmap:${n}`]
    return decal ? images[decal] ?? decal : 0
  }
  writeFileSync(
    join(ROOT, 'src/shared/PlotMapArt.luau'),
    [
      '--!strict',
      '-- Generated by tools/worldmap/build.mjs --plots (the plot picker\'s map picture); do not edit.',
      '-- id/town are 0 until tools/models/upload.mjs uploads them; client/Popups/Claim then draws its plain board.',
      '-- ext: studs across the picture (and down), centred on the hub, turned as shared/Places.mapXY.',
      '-- townSize: the town picture\'s side as a share of the map\'s.',
      `return { id = ${idOf(pl[0].name)}, town = ${idOf(pl[1].name)}, size = ${W}, ext = ${EXT_X}, townSize = ${(T / DW).toFixed(4)} }`,
      '',
    ].join('\n'),
  )
  console.log(`plot map ${W}x${H}, town ${Math.round(T * k)}px${idOf(pl[0].name) ? ', uploaded' : ', not uploaded yet'}`)
  process.exit(0)
}

const hash = hashOf(png)
writeFileSync(join(OUT, 'map.png'), png)
const name = `map-${hash}`
const list = [{ key: 'map', name, file: 'map.png' }]
// The plot picker's map (this same script, --plots), and the lands past the edges (./regions.mjs).
await plots
for (const { id, png: land } of await lands) {
  writeFileSync(join(OUT, `${id}.png`), land)
  list.push({ key: id, name: `${id}-${hashOf(land)}`, file: `${id}.png` })
}

// The tiles, left to right then top to bottom, each with its rim (copied out at the map's edges).
const rimmed = await sharp(big).extend({ top: BLEED, bottom: BLEED, left: BLEED, right: BLEED, extendWith: 'copy' }).png().toBuffer()
const tileNames = []
for (let r = 0; r < ROWS; r++) {
  for (let c = 0; c < COLS; c++) {
    const k = r * COLS + c + 1
    const tile = await sharp(rimmed).extract({ left: c * TW, top: r * TH, width: TW + BLEED * 2, height: TH + BLEED * 2 }).png({ compressionLevel: 9 }).toBuffer()
    const tname = `tile${k}-${createHash('sha1').update(tile).digest('hex').slice(0, 8)}`
    writeFileSync(join(OUT, `tile${k}.png`), tile)
    list.push({ key: `tile${k}`, name: tname, file: `tile${k}.png` })
    tileNames.push(tname)
  }
}
list.push(...JSON.parse(readFileSync(join(OUT, 'list-plots.json'), 'utf8')))
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))
if (pi > 0) writeFileSync(process.argv[pi + 1], png)

const assetsFile = join(ROOT, 'tools/models/assets.json')
const assets = existsSync(assetsFile) ? JSON.parse(readFileSync(assetsFile, 'utf8')) : {}
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const idOf = (n) => {
  const decal = assets[`worldmap:${n}`]
  return decal ? images[decal] ?? decal : 0
}
const id = idOf(name)
const tiles = tileNames.map(idOf)
writeFileSync(
  join(ROOT, 'src/shared/WorldMapArt.luau'),
  [
    '--!strict',
    '-- Generated by tools/worldmap/build.mjs (the Warp menu\'s world map picture); do not edit.',
    '-- id is 0 until tools/models/upload.mjs uploads it; client/Popups/Warp then draws its plain map.',
    '',
    '-- tiles: the same map in cols x rows pieces (tileW x tileH, each with a bleed-pixel rim to cut off),',
    '-- for the big map zoomed in; 0 until uploaded (the one picture stands in).',
    '-- regions: the lands past the edges, a picture each (shared/MapRegions, tools/worldmap/regions.mjs).',
    `return { id = ${id}, width = ${W}, height = ${H}, tiles = { ${tiles.join(', ')} }, cols = ${COLS}, rows = ${ROWS}, tileW = ${TW + BLEED * 2}, tileH = ${TH + BLEED * 2}, bleed = ${BLEED}, regions = { ${REGIONS.map((id) => `${id} = ${idOf(list.find((l) => l.key === id).name)}`).join(', ')} } }`,
    '',
  ].join('\n'),
)
console.log(`world map ${W}x${H}${id ? `, uploaded (${id})` : ', not uploaded yet'}; ${COLS}x${ROWS} tiles of ${TW + BLEED * 2}x${TH + BLEED * 2}, ${tiles.filter(Boolean).length} uploaded`)
