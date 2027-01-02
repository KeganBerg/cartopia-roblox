// @vitest-environment jsdom
// Renders every building and car the web game draws and writes what it drew: each mesh's shape,
// place, size and look. tools/models/build.mjs copies this file into the web game's src folder,
// runs it with the web game's own test runner, and turns the result into Roblox parts.
//
// Nothing here draws to a screen: @react-three/test-renderer builds the same three.js scene the
// game would show, and this walks it.
import { closeSync, mkdirSync, openSync, writeFileSync, writeSync } from 'fs'
import { createHash } from 'crypto'
import { basename, dirname, join } from 'path'
import { deflateSync } from 'zlib'
import { it, vi } from 'vitest'
import ReactThreeTestRenderer from '@react-three/test-renderer'
import {
  BufferAttribute, BufferGeometry as BufferGeom, BoxGeometry as BoxGeom, Color, CylinderGeometry as CylinderGeom, DoubleSide, Euler, Group, InstancedMesh, Matrix3, Matrix4, Mesh, Quaternion, Vector3,
  type BoxGeometry, type BufferGeometry, type Material, type MeshBasicMaterial, type MeshStandardMaterial, type Object3D, type PlaneGeometry,
} from 'three'
import { BUILDINGS, CARS } from './game/data'

// Batch (scene/Batch.tsx) merges a scene's meshes into a few big ones, baking their colours into
// vertices. The race venues are exported with it switched off, so every piece keeps its own shape
// and look (the countryside is still exported merged, as it always was).
const batching = vi.hoisted(() => ({ off: false }))
vi.mock('./scene/Batch', async (load) => {
  const real = (await load()) as Record<string, unknown>
  const React = await import('react')
  const Plain = (p: { children?: React.ReactNode }) => React.createElement('group', null, p.children)
  return { ...real, Batch: (p: Record<string, unknown>) => React.createElement((batching.off ? Plain : real.Batch) as React.FC, p) }
})
// Every hand-drawn texture (scene/textures.ts) is tagged with the name of the function that made it,
// so build.mjs can give the surface the nearest Roblox material (brick walls as Brick, shingles as
// RoofShingles): seen up close in walk mode, a flat colour reads as an untextured wall.
vi.mock('./scene/textures', async (load) => {
  const real = (await load()) as Record<string, unknown>
  const out: Record<string, unknown> = {}
  for (const [name, f] of Object.entries(real)) {
    out[name] = typeof f === 'function' && name.endsWith('Tex')
      ? (...args: unknown[]) => {
          const t = (f as (...a: unknown[]) => unknown)(...args) as { userData?: Record<string, unknown> } | null
          if (t && typeof t === 'object' && t.userData) t.userData.rbxTex = name
          return t
        }
      : f
  }
  return out
})
// Roblox only: the "turbine" aero rims (Eclat, Sovereign, Fulmine, Nightfall, Bandit, Current,
// Kestrel, Ringmeister). The web draws a solid disc with raised slots in the rim's own colour and
// lets its lighting pick them out; under Roblox's flat lighting that read as a plain flat disc in
// the tyre (Kegan, 2026-12-13: "Wheels"). Here the disc is open: ten swept blades between an outer
// ring and the hub, so the tyre's dark dish shows between them.
vi.mock('./scene/carWheels', async (load) => {
  const real = (await load()) as typeof import('./scene/carWheels')
  const THREE = await import('three')
  const { mergeGeometries } = await import('three/examples/jsm/utils/BufferGeometryUtils.js')
  type V3 = [number, number, number]
  const put = (list: InstanceType<typeof THREE.BufferGeometry>[], geo: InstanceType<typeof THREE.BufferGeometry>, p: V3 = [0, 0, 0], r: V3 = [0, 0, 0]) => {
    const m = new THREE.Matrix4().compose(new THREE.Vector3(...p), new THREE.Quaternion().setFromEuler(new THREE.Euler(...r)), new THREE.Vector3(1, 1, 1))
    const g = (geo.index ? geo.toNonIndexed() : geo).applyMatrix4(m)
    for (const n of Object.keys(g.attributes)) if (n !== 'position' && n !== 'normal' && n !== 'uv') g.deleteAttribute(n)
    list.push(g)
  }
  // Built facing +y (the axle), as carWheels' rimFace; ri: the rim's radius, h: half the tyre's width.
  const turbineFace = (ri: number, h: number) => {
    const L: InstanceType<typeof THREE.BufferGeometry>[] = []
    const y = h * 0.62
    const ring = (rad: number, tube: number, yy: number) => put(L, new THREE.TorusGeometry(rad, tube, 4, 28), [0, yy, 0], [Math.PI / 2, 0, 0])
    // Outer lip and barrel, as every rim has.
    ring(ri * 0.97, ri * 0.05, h * 0.72)
    put(L, new THREE.CylinderGeometry(ri * 0.95, ri * 0.95, h * 0.9, 24, 1, true), [0, h * 0.25, 0])
    // A flat outer band the blades run into: a thin washer, open in the middle.
    put(L, new THREE.RingGeometry(ri * 0.78, ri * 0.93, 32), [0, y, 0], [-Math.PI / 2, 0, 0])
    put(L, new THREE.RingGeometry(ri * 0.78, ri * 0.93, 32), [0, y - h * 0.08, 0], [Math.PI / 2, 0, 0])
    put(L, new THREE.CylinderGeometry(ri * 0.78, ri * 0.78, h * 0.08, 32, 1, true), [0, y - h * 0.04, 0])
    // Ten swept blades from the hub out to the band, each turned a little on its own length.
    const n = 10
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2
      const len = ri * 0.56
      const g = new THREE.BoxGeometry(len, h * 0.1, ri * 0.15)
      g.rotateX(0.35) // pitched like a fan blade
      g.translate(ri * 0.52, y - h * 0.02, 0)
      g.rotateY(0.42) // swept round the wheel
      g.rotateY(a)
      put(L, g)
    }
    // The hub: a centre cap with five lug nuts.
    const rad = ri * 0.3
    put(L, new THREE.CylinderGeometry(rad, rad * 1.1, h * 0.3, 18), [0, y + h * 0.05, 0])
    put(L, new THREE.CylinderGeometry(rad * 0.5, rad * 0.55, h * 0.2, 12), [0, y + h * 0.22, 0])
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2
      put(L, new THREE.CylinderGeometry(rad * 0.13, rad * 0.13, h * 0.16, 6), [Math.cos(a) * rad * 0.72, y + h * 0.2, Math.sin(a) * rad * 0.72])
    }
    return mergeGeometries(L)!
  }
  const cache = new Map<string, ReturnType<typeof real.wheelGeo>>()
  const wheelGeo: typeof real.wheelGeo = (style, r, w, whitewall = false) => {
    const stock = real.wheelGeo(style, r, w, whitewall)
    if (style !== 'turbine') return stock
    const key = `${r}|${w}|${whitewall ? 1 : 0}`
    const hit = cache.get(key)
    if (hit) return hit
    const face = turbineFace(r * 0.68, w / 2)
    const right = face.clone().rotateZ(-Math.PI / 2)
    const left = face.rotateZ(Math.PI / 2)
    for (const g of [left, right]) g.userData.carWheel = true
    const out = { tire: stock.tire, rims: [left, right] as [typeof left, typeof right] }
    cache.set(key, out)
    return out
  }
  return { ...real, wheelGeo }
})
// Screen effects and the sky's reflections need a real renderer and draw no shapes.
vi.mock('./scene/PostFx', async (load) => ({ ...((await load()) as object), PostFx: () => null }))
vi.mock('./scene/SkyEnv', async (load) => ({ ...((await load()) as object), SkyEnv: () => null }))
// The Speedway's race and crowd (SpeedwayLife.tsx) move every frame, so the game draws them on each
// player's own screen (client/SpeedwayLife.luau) instead of baking one still frame into the model.
vi.mock('./scene/SpeedwayLife', async (load) => ({ ...((await load()) as object), SpeedwayLife: () => null }))
// The nightclub's dancers, bouncer and searchlights (ClubLife.tsx) too: client/ClubLife.luau.
vi.mock('./scene/ClubLife', async (load) => ({ ...((await load()) as object), ClubLife: () => null }))
// So do the campuses' people and learner cars (CampusLife.tsx Crowd and StudentCars, drawn by
// client/CampusLife.luau; the parked LearnerCars stay in the model) and the funfair's visitors
// (FairCrowd.tsx, client/FairCrowd.luau). Left in, they'd be baked where their first frame put them:
// the campus crowds and the class all piled up at the middle of the lot.
vi.mock('./scene/CampusLife', async (load) => ({ ...((await load()) as object), Crowd: () => null, StudentCars: () => null }))
vi.mock('./scene/FairCrowd', async (load) => ({ ...((await load()) as object), FairCrowd: () => null }))
// So do the countryside lake's fisherman, gulls and ducks (LakeLife.tsx): client/LakeLife.luau. Until
// the next conversion the forest still has one still frame of them, which that hides.
vi.mock('./scene/LakeLife', async (load) => ({ ...((await load()) as object), LakeLife: () => null }))
// The town is drawn in today's season's own palette, never the web's blend into the next season
// (SEASON_MIX, its last and first couple of weeks): client/SeasonLook recolours from
// PALETTES[Catalog.SEASON], so a blended lawn or leaf colour would match nothing there, and each
// player's screen blends toward the next season itself from its own date.
// (vi.hoisted: vi.mock calls run before the rest of the file.)
const pureSeason = vi.hoisted(() => (season: string | null) => async (load: () => Promise<unknown>) => {
  const m = (await load()) as { SEASON: string; PALETTES: Record<string, unknown>; seasonOf: (month: number) => string }
  // Today's season by the calendar (northern half, as the servers run on UTC), not m.SEASON: the
  // web's vite.config pins VITE_TEST_SEASON=fall for its own tests, which this export runs under,
  // so m.SEASON is always 'fall' here and the whole world was baked in autumn all winter.
  // RBX_SEASON=<season> overrides it for a preview.
  const s = season ?? process.env.RBX_SEASON ?? m.seasonOf(new Date().getUTCMonth() + 1)
  // The Roblox game's winter ground is frosted grass, not the web's white blanket: shared/
  // SeasonColours.FROST holds the same two colours (keep them in step).
  const pals = m.PALETTES as Record<string, Record<string, unknown>>
  const PALETTES = { ...pals, winter: { ...pals.winter, grass: '#bccaa9', ground: '#a9b793' } }
  return { ...m, SEASON: s, PALETTES, PAL: PALETTES[s], SEASON_MIX: { other: s, mix: 0 } }
})
vi.mock('./scene/season', pureSeason(null))

// --- A canvas that remembers what was painted on it ---------------------------------------
// Signs and other painted textures are drawn on 2D canvases. jsdom has none, so this records
// the colours and text instead: a painted texture becomes a colour, or a colour with lettering.
type Paint = { fills: { color: string; area: number }[]; texts: { text: string; color: string }[]; w: number; h: number }
const paints = new WeakMap<HTMLCanvasElement, Paint>()
const noop = () => undefined
HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement) {
  const canvas = this
  if (painting) return rasterContext(canvas)
  const rec: Paint = paints.get(canvas) ?? { fills: [], texts: [], w: canvas.width, h: canvas.height }
  paints.set(canvas, rec)
  const state: Record<string | symbol, unknown> = { fillStyle: '#000000', strokeStyle: '#000000', canvas }
  return new Proxy(state, {
    get(t, k) {
      if (k in t) return t[k]
      if (k === 'fillRect') return (_x: number, _y: number, w: number, h: number) => {
        rec.w = canvas.width; rec.h = canvas.height
        if (typeof t.fillStyle === 'string') rec.fills.push({ color: t.fillStyle, area: Math.abs(w * h) })
      }
      if (k === 'fillText') return (text: string) => {
        if (typeof t.fillStyle === 'string') rec.texts.push({ text: String(text), color: t.fillStyle })
      }
      if (k === 'measureText') return (s: string) => ({ width: String(s).length * 10 })
      if (k === 'getImageData' || k === 'createImageData') return (_x: number, _y: number, w = 1, h = 1) => ({ data: new Uint8ClampedArray(w * h * 4), width: w, height: h })
      if (k === 'createLinearGradient' || k === 'createRadialGradient' || k === 'createPattern') return () => ({ addColorStop: noop })
      return noop
    },
    set(t, k, v) {
      t[k] = v
      return true
    },
  }) as unknown as CanvasRenderingContext2D
} as unknown as HTMLCanvasElement['getContext']

// @react-three/test-renderer wraps HTMLCanvasElement.prototype.getContext again on EVERY create()
// (to hand out its fake WebGL context), each wrapper calling the one before. With a create per
// building and car the chain outgrew the call stack once the Bullion joined (publish run
// 51543978210, 2026-12-24: "RangeError: Maximum call stack size exceeded" in getContext). Keep
// only the first wrapper (its WebGL context, then the canvas above).
{
  const R = ReactThreeTestRenderer as unknown as { create: (...a: unknown[]) => Promise<unknown> }
  const create0 = R.create.bind(R)
  let first: HTMLCanvasElement['getContext'] | null = null
  R.create = async (...a: unknown[]) => {
    const r = await create0(...a)
    if (first === null) first = HTMLCanvasElement.prototype.getContext
    else HTMLCanvasElement.prototype.getContext = first
    return r
  }
}

// --- A canvas that really paints, for the ground textures ---------------------------------
// The lawn and meadow are textured images in the web game (textures.ts grassTex, meadowTex), not
// flat colours. While `painting` is on, canvases get this small software painter instead (the
// shapes those textures use: rectangles, ellipses, arcs and short strokes), so the images can go to
// Roblox as they are. No antialiasing; at 256 pixels nobody sees it.
let painting = false
const pixels = new WeakMap<HTMLCanvasElement, { w: number; h: number; px: Float32Array }>()

function rgba(style: unknown): [number, number, number, number] {
  if (typeof style !== 'string') return [0, 0, 0, 1]
  const c = new Color().setStyle(style).getHexString()
  const a = /^(?:rgba|hsla)\(.*,\s*([\d.]+)\s*\)$/.exec(style.trim())
  return [parseInt(c.slice(0, 2), 16), parseInt(c.slice(2, 4), 16), parseInt(c.slice(4, 6), 16), a ? Number(a[1]) : 1]
}

function rasterContext(canvas: HTMLCanvasElement): CanvasRenderingContext2D {
  const w = canvas.width, h = canvas.height
  const img = { w, h, px: new Float32Array(w * h * 4) }
  pixels.set(canvas, img)
  let paths: [number, number][][] = []
  let cur: [number, number][] | null = null
  const ctx = {
    canvas, fillStyle: '#000000' as unknown, strokeStyle: '#000000' as unknown, globalAlpha: 1, lineWidth: 1,
    beginPath() { paths = []; cur = null },
    moveTo(x: number, y: number) { cur = [[x, y]]; paths.push(cur) },
    lineTo(x: number, y: number) { if (!cur) ctx.moveTo(x, y); else cur.push([x, y]) },
    closePath() { if (cur && cur.length) cur.push(cur[0]) },
    quadraticCurveTo(cx: number, cy: number, x: number, y: number) {
      if (!cur) ctx.moveTo(cx, cy)
      const [x0, y0] = cur![cur!.length - 1]
      for (let i = 1; i <= 8; i++) {
        const t = i / 8, u = 1 - t
        cur!.push([u * u * x0 + 2 * u * t * cx + t * t * x, u * u * y0 + 2 * u * t * cy + t * t * y])
      }
    },
    ellipse(cx: number, cy: number, rx: number, ry: number, rot: number, a0: number, a1: number) {
      if (!cur) { cur = []; paths.push(cur) }
      const n = Math.max(12, Math.ceil(Math.max(rx, ry) * Math.abs(a1 - a0) / 3))
      const cr = Math.cos(rot), sr = Math.sin(rot)
      for (let i = 0; i <= n; i++) {
        const a = a0 + ((a1 - a0) * i) / n, ex = Math.cos(a) * rx, ey = Math.sin(a) * ry
        cur.push([cx + ex * cr - ey * sr, cy + ex * sr + ey * cr])
      }
    },
    arc(cx: number, cy: number, r: number, a0: number, a1: number) { ctx.ellipse(cx, cy, r, r, 0, a0, a1) },
    rect(x: number, y: number, rw: number, rh: number) { ctx.moveTo(x, y); ctx.lineTo(x + rw, y); ctx.lineTo(x + rw, y + rh); ctx.lineTo(x, y + rh); ctx.closePath() },
    // A linear gradient (the curtain glass's sky reflection): its colour at each pixel.
    createLinearGradient(gx0: number, gy0: number, gx1: number, gy1: number) {
      const stops: [number, number[]][] = []
      return { stops, line: [gx0, gy0, gx1, gy1], addColorStop(at: number, color: string) { stops.push([at, rgba(color)]); stops.sort((p, q) => p[0] - q[0]) } }
    },
    fillRect(x: number, y: number, rw: number, rh: number) {
      const x0 = Math.round(x), y0 = Math.round(y)
      const x1 = Math.max(x0 + 1, Math.round(x + rw)), y1 = Math.max(y0 + 1, Math.round(y + rh))
      const c = colourOf(ctx.fillStyle)
      for (let py = Math.max(0, y0); py < Math.min(h, y1); py++) for (let px = Math.max(0, x0); px < Math.min(w, x1); px++) blend(px, py, c(px, py))
    },
    fill() {
      const c = rgba(ctx.fillStyle)
      const edges: [number, number, number, number][] = []
      for (const path of paths) for (let i = 0; i < path.length; i++) {
        const a = path[i], b = path[(i + 1) % path.length]
        if (a[1] !== b[1]) edges.push([a[0], a[1], b[0], b[1]])
      }
      for (let py = 0; py < h; py++) {
        const y = py + 0.5
        const hits: [number, number][] = []
        for (const [x0, y0, x1, y1] of edges) {
          if ((y0 <= y && y1 > y) || (y1 <= y && y0 > y)) hits.push([x0 + ((y - y0) / (y1 - y0)) * (x1 - x0), y1 > y0 ? 1 : -1])
        }
        if (!hits.length) continue
        hits.sort((p, q) => p[0] - q[0])
        let wind = 0
        for (let i = 0; i < hits.length - 1; i++) {
          wind += hits[i][1]
          if (wind === 0) continue
          for (let px = Math.max(0, Math.ceil(hits[i][0] - 0.5)); px < Math.min(w, Math.ceil(hits[i + 1][0] - 0.5)); px++) blend(px, py, c)
        }
      }
    },
    stroke() {
      const c = rgba(ctx.strokeStyle)
      const r = Math.max(0.5, ctx.lineWidth / 2)
      const hit = new Set<number>()
      for (const path of paths) for (let i = 0; i + 1 < path.length; i++) {
        const [ax, ay] = path[i], [bx, by] = path[i + 1]
        const dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy || 1
        for (let py = Math.max(0, Math.floor(Math.min(ay, by) - r)); py <= Math.min(h - 1, Math.ceil(Math.max(ay, by) + r)); py++)
          for (let px = Math.max(0, Math.floor(Math.min(ax, bx) - r)); px <= Math.min(w - 1, Math.ceil(Math.max(ax, bx) + r)); px++) {
            const t = Math.max(0, Math.min(1, ((px + 0.5 - ax) * dx + (py + 0.5 - ay) * dy) / l2))
            if (Math.hypot(px + 0.5 - ax - t * dx, py + 0.5 - ay - t * dy) <= r) hit.add(py * w + px)
          }
      }
      for (const i of hit) blend(i % w, Math.floor(i / w), c)
    },
    save: noop, restore: noop, translate: noop, rotate: noop, scale: noop, setTransform: noop, clearRect: noop,
    fillText: noop, strokeText: noop, measureText: (t: string) => ({ width: String(t).length * 10 }),
  }
  function colourOf(style: unknown): (px: number, py: number) => number[] {
    const gr = style as { stops?: [number, number[]][]; line?: number[] }
    if (!gr || typeof gr !== 'object' || !gr.stops?.length || !gr.line) {
      const c = rgba(style)
      return () => c
    }
    const [lx0, ly0, lx1, ly1] = gr.line, dx = lx1 - lx0, dy = ly1 - ly0, l2 = dx * dx + dy * dy || 1
    const stops = gr.stops
    return (px, py) => {
      const t = ((px + 0.5 - lx0) * dx + (py + 0.5 - ly0) * dy) / l2
      if (t <= stops[0][0]) return stops[0][1]
      for (let i = 1; i < stops.length; i++) if (t <= stops[i][0]) {
        const [a0, c0] = stops[i - 1], [a1, c1] = stops[i], k = (t - a0) / (a1 - a0 || 1)
        return c0.map((v, j) => v + (c1[j] - v) * k)
      }
      return stops[stops.length - 1][1]
    }
  }
  function blend(px: number, py: number, [r, g, b, a]: number[]) {
    const k = (py * w + px) * 4, al = a * ctx.globalAlpha, da = img.px[k + 3]
    const oa = al + da * (1 - al)
    if (oa <= 0) return
    img.px[k] = (r * al + img.px[k] * da * (1 - al)) / oa
    img.px[k + 1] = (g * al + img.px[k + 1] * da * (1 - al)) / oa
    img.px[k + 2] = (b * al + img.px[k + 2] * da * (1 - al)) / oa
    img.px[k + 3] = oa
  }
  return ctx as unknown as CanvasRenderingContext2D
}

// An RGBA PNG of a painted canvas.
function png(canvas: HTMLCanvasElement): Buffer {
  const img = pixels.get(canvas)
  if (!img) throw new Error('that canvas was not painted')
  const { w, h, px } = img
  const raw = Buffer.alloc((w * 4 + 1) * h)
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const k = (y * w + x) * 4, o = y * (w * 4 + 1) + 1 + x * 4
    raw[o] = Math.round(px[k]); raw[o + 1] = Math.round(px[k + 1]); raw[o + 2] = Math.round(px[k + 2]); raw[o + 3] = Math.round(px[k + 3] * 255)
  }
  const crcTable = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0 })
  const crc = (b: Buffer) => { let c = 0xffffffff; for (const v of b) c = crcTable[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0 }
  const chunk = (type: string, data: Buffer) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length)
    const body = Buffer.concat([Buffer.from(type, 'ascii'), data])
    const sum = Buffer.alloc(4); sum.writeUInt32BE(crc(body))
    return Buffer.concat([len, body, sum])
  }
  const head = Buffer.alloc(13)
  head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 6
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))])
}

// --- Walking a scene ----------------------------------------------------------------------
const hex = (c: Color) => '#' + c.getHexString()
const r4 = (n: number) => Math.round(n * 1e4) / 1e4

type Look = {
  c: string // colour
  o: number // opacity, 1 = solid
  e?: string // glow colour
  met?: number
  rough?: number
  basic?: boolean // unlit
  text?: { text: string; fg: string; bg: string }
  tex?: string // the texture's maker in scene/textures.ts (brickTex, sidingTex...)
  tile?: [number, number] // curtain glass: units one window picture covers, across and up
  club?: boolean // glows the nightclub's colour (the Vanguard penthouse, clubLeds.ts)
  live?: string // a piece the client moves: "<kind>:x,y,z,turn,size" (liveOf, client/LandmarkLife)
}

// Curtain glass (curtainTex: the office towers' and landmarks' glass walls) keeps its windows in
// Roblox as a tiled picture over the part (Builder), as big as the web's: how many units one
// picture covers across and up on its flat front face, from the geometry's own UVs and the
// texture's repeat. Read off the biggest triangle facing along the geometry's z (a plane, or an
// extruded shape's front).
function curtainTile(geo: BufferGeometry, m: Matrix4, repeat: { x: number; y: number }): [number, number] | undefined {
  const pos = geo.getAttribute('position'), uv = geo.getAttribute('uv')
  if (!pos || !uv) return undefined
  const idx = geo.getIndex()
  const n = idx ? idx.count : pos.count
  const at = (k: number) => (idx ? idx.getX(k) : k)
  const P = [new Vector3(), new Vector3(), new Vector3()]
  const e1 = new Vector3(), e2 = new Vector3(), nrm = new Vector3()
  let best = 0, tile: [number, number] | undefined
  for (let t = 0; t + 2 < n; t += 3) {
    const v = [at(t), at(t + 1), at(t + 2)]
    for (let j = 0; j < 3; j++) P[j].fromBufferAttribute(pos, v[j])
    e1.subVectors(P[1], P[0]); e2.subVectors(P[2], P[0])
    nrm.crossVectors(e1, e2)
    const area = nrm.length()
    if (area <= best || Math.abs(nrm.z) < 0.9 * area) continue
    const du1 = uv.getX(v[1]) - uv.getX(v[0]), dv1 = uv.getY(v[1]) - uv.getY(v[0])
    const du2 = uv.getX(v[2]) - uv.getX(v[0]), dv2 = uv.getY(v[2]) - uv.getY(v[0])
    const det = du1 * dv2 - du2 * dv1
    if (Math.abs(det) < 1e-9) continue
    // Where a step along u and along v goes, in the model's own units (its scale included).
    const lin = new Matrix3().setFromMatrix4(m)
    const dPu = e1.clone().multiplyScalar(dv2).addScaledVector(e2, -dv1).divideScalar(det).applyMatrix3(lin)
    const dPv = e2.clone().multiplyScalar(du1).addScaledVector(e1, -du2).divideScalar(det).applyMatrix3(lin)
    best = area
    tile = [r4(dPu.length() / (repeat.x || 1)), r4(dPv.length() / (repeat.y || 1))]
  }
  return tile
}

// ---------------------------------------------------------------------------------------------
// The season-only pieces (see the call above). A stand-in PropKit (propKit.tsx) keeps each shape it
// is asked for apart, with its place, instead of merging them, so two seasons' props can be
// compared shape by shape. Shapes are compared by kind, size and place only: a colour that changes
// with the season (leaves, hedges, grass) is SeasonLook's recolouring, not a new piece.
type PropLook = { c: string; r?: number; m?: number; e?: string; cast?: boolean; glow?: unknown; use?: { uuid: string } }
type Shape = { key: string; group: string; look: PropLook; geo: () => BufferGeometry; mx: Matrix4 }
type V3 = [number, number, number]
const SEASONS = ['winter', 'spring', 'summer', 'fall'] as const

async function seasonPieces(models: { id: string; kind: string; level?: number; block?: string; pieces: Piece[] }[], geos: Map<BufferGeometry, number>, geoList: Geo[]) {
  const THREE = await import('three')
  const real = await import('./scene/season')
  const decor = await import('./scene/decorProps')
  // Each prop of decorProps.ts that changes with the season, as the town above drew it (propKit
  // keeps each one built, so these are the very shapes the models were drawn with).
  const pick = (d: typeof decor) => ({
    oak: d.DECOR_PROPS.oak, pine: d.DECOR_PROPS.pine, hedge: d.DECOR_PROPS.hedge,
    'wild-oak': d.WILD_PROPS.oak, 'wild-pine': d.WILD_PROPS.pine, 'wild-rock': d.WILD_PROPS.boulder,
  }) as unknown as Record<string, () => unknown>
  const drawn = pick(decor)
  // propKit's own grouping: one mesh per look, in the order looks are first used.
  const groupOf = (l: PropLook) => (l.use ? `use${l.use.uuid}|${l.cast ? 1 : 0}` : l.glow ? `glow${l.glow}` : `${l.c}|${l.r ?? 0.8}|${l.m ?? 0}|${l.e ?? ''}|${l.cast ? 1 : 0}`)
  const euler = (r?: V3) => new Quaternion().setFromEuler(new Euler(r?.[0] ?? 0, r?.[1] ?? 0, r?.[2] ?? 0, 'YXZ'))
  const at = (p: V3, q: Quaternion, s: V3) => new Matrix4().compose(new Vector3(...p), q, new Vector3(...s))
  class Recorder {
    shapes: Shape[] = []
    private put(look: PropLook, kind: string, geo: () => BufferGeometry, mx: Matrix4) {
      this.shapes.push({ key: `${kind}|${mx.elements.map((x) => Math.round(x * 1e4)).join(',')}`, group: groupOf(look), look, geo, mx })
      return this
    }
    add(look: PropLook, geo: BufferGeometry, p: V3, r?: V3, s: V3 = [1, 1, 1]) {
      return this.put(look, `${geo.type}${JSON.stringify((geo as { parameters?: unknown }).parameters ?? {})}`, () => geo, at(p, euler(r), s))
    }
    box(look: PropLook, s: V3, p: V3, r?: V3) {
      return this.put(look, 'box', () => new THREE.BoxGeometry(1, 1, 1), at(p, euler(r), s))
    }
    cyl(look: PropLook, rt: number, rb: number, h: number, p: V3, r?: V3, n = 10) {
      return this.put(look, `cyl${rt / rb}|${n}`, () => new THREE.CylinderGeometry(rt / rb, 1, 1, n), at(p, euler(r), [rb, h, rb]))
    }
    rod(look: PropLook, a: V3, b: V3, rad: number, n = 6) {
      const d = new Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2])
      const len = d.length()
      const q = new Quaternion().setFromUnitVectors(new Vector3(0, 1, 0), d.normalize())
      return this.put(look, `rod${n}`, () => new THREE.CylinderGeometry(1, 1, 1, n, 1, true), at([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2], q, [rad, len, rad]))
    }
    sphere(look: PropLook, rad: number, p: V3, s: V3 = [1, 1, 1], w = 10, h = 6, cap = Math.PI) {
      return this.put(look, `sph${w}|${h}|${cap}`, () => new THREE.SphereGeometry(1, w, h, 0, Math.PI * 2, 0, cap), at(p, euler(), [rad * s[0], rad * s[1], rad * s[2]]))
    }
    ico(look: PropLook, rad: number, p: V3, s: V3 = [1, 1, 1], detail = 1) {
      const make = () => {
        const g = new THREE.IcosahedronGeometry(1, detail)
        g.computeVertexNormals()
        return g
      }
      return this.put(look, `ico${detail}`, make, at(p, euler(), [rad * s[0], rad * s[1], rad * s[2]]))
    }
    cone(look: PropLook, rad: number, h: number, p: V3, r?: V3, n = 10) {
      return this.put(look, `cone${n}`, () => new THREE.ConeGeometry(1, 1, n), at(p, euler(r), [rad, h, rad]))
    }
    torus(look: PropLook, R: number, t: number, p: V3, r?: V3, arc = Math.PI * 2, seg = 16, tube = 5) {
      return this.put(look, `tor${R}|${t}|${arc}|${seg}|${tube}`, () => new THREE.TorusGeometry(R, t, tube, seg, arc), at(p, euler(r), [1, 1, 1]))
    }
  }
  // Every prop's shapes in a season (null: today's, as drawn above), from a fresh load of the scene
  // modules with the season (and the stand-in PropKit) swapped in.
  const record = async (season: string | null) => {
    vi.resetModules()
    vi.doMock('./scene/propKit', () => ({
      PropKit: Recorder,
      prop: (_key: string, make: (k: Recorder) => void) => {
        const k = new Recorder()
        make(k)
        return k.shapes
      },
      PropMesh: () => null,
      propMat: () => null,
    }))
    vi.doMock('./scene/season', pureSeason(season))
    const out: Record<string, Shape[]> = {}
    for (const [name, make] of Object.entries(pick(await import('./scene/decorProps')))) out[name] = make() as Shape[]
    return out
  }
  const today = await record(null)
  // What each season adds to each prop, and the looks (by today's mesh order) it leaves out.
  const adds: Record<string, Record<string, Shape[]>> = {}
  const leaves: Record<string, Record<number, string[]>> = {}
  for (const season of SEASONS) {
    if (season === real.SEASON) continue
    const then = await record(season)
    for (const [name, now] of Object.entries(today)) {
      const left = new Map<string, number>()
      for (const s of now) left.set(s.key, (left.get(s.key) ?? 0) + 1)
      const extra: Shape[] = []
      const kept = new Map<string, number>()
      for (const s of then[name]) {
        if ((left.get(s.key) ?? 0) > 0) {
          left.set(s.key, left.get(s.key)! - 1)
          kept.set(s.key, (kept.get(s.key) ?? 0) + 1)
        } else extra.push(s)
      }
      if (extra.length) (adds[name] ??= {})[season] = extra
      // A look whose every shape is gone that season is hidden then.
      const order = [...new Set(now.map((s) => s.group))]
      order.forEach((group, i) => {
        const gone = now.filter((s) => s.group === group).every((s) => {
          const n = kept.get(s.key) ?? 0
          if (n > 0) kept.set(s.key, n - 1)
          return n === 0
        })
        if (gone) ((leaves[name] ??= {})[i] ??= []).push(season)
      })
    }
  }
  vi.doUnmock('./scene/propKit')
  vi.doMock('./scene/season', pureSeason(null))
  // Which prop and look each of today's meshes is (props share some: the wild land's grass and
  // pebbles are the same shapes round an oak, a pine or a boulder), and each prop's meshes.
  const meshOf = new Map<number, { name: string; group: number }[]>()
  const meshesOf = new Map<string, number[]>()
  for (const [name, make] of Object.entries(drawn)) {
    const ids: number[] = []
    ;(make() as { geo: BufferGeometry }[]).forEach((b, group) => {
      const id = geos.get(b.geo)
      if (id === undefined) return
      ids.push(id)
      if (!meshOf.has(id)) meshOf.set(id, [])
      meshOf.get(id)!.push({ name, group })
    })
    meshesOf.set(name, ids)
  }
  const extras: typeof models = []
  for (const model of models) {
    if (model.kind !== 'building') continue
    // Each prop in the model, where it stands: one whose every mesh is there, in the same place.
    const at = new Map<string, Piece[]>()
    for (const piece of model.pieces) {
      for (const hit of meshOf.get(piece.g) ?? []) {
        const k = `${hit.name}|${piece.m.join(',')}`
        if (!at.has(k)) at.set(k, [])
        at.get(k)!.push(piece)
      }
    }
    const props = new Map<string, { name: string; m: number[] }>()
    for (const [k, pieces] of at) {
      const name = k.slice(0, k.indexOf('|'))
      if (!meshesOf.get(name)!.every((id) => pieces.some((p) => p.g === id))) continue
      props.set(k, { name, m: pieces[0].m })
      for (const piece of pieces) {
        const group = meshOf.get(piece.g)!.find((h) => h.name === name)!.group
        const hide = leaves[name]?.[group]
        if (hide) piece.hide = hide
      }
    }
    for (const season of SEASONS) {
      const root = new THREE.Group()
      for (const { name, m } of props.values()) {
        const place = new Matrix4().fromArray(m)
        for (const s of adds[name]?.[season] ?? []) {
          const mesh = new Mesh(s.geo(), new THREE.MeshStandardMaterial({ color: s.look.c, roughness: s.look.r ?? 0.8, metalness: s.look.m ?? 0 }))
          mesh.matrixAutoUpdate = false
          mesh.matrix.multiplyMatrices(place, s.mx)
          root.add(mesh)
        }
      }
      if (!root.children.length) continue
      const name = `${model.id}@${model.level ?? 1}${model.block ? `/${model.block}` : ''}`
      extras.push({ id: `season:${name}:${season}`, kind: 'season', pieces: walk(root, geos, geoList) })
    }
  }
  models.push(...extras)
}

function cssColor(s: string): string | null {
  try {
    return hex(new Color().setStyle(s))
  } catch {
    return null
  }
}

function lookOf(m: Material, tint?: Color): Look | null {
  const sm = m as MeshStandardMaterial & { color?: Color; emissive?: Color; emissiveIntensity?: number; map?: { image?: unknown; userData?: Record<string, unknown> } | null }
  if (!m.visible || (m as { colorWrite?: boolean }).colorWrite === false) return null
  const o = m.transparent ? m.opacity : 1
  if (o < 0.02) return null
  const color = sm.color ? sm.color.clone() : new Color(1, 1, 1)
  // Live water (liveWater.ts) is white until its shader paints it: run the shader hook on a stand-in
  // to read its deep and shallow colours, and take the colour between them.
  if (m.userData?.live && m.onBeforeCompile) {
    const sh = { uniforms: {} as Record<string, { value: unknown }>, vertexShader: '', fragmentShader: '', defines: {} }
    try {
      m.onBeforeCompile(sh as never, null as never)
    } catch {
      // Only the uniforms matter here.
    }
    const deep = sh.uniforms.uDeep?.value as Color | undefined, shallow = sh.uniforms.uShallow?.value as Color | undefined
    if (deep && shallow) color.copy(deep).lerp(shallow, 0.5)
  }
  if (tint) color.multiply(tint)
  const look: Look = { c: hex(color), o: r4(o) }
  const img = sm.map?.image as HTMLCanvasElement | undefined
  const paint = img && paints.get(img)
  const raster = img && !paint && batching.off ? pixels.get(img) : undefined
  if (raster) {
    // An image painted for real (the ground textures): its average colour. Race venues only; the
    // countryside was always exported with the material's own colour, and its meshes are uploaded.
    const sum = [0, 0, 0]
    let n = 0
    for (let k = 0; k < raster.px.length; k += 4) {
      const a = raster.px[k + 3]
      for (let c = 0; c < 3; c++) sum[c] += raster.px[k + c] * a
      n += a
    }
    if (n > 0) look.c = hex(new Color(sum[0] / n / 255, sum[1] / n / 255, sum[2] / n / 255).convertSRGBToLinear().multiply(color))
  }
  if (paint) {
    // The largest fill is the board's colour; lettering keeps its own.
    const bg = paint.fills.reduce<{ color: string; area: number } | null>((a, f) => (!a || f.area > a.area ? f : a), null)
    const bgc = bg && cssColor(bg.color)
    if (bgc) look.c = hex(new Color(bgc).multiply(color))
    const label = paint.texts.map((t) => t.text).join(' ').trim()
    if (label) look.text = { text: label, fg: cssColor(paint.texts[0].color) ?? '#000000', bg: bgc ?? look.c }
  }
  if (sm.emissive && (sm.emissiveIntensity ?? 1) > 0 && sm.emissive.getHex() !== 0) {
    look.e = hex(sm.emissive.clone().multiplyScalar(Math.min(1, sm.emissiveIntensity ?? 1)))
  }
  const tex = sm.map?.userData?.rbxTex
  if (typeof tex === 'string') look.tex = tex
  if ('metalness' in sm) look.met = r4(sm.metalness)
  if ('roughness' in sm) look.rough = r4(sm.roughness)
  if ((m as { type: string }).type === 'MeshBasicMaterial') look.basic = true
  return look
}

const visible = (o: Object3D, root: Object3D) => {
  for (let c: Object3D | null = o; c && c !== root.parent; c = c.parent) if (!c.visible) return false
  return true
}

// One drawn piece: its geometry (by id), where it is, and how it looks.
type Piece = { g: number; group?: number; m: number[]; look: Look; spin?: number; hide?: string[] }

type Geo = { type: string; params: Record<string, unknown>; pos: number[]; idx: number[]; nrm?: number[]; col?: number[] }

// A shape's numbers, rounded, and a hash of them (what makes two shapes the same). Every mod draws
// the whole car again, so most shapes come round many times: one whose raw numbers have been read
// before gets the same answer without rounding and writing them all out again (that was 4/10 of the
// export's time). The last few hundred MB of them are kept.
type Read = { sum: string; geo: Geo }
const shapesRead = new Map<string, Read>()
let shapesHeld = 0
const HOLD = 24e6 // numbers
function readShape(g: BufferGeometry): Read {
  const params = { ...((g as { parameters?: Record<string, unknown> }).parameters ?? {}) }
  // Material groups: which triangles each material slot draws.
  const groups = g.groups.map((x) => ({ start: x.start, count: x.count, materialIndex: x.materialIndex ?? 0 }))
  const raw = createHash('sha1').update(JSON.stringify([g.type, params, groups]))
  let plain = true
  let numbers = 0
  for (const a of [g.getAttribute('position'), g.index, g.getAttribute('normal'), g.getAttribute('color')]) {
    if (!a) {
      raw.update('|none')
      continue
    }
    const list = (a as { array?: ArrayBufferView & { length: number } }).array
    if (!(a as { isBufferAttribute?: boolean }).isBufferAttribute || !ArrayBuffer.isView(list)) {
      plain = false // (numbers shared between attributes: read the long way)
      break
    }
    raw.update(`|${list.constructor.name},${a.itemSize},${a.count},${a.normalized}|`).update(new Uint8Array(list.buffer, list.byteOffset, list.byteLength))
    numbers += list.length
  }
  const key = plain ? raw.digest('hex') : ''
  const before = plain ? shapesRead.get(key) : undefined
  if (before) return before
  const pos = g.getAttribute('position')
  const p: number[] = []
  for (let i = 0; i < pos.count; i++) p.push(r4(pos.getX(i)), r4(pos.getY(i)), r4(pos.getZ(i)))
  const idx: number[] = g.index ? Array.from(g.index.array as ArrayLike<number>) : Array.from({ length: pos.count }, (_, i) => i)
  const n = g.getAttribute('normal')
  const nrm: number[] | undefined = n ? [] : undefined
  if (n && nrm) for (let i = 0; i < n.count; i++) nrm.push(r4(n.getX(i)), r4(n.getY(i)), r4(n.getZ(i)))
  const c = g.getAttribute('color')
  const col: number[] | undefined = c ? [] : undefined
  if (c && col) for (let i = 0; i < c.count; i++) col.push(r4(c.getX(i)), r4(c.getY(i)), r4(c.getZ(i)))
  const sum = createHash('sha1').update(JSON.stringify([g.type, params, p, idx, nrm, col, groups])).digest('hex')
  const geo = { type: g.type, params, pos: p, idx, nrm, col, groups } as Geo
  const shape = { sum, geo }
  if (plain) {
    if (shapesHeld > HOLD) {
      shapesRead.clear()
      shapesHeld = 0
    }
    shapesRead.set(key, shape)
    shapesHeld += numbers
  }
  return shape
}

// "<kind>:x,y,z,turn,size" for a piece of something that moves: the middle, quarter-free turn (radians
// about y) and size of the nearest group with a userData.rbxLive kind, in the model's own units.
function liveOf(mesh: Object3D, root: Object3D, inv: Matrix4): string | undefined {
  let o: Object3D | null = mesh
  while (o && o !== root && !o.userData.rbxLive) o = o.parent
  if (!o || !o.userData.rbxLive) return undefined
  const e = new Matrix4().multiplyMatrices(inv, o.matrixWorld).elements
  const n = (v: number) => String(Math.round(v * 1000) / 1000)
  return `${o.userData.rbxLive}:${[e[12], e[13], e[14], Math.atan2(e[8], e[10]), Math.hypot(e[4], e[5], e[6])].map(n).join(',')}`
}

// Per list of shapes: the same shape drawn again maps to the id it already has in that list.
const sameShapes = new WeakMap<Geo[], Map<string, number>>()
function walk(root: Object3D, geos: Map<BufferGeometry, number>, geoList: Geo[]) {
  root.updateMatrixWorld(true)
  const inv = new Matrix4().copy(root.matrixWorld).invert()
  const out: Piece[] = []
  const geoId = (g: BufferGeometry) => {
    let id = geos.get(g)
    if (id !== undefined) return id
    const pos = g.getAttribute('position')
    if (!pos) return -1
    const { sum, geo } = readShape(g)
    let sameShape = sameShapes.get(geoList)
    if (!sameShape) sameShapes.set(geoList, (sameShape = new Map()))
    id = sameShape.get(sum)
    if (id === undefined) {
      id = geoList.length
      geoList.push(geo)
      sameShape.set(sum, id)
    }
    geos.set(g, id)
    return id
  }
  root.traverse((o) => {
    const mesh = o as Mesh
    if (!mesh.isMesh || !visible(o, root)) return
    const g = geoId(mesh.geometry)
    if (g < 0) return
    const mats = Array.isArray(mesh.material) ? mesh.material : [mesh.material]
    const base = new Matrix4().multiplyMatrices(inv, mesh.matrixWorld)
    // A piece that moves in the game (userData.rbxLive on it or a group round it, client/LandmarkLife):
    // what it's part of and where that stands, so the client can move it about its own middle.
    const live = liveOf(mesh, root, inv)
    // Curtain glass: how big its window picture is, and whether it glows with the club.
    const glassOf = (look: Look | null, mat: Material, m: Matrix4) => {
      if (look && live) look.live = live
      if (!look || look.tex !== 'curtainTex') return look
      const map = (mat as MeshStandardMaterial).map
      const tile = map && curtainTile(mesh.geometry, m, map.repeat)
      if (tile) look.tile = tile
      if (mat.userData?.clubLed) look.club = true
      return look
    }
    const emit = (m: Matrix4, tint?: Color) => {
      const start = out.length
      const groups = mesh.geometry.groups
      if (Array.isArray(mesh.material) && groups.length) {
        groups.forEach((gr, gi) => {
          const look = glassOf(lookOf(mats[gr.materialIndex ?? 0], tint), mats[gr.materialIndex ?? 0], m)
          if (look) out.push({ g, group: gi, m: m.elements.map(r4), look })
        })
      } else {
        const look = glassOf(lookOf(mats[0], tint), mats[0], m)
        if (look) out.push({ g, m: m.elements.map(r4), look })
      }
      // A turning part (a fly-over's rotor or prop): which of the model's spinners it belongs to.
      const spin = mesh.userData.rbxSpin as number | undefined
      if (spin !== undefined) for (let k = start; k < out.length; k++) out[k].spin = spin
    }
    const inst = mesh as InstancedMesh
    if (inst.isInstancedMesh) {
      const im = new Matrix4()
      const tint = new Color()
      for (let i = 0; i < inst.count; i++) {
        inst.getMatrixAt(i, im)
        const s = new Vector3().setFromMatrixScale(im)
        if (s.x * s.y * s.z === 0) continue // a hidden slot
        if (inst.instanceColor) inst.getColorAt(i, tint)
        emit(new Matrix4().multiplyMatrices(base, im), inst.instanceColor ? tint.clone() : undefined)
      }
    } else emit(base)
  })
  return out
}

// --- Pattern tiles -------------------------------------------------------------------------
// Value noise that repeats every `p` cells, so a tile's edges meet.
const hash2 = (x: number, y: number, seed: number) => {
  const v = Math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453
  return v - Math.floor(v)
}
function noise(x: number, y: number, p: number, seed: number) {
  const ix = Math.floor(x), iy = Math.floor(y)
  const fx = x - ix, fy = y - iy
  const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
  const w = (i: number) => ((i % p) + p) % p
  const h = (i: number, j: number) => hash2(w(i), w(j), seed)
  const top = h(ix, iy) + (h(ix + 1, iy) - h(ix, iy)) * sx
  const bottom = h(ix, iy + 1) + (h(ix + 1, iy + 1) - h(ix, iy + 1)) * sx
  return top + (bottom - top) * sy
}
// The shader's three-octave noise, at f cells a unit over a tile `span` units wide.
const fbm = (u: number, v: number, f: number, span: number, seed: number) => {
  const p = Math.round(f * span)
  const k = p / span
  return noise(u * k, v * k, p, seed) * 0.55 + noise(u * k * 2, v * k * 2, p * 2, seed + 1) * 0.3 + noise(u * k * 4, v * k * 4, p * 4, seed + 2) * 0.15
}
const smooth = (a: number, b: number, x: number) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)))
  return t * t * (3 - 2 * t)
}
type Over = [number, number, number, number]
const CLEAR: Over = [0, 0, 0, 0]
const BLACK = (a: number): Over => [3, 3, 3, a]
const WHITE = (a: number): Over => [255, 255, 255, a]
// Camo's blobs: dark, darker, and light flecks between the dark ones.
const camo = (u: number, v: number, span: number, edge: number): Over => {
  const a = fbm(u, v, 6.5, span, 1), b = fbm(u, v, 6.5, span, 11), l = fbm(u, v, 8, span, 21)
  const darker = smooth(0.56 - edge, 0.56 + edge, b), dark = smooth(0.5 - edge, 0.5 + edge, a)
  if (darker > 0.5) return BLACK(0.74)
  if (dark > 0.5) return BLACK(0.45)
  return smooth(0.63 - edge, 0.63 + edge, l) > 0.5 ? WHITE(0.4) : CLEAR
}
// [pattern id, tile size (units), colour at (u, v)].
const PATTERN_TILES: [string, number, (u: number, v: number, span: number) => Over][] = [
  ['camo', 2, (u, v, s) => camo(u, v, s, 0.012)],
  ['digicamo', 2, (u, v, s) => {
    const c = s / 72
    return camo(Math.floor(u / c) * c, Math.floor(v / c) * c, s, 0)
  }],
  ['tiger', 2, (u, v, s) => {
    // Dark stripes across, wavering, thinning out to points.
    const w = u * ((2 * Math.PI * 13) / s) + v * ((2 * Math.PI * 4) / s) + fbm(u, v, 4, s, 31) * 6
    const t = Math.sin(w) * 0.5 + 0.5
    const k = 0.55 + 0.4 * hash2(Math.floor(w / (2 * Math.PI)), 0, 37)
    return BLACK(0.94 * smooth(k, k + 0.05, t))
  }],
  ['checker', 2, (u, v, s) => ((Math.floor(u / (s / 28)) + Math.floor(v / (s / 28))) % 2 ? BLACK(0.99) : CLEAR)],
  ['carbon', 2, (u, v, s) => {
    const c = s / 90
    const cx = Math.floor(u / c), cy = Math.floor(v / c)
    const along = (cx + cy) % 2 === 0
    const across = along ? v / c - cy : u / c - cx
    const sheen = 0.5 + 0.5 * Math.sin(across * Math.PI)
    return BLACK(1 - 0.35 * sheen * (along ? 0.75 : 0.45))
  }],
  ['hex', 0.075 * 1.732 * 15, (u, v) => {
    // A honeycomb of cells in two shades, with dark seams.
    const hx = u / 0.075, hy = v / 0.075
    const ry = 1.732
    const mod = (a: number, b: number) => a - b * Math.floor(a / b)
    const a = [mod(hx, 1) - 0.5, mod(hy, ry) - ry / 2]
    const b = [mod(hx - 0.5, 1) - 0.5, mod(hy - ry / 2, ry) - ry / 2]
    const g = a[0] * a[0] + a[1] * a[1] < b[0] * b[0] + b[1] * b[1] ? a : b
    const d = Math.max(Math.abs(g[0]) * 0.5 + Math.abs(g[1]) * 0.866, Math.abs(g[0]))
    if (smooth(0.44, 0.47, d) > 0.5) return BLACK(0.6)
    return hash2(Math.floor(hx - g[0] + 0.5), Math.floor(hy - g[1] + 0.5), 41) > 0.5 ? CLEAR : BLACK(0.22)
  }],
  ['splatter', 2, (u, v, s) => {
    if (fbm(u, v, 14, s, 51) > 0.7) return BLACK(0.88)
    if (noise((u * 140) / s, (v * 140) / s, 140, 61) > 0.93 && fbm(u, v, 6, s, 71) > 0.5) return WHITE(0.95)
    return fbm(u, v, 9, s, 81) > 0.65 ? WHITE(0.75) : CLEAR
  }],
  ['flames', 2, (u, v, s) => {
    // Tongues licking back along the tile, yellow at the root through orange to red tips, outlined.
    const w = ((v * 44) / s) * 2 + fbm(u, v, 5, s, 91) * 3
    const tongue = Math.pow(Math.sin(w) * 0.5 + 0.5, 1.6)
    const back = s - u
    const edge = (0.4 * (1 - tongue) + 0.04) * s * 0.5
    if (back < edge) return CLEAR
    if (back < edge + 0.02) return BLACK(1)
    const t = smooth(edge + 0.02, edge + 0.3 * s, back)
    return [255 * (0.85 + 0.15 * t), 255 * (0.06 + 0.79 * t), 255 * (0.02 + 0.08 * t), 1]
  }],
  ['signature', 2.5, (u, v, s) => {
    // A dark sash sweeping back, edged in gold.
    const side = (v * 1.4 - u * 0.55) * 1.6 * (2 / s)
    const f = Math.abs(side - Math.floor(side) - 0.5) - 0.28
    if (Math.abs(f) < 0.012) return [255, 200, 61, 1]
    return f > 0.02 ? CLEAR : BLACK(0.78)
  }],
  ['pinstripe', 2, (u, v) => (Math.abs((v / 0.05) % 1 - 0.5) * 0.05 < 0.0025 ? WHITE(0.65) : CLEAR)],
  ['polka', 0.06 * 33, (u, v) => {
    const dx = (u / 0.06) % 1 - 0.5, dy = (v / 0.06) % 1 - 0.5
    return Math.hypot(dx, dy) < 0.285 ? WHITE(0.75) : CLEAR
  }],
]

const OUT = process.env.RBX_MODELS_OUT ?? 'rbx-models.json'
// Web units one far-city window tile spans across (4 windows; it's twice as tall: 8 floors).
const CITY_TILE = 14

it('exports every building and car', async () => {
  const geos = new Map<BufferGeometry, number>()
  const geoList: Geo[] = []
  const models: { id: string; kind: string; level?: number; block?: string; lot?: number[]; pieces: Piece[]; paint?: number[] }[] = []
  // The far land's wind turbines, for the rotors client/Horizon spins: [x, y, z, yaw, tint].
  const turbines: number[][] = []
  // (Something was left out, so parts.mjs doesn't keep this part.)
  let incomplete = false
  // The far city's towers, which client/Horizon builds itself (windows by day, lit at night):
  // [x, y, z (the middle of each box), width, height, depth, yaw, colour].
  const city: (number | string)[][] = []
  const { BuildingModel } = await import('./scene/BuildingModel')
  const { CarModel } = await import('./scene/CarModel')
  // Where each car's driver sits (tools/interiors, which furnishes every car's cabin): CABIN fills
  // in as the cars are drawn. Taken from the module the cars are drawn with, here at the start:
  // seasonPieces loads the scene's modules afresh, and a CarModel imported after it is a new one
  // whose CABIN is empty (no car in the live game had a driver's seat until 2026-12-28).
  // (undefined in a checkout tools/interiors/apply.mjs hasn't patched.)
  const cabins = ((await import('./scene/CarModel')) as { CABIN?: Record<string, unknown> }).CABIN
  const render = async (el: React.ReactElement) => {
    const r = await ReactThreeTestRenderer.create(el)
    const pieces = walk(r.scene.instance as Object3D, geos, geoList)
    await r.unmount()
    return pieces
  }
  // The ground textures, painted first (textures.ts keeps each image once it's made): the lawn on
  // the town's own land, one image per four tiles, and the meadow past it, one per 16 units.
  const { grassTex, meadowTex } = await import('./scene/textures')
  const { TILE } = await import('./game/data')
  const textures: { key: string; name: string; file: string; span: number }[] = []
  painting = true
  for (const [key, make, span] of [['grass', grassTex, 4 * TILE], ['meadow', meadowTex, 16]] as const) {
    const data = png(make().image as HTMLCanvasElement)
    const name = `${key}-${createHash('sha1').update(data).digest('hex').slice(0, 16)}`
    const file = join(dirname(OUT), 'textures', `${name}.png`)
    mkdirSync(dirname(file), { recursive: true })
    writeFileSync(file, data)
    textures.push({ key, name, file: `${name}.png`, span })
  }
  // The far city's windows (Horizon.tsx City: towerTex by day, towerGlowTex lit at night), one image
  // per 4 windows across and 8 floors up; client/Horizon tiles them over each tower. The night one
  // is made see-through where it's black, so only its lit windows show over the tower.
  {
    const { towerTex, towerGlowTex, curtainTex, curtainGlowTex } = await import('./scene/textures')
    // (And the curtain glass's windows, curtainTex by day and curtainGlowTex lit at night, which
    // Builder tiles over the town's glass towers, each piece at its own size: Look.tile.)
    for (const [key, make, glow] of [['tower', towerTex, false], ['towerGlow', towerGlowTex, true], ['curtain', curtainTex, false], ['curtainGlow', curtainGlowTex, true]] as const) {
      const canvas = make().image as HTMLCanvasElement
      const img = pixels.get(canvas)
      if (img && glow) {
        for (let k = 0; k < img.px.length; k += 4) {
          const a = Math.max(img.px[k], img.px[k + 1], img.px[k + 2]) / 255
          if (a > 0) for (let c = 0; c < 3; c++) img.px[k + c] = Math.min(255, img.px[k + c] / a)
          img.px[k + 3] = a
        }
      }
      const data = png(canvas)
      const name = `${key}-${createHash('sha1').update(data).digest('hex').slice(0, 16)}`
      const file = join(dirname(OUT), 'textures', `${name}.png`)
      mkdirSync(dirname(file), { recursive: true })
      writeFileSync(file, data)
      textures.push({ key, name, file: `${name}.png`, span: key.startsWith('curtain') ? 1 : CITY_TILE })
    }
    // The curtain glass by night: its panes with the lit ones (curtainGlowTex) cut out, so the part
    // under it, turned Neon after dark (client/WindowLights), shows through as lit offices.
    const day = pixels.get(curtainTex().image as HTMLCanvasElement), lit = pixels.get(curtainGlowTex().image as HTMLCanvasElement)
    if (!day || !lit || day.w !== lit.w || day.h !== lit.h) throw new Error('curtain glass pictures were not painted')
    const cv = document.createElement('canvas')
    const px = new Float32Array(day.px)
    for (let k = 0; k < px.length; k += 4) px[k + 3] = 1 - lit.px[k + 3]
    pixels.set(cv, { w: day.w, h: day.h, px })
    const data = png(cv)
    const name = `curtainNight-${createHash('sha1').update(data).digest('hex').slice(0, 16)}`
    writeFileSync(join(dirname(OUT), 'textures', `${name}.png`), data)
    textures.push({ key: 'curtainNight', name, file: `${name}.png`, span: 1 })
  }
  painting = false
  // Custom paint patterns (panelPaint.ts's panPattern), as tiles laid over a panel in its own
  // colour: each pixel is the black, white or fire colour the shader mixes into the panel's colour,
  // and how much. Worked out flat, on one face, from the shader's own sums.
  for (const [id, span, at] of PATTERN_TILES) {
    const N = 256
    const px = new Float32Array(N * N * 4)
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const [r, g, b, a] = at(((x + 0.5) / N) * span, ((y + 0.5) / N) * span, span)
      const k = (y * N + x) * 4
      px[k] = r; px[k + 1] = g; px[k + 2] = b; px[k + 3] = a
    }
    const cv = document.createElement('canvas')
    pixels.set(cv, { w: N, h: N, px })
    const data = png(cv)
    const name = `pattern-${id}-${createHash('sha1').update(data).digest('hex').slice(0, 16)}`
    const file = join(dirname(OUT), 'textures', `${name}.png`)
    mkdirSync(dirname(file), { recursive: true })
    writeFileSync(file, data)
    textures.push({ key: `pattern_${id}`, name, file: `${name}.png`, span })
  }
  if (process.env.RBX_ONLY === 'textures') return void writeFileSync(OUT, JSON.stringify({ textures }))
  // Every building at every level, alone and merged. Most buildings have their own design at each
  // level (a storey, an awning, a sign, a roof garden), so each is drawn at all ten. A merged block
  // is drawn as World.tsx's BuildingLot draws it: the model inside the block's scale, told that
  // scale (MergeScale) so a pair lays out more windows along its length and props, people and
  // cars keep their true size. Shapes: a pair along the model's own x or z, and a 2x2 (a 4x4 is
  // the 2x2 grown twice over; a 2x4 is two 2x2s side by side: game/merge.ts groupParts).
  // A model drawn the same as at the level below isn't kept: the game falls back to the nearest
  // level below (Builder.buildingName). RBX_LEVELS=1,4 draws only those levels (a quicker run).
  const LEVELS = (process.env.RBX_LEVELS ?? '1,2,3,4,5,6,7,8,9,10').split(',').map(Number)
  // RBX_ONLY=outskirts skips the buildings, cars and street pieces (a quicker run while working on
  // the countryside); RBX_ONLY=buildings draws only the buildings.
  const only = process.env.RBX_ONLY
  // RBX_PART: which part of the export this run draws (tools/models/parts.mjs draws them side by side,
  // keeps each one until something it's made from changes, and puts them together): 'buildings',
  // 'cars' (every n-th from the i-th: RBX_SHARD=i/n), 'land' or 'scenes' (the rest).
  const part = process.env.RBX_PART
  const [shard, shards] = (process.env.RBX_SHARD ?? '0/1').split('/').map(Number)
  const mine = (i: number) => !part || i % shards === shard
  const on = (name: string, ...onlys: string[]) => (part ? part === name : !only || onlys.includes(only))
  // Where each stretch of the models begins, with its place in the whole export (parts.mjs puts them
  // back in that order), and how many entries each table held by then.
  const marks: { at: number; order: number[]; had: Record<string, number> }[] = [{ at: 0, order: [0], had: {} }]
  const { MergeScale, KeepShapes } = await import('./scene/mergeScale')
  const { limitFor } = await import('./scene/keepShape')
  const { mergeable } = await import('./game/merge')
  const BLOCKS: [number, number, number][] = [[1, 1, 1], [2, 1, 1], [1, 1, 2], [2, 2, 2]]
  // RBX_BUILDINGS=a,b: only those buildings (with RBX_ONLY=buildings, a quick look at a few).
  const buildingsOnly = process.env.RBX_BUILDINGS?.split(',')
  if (on('buildings', 'buildings')) for (const d of BUILDINGS.filter((d) => !buildingsOnly || buildingsOnly.includes(d.id))) {
    const last = new Map<string, string>()
    for (const level of LEVELS) {
      for (const scale of BLOCKS) {
        const one = scale[0] === 1 && scale[2] === 1
        if (!one && !mergeable(d.id)) continue
        const pieces = await render(
          one ? <BuildingModel def={d} level={level} /> : (
            <group scale={scale}>
              <MergeScale.Provider value={scale}>
                <KeepShapes limit={limitFor(d)}>
                  <BuildingModel def={d} level={level} />
                </KeepShapes>
              </MergeScale.Provider>
            </group>
          ),
        )
        const block = one ? undefined : scale.join('x')
        const key = JSON.stringify(pieces)
        if (last.get(block ?? '') === key) continue
        last.set(block ?? '', key)
        models.push({ id: d.id, kind: 'building', level, block, lot: [d.w * TILE * scale[0], d.h * TILE * scale[2]], pieces })
      }
    }
  }
  if (only === 'buildings') {
    // The landmarks too (drawn again below in a full run).
    const { VanguardTower } = await import('./scene/Landmark')
    const { GlobeTower } = await import('./scene/GlobeTower')
    models.push({ id: 'landmark:vanguard', kind: 'piece', pieces: await render(<group><VanguardTower /></group>) })
    models.push({ id: 'landmark:globe', kind: 'piece', pieces: await render(<group><GlobeTower /></group>) })
    const fd = openSync(`${OUT}.geos`, 'w')
    for (const g of geoList) writeSync(fd, JSON.stringify(g) + '\n')
    closeSync(fd)
    return void writeFileSync(OUT, JSON.stringify({ geosFile: `${basename(OUT)}.geos`, models, textures }))
  }
  // Mods (CarMods.tsx, the Rims and Stance looks): each car drawn with one part fitted at a time
  // and compared with the stock car. The pieces the part adds are its model ("mod:<car>:<part>"),
  // and the stock pieces it takes away (a roof rack where the roof gear was) are listed by index.
  // A stance moves the whole body, so it's kept as numbers instead: how far the body rises.
  const { MODS, modFits } = await import('./game/data')
  // Drawn with geometry lists of their own, so only the pieces a mod adds reach the export.
  type Drawn = { pieces: Piece[]; list: Geo[] }
  const renderApart = async (el: React.ReactElement): Promise<Drawn> => {
    const list: Geo[] = []
    const r = await ReactThreeTestRenderer.create(el)
    const pieces = walk(r.scene.instance as Object3D, new Map(), list)
    await r.unmount()
    return { pieces, list }
  }
  const geoHash = (G: Geo) => createHash('sha1').update(JSON.stringify([G.type, G.params, G.pos, G.idx, G.col ?? null])).digest('hex').slice(0, 16)
  const sigs = new WeakMap<Geo, string>()
  const sigOf = (p: Piece, list: Geo[]) => {
    const G = list[p.g]
    let h = sigs.get(G)
    if (!h) sigs.set(G, (h = geoHash(G)))
    return `${h}/${p.group ?? ''}/${p.m.join(',')}/${JSON.stringify(p.look)}`
  }
  // A piece drawn apart, with its geometry moved into the export's own list (once per shape).
  const byHash = new Map<string, number>()
  const adopt = (p: Piece, list: Geo[]): Piece => {
    const G = list[p.g]
    const h = sigs.get(G) ?? geoHash(G)
    let g = byHash.get(h)
    if (g === undefined) byHash.set(h, (g = geoList.push(G) - 1))
    return { ...p, g }
  }
  // The stock pieces missing from `next`, and the indices of `next`'s pieces stock doesn't have.
  const diff = (stock: Piece[], next: Drawn, stockList = geoList) => {
    const left = new Map<string, number[]>()
    stock.forEach((p, i) => {
      const k = sigOf(p, stockList)
      left.set(k, [...(left.get(k) ?? []), i])
    })
    const added: number[] = []
    next.pieces.forEach((p, i) => {
      const hit = left.get(sigOf(p, next.list))
      if (hit?.length) hit.shift()
      else added.push(i)
    })
    return { dropped: [...left.values()].flat().sort((a, b) => a - b), added }
  }
  const modDrops: Record<string, Record<string, number[]>> = {}
  // The lofted cars (Sparkplug Customs' bodies and the rares redrawn on them): each mod's own pieces
  // that are the car redrawn (a plate moved up over a body kit), not the mod.
  const modRedraws: Record<string, Record<string, number[]>> = {}
  const wheelsOf: Record<string, number[]> = {}
  const hatSpotOf: Record<string, number[]> = {}
  // Each fly-over's turning parts (rotors, props): where it turns about, the axis, how fast, and its pieces.
  const spinsOf: Record<string, { at: number[]; axis: number[]; speed: number; pieces: number[] }[]> = {}
  const rimsOf: Record<string, number[]> = {}
  // Custom panel paint (panelPaint.ts): the hood, the doors and the roof can each have their own
  // colour and pattern. The web's shader picks the panel per pixel from where it is on the body;
  // here the body's paint is cut into those panels the same way, triangle by triangle, as models
  // of their own ("panel:<car>:<hood|doors|roof|body>"), which take the place of its paint.
  const { freshGeo } = await import('./scene/CarModel')
  const { isBike } = await import('./game/data')
  const panelDrops: Record<string, number[]> = {}
  // Each car's trim pieces (game/trim.ts): drawn with a tint, headlights and handles in colours
  // nothing else on a car uses, the pieces that change are its glass, lamps and handles.
  const trimOf: Record<string, Record<string, number[]>> = {}
  const TRIM_MARK: Record<string, string> = { tint: '#0c0e10', lights: '#d3a6ff', handles: '#161616' }
  const panelOf = (p: number[], n: number[], z: number[]) => {
    if (p[1] > z[1] + 0.015 && p[2] < z[0] + 0.02) return 'roof'
    if (n[1] > 0.35 && p[2] > z[0]) return 'hood'
    if (Math.abs(n[0]) > 0.55 && p[2] < z[2] && p[2] > z[3] && p[1] < z[1]) return 'doors'
    return 'body'
  }
  const SOLIDS = (await import('./scene/workshopSeat').catch(() => null))?.SOLIDS
  // A polygon (its corners [x, y, z, normal]) parted into what lies in each panel's solids and the body.
  const cutSolids = (poly: number[][], solids: Record<string, number[][][]>) => {
    const out: Record<string, number[][][]> = {}
    let left = [poly]
    const side = (shape: number[][], [a, b, c, d]: number[], keep: 1 | -1) => {
      const at = shape.map((p) => (d - a * p[0] - b * p[1] - c * p[2]) * keep)
      return shape.flatMap((p, i) => {
        const j = (i + 1) % shape.length, q = shape[j], got = at[i] >= 0 ? [p] : []
        if (at[i] >= 0 === at[j] >= 0) return got
        const t = at[i] / (at[i] - at[j])
        return [...got, p.map((v, k) => v + (q[k] - v) * t)]
      })
    }
    for (const [panel, list] of Object.entries(solids)) for (const planes of list) {
      const next: number[][][] = []
      for (const shape of left) {
        let inside = shape
        const rest: number[][][] = []
        for (const plane of planes) {
          rest.push(side(inside, plane, -1))
          inside = side(inside, plane, 1)
          if (inside.length < 3) break
        }
        if (inside.length < 3) next.push(shape)
        else {
          ;(out[panel] ??= []).push(inside)
          next.push(...rest.filter((r) => r.length > 2))
        }
      }
      left = next
    }
    if (left.length) out.body = left
    return out
  }
  const cutPanels = (car: string, body: string, pieces: Piece[], paint: number[]) => {
    const zones = isBike(body as never) ? undefined : freshGeo(body as never, {}, car).zones
    if (!zones || !paint.length) return
    const solids = SOLIDS?.[car]
    const out: Record<string, Piece[]> = {}
    for (const i of paint) {
      const piece = pieces[i]
      const G = geoList[piece.g]
      const M = new Matrix4().fromArray(piece.m)
      const tri = (G as Geo & { groups?: { start: number; count: number }[] }).groups?.[piece.group ?? -1]
      const idx = tri ? G.idx.slice(tri.start, tri.start + tri.count) : G.idx
      const cut: Record<string, { pos: number[]; nrm: number[] }> = {}
      for (let t = 0; t + 2 < idx.length; t += 3) {
        const vs = [0, 1, 2].map((k) => G.pos.slice(idx[t + k] * 3, idx[t + k] * 3 + 3))
        const mid = [0, 1, 2].map((a) => (vs[0][a] + vs[1][a] + vs[2][a]) / 3)
        const e1 = new Vector3(...vs[1]).sub(new Vector3(...vs[0])), e2 = new Vector3(...vs[2]).sub(new Vector3(...vs[0]))
        const face = e1.cross(e2).normalize()
        const n = G.nrm ? [0, 1, 2].map((a) => G.nrm![idx[t] * 3 + a] + G.nrm![idx[t + 1] * 3 + a] + G.nrm![idx[t + 2] * 3 + a]) : [face.x, face.y, face.z]
        // (A lofted car's panels part along its shut lines, through its triangles.)
        if (solids) {
          const poly = vs.map((v, k) => [...v, ...(G.nrm ? G.nrm.slice(idx[t + k] * 3, idx[t + k] * 3 + 3) : [])])
          for (const [panel, bits] of Object.entries(cutSolids(poly, solids))) {
            const into = (cut[panel] ??= { pos: [], nrm: [] })
            for (const bit of bits) for (let k = 1; k + 1 < bit.length; k++) for (const q of [bit[0], bit[k], bit[k + 1]]) {
              const v = new Vector3(q[0], q[1], q[2]).applyMatrix4(M)
              into.pos.push(r4(v.x), r4(v.y), r4(v.z))
              if (G.nrm) {
                const w = new Vector3(q[3], q[4], q[5]).transformDirection(M)
                into.nrm.push(r4(w.x), r4(w.y), r4(w.z))
              }
            }
          }
          continue
        }
        const len = Math.hypot(n[0], n[1], n[2]) || 1
        const panel = panelOf(mid, n.map((x) => x / len), zones)
        const into = (cut[panel] ??= { pos: [], nrm: [] })
        for (let k = 0; k < 3; k++) {
          const v = new Vector3(...vs[k]).applyMatrix4(M)
          into.pos.push(r4(v.x), r4(v.y), r4(v.z))
          if (G.nrm) {
            const w = new Vector3(...G.nrm.slice(idx[t + k] * 3, idx[t + k] * 3 + 3)).transformDirection(M)
            into.nrm.push(r4(w.x), r4(w.y), r4(w.z))
          }
        }
      }
      for (const [panel, { pos, nrm }] of Object.entries(cut)) {
        const g = geoList.push({ type: 'BufferGeometry', params: {}, pos, idx: pos.map((_, k) => k).slice(0, pos.length / 3), nrm: G.nrm ? nrm : undefined }) - 1
        ;(out[panel] ??= []).push({ g, m: new Matrix4().elements.map(r4), look: piece.look })
      }
    }
    // Only cars whose panels are really apart (some have no hood or doors of their own).
    if (Object.keys(out).length < 2) return
    for (const [panel, list] of Object.entries(out)) models.push({ id: `panel:${car}:${panel}`, kind: 'piece', pieces: list, paint: list.map((_, k) => k) })
    panelDrops[car] = paint
  }
  const stanceOf: Record<string, Record<string, number>> = {}
  const mark = (...order: number[]) => {
    const tables = { cabins: cabins ?? {}, hatSpots: hatSpotOf, modDrops, modRedraws, wheelsOf, rimsOf, spinsOf, stanceOf, panelDrops, trimOf }
    marks.push({ at: models.length, order, had: Object.fromEntries(Object.entries(tables).map(([k, t]) => [k, Object.keys(t).length])) })
  }
  // Sparkplug Customs (tools/workshop, Roblox only): a build is a base car with a front, a back and
  // a hood of its own, any with any. Each base car is drawn once with every front, every back and
  // every hood, and compared triangle by triangle with the stock car: the triangles some front (or
  // back, or hood) takes away are the stock front's (back's, hood's), and what's left is the core,
  // which takes the place of the base car's own pieces at the same places in its list (so its mods,
  // wheels, panels and trim still point at the right pieces). Each is a model of its own,
  // "kit:<car>:front:<id>" / "kit:<car>:back:<id>" / "kit:<car>:hood:<id>", which the game puts on
  // the core. A base car's mods leave out those stock triangles too, so they go on any of them.
  // The two-tones ("kit:<car>:tone:<id>") lie over the paint like the racing stripes, in the
  // second colour (drawn in the stripes' marker blue, which the game paints).
  const wsKit = (await import('./scene/workshopKit').catch(() => null)) as null | {
    WORKSHOP_FRONTS: Record<string, Record<string, unknown>>
    WORKSHOP_BACKS: Record<string, Record<string, unknown>>
    WORKSHOP_HOODS: Record<string, Record<string, unknown>>
    WORKSHOP_TONES: Record<string, Record<string, unknown>>
    WORKSHOP_CARS: { id: string; body: string; colors: string[]; shape: Record<string, unknown>; fronts: string[]; backs: string[]; hoods: string[]; bonnet: string; tones: string[] }[]
  }
  const WORKSHOP = new Map((wsKit?.WORKSHOP_CARS ?? []).map((w) => [w.id, w]))
  const RARE_IDS = new Set(Object.keys((await import('./scene/workshopRares').catch(() => null))?.RARES ?? {}))
  // (And the everyday cars, drawn on the same bodies.)
  for (const id of (await import('./scene/workshopEveryday').catch(() => null))?.EVERYDAY ?? []) RARE_IDS.add(id)
  // The Lucky Roll cars past the Paradox (tools/rollcars) have their mods cut apart the same way: a
  // wing takes their own wings, towers or key, and a body kit beside it must not bring bits of them back.
  const CUT_MODS = new Set(['clockwork', 'cathedral', 'phoenix', 'orrery', 'seraph', 'fossil', 'ronin', 'pharaoh', 'kraken', 'kintsugi', 'dragon'])
  // Every car drawn: the game's own and the base cars (which aren't in CARS).
  const ALL_CARS = [...CARS, ...(wsKit?.WORKSHOP_CARS ?? []).map((w) => ({ id: w.id, body: w.body as (typeof CARS)[number]['body'], colors: w.colors }))]
  type Tri = { key: string; look: string; v: number[]; n?: number[] }
  // A piece's triangles in the car's own space (wound as they face out), each keyed by its look and corners.
  const trisOf = (p: Piece, list: Geo[]): Tri[] => {
    const G = list[p.g] as Geo & { groups?: { start: number; count: number }[] }
    const M = new Matrix4().fromArray(p.m)
    const N = new Matrix3().getNormalMatrix(M)
    const flip = M.determinant() < 0
    const gr = p.group === undefined ? undefined : G.groups?.[p.group]
    const idx = gr ? G.idx.slice(gr.start, gr.start + gr.count) : G.idx
    const look = JSON.stringify(p.look)
    const out: Tri[] = []
    for (let t = 0; t + 2 < idx.length; t += 3) {
      const order = flip ? [0, 2, 1] : [0, 1, 2]
      const v: number[] = [], n: number[] = []
      for (const k of order) {
        const i = idx[t + k]
        const w = new Vector3(G.pos[i * 3], G.pos[i * 3 + 1], G.pos[i * 3 + 2]).applyMatrix4(M)
        v.push(r4(w.x), r4(w.y), r4(w.z))
        if (G.nrm) {
          const q = new Vector3(G.nrm[i * 3], G.nrm[i * 3 + 1], G.nrm[i * 3 + 2]).applyMatrix3(N).normalize()
          n.push(r4(q.x), r4(q.y), r4(q.z))
        }
      }
      const c = [0, 1, 2].map((k) => v.slice(k * 3, k * 3 + 3).map((x) => x.toFixed(3)).join(','))
      const s = c.indexOf([...c].sort()[0])
      out.push({ key: `${look}|${c[s]}|${c[(s + 1) % 3]}|${c[(s + 2) % 3]}`, look, v, n: G.nrm ? n : undefined })
    }
    return out
  }
  // Triangles as one piece (in the car's own space), corners they share kept once: a base car's
  // mods and kits each hold most of a car, and all of them stay in memory till the end.
  const triPiece = (tris: Tri[], look: Piece["look"]): Piece => {
    const smooth = tris.every((t) => t.n)
    const pos: number[] = [], nrm: number[] = [], idx: number[] = []
    const seen = new Map<string, number>()
    for (const t of tris) for (let k = 0; k < 9; k += 3) {
      const v = t.v.slice(k, k + 3), n = smooth ? t.n!.slice(k, k + 3) : []
      const key = `${v.join()}|${n.join()}`
      let i = seen.get(key)
      if (i === undefined) {
        seen.set(key, (i = pos.length / 3))
        pos.push(...v)
        nrm.push(...n)
      }
      idx.push(i)
    }
    const g = geoList.push({ type: 'BufferGeometry', params: {}, pos, idx, nrm: smooth ? nrm : undefined }) - 1
    return { g, m: new Matrix4().elements.map(r4), look }
  }
  // A piece without the triangles in `drop`: itself when it has none of them, null when it's all of them.
  const without = (p: Piece, list: Geo[], drop: Set<string>): Piece | null => {
    const tris = trisOf(p, list)
    const kept = tris.filter((t) => !drop.has(t.key))
    if (kept.length === tris.length) return p
    return kept.length ? triPiece(kept, p.look) : null
  }
  // A lofted car's pieces are merged by look, so a wing and a scoop on one car would both redraw the
  // same whole piece and the first one's redraw would bring back what the second takes away. So
  // whatever any mod takes away is cut out into pieces of its own here (`pieces` gets them at its end,
  // the rest stays in place), and a mod's model holds only what it adds.
  type ModDraw = { id: string; now: Drawn; paint: boolean[]; dropped: number[]; added: number[] }
  const splitMods = (car: string, pieces: Piece[], paint: number[], stock: Set<string>, mods: ModDraw[]) => {
    const left = mods.map((m) => new Set(m.added.flatMap((i) => trisOf(m.now.pieces[i], m.now.list).map((t) => t.key))))
    pieces.slice().forEach((p, i) => {
      const by = mods.flatMap((m, j) => (m.dropped.includes(i) ? [j] : []))
      if (!by.length) return
      const groups = new Map<string, Tri[]>()
      for (const t of trisOf(p, geoList)) {
        const off = by.filter((j) => !left[j].has(t.key)).join()
        groups.set(off, [...(groups.get(off) ?? []), t])
      }
      if (groups.size === 1 && groups.has('')) return
      // (The part no mod touches keeps the piece's place, or when every bit goes, one of the bits.)
      const keep = groups.has('') ? '' : groups.keys().next().value!
      for (const [off, tris] of groups) {
        const at = off === keep ? i : pieces.length
        pieces[at] = triPiece(tris, p.look)
        if (at !== i) {
          if (paint.includes(i)) paint.push(at)
          for (const list of Object.values(trimOf[car] ?? {})) if (list.includes(i)) list.push(at)
        }
        for (const j of off ? off.split(',') : []) ((modDrops[car] ??= {})[mods[j].id] ??= []).push(at)
      }
    })
    for (const m of mods) {
      const own: Piece[] = [], ownPaint: number[] = [], redraws: number[] = []
      for (const i of m.added) {
        const p = m.now.pieces[i], q = without(p, m.now.list, stock)
        if (!q) continue
        if (m.paint[i]) ownPaint.push(own.length)
        if (q !== p) redraws.push(own.length)
        own.push(q === p ? adopt(p, m.now.list) : q)
      }
      models.push({ id: `mod:${car}:${m.id}`, kind: 'piece', pieces: own, paint: ownPaint })
      ;(modRedraws[car] ??= {})[m.id] = redraws
    }
  }
  // A base car drawn with its shape changed, once in each of these paints (CarModel keeps each
  // model's shapes once drawn, so the shape goes in for the draws; ownShape puts the car's own back).
  const { MODEL_SHAPE } = (await import('./scene/carLooks')) as { MODEL_SHAPE: Record<string, { body: string; shape: Record<string, unknown> }> }
  const drawAs = async (c: { id: string; body: string }, shape: Record<string, unknown>, paints: { color: string; stripe?: string; mods?: string[] }[]) => {
    const own = MODEL_SHAPE[c.id]
    MODEL_SHAPE[c.id] = { body: c.body, shape: { ...own.shape, ...shape } }
    try {
      freshGeo(c.body as never, {}, c.id)
      const out: Drawn[] = []
      for (const p of paints) out.push(await renderApart(<CarModel body={c.body as never} model={c.id} color={p.color} stripe={p.stripe} mods={p.mods} />))
      return out
    } finally {
      MODEL_SHAPE[c.id] = own
    }
  }
  const ownShape = (c: { id: string; body: string }) => freshGeo(c.body as never, {}, c.id)
  const workshop = async (c: { id: string; body: string; colors: string[] }, pieces: Piece[]) => {
    const w = WORKSHOP.get(c.id)!
    const stock = pieces.map((p) => trisOf(p, geoList))
    const stockKeys = new Set(stock.flat().map((t) => t.key))
    // Each front and back: its triangles, with which are paint (from a second draw in magenta), and
    // which slot's mods take each away (a garage wing takes the ducktail's place).
    // (Only a body kit touches a front, only a wing a back; a hood mod takes the whole hood.)
    const KIT_SLOTS = { front: ['kit'], back: ['spoiler'], hood: [] as string[] }
    type Part = Tri & { paint: boolean; off: string }
    const drawn: Record<string, { tris: Part[]; keys: Set<string> }> = {}
    for (const [side, ids, flags] of [['front', w.fronts, wsKit!.WORKSHOP_FRONTS], ['back', w.backs, wsKit!.WORKSHOP_BACKS], ['hood', w.hoods, wsKit!.WORKSHOP_HOODS]] as const) {
      for (const id of ids) {
        const sh = flags[id] ?? {}
        const slots = process.env.RBX_MODS === '0' ? [] : KIT_SLOTS[side].filter((slot) => MODS.some((q) => q.slot === slot && modFits(q, c.body as never)))
        const [d, m, ...fitted] = await drawAs(c, sh, [{ color: c.colors[0] }, { color: '#ff00ff' }, ...slots.map((slot) => ({ color: c.colors[0], mods: [MODS.find((q) => q.slot === slot && modFits(q, c.body as never))!.id] }))])
        const gone = fitted.map((f) => {
          const { dropped, added } = diff(d.pieces, f, d.list)
          const kept = new Set(added.flatMap((i) => trisOf(f.pieces[i], f.list).map((t) => t.key)))
          return new Set(dropped.flatMap((i) => trisOf(d.pieces[i], d.list).map((t) => t.key)).filter((key) => !kept.has(key)))
        })
        const offOf = (key: string) => gone.flatMap((keys, i) => (keys.has(key) ? [slots[i]] : [])).join()
        const tris = d.pieces.flatMap((p, j) => trisOf(p, d.list).map((t) => ({ ...t, off: offOf(t.key), paint: !!m.pieces[j] && m.pieces[j].look.c !== p.look.c })))
        drawn[`${side}:${id}`] = { tris, keys: new Set(tris.map((t) => t.key)) }
      }
    }
    const gone = (side: 'front' | 'back' | 'hood') => {
      const out = new Set<string>()
      for (const [k, d] of Object.entries(drawn)) if (k.startsWith(side + ':')) for (const t of stockKeys) if (!d.keys.has(t)) out.add(t)
      return out
    }
    // (The hood a body comes with must draw nothing different, or it wouldn't be the stock car's.)
    const own = drawn[`hood:${w.bonnet}`]
    if (!own || [...stockKeys].some((t) => !own.keys.has(t))) throw new Error(`${c.id}: hood ${w.bonnet} isn't its own (tools/workshop/cars.mjs)`)
    const Fv = gone('front'), Bv = gone('back'), Hv = gone('hood')
    const backOnly = new Set([...Bv].filter((t) => !Fv.has(t)))
    const hoodOnly = new Set([...Hv].filter((t) => !Fv.has(t) && !Bv.has(t)))
    const drop = new Set([...Fv, ...Bv, ...Hv])
    const core = new Set([...stockKeys].filter((t) => !drop.has(t)))
    // The core in the base car's own places.
    pieces.forEach((p, i) => {
      if (!stock[i].some((t) => drop.has(t.key))) return
      const kept = stock[i].filter((t) => !drop.has(t.key))
      pieces[i] = triPiece(kept, p.look)
    })
    // Trim on the kits (lamp glass and lamps; no door handles on a front or back): by the looks
    // of the base car's own trim pieces.
    const trimLooks = Object.entries(trimOf[c.id] ?? {}).filter(([kind]) => kind !== 'handles').map(([kind, list]) => [kind, new Set(list.map((i) => JSON.stringify(pieces[i].look)))] as const)
    for (const [k, d] of Object.entries(drawn)) {
      const [side] = k.split(':')
      const skip = side === 'front' ? new Set([...backOnly, ...hoodOnly]) : side === 'back' ? new Set([...Fv, ...hoodOnly]) : new Set([...Fv, ...backOnly])
      const tris = d.tris.filter((t) => !core.has(t.key) && !skip.has(t.key))
      const groups = new Map<string, Part[]>()
      for (const t of tris) {
        const g = `${t.paint ? 1 : 0}${t.off}${t.look}`
        groups.set(g, [...(groups.get(g) ?? []), t])
      }
      const list: Piece[] = [], paintIdx: number[] = [], offs: Record<string, number[]> = {}
      for (const g of groups.values()) {
        if (g[0].paint) paintIdx.push(list.length)
        for (const slot of g[0].off ? g[0].off.split(',') : []) (offs[slot] ??= []).push(list.length)
        list.push(triPiece(g, JSON.parse(g[0].look)))
      }
      const id = `kit:${c.id}:${k}`
      models.push({ id, kind: 'piece', pieces: list, paint: paintIdx })
      if (Object.keys(offs).length) modDrops[id] = offs // (by slot: src/shared/CustomCars.luau gives them to each mod)
      for (const [kind, looks] of trimLooks) {
        const hit = list.flatMap((p, j) => (looks.has(JSON.stringify(p.look)) ? [j] : []))
        if (hit.length) (trimOf[id] ??= {})[kind] = hit
      }
    }
    for (const id of w.tones) {
      const [d] = await drawAs(c, wsKit!.WORKSHOP_TONES[id], [{ color: c.colors[0], stripe: '#0000fe' }])
      const tris = d.pieces.filter((p) => p.look.c === '#0000fe').flatMap((p) => trisOf(p, d.list))
      if (!tris.length) throw new Error(`${c.id}: two-tone ${id} draws nothing`)
      models.push({ id: `kit:${c.id}:tone:${id}`, kind: 'piece', pieces: [triPiece(tris, JSON.parse(tris[0].look))] })
    }
    ownShape(c)
  }
  // Each car twice in two paints: the pieces that change colour are its paint.
  // RBX_ONLY=cars draws only the cars (RBX_CARS=a,b: only those), a quick look while drawing one.
  const carsOnly = process.env.RBX_CARS?.split(',')
  // The city's service vehicles (tools/servicecars, Roblox only: not in CARS), each as "svc:<id>"
  // in its livery (paint, and stripe for the livery's second colour). None in a checkout that
  // tools/servicecars/apply.mjs hasn't patched.
  if (on('cars', 'cars')) {
    const svc = await import('./scene/serviceCars/index').catch(() => null)
    for (const [i, c] of (svc?.SERVICE_LIST ?? []).entries()) {
      const id = `svc:${c.id}`
      if ((carsOnly && !carsOnly.includes(id)) || !mine(i)) continue
      mark(1, i)
      const a = await render(<CarModel body={c.body as never} model={id} color="#ff00ff" stripe={c.stripe} />)
      const b = await render(<CarModel body={c.body as never} model={id} color="#00ff00" stripe={c.stripe} />)
      const paint = a.flatMap((p, i) => (b[i] && b[i].look.c !== p.look.c ? [i] : []))
      const pieces = await render(<CarModel body={c.body as never} model={id} color={c.paint} stripe={c.stripe} />)
      models.push({ id, kind: 'car', pieces, paint })
      // Its wheels (tyre and rim, each piece centred on its hub), so they roll in the city's
      // traffic (shared/Models/Wheels): CarModel stands them at ±len * 0.33, wid / 2 - 0.02 out, or
      // where tools/coachwork put them.
      const sh = (c as { shape?: { len: number; wid: number; wheel: number } }).shape
      if (sh) {
        const own = (await import('./scene/coach')).COACH[id]
        const hz = sh.len * 0.33, hx = own?.track[0] ?? sh.wid / 2 - 0.02, hy = own?.r ?? sh.wheel
        const list = pieces.flatMap((p, i) => (Math.abs(p.m[13] - hy) < 1e-3 && Math.abs(Math.abs(p.m[14]) - hz) < 1e-3 && Math.abs(Math.abs(p.m[12]) - hx) < 0.2 ? [i] : []))
        if (list.length >= 4) wheelsOf[id] = list
      }
    }
  }
  // The everyday motorbikes without their riders (tools/servicecars/apply.mjs's RIDERLESS): the
  // city's motorcyclists ride them as separate figures, who can be knocked off (client/WorldLife).
  if (on('cars', 'cars')) {
    const cm = (await import('./scene/CarModel')) as { RIDERLESS?: { on: boolean } }
    const flag = cm.RIDERLESS
    if (flag) {
      const BIKES = new Set(['scooter', 'chopper', 'sportbike'])
      for (const [i, c] of CARS.filter((c) => BIKES.has(c.body) && !c.bucks && (c.price ?? 0) > 0 && c.price <= 22000).entries()) {
        const id = `bike:${c.id}`
        if ((carsOnly && !carsOnly.includes(id)) || !mine(i)) continue
        mark(2, i)
        flag.on = true
        try {
          const a = await render(<CarModel body={c.body} model={c.id} color="#ff00ff" />)
          const b = await render(<CarModel body={c.body} model={c.id} color="#00ff00" />)
          const paint = a.flatMap((p, i) => (b[i] && b[i].look.c !== p.look.c ? [i] : []))
          models.push({ id, kind: 'car', pieces: await render(<CarModel body={c.body} model={c.id} color={c.colors[0]} />), paint })
        } finally {
          flag.on = false
        }
      }
    }
  }
  if (on('cars', 'cars')) for (const [i, c] of ALL_CARS.filter((c) => !carsOnly || carsOnly.includes(c.id)).entries()) {
    if (!mine(i)) continue
    mark(3, i)
    const a = await render(<CarModel body={c.body} model={c.id} color="#ff00ff" />)
    const b = await render(<CarModel body={c.body} model={c.id} color="#00ff00" />)
    const paint = a.flatMap((p, i) => (b[i] && b[i].look.c !== p.look.c ? [i] : []))
    const pieces = await render(<CarModel body={c.body} model={c.id} color={c.colors[0]} />)
    models.push({ id: c.id, kind: 'car', pieces, paint })
    const lofted = WORKSHOP.has(c.id) || RARE_IDS.has(c.id)
    const apart = lofted || CUT_MODS.has(c.id)
    // Its racing stripes (drawn only when painted on), in a colour nothing else on a car uses: the
    // game lays them over the car and paints them the stripe colour.
    const striped = await render(<CarModel body={c.body} model={c.id} color={c.colors[0]} stripe="#0000fe" />)
    const stripes = striped.filter((p) => p.look.c === '#0000fe')
    // (The game lifts them 0.3 studs, for the box cars' bodies: src/shared/Models/Paint.luau. These bodies
    // are followed closely, so theirs go down by nearly all of that and lie on the paint.)
    if (lofted) for (const p of stripes) p.m = p.m.map((v, i) => (i === 13 ? v - 0.03 : v))
    if (stripes.length) models.push({ id: `stripe:${c.id}`, kind: 'piece', pieces: stripes })
    const stock = apart ? new Set(pieces.flatMap((p) => trisOf(p, geoList).map((t) => t.key))) : undefined
    if (!apart) cutPanels(c.id, c.body, pieces, paint)
    const trimmed = (await renderApart(<CarModel body={c.body} model={c.id} color="#ff00ff" trim={{ tint: 'limo', lights: 'violet', handles: 'black' }} />)).pieces
    for (const [kind, mark] of Object.entries(TRIM_MARK)) {
      const list = a.flatMap((p, i) => (trimmed[i] && trimmed[i].look.c !== p.look.c && trimmed[i].look.c === mark ? [i] : []))
      if (list.length) (trimOf[c.id] ??= {})[kind] = list
    }
    if (WORKSHOP.has(c.id)) await workshop(c, pieces)
    if (process.env.RBX_MODS === '0') {
      if (apart) cutPanels(c.id, c.body, pieces, paint)
      continue
    }
    const shapeMods: ModDraw[] = []
    for (const m of MODS) {
      if (!modFits(m, c.body) || m.slot === 'tires') continue
      const ma = await renderApart(<CarModel body={c.body} model={c.id} color="#ff00ff" mods={[m.id]} />)
      const { dropped, added } = diff(a, ma)
      if (m.slot === 'stance') {
        // The body's paint, moved up or down: how far it rose.
        const at = ma.pieces.find((p) => p.look.c === '#ff00ff')
        const was = a.find((p) => p.look.c === '#ff00ff')
        if (at && was) (stanceOf[c.id] ??= {})[m.id] = r4(at.m[13] - was.m[13])
        continue
      }
      if (!added.length && !dropped.length) continue
      const mc = await renderApart(<CarModel body={c.body} model={c.id} color={c.colors[0]} mods={[m.id]} />)
      if (apart && m.slot !== 'rims') {
        shapeMods.push({ id: m.id, now: mc, paint: ma.pieces.map((p) => p.look.c === '#ff00ff'), dropped, added })
        continue
      }
      models.push({ id: `mod:${c.id}:${m.id}`, kind: 'piece', pieces: added.map((i) => adopt(mc.pieces[i], mc.list)), paint: added.flatMap((i, k) => (ma.pieces[i].look.c === '#ff00ff' ? [k] : [])) })
      if (dropped.length) (modDrops[c.id] ??= {})[m.id] = dropped
      // The stock rims are what a set of rims replaces; with the tyres round them they're the
      // wheels (each piece centred on a rim's hub), which a stance resizes.
      if (m.slot === 'rims' && !rimsOf[c.id]) {
        rimsOf[c.id] = dropped
        const hubs = dropped.map((i) => a[i].m.slice(12, 15))
        wheelsOf[c.id] = a.flatMap((p, i) => (hubs.some((h) => Math.abs(p.m[13] - h[1]) < 1e-3 && Math.abs(p.m[14] - h[2]) < 1e-3 && Math.abs(p.m[12] - h[0]) < 0.2) ? [i] : []))
      }
    }
    if (apart) {
      const whole = paint.length
      splitMods(c.id, pieces, paint, stock!, shapeMods)
      // (Its panels are cut from the paint no mod takes away: the rest stays, in the body's color.)
      cutPanels(c.id, c.body, pieces, paint.slice(0, whole))
    }
  }
  // The city's riderless motorbikes are drawn piece for piece as their own bike, so their wheels
  // are the same pieces (they roll in the traffic too). (parts.mjs does this again: a bike and its
  // riderless copy may be drawn in different parts.)
  for (const m of models) {
    const base = m.id.startsWith('bike:') ? wheelsOf[m.id.slice(5)] : undefined
    if (base) wheelsOf[m.id] = base
  }
  // Hats (CarHat.tsx), each standing on its own origin, once in every colour it comes in (named as
  // CarHat caches them: "hat:<id>|<colours>"). The shapes are the same in each colour, so only the
  // looks add up.
  const { HATS, hatChoices, hatPaint } = await import('./game/hats')
  const { HatModel } = await import('./scene/CarHat')
  mark(4)
  if (on('scenes')) {
    for (const h of HATS) {
      const choices = hatChoices(h)
      const fits: { id: string; colors?: string[] }[] = [{ id: h.id }]
      if (choices) for (const a of choices) {
        fits.push({ id: h.id, colors: [a] })
        if (h.colors === 'twoTone') for (const b of choices) if (b !== a) fits.push({ id: h.id, colors: [a, b] })
      }
      const done = new Set<string>()
      for (const fit of fits) {
        const id = `hat:${h.id}|${hatPaint(fit).join(',')}`
        if (done.has(id)) continue
        done.add(id)
        models.push({ id, kind: 'piece', pieces: await render(<HatModel hat={fit} />) })
      }
    }
    // Where each car wears a hat (CarModel's hatSpot): drawn wearing the Hard Hat, the hat's own
    // pieces (the same shapes as the Hard Hat drawn alone) give its place, tilt and size.
    const alone = await render(<HatModel hat={{ id: 'hardhat' }} />)
    const hatGeos = new Set(alone.map((p) => p.g))
    for (const c of ALL_CARS) {
      const worn = await render(<CarModel body={c.body} model={c.id} color={c.colors[0]} hat={{ id: 'hardhat' }} />)
      const p = worn.find((x) => hatGeos.has(x.g))
      if (p) hatSpotOf[c.id] = p.m
    }
  }
  // Street pieces the town is assembled from (TownView draws each road tile from these, the way
  // World.tsx's RoadTile does): sidewalks for every side and pair of ends, the rounded corners,
  // manholes, and sidewalk furniture standing at its spot's origin, facing south.
  const piece = async (id: string, el: React.ReactElement) => {
    if (!part || part === 'scenes') models.push({ id, kind: 'piece', pieces: await render(<group>{el}</group>) })
  }
  const { Sidewalk, CornerCurb, CornerFillet, StreetProp, Hydrant, StreetLamp } = await import('./scene/Roadside')
  const { Manhole } = await import('./scene/BuildingDetail')
  const { PROPS } = await import('./game/streetFurniture')
  const ENDS = ['corner', 'ramp', 'open'] as const
  for (const side of ['e', 'w', 's', 'n'] as const) {
    for (const a of ENDS) for (const b of ENDS) await piece(`walk:${side}:${a}:${b}`, <Sidewalk side={side} ends={[a, b]} />)
    await piece(`walk:${side}:open:open:drain`, <Sidewalk side={side} ends={['open', 'open']} drain />)
  }
  for (let turn = 0; turn < 4; turn++) {
    await piece(`curb:${turn}`, <CornerCurb turn={turn} />)
    await piece(`fillet:${turn}`, <CornerFillet turn={turn} />)
  }
  await piece('manhole', <Manhole x={0} z={0} />)
  for (const kind of PROPS) await piece(`prop:${kind}`, <StreetProp kind={kind} side="s" x={0} z={0} />)
  await piece('prop:hydrant', <Hydrant side="s" x={0} z={0} />)
  await piece('prop:lamp', <StreetLamp side="s" x={0} z={0} />)
  // The landmarks merged level 10 houses become (merge.ts isLandmark, isGlobe): the Vanguard Tower
  // fills a 2x2 lot, the Globe Tower a 2x4 (long side along x). TownView draws them in place of
  // the scaled-up house.
  const { VanguardTower } = await import('./scene/Landmark')
  const { GlobeTower } = await import('./scene/GlobeTower')
  await piece('landmark:vanguard', <VanguardTower />)
  await piece('landmark:globe', <GlobeTower />)
  // Lawn detail (Tufts.tsx): one of each shape, in each of the season's tints it comes in.
  const { Scatter } = await import('./scene/Outskirts')
  const { PAL, SEASON } = await import('./scene/season')
  const { shade } = await import('./scene/flora')
  const greens = SEASON === 'winter' ? ['#c9b98f', '#bfae84', '#d6c79d'] : [shade(PAL.grass, -0.1), shade(PAL.grass, 0.06), PAL.grassSpeckle[2], PAL.grassSpeckle[3], shade(PAL.grass, -0.16)]
  for (const [i, tint] of greens.entries()) await piece(`tuft:${i + 1}`, <Scatter sets={{ tuft: [{ x: 0, z: 0, tint }] }} />)
  for (const [i, tint] of ['#ffffff', '#e8e8e8', '#d6d6d6'].entries()) await piece(`rock:${i + 1}`, <Scatter sets={{ rock: [{ x: 0, z: 0, tint, sy: 0.7 }] }} />)
  for (const k of ['heap', 'mushroom', 'flower'] as const) await piece(k, <Scatter sets={{ [k]: [{ x: 0, z: 0 }] }} />)
  // The countryside past the town (Outskirts.tsx): the forest ring with its farm and lake, which
  // never changes, and the wild meadow on each plot, for whichever plots the player hasn't bought.
  // Outskirts draws <Wilds> (loose instanced meshes), then <TownLine> and <Forest> (a group each);
  // TownView draws the fence itself. Each plot's wilds are drawn with every other plot bought, so
  // its trees keep back from the town line on every side.
  const { Outskirts } = await import('./scene/Outskirts')
  const { PLOT_MIN, PLOT_MAX } = await import('./game/data')
  const plots: string[] = []
  for (let x = PLOT_MIN; x <= PLOT_MAX; x++) for (let z = PLOT_MIN; z <= PLOT_MAX; z++) plots.push(`${x},${z}`)
  // The forest is drawn a few frames in, for anything its useFrames put in place (the lake's
  // fisherman, rowboat and gulls were, before LakeLife.tsx was left out above: until then they sat
  // at the town's middle).
  const { useThree: useOutskirtsThree } = await import('@react-three/fiber')
  const outskirtsState: { now?: { internal: { subscribers: { ref: { current: (s: unknown, dt: number) => void } }[] } } } = {}
  const GrabOutskirts = () => {
    outskirtsState.now = useOutskirtsThree() as never
    return null
  }
  const outskirts = async (id: string, land: string[], forest: boolean) => {
    const r = await ReactThreeTestRenderer.create(
      <>
        <Outskirts land={land} exits="" small={false} />
        <GrabOutskirts />
      </>,
    )
    if (forest) for (let i = 0; i < 30; i++) for (const sub of outskirtsState.now!.internal.subscribers) sub.ref.current(outskirtsState.now, 1 / 60)
    const top = (r.scene.instance as Object3D).children[0]
    const groups = top.children.filter((c) => (c as { isGroup?: boolean }).isGroup)
    if (forest) models.push({ id, kind: 'scenery', pieces: walk(groups[groups.length - 1], geos, geoList) })
    else {
      // Everything but the groups (and the fireflies, which aren't meshes) is the wilds.
      const kept = top.children.slice()
      top.children = kept.filter((c) => !groups.includes(c))
      models.push({ id, kind: 'scenery', pieces: walk(top, geos, geoList) })
      top.children = kept
    }
    await r.unmount()
  }
  mark(5)
  if (on('land', 'outskirts')) {
    await outskirts('outskirts:forest', plots, true)
    for (const key of plots) await outskirts(`wilds:${key}`, plots.filter((k) => k !== key), false)
  }
  // The world past the countryside (Horizon.tsx, the web's free view): land rolling out to the
  // horizon with its mountains and wind farm, the lake, farms and railway, the highway and the far
  // city, and balloons. One still frame of it at noon in fair weather; the sky is baked into
  // skybox pictures separately (tools/sky/build.mjs).
  if (on('land', 'outskirts', 'horizon')) await horizon()
  // What flies over the town now and then (SkyExtras.tsx FlyBys, models in FlyByModels.tsx and
  // Balloon.tsx), each at the size the town sees it: an airliner in each livery, the news
  // helicopter, the banner plane with each banner, the blimp, the town's balloon in each of its
  // colourings and the cartoon rocket. client/SkyExtras flies them. Contrails (a shader) stay behind.
  mark(6)
  if (on('scenes', 'flyby')) await flyBys()
  async function flyBys() {
    type V3 = [number, number, number]
    const { Airliner, BannerPlane, Blimp, NewsHeli, LIVERIES, BANNERS, airlinerGeo, rocketGeo, flyMat } = await import('./scene/FlyByModels')
    // The web's balloon (Balloon.tsx) seen close, as it is on the Sky Run: the envelope's gores run on
    // down to its mouth, a skirt under it, a burner, ropes, and a wicker basket with a padded rim. As
    // tall and wide as the web's, so what's stood on or steered round stays where it was.
    const Balloon = ({ c }: { c: readonly string[] }) => {
      const box = (k: string, p: V3, s: V3, col: string, ry = 0) => (
        <mesh key={k} position={p} scale={s} rotation-y={ry}><boxGeometry /><meshStandardMaterial color={col} /></mesh>
      )
      const rod = (k: string, a: V3, b: V3, r: number, col: string) => {
        const d = new Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2])
        const q = new Quaternion().setFromUnitVectors(new Vector3(0, 1, 0), d.clone().normalize())
        return <mesh key={k} position={[(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]} quaternion={q} scale={[r, d.length(), r]}><cylinderGeometry args={[1, 1, 1, 6]} /><meshStandardMaterial color={col} /></mesh>
      }
      const [W, H, Y] = [1.1, 0.72, -5.49] // the basket: across, tall, its middle
      const sides = [[1, 0], [-1, 0], [0, 1], [0, -1]] as const
      const posts = [[1, 1], [1, -1], [-1, 1], [-1, -1]] as const
      return (
        <>
          {Array.from({ length: 8 }, (_, k) => (
            <group key={k} rotation-y={(k / 8) * Math.PI * 2}>
              <mesh><sphereGeometry args={[3.2, 6, 12, 0, Math.PI / 4, 0, Math.PI * 0.75]} /><meshStandardMaterial color={c[k % 2]} side={DoubleSide} /></mesh>
              <mesh position={[0, -3.09, 0]}><cylinderGeometry args={[2.263, 0.86, 1.66, 6, 1, true, -Math.PI / 2, Math.PI / 4]} /><meshStandardMaterial color={c[k % 2]} side={DoubleSide} /></mesh>
            </group>
          ))}
          <mesh position={[0, -4.06, 0]}><cylinderGeometry args={[0.86, 0.72, 0.28, 16, 1, true]} /><meshStandardMaterial color={c[1]} side={DoubleSide} /></mesh>
          <mesh position={[0, -3.92, 0]} rotation-x={Math.PI / 2}><torusGeometry args={[0.87, 0.045, 6, 20]} /><meshStandardMaterial color="#4e342e" /></mesh>
          {posts.map(([x, z], i) => rod(`rope${i}`, [x * 0.52, -4.18, z * 0.52], [x * (W / 2 - 0.04), Y + H / 2, z * (W / 2 - 0.04)], 0.028, '#d7ccc8'))}
          {box('burnerbar', [0, -4.72, 0], [1.02, 0.05, 0.05], '#78909c')}
          {box('burner', [0, -4.62, 0], [0.24, 0.22, 0.24], '#b0bec5')}
          {sides.map(([x, z], i) => box(`side${i}`, [x * (W / 2 - 0.04), Y, z * (W / 2 - 0.04)], [x ? 0.08 : W, H, x ? W - 0.16 : 0.08], '#a1743f'))}
          {box('floor', [0, Y - H / 2 + 0.04, 0], [W - 0.1, 0.08, W - 0.1], '#6d4c2b')}
          {[0, 1, 2].flatMap((r) => sides.map(([x, z], i) => box(`weave${r}${i}`, [x * (W / 2 + 0.005), Y - 0.24 + r * 0.2, z * (W / 2 + 0.005)], [x ? 0.03 : W + 0.04, 0.06, x ? W + 0.04 : 0.03], r % 2 ? '#bb8a50' : '#7d5629')))}
          {sides.map(([x, z], i) => box(`rim${i}`, [x * (W / 2 - 0.03), Y + H / 2 + 0.03, z * (W / 2 - 0.03)], [x ? 0.14 : W + 0.08, 0.1, x ? W + 0.08 - 0.28 : 0.14], '#5d3a1a'))}
        </>
      )
    }
    const { signTexture } = await import('./scene/signTexture')
    const { heliParts } = await import('./scene/ServiceVehicles')
    // spin picks out the parts that turn (useFrame in FlyByModels.tsx): the axis they turn about,
    // in their own frame, and how fast (radians a second).
    type Spin = (o: Mesh) => [V3, number] | null
    const one = async (id: string, el: React.ReactElement, prep?: (root: Object3D) => void, spin?: Spin) => {
      const r = await ReactThreeTestRenderer.create(el)
      const root = r.scene.instance as Object3D
      root.traverse((o) => {
        if ((o as Mesh).isMesh && ((o as Mesh).material as { isShaderMaterial?: boolean }).isShaderMaterial) o.visible = false
      })
      prep?.(root)
      root.updateMatrixWorld(true)
      const inv = new Matrix4().copy(root.matrixWorld).invert()
      const spins: { at: V3; axis: V3; speed: number }[] = []
      if (spin) root.traverse((o) => {
        const s = (o as Mesh).isMesh && spin(o as Mesh)
        if (!s) return
        const m = new Matrix4().multiplyMatrices(inv, o.matrixWorld)
        const p = new Vector3().setFromMatrixPosition(m)
        const axis = new Vector3(...s[0]).transformDirection(m)
        o.userData.rbxSpin = spins.length
        spins.push({ at: [r4(p.x), r4(p.y), r4(p.z)], axis: [r4(axis.x), r4(axis.y), r4(axis.z)], speed: s[1] })
      })
      const pieces = walk(root, geos, geoList)
      models.push({ id, kind: 'piece', pieces })
      if (spins.length)
        spinsOf[id] = spins.map((s, k) => ({ ...s, pieces: pieces.flatMap((p, i) => (p.spin === k ? [i] : [])) }))
      await r.unmount()
    }
    const near = (a: number, b: number) => Math.abs(a - b) < 1e-3
    const heliSpin: Spin = (o) => (o.geometry === heliParts.blades ? [[0, 1, 0], 28] : o.geometry === heliParts.tail ? [[1, 0, 0], 28 * 1.6] : null)
    // The banner plane's prop sits on its nose; the blimp's two hang either side of its gondola.
    const bannerSpin: Spin = (o) => (near(o.position.z, 0.6) && near(o.position.x, 0) && near(o.position.y, 0) ? [[0, 0, 1], 45] : null)
    const blimpSpin: Spin = (o) => (near(Math.abs(o.position.x), 0.32) && near(o.position.y, -0.6) ? [[0, 0, 1], 20] : null)
    for (let i = 0; i < LIVERIES.length; i++)
      await one(`fly:plane:${i + 1}`, <group scale={0.9}><Airliner livery={{ current: i }} /></group>, (root) =>
        root.traverse((o) => {
          if ((o as Mesh).isMesh && (o as Mesh).geometry === airlinerGeo(0)) (o as Mesh).geometry = airlinerGeo(i)
        }))
    await one('fly:heli', <group scale={1.2}><NewsHeli /></group>, undefined, heliSpin)
    for (let i = 0; i < BANNERS.length; i++) await one(`fly:banner:${i + 1}`, <group scale={1.3}><BannerPlane message={{ current: i }} /></group>, (root) => {
      // The banner's lettering is set on its first frame: set it now.
      root.traverse((o) => {
        const m = (o as Mesh).material as MeshStandardMaterial | undefined
        if (m && !Array.isArray(m) && m.map && m.type === 'MeshStandardMaterial' && m !== flyMat) m.map = signTexture(BANNERS[i], '#ffffff', '#d32f2f', 5.2)
      })
    }, bannerSpin)
    await one('fly:blimp', <group scale={1.4}><Blimp /></group>, undefined, blimpSpin)
    const COLOURS = [['#e53935', '#fdd835'], ['#1e88e5', '#ffffff'], ['#43a047', '#ff7043'], ['#8e24aa', '#ffca28']]
    for (let i = 0; i < COLOURS.length; i++) await one(`fly:balloon:${i + 1}`, <group scale={0.27}><Balloon c={COLOURS[i]} /></group>)
    await one('fly:rocket', (
      <group>
        <mesh geometry={rocketGeo} material={flyMat} />
        <group position={[0, -0.78, 0]}>
          <mesh position={[0, -0.3, 0]} rotation-x={Math.PI}><coneGeometry args={[0.22, 0.6, 10]} /><meshBasicMaterial color="#ff9800" toneMapped={false} /></mesh>
          <mesh position={[0, -0.2, 0]} rotation-x={Math.PI}><coneGeometry args={[0.12, 0.4, 10]} /><meshBasicMaterial color="#fff59d" toneMapped={false} /></mesh>
        </group>
      </group>
    ))
  }
  // The far copy of the countryside band (shared/Landscape) as one three.js mesh in web units, from
  // tools/landfar/dump.luau run with today's season and meadow colour. Null (with a warning) where
  // there's no luau to run it, so the far land is built as before.
  async function landfarMesh() {
    const { PAL, SEASON } = await import('./scene/season')
    const root = process.env.RBX_ROOT
    if (!root) return null
    let raw: string
    try {
      const { execFileSync } = await import('child_process')
      raw = execFileSync('luau', ['--codegen', join(root, 'tools/landfar/dump.luau'), '-a', SEASON, PAL.ground], { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 })
    } catch (e) {
      incomplete = true
      console.warn(`landfar: couldn't run luau (${(e as Error).message}); the far land has no countryside copy`)
      return null
    }
    const THREE = await import('three')
    type EdgeGrid = { step: number; x0: number; z0: number; nx: number; nz: number; h: (number | null)[]; c: number[]; lots: [number, number, number, number, number, number, number, number, number, number, number][]; look: Record<string, [string, string]> }
    const d = JSON.parse(raw) as { step: number; x0: number; n: number; pure: Record<string, number>; h: (number | null)[]; c: number[]; lid?: [number, number, number, number, number, number][]; bare?: Record<string, number>; trees: [number, number, number, string, number][]; edge?: EdgeGrid; desert?: Omit<EdgeGrid, 'lots' | 'look'>; snow?: Omit<EdgeGrid, 'lots' | 'look'>; lost?: Omit<EdgeGrid, 'lots' | 'look'> }
    // Each facet's colour snaps to the nearest of the land's pure colours or an even mix of two
    // (build.mjs keeps these exactly for this model), so a slope keeps to a few clean shades.
    const rgb = (c: number) => [(c >> 16) & 255, (c >> 8) & 255, c & 255]
    const palette: number[][] = []
    const seen = new Set<string>()
    const addTone = (v: number[]) => {
      const k = v.map(Math.round)
      if (!seen.has(k.join())) {
        seen.add(k.join())
        palette.push(k)
      }
    }
    // (Mixes only of what meets on the land: a short list keeps the far copy to few parts.)
    const MIXES = [['Grass', 'Ground'], ['Grass', 'Rock'], ['Ground', 'Rock'], ['Rock', 'Snow'], ['Grass', 'Snow'], ['Ground', 'Snow'], ['Grass', 'Sand'], ['Sand', 'Water'], ['Grass', 'Asphalt'], ['Grass', 'Pavement'], ['Grass', 'LeafyGrass'], ['Ground', 'Mud'], ['Snow', 'Mud'], ['LeafyGrass', 'Ground'], ['Sand', 'Sandstone'], ['Sandstone', 'Limestone'], ['Sand', 'Limestone'], ['Sandstone', 'Rock'], ['Sandstone', 'Grass'], ['Sand', 'Asphalt'], ['Snow', 'Asphalt']]
    for (const c of Object.values(d.pure)) addTone(rgb(c))
    for (const [a, b] of MIXES) {
      if (d.pure[a] !== undefined && d.pure[b] !== undefined) addTone(rgb(d.pure[a]).map((x, i) => (x + rgb(d.pure[b])[i]) / 2))
    }
    const snap = (c: number) => {
      const v = rgb(c)
      let best = palette[0], bestD = Infinity
      for (const p of palette) {
        const dd = (p[0] - v[0]) ** 2 + (p[1] - v[1]) ** 2 + (p[2] - v[2]) ** 2
        if (dd < bestD) {
          best = p
          bestD = dd
        }
      }
      return (best[0] << 16) | (best[1] << 8) | best[2]
    }
    const SINK = 6 // studs under the real ground, so wherever the Terrain is in, it covers this
    const W = 10 // studs per web unit
    const pos: number[] = []
    const col: number[] = []
    const color = new THREE.Color()
    const vert = (x: number, y: number, z: number, c: number) => {
      pos.push(x / W, y / W, z / W)
      color.setRGB(((c >> 16) & 255) / 255, ((c >> 8) & 255) / 255, (c & 255) / 255, THREE.SRGBColorSpace)
      col.push(color.r, color.g, color.b)
    }
    const N = d.n + 1
    for (let j = 0; j < d.n; j++) {
      for (let i = 0; i < d.n; i++) {
        const k = [j * N + i, j * N + i + 1, (j + 1) * N + i, (j + 1) * N + i + 1]
        if (k.some((q) => d.h[q] === null)) continue
        const at = (q: number) => [d.x0 + (q % N) * d.step, (d.h[q] as number) - SINK, d.x0 + Math.floor(q / N) * d.step] as const
        // Two triangles, facing up, split along the diagonal nearer level.
        const [a, b, c2, e] = k
        const tris = Math.abs((d.h[a] as number) - (d.h[e] as number)) <= Math.abs((d.h[b] as number) - (d.h[c2] as number)) ? [[a, c2, e], [a, e, b]] : [[a, c2, b], [b, c2, e]]
        for (const t of tris) {
          // One colour per facet: the average of its corners.
          let r = 0, g = 0, bl = 0
          for (const q of t) {
            r += (d.c[q] >> 16) & 255
            g += (d.c[q] >> 8) & 255
            bl += d.c[q] & 255
          }
          const avg = snap((Math.round(r / 3) << 16) | (Math.round(g / 3) << 8) | Math.round(bl / 3))
          for (const q of t) vert(...at(q), avg)
        }
      }
    }
    // Over the Hollow Peak Tunnel (tools/landfar/tunnel.luau): the grid above is lowered under its
    // road there, and the true mountain is drawn again over it, facet by facet, as a lid.
    for (const [k1, k2, k3, h1, h2, h3] of d.lid ?? []) {
      let r = 0, g = 0, bl = 0
      for (const q of [k1, k2, k3]) {
        r += (d.c[q] >> 16) & 255
        g += (d.c[q] >> 8) & 255
        bl += d.c[q] & 255
      }
      const avg = snap((Math.round(r / 3) << 16) | (Math.round(g / 3) << 8) | Math.round(bl / 3))
      const ks = [k1, k2, k3], hs = [h1, h2, h3]
      for (let t = 0; t < 3; t++) vert(d.x0 + (ks[t] % N) * d.step, hs[t] - SINK, d.x0 + Math.floor(ks[t] / N) * d.step, avg)
    }
    // Velora City's outskirts (shared/MetroEdge, its own grid in the dump): the same, and its
    // houses and shops as a box under a roof each, a little smaller than the real ones (which
    // client/CityProps builds near), so from afar the suburbs read as rows of roofs.
    if (d.edge) {
      const e = d.edge
      const EN = e.nx + 1
      for (let j = 0; j < e.nz; j++) {
        for (let i = 0; i < e.nx; i++) {
          const k = [j * EN + i, j * EN + i + 1, (j + 1) * EN + i, (j + 1) * EN + i + 1]
          if (k.some((q) => e.h[q] === null)) continue
          const at = (q: number) => [e.x0 + (q % EN) * e.step, (e.h[q] as number) - SINK, e.z0 + Math.floor(q / EN) * e.step] as const
          const [a, b, c2, f] = k
          const tris = Math.abs((e.h[a] as number) - (e.h[f] as number)) <= Math.abs((e.h[b] as number) - (e.h[c2] as number)) ? [[a, c2, f], [a, f, b]] : [[a, c2, b], [b, c2, f]]
          for (const t of tris) {
            let r = 0, g = 0, bl = 0
            for (const q of t) {
              r += (e.c[q] >> 16) & 255
              g += (e.c[q] >> 8) & 255
              bl += e.c[q] & 255
            }
            const avg = snap((Math.round(r / 3) << 16) | (Math.round(g / 3) << 8) | Math.round(bl / 3))
            for (const q of t) vert(...at(q), avg)
          }
        }
      }
      const hex = (h: string) => parseInt(h.slice(1), 16)
      for (const [x, z, y, yaw, cx, cz, A, D, H, R, shop] of e.lots) {
        const [wallHex, roofHex] = e.look[shop ? 'shop' : 'home']
        const wall = hex(wallHex), roof = hex(roofHex)
        const cs = Math.cos(yaw), sn = Math.sin(yaw)
        // (Its main walls' box in the model's own frame, x along the street, z out of its front,
        // turned by yaw as Roblox turns the model; a ridge roof along x on top.)
        const P = (lx: number, ly: number, lz: number) => [x + (cx + lx) * cs + (cz + lz) * sn, y - 1 + ly, z - (cx + lx) * sn + (cz + lz) * cs] as const
        const quad = (p: (readonly [number, number, number])[], c: number) => {
          vert(...p[0], c); vert(...p[1], c); vert(...p[2], c)
          vert(...p[0], c); vert(...p[2], c); vert(...p[3], c)
        }
        // Four walls (facing out), then the roof: a ridge along x, gable ends.
        quad([P(-A, 0, D), P(A, 0, D), P(A, H, D), P(-A, H, D)], wall)
        quad([P(A, 0, -D), P(-A, 0, -D), P(-A, H, -D), P(A, H, -D)], wall)
        quad([P(A, 0, D), P(A, 0, -D), P(A, H, -D), P(A, H, D)], wall)
        quad([P(-A, 0, -D), P(-A, 0, D), P(-A, H, D), P(-A, H, -D)], wall)
        if (R <= 0) {
          quad([P(-A, H, D), P(A, H, D), P(A, H, -D), P(-A, H, -D)], roof)
          continue
        }
        quad([P(-A, H, D), P(A, H, D), P(A, H + R, 0), P(-A, H + R, 0)], roof)
        quad([P(A, H, -D), P(-A, H, -D), P(-A, H + R, 0), P(A, H + R, 0)], roof)
        vert(...P(A, H, D), roof); vert(...P(A, H, -D), roof); vert(...P(A, H + R, 0), roof)
        vert(...P(-A, H, -D), roof); vert(...P(-A, H, D), roof); vert(...P(-A, H + R, 0), roof)
      }
    }
    // The Sundown Badlands (shared/Desert, its own grid in the dump) and Snowcrest Peaks
    // (shared/Snowcrest, likewise) and the Lost Valley (shared/LostValley): the same, no buildings.
    for (const e of [d.desert, d.snow, d.lost]) {
      if (!e) continue
      const EN = e.nx + 1
      for (let j = 0; j < e.nz; j++) {
        for (let i = 0; i < e.nx; i++) {
          const k = [j * EN + i, j * EN + i + 1, (j + 1) * EN + i, (j + 1) * EN + i + 1]
          if (k.some((q) => e.h[q] === null)) continue
          const at = (q: number) => [e.x0 + (q % EN) * e.step, (e.h[q] as number) - SINK, e.z0 + Math.floor(q / EN) * e.step] as const
          const [a, b, c2, f] = k
          const tris = Math.abs((e.h[a] as number) - (e.h[f] as number)) <= Math.abs((e.h[b] as number) - (e.h[c2] as number)) ? [[a, c2, f], [a, f, b]] : [[a, c2, b], [b, c2, f]]
          for (const t of tris) {
            let r = 0, g = 0, bl = 0
            for (const q of t) {
              r += (e.c[q] >> 16) & 255
              g += (e.c[q] >> 8) & 255
              bl += e.c[q] & 255
            }
            const avg = snap((Math.round(r / 3) << 16) | (Math.round(g / 3) << 8) | Math.round(bl / 3))
            for (const q of t) vert(...at(q), avg)
          }
        }
      }
    }
    // The trees: a pine as a cone, an oak as a double cone (its canopy is bare in winter: left out),
    // each a little smaller than the real tree, so the real one hides it up close.
    const winter = SEASON === 'winter'
    const SIDES = 6
    // Each tree goes into the mesh of its TREE_CELL-stud square (by its foot), its own model
    // ("horizon:landtrees", cut along the same squares by build.mjs): client/Horizon hides every
    // square near the camera, where the real trees stand, so a far copy is never seen up close (a
    // lone cone pair by a farm fence, Kegan 2026-12-14). Not part of the land: build.mjs's backing
    // never takes a tree's faces either.
    const TREE_CELL = 700
    const cells = new Map<string, { pos: number[]; col: number[] }>()
    const landPos = pos, landCol = col
    let treePos = pos, treeCol = col
    const into = (x: number, z: number) => {
      const k = `${Math.floor(x / TREE_CELL)},${Math.floor(z / TREE_CELL)}`
      let c = cells.get(k)
      if (!c) cells.set(k, (c = { pos: [], col: [] }))
      treePos = c.pos
      treeCol = c.col
    }
    const tvert = (x: number, y: number, z: number, c: number) => {
      treePos.push(x / W, y / W, z / W)
      color.setRGB(((c >> 16) & 255) / 255, ((c >> 8) & 255) / 255, (c & 255) / 255, THREE.SRGBColorSpace)
      treeCol.push(color.r, color.g, color.b)
    }
    // Pines in three tiers like the real ones, dark green (frosted in winter, the top tier snowier).
    const PINE = winter ? 0x4f7258 : 0x2c5e33
    // (Out of winter the top tier is the same green: each colour is a part per square of trees.)
    const PINE_TOP = winter ? 0xc9d8cf : PINE
    const OAK = SEASON === 'fall' ? 0xc0702a : 0x3f8a3a
    for (const [x, z, y, kind, s] of d.trees) {
      if (kind === 'oak' && winter) continue
      into(x, z)
      const base = y - SINK
      const ring = (yy: number, r: number) => Array.from({ length: SIDES }, (_, a) => [x + Math.cos((a / SIDES) * 2 * Math.PI) * r, yy, z + Math.sin((a / SIDES) * 2 * Math.PI) * r] as const)
      const fan = (tip: readonly [number, number, number], rim: (readonly [number, number, number])[], up: boolean, c: number) => {
        for (let a = 0; a < SIDES; a++) {
          const p = rim[a], q = rim[(a + 1) % SIDES]
          if (up) {
            tvert(...p, c); tvert(...tip, c); tvert(...q, c)
          } else {
            tvert(...q, c); tvert(...tip, c); tvert(...p, c)
          }
        }
      }
      if (kind === 'pine') {
        // (bottom, top, radius) of each tier, in the real pine's units (pine@1: crowns from 2.5 to 17.5).
        // Narrower than the real tiers (x0.75): a six-sided cone's corners stood out through the real
        // pine's needles up close (pale shards round the roadside stop's pines).
        const tiers: [number, number, number, number][] = [[2.5, 9.5, 3.6, PINE], [6.5, 13, 2.85, PINE], [10, 16.2, 2.1, PINE_TOP]]
        for (const [lo, hi, r, c] of tiers) {
          const rim = ring(base + lo * s, r * s)
          fan([x, base + hi * s, z], rim, true, c)
          // (Closed underneath, so a tier seen from below isn't hollow: by a shallow cone up into
          // the tier rather than a flat disc. build.mjs backs the far land (its hull) with every face
          // that lies within ~45 degrees of flat, either way up, so flat undersides floating in the
          // air were welded into the ground's backing and stood up as pale shards round farms.)
          fan([x, base + (lo + r * 1.3) * s, z], rim, false, c)
        }
      } else {
        const rim = ring(base + 9 * s, 5.5 * s)
        fan([x, base + 16 * s, z], rim, true, OAK)
        // (Its underside is steeper than build.mjs's hull takes: see the pines.)
        fan([x, base + 2.5 * s, z], rim, false, OAK)
      }
    }
    const meshOf = (p: number[], c: number[], name: string) => {
      const geo = new THREE.BufferGeometry()
      geo.setAttribute('position', new THREE.Float32BufferAttribute(p, 3))
      geo.setAttribute('color', new THREE.Float32BufferAttribute(c, 3))
      geo.computeVertexNormals()
      const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 0 }))
      mesh.name = name
      return mesh
    }
    const trees = new THREE.Group()
    let treeTris = 0
    for (const [k, c] of cells) {
      if (!c.pos.length) continue
      trees.add(meshOf(c.pos, c.col, `landtrees:${k}`))
      treeTris += c.pos.length / 9
    }
    console.log(`landfar: ${landPos.length / 9} triangles, trees ${treeTris} in ${trees.children.length} squares (${d.trees.length} trees)`)
    return { land: meshOf(landPos, landCol, 'landfar'), trees, bare: d.bare }
  }
  async function horizon() {
    const { Horizon } = await import('./scene/Horizon')
    const { useThree } = await import('@react-three/fiber')
    const { DAY_MS } = await import('./game/clock')
    const { weatherNow } = await import('./game/weather')
    const st: { state?: { internal: { subscribers: { ref: { current: (s: unknown, dt: number) => void } }[] } } } = {}
    const Grab = () => {
      st.state = useThree() as never
      return null
    }
    // Noon on the first fair day from a fixed date, so lamps stay off and the balloons fly.
    let noon = Math.ceil(Date.UTC(2026, 0, 1) / DAY_MS) * DAY_MS
    for (let i = 0; i < 500 && weatherNow(noon).kind !== 'clear'; i++) noon += DAY_MS
    const realNow = Date.now
    Date.now = () => noon
    try {
      const r = await ReactThreeTestRenderer.create(
        <>
          <Grab />
          <Horizon />
        </>,
        { width: 1280, height: 800 },
      )
      for (let i = 0; i < 3; i++) for (const sub of st.state!.internal.subscribers) sub.ref.current(st.state, 1 / 60)
      const root = r.scene.instance as Object3D
      const dimmed: [MeshStandardMaterial, number][] = []
      root.traverse((o) => {
        const m = (o as Mesh).material as (MeshBasicMaterial & MeshStandardMaterial) | undefined
        if (!m || Array.isArray(m)) return
        // Unlit pieces: lamps and blinking aircraft lights, shown only after dark or now and then,
        // and the flocks of birds, which would hang still in the air.
        if (m.isMeshBasicMaterial) o.visible = false
        // The city's lit windows are for the night (a faint glow by day would read as Neon).
        // Materials can be shared with what's exported after, so each is put back below.
        if (m.isMeshStandardMaterial && m.emissiveIntensity) {
          dimmed.push([m, m.emissiveIntensity])
          m.emissiveIntensity = 0
        }
      })
      // The wind farm's rotors and the hot-air balloons move, so they stay out of the still land:
      // client/Horizon builds and moves them itself, the rotors round the hubs kept here (the
      // middle of each rotor, its heading, and its tint, which the web starts its spin from).
      root.traverse((o) => {
        const im = o as InstancedMesh
        if (!im.isInstancedMesh || im.frustumCulled) return
        const g = im.geometry as BufferGeometry & { parameters?: Record<string, number> }
        const prm = g.parameters ?? {}
        const color = (im.material as MeshStandardMaterial).color?.getHexString()
        const rotor = g.type === 'BufferGeometry' && color === 'f2f4f5'
        const balloon =
          (g.type === 'SphereGeometry' && prm.radius === 1) ||
          (g.type === 'CylinderGeometry' && prm.radiusTop === 9.15) ||
          (g.type === 'BoxGeometry' && prm.width === 3.2 && prm.height === 2.6)
        if (!rotor && !balloon) return
        im.visible = false
        if (!rotor) return
        const m = new Matrix4(), at = new Vector3(), q = new Quaternion(), s = new Vector3()
        for (let i = 0; i < im.count; i++) {
          im.getMatrixAt(i, m)
          m.decompose(at, q, s)
          const e = new Euler().setFromQuaternion(q, 'YXZ')
          const spin = ((e.z % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI)
          turbines.push([r4(at.x), r4(at.y), r4(at.z), r4(e.y), r4(spin / (2 * Math.PI))])
        }
      })
      if (!turbines.length) throw new Error('horizon: no wind turbine rotors found')
      // The city's towers (one instanced box each, textured with towerTex) leave the land too.
      root.updateMatrixWorld(true)
      root.traverse((o) => {
        const im = o as InstancedMesh
        const mat = im.material as MeshStandardMaterial
        if (!im.isInstancedMesh || im.geometry.type !== 'BoxGeometry' || !mat?.emissiveMap) return
        im.visible = false
        const m = new Matrix4(), at = new Vector3(), q = new Quaternion(), s = new Vector3(), c = new Color()
        for (let i = 0; i < im.count; i++) {
          im.getMatrixAt(i, m)
          m.premultiply(im.matrixWorld)
          m.decompose(at, q, s)
          const e = new Euler().setFromQuaternion(q, 'YXZ')
          im.getColorAt(i, c)
          city.push([r4(at.x), r4(at.y), r4(at.z), r4(s.x), r4(s.y), r4(s.z), r4(e.y), '#' + c.getHexString()])
        }
      })
      if (!city.length) throw new Error('horizon: no city towers found')
      // The towns share one world (server/World): a square of ground reaching RBX_WORLD_REACH
      // studs each way, where the web game has one town's meadow. The land is pushed out to start
      // at its edge: each point moves out along its bearing, the terrain's inner edge (R0, flat
      // and just under the meadow) onto the square's edge and R1 left where it is, so the slopes
      // rise straight from the world's ground with nothing missing under the hills. Heights stay
      // as they are; trees, towers and rotors move with the ground under them, unstretched.
      const { R0, R1 } = await import('./scene/horizonLand')
      const half = Number(process.env.RBX_WORLD_REACH ?? 0) / 10 - 2
      if (half > 0) {
        const out = (x: number, z: number): [number, number] => {
          const r = Math.hypot(x, z)
          if (r < 1e-6) return [x, z]
          const c = Math.abs(x) / r, s = Math.abs(z) / r
          const edge = half / Math.max(c, s)
          const to = r <= R0 ? (r * edge) / R0 : edge + ((r - R0) * (R1 - edge)) / (R1 - R0)
          return [(x * to) / r, (z * to) / r]
        }
        // Velora City (RBX_CITY, from shared/Metro, in studs): the land under its streets and its
        // highway is pressed down to just under them, easing back up to the hills round it over
        // SINK_EASE; trees and small things standing in it go too (they'd stand up through the
        // streets). Without this the hills (40-170 studs) stood up through the city.
        const cityArgs = process.env.RBX_CITY?.split(',').map(Number)
        const desertArgs = process.env.RBX_DESERT?.split(',').map(Number)
        const snowArgs = process.env.RBX_SNOW?.split(',').map(Number)
        const lostArgs = process.env.RBX_LOST ? process.env.RBX_LOST.split(',').map(Number) : undefined
        const gullArgs = (process.env.RBX_GULL || '').split(';').filter(Boolean).map((q) => q.split(',').map(Number))
        const SINK_EASE = 80 // web units (800 studs)
        // Past the desert the web land's outer ring rose 4,000 studs only ~4,500 out from its floor: a
        // pale wall filling the sky over its cliffs (Studio, 2026-12-25). Round the desert ("wide")
        // the land is pressed to DESERT_LOW of its height at SINK_EASE out, easing back to full height
        // at DESERT_EASE, so the ring reads as a far range over the cliffs.
        const DESERT_EASE = 700 // web units (7,000 studs)
        const DESERT_LOW = 0.08
        const zonesOf = (x: number, z: number): { d: number; to: number; wide?: boolean }[] => {
          if (!cityArgs) return []
          const [yaw, u0, u1, v0, v1, , , out] = cityArgs
          const X = x * 10, Z = z * 10
          const u = X * Math.cos(yaw) - Z * Math.sin(yaw), w = X * Math.sin(yaw) + Z * Math.cos(yaw)
          const box = (a0: number, a1: number, b0: number, b1: number) => Math.hypot(Math.max(a0 - u, 0, u - a1), Math.max(b0 - w, 0, w - b1)) / 10
          // (The city's ground reaches 40 past its outer streets, and its outskirts' own ground
          // (shared/MetroEdge: suburbs, the highway's valley, wooded hills down to -25 at their rim)
          // OUT past that: the far land lies at -30 under all of it, broad and level, so Roblox's
          // simplified far copy can't fold it up over the highway (a narrow trench here once showed
          // as a grey ridge across the road, 2026-12-14). The highway, on u = 0 out to Highvale,
          // is inside it.)
          const zones = [{ d: box(u0 - 40 - out, u1 + 40 + out, v0 - 40 - out, v1 + 40 + out), to: -3 }]
          // The Sundown Badlands (RBX_DESERT, from shared/Desert: its box past the +x/+z corner, in
          // its own frame turned a quarter of a right angle, in studs): pressed down the same, under
          // its floor and the high ground round it.
          // (90 studs down, not the city's 30: Rattlesnake Canyon and the Coyote gorge are cut to -43,
          // and at -30 the far land lay across the canyon's floor as a flat blue sheet, Studio 2026-12-26.)
          if (desertArgs) {
            const [du0, du1, dv0, dv1] = desertArgs
            const du = (X - Z) * Math.SQRT1_2, dv = (X + Z) * Math.SQRT1_2
            zones.push({ d: Math.hypot(Math.max(du0 - du, 0, du - du1), Math.max(dv0 - dv, 0, dv - dv1)) / 10, to: -9, wide: true })
          }
          // Snowcrest Peaks (RBX_SNOW, from shared/Snowcrest: its box past the +x/-z corner, u across
          // that diagonal, v out along it): the same.
          if (snowArgs) {
            const [su0, su1, sv0, sv1] = snowArgs
            const su = (X + Z) * Math.SQRT1_2, sv = (X - Z) * Math.SQRT1_2
            zones.push({ d: Math.hypot(Math.max(su0 - su, 0, su - su1), Math.max(sv0 - sv, 0, sv - sv1)) / 10, to: -3 })
          }
          // The Lost Valley (RBX_LOST, from shared/LostValley: its middle and how far its cliffs reach,
          // in studs; empty until it opens): the same, under its river's bed.
          if (lostArgs) zones.push({ d: Math.max(0, Math.hypot(X - lostArgs[0], Z - lostArgs[1]) - lostArgs[2]) / 10, to: -4 })
          // Blackgull Prison's sea (RBX_GULL, from shared/Blackgull): the same, well under its bed.
          for (const g of gullArgs) zones.push({ d: Math.max(0, Math.hypot(X - g[0], Z - g[1]) - g[2]) / 10, to: -4 })
          return zones
        }
        const sink = (x: number, z: number, y: number): number => {
          const ease = (t: number) => t * t * (3 - 2 * t)
          for (const s of zonesOf(x, z)) {
            if (y <= s.to || s.d >= (s.wide ? DESERT_EASE : SINK_EASE)) continue
            const k = !s.wide ? ease(s.d / SINK_EASE) : s.d < SINK_EASE ? DESERT_LOW * ease(s.d / SINK_EASE) : DESERT_LOW + (1 - DESERT_LOW) * ease((s.d - SINK_EASE) / (DESERT_EASE - SINK_EASE))
            y = s.to + (y - s.to) * k
          }
          return y
        }
        const inCity = (x: number, z: number): boolean => zonesOf(x, z).some((s) => s.d < 4)
        // How much the desert's press flattens the land at (x, z): trees there shrink by as much,
        // or they stood full height on the pressed ridge, a row of spikes along the desert's skyline
        // (Studio, 2026-12-26).
        const squash = (x: number, z: number): number => {
          const ease = (t: number) => t * t * (3 - 2 * t)
          let k = 1
          for (const s of zonesOf(x, z)) {
            if (!s.wide || s.d >= DESERT_EASE) continue
            k *= s.d < SINK_EASE ? DESERT_LOW : DESERT_LOW + (1 - DESERT_LOW) * ease((s.d - SINK_EASE) / (DESERT_EASE - SINK_EASE))
          }
          return k
        }
        root.updateMatrixWorld(true)
        const moved: [number, number, number, number][] = [] // [x, z, y, dy] of each instance moved down
        const m = new Matrix4(), inv = new Matrix4(), v = new Vector3(), at = new Vector3(), q = new Quaternion(), sc = new Vector3()
        root.traverse((o) => {
          const mesh = o as InstancedMesh
          if (!mesh.isMesh || !visible(o, root)) return
          if (mesh.isInstancedMesh) {
            for (let i = 0; i < mesh.count; i++) {
              mesh.getMatrixAt(i, m)
              v.setFromMatrixPosition(m).applyMatrix4(mesh.matrixWorld)
              const v0y = v.y
              const [x, z] = out(v.x, v.z)
              // (In the city: sunk out of sight. Near it: down with the ground under it.)
              const y = inCity(x, z) ? -50 : sink(x, z, v.y)
              v.set(x, y, z).applyMatrix4(inv.copy(mesh.matrixWorld).invert())
              m.decompose(at, q, sc)
              // (Trees (the web's Trees, its only noBatch instances) shrink with the desert's press;
              // the wind turbines keep their size, down with the ground, their rotors with them.)
              if (mesh.userData.noBatch) sc.multiplyScalar(squash(x, z))
              else {
                if (y !== v0y) moved.push([x, z, v0y, y - v0y])
                // (Out of sight means the whole of it: a turbine's tower is 640 studs tall, and sunk
                // 500 its top stood 176 studs up out of Cactus Junction, Studio 2026-12-26.)
                if (y === -50) sc.multiplyScalar(0.2)
              }
              m.compose(v, q, sc)
              mesh.setMatrixAt(i, m)
            }
            mesh.instanceMatrix.needsUpdate = true
            return
          }
          const g = mesh.geometry
          if (!g.boundingSphere) g.computeBoundingSphere()
          if ((g.boundingSphere?.radius ?? 0) > 30) {
            // Ground-sized (the terrain, the water, the highway): every point moves.
            const geo = (mesh.geometry = g.clone())
            const pos = geo.getAttribute('position')
            inv.copy(mesh.matrixWorld).invert()
            for (let i = 0; i < pos.count; i++) {
              v.fromBufferAttribute(pos, i).applyMatrix4(mesh.matrixWorld)
              const [x, z] = out(v.x, v.z)
              v.set(x, sink(x, z, v.y), z).applyMatrix4(inv)
              pos.setXYZ(i, v.x, v.y, v.z)
            }
            geo.computeBoundingSphere()
          } else {
            // A small thing (a mast, a beacon): the whole of it moves.
            v.setFromMatrixPosition(mesh.matrixWorld)
            const [x, z] = out(v.x, v.z)
            const shift = new Vector3(x - v.x, 0, z - v.z)
            if (mesh.parent) shift.transformDirection(inv.copy(mesh.parent.matrixWorld).invert()).multiplyScalar(Math.hypot(x - v.x, z - v.z))
            mesh.position.add(shift)
            if (inCity(x, z)) mesh.visible = false
            mesh.updateMatrixWorld(true)
          }
        })
        for (const t of turbines) {
          ;[t[0], t[2]] = out(t[0], t[2]).map(r4) as [number, number]
          // (Down as far as its tower went: the lowest instance standing within a few units of it,
          // so a rotor never hangs over a pressed-down tower, as it did by the desert.)
          let low = Infinity, dy = 0
          for (const [x, z, y, d] of moved) {
            if (y < low && Math.hypot(x - t[0], z - t[2]) < 6) [low, dy] = [y, d]
          }
          t[1] = r4(t[1] + dy)
          if (dy < -30) t[4] = -1
        }
        // (A turbine sunk out of sight has no rotor to spin.)
        turbines.splice(0, turbines.length, ...turbines.filter((t) => t[4] >= 0))
        if (!turbines.length) throw new Error('horizon: every wind turbine is sunk')
        for (const t of city) [t[0], t[2]] = out(t[0] as number, t[2] as number).map(r4) as [number, number]
      }
      // The countryside's far copy (tools/landfar): the land between the ring road and the world's
      // edge, which Roblox only sends a player as Terrain within its streaming radius (and a new
      // server takes over a minute to build), as a low mesh sunk a little under the real ground,
      // with its forest's trees as simple cones, so it's seen out to the horizon from anywhere. A
      // model of its own ("horizon:landscape"), so build.mjs draws its colours together only with
      // each other: shared with the far land's, its greys took on the far mountains' pink.
      const landfar = await landfarMesh()
      if (landfar) {
        const own = new Group()
        own.add(landfar.land)
        models.push({ id: 'horizon:landscape', kind: 'scenery', pieces: walk(own, geos, geoList), bare: landfar.bare })
        // Its trees, a model of their own in squares (see landfarMesh).
        const trees = new Group()
        trees.add(landfar.trees)
        models.push({ id: 'horizon:landtrees', kind: 'scenery', pieces: walk(trees, geos, geoList) })
      }
      // The sky dome (a shader sphere): Roblox shows the baked skybox instead.
      const pieces = walk(root, geos, geoList).filter((p) => {
        const g = geoList[p.g]
        return !(g.type === 'SphereGeometry' && (g.params.radius as number) >= 1000)
      })
      for (const [m, v] of dimmed) m.emissiveIntensity = v
      models.push({ id: 'horizon:land', kind: 'scenery', pieces })
      console.log(`horizon:land: ${pieces.length} pieces`)
      await r.unmount()
    } finally {
      Date.now = realNow
    }
  }
  // The drag strip at each venue (RaceScene.tsx), everything but the cars: the road and its
  // markings, the sidewalks or shoulders, lamps, banners, barriers, bunting, the crowd, and the
  // venue's own scenery out to the horizon (RaceVenues.tsx, or Skyline.tsx on Main Street). The
  // shops along Main Street aren't in it: the race screen lines the street with them itself.
  // Far-off pieces ride along with the camera in the web game (too distant to show parallax):
  // the scene is drawn twice with the camera in two places, and whatever moved with it becomes
  // "race:<venue>:far", drawn round the camera; the rest is "race:<venue>".
  // At noon on a fixed day, as the countryside is: the scene lights its lamps and towers by the clock,
  // so Main Street's skyline came out black, or glowing white, by the hour the conversion ran.
  let boxes: BufferGeometry | null = null // (container)
  if (on('scenes', 'race')) {
    const { DAY_MS } = await import('./game/clock')
    const realNow = Date.now
    Date.now = () => Math.ceil(Date.UTC(2026, 0, 1) / DAY_MS) * DAY_MS
    try {
      await races()
    } finally {
      Date.now = realNow
    }
  }
  // Blades of a plant as one shape: each a strip of points (its middle line) `w` wide at the foot,
  // narrowing to its tip, seen from both sides.
  function blades(list: { yaw: number; w: number; line: [number, number][] }[]): BufferGeometry {
    const pos: number[] = []
    for (const { yaw, w, line } of list) {
      const s = Math.sin(yaw), c = Math.cos(yaw)
      const at = (k: number, side: number) => {
        const [out, y] = line[k], half = side * (w / 2) * (1 - (k / (line.length - 1)) * 0.85)
        return [out * s + half * c, y, out * c - half * s]
      }
      for (let k = 0; k + 1 < line.length; k++) {
        const a = at(k, -1), b = at(k, 1), d = at(k + 1, -1), e = at(k + 1, 1)
        pos.push(...a, ...b, ...e, ...a, ...e, ...d, ...a, ...e, ...b, ...a, ...d, ...e)
      }
    }
    const g = new BufferGeom()
    g.setAttribute('position', new BufferAttribute(new Float32Array(pos), 3))
    g.setAttribute('uv', new BufferAttribute(new Float32Array((pos.length / 3) * 2), 2))
    g.computeVertexNormals()
    return g
  }
  // A dry corn plant's leaves, arching up off the stalk and drooping (the stalk's foot is 0.19 under
  // its middle, as the web's cone sat on it).
  function dryCornLeaves(): BufferGeometry {
    const leaf = (yaw: number, y: number, r: number) => ({ yaw, w: 0.1, line: [[0, y], [r * 0.5, y + 0.12], [r, y - 0.12]] as [number, number][] })
    return blades([leaf(0.2, 0.05, 0.26), leaf(2.5, 0.2, 0.3), leaf(4.4, 0.3, 0.3), leaf(1.3, 0.4, 0.26), leaf(3.5, 0.5, 0.24), leaf(5.6, 0.58, 0.2), { yaw: 0.9, w: 0.06, line: [[0, 0.6], [0.03, 0.82]] }])
  }
  // A tuft of dry grass, its foot at 0.
  function grassTuft(): BufferGeometry {
    return blades([0, 1.3, 2.5, 3.8, 5.1].map((yaw, i) => ({ yaw, w: 0.035, line: [[0.01, -0.02], [0.05 + (i % 2) * 0.03, 0.14 + (i % 3) * 0.03], [0.13 + (i % 3) * 0.03, 0.2 + (i % 2) * 0.06]] as [number, number][] })))
  }
  // Several shapes as one.
  function joined(list: BufferGeometry[]): BufferGeometry {
    const pos: number[] = []
    for (const g of list) pos.push(...(g.index ? g.toNonIndexed() : g).getAttribute('position').array)
    const g = new BufferGeom()
    g.setAttribute('position', new BufferAttribute(new Float32Array(pos), 3))
    g.setAttribute('uv', new BufferAttribute(new Float32Array((pos.length / 3) * 2), 2))
    g.computeVertexNormals()
    return g
  }
  // A shipping container in the unit box: its frame of rails and corner posts, its ends and roof, and
  // the ribs standing proud of its long walls (themselves a darker box, just behind: see below).
  function container(): BufferGeometry {
    if (boxes) return boxes
    const RIBS = 10
    const parts: BufferGeometry[] = [new BoxGeom(0.9, 0.98, 0.98)]
    for (const x of [-0.47, 0.47]) {
      for (const y of [-0.465, 0.465]) parts.push(new BoxGeom(0.06, 0.07, 1).translate(x, y, 0))
      for (const z of [-0.48, 0.48]) parts.push(new BoxGeom(0.06, 0.9, 0.04).translate(x, 0, z))
      for (let i = 0; i < RIBS; i++) parts.push(new BoxGeom(0.05, 0.86, 0.052).translate(x * 0.985, 0, -0.46 + ((i + 0.5) / RIBS) * 0.92))
    }
    boxes = joined(parts)
    return boxes
  }
  // Keeps every other plant of the cornfield's first 7 rows (13 rows of equal length, in turn).
  function thin(m: InstancedMesh) {
    const none = new Matrix4().makeScale(0, 0, 0), row = m.count / 13
    for (let i = 0; i < m.count; i++) if (i >= row * 7 || i % 2) m.setMatrixAt(i, none)
  }
  async function races() {
    const { RaceScene } = await import('./scene/RaceScene')
    const { VENUES } = await import('./scene/venues')
    const { TRACK } = await import('./game/race')
    const { useThree } = await import('@react-three/fiber')
    const car = CARS[0]
    const cam: { now?: Object3D; state?: { internal: { subscribers: { ref: { current: (s: unknown, dt: number) => void } }[] } } } = {}
    const Grab = () => {
      cam.now = useThree((s) => s.camera)
      cam.state = useThree() as never
      return null
    }
    // A frame as the game draws one: every useFrame callback once, in order (the test renderer's
    // advanceFrames runs each callback many times before the next, and drops their errors).
    const frame = (n: number) => {
      for (let i = 0; i < n; i++) for (const sub of cam.state!.internal.subscribers) sub.ref.current(cam.state, 1 / 60)
    }
    const { raceWeather } = await import('./game/weather')
    const { DIST } = await import('./game/distance')
    const { PAINT_RIVALS } = await import('./game/paintRivals')
    // Every venue over a quarter mile; the longer strips (a half mile, a mile: the street, scenery
    // and finish line run on further) for the venues that race over them, as "race:<venue>:<dist>".
    // Their horizon is the quarter mile's.
    const strips: { v: (typeof VENUES)[number]; dist: keyof typeof DIST }[] = VENUES.map((v) => ({ v, dist: 'quarter' as const }))
    for (const d of ['half', 'mile'] as const) {
      for (const v of VENUES) if (PAINT_RIVALS.some((r) => r.venue === v.id && r.dist === d)) strips.push({ v, dist: d })
    }
    batching.off = true
    for (const { v, dist } of strips) {
      const track = DIST[dist].m
      const id = dist === 'quarter' ? `race:${v.id}` : `race:${v.id}:${dist}`
      const me = { current: { dist: 0 } }, them = { current: { dist: 0 } }
      const r = await ReactThreeTestRenderer.create(
        <>
          <Grab />
          <RaceScene track={track} me={me} them={them} mine={{ body: car.body, model: car.id, color: '#ff0000' }} theirs={{ body: car.body, model: car.id, color: '#00ff00' }} venue={v} weather={raceWeather(v.id, 'export', 'clear')} night={false} />
        </>,
        { width: 1280, height: 800 },
      )
      frame(300)
      const root = r.scene.instance as Object3D
      // The racers (each a group drawn 1.4x) stay out, and so does the countdown bar under the START
      // banner (StartLights, at 0, 2.5, -0.85), which the race screen lights itself.
      const racers = new Set<Object3D>()
      root.traverse((o) => {
        if (!(o as { isGroup?: boolean }).isGroup) return
        if (Math.abs(o.scale.x - 1.4) < 1e-6 || o.position.distanceTo(new Vector3(0, 2.5, -0.85)) < 1e-6) racers.add(o)
      })
      for (const o of racers) o.visible = false
      // The crowd by the start and finish (Spectators: 90 fans, instanced, scaled 1.3) stays out too:
      // frozen mid-hop its pieces came out as peg figures with floating heads, and the race screen
      // stands detailed townspeople in the same spots instead (client/VenueDress, shared/VenueDress).
      const bulbs: Mesh[] = []
      const walls: [Mesh, MeshStandardMaterial][] = []
      const panes: Mesh[] = []
      root.traverse((o) => {
        const im = o as { isInstancedMesh?: boolean; count?: number; parent?: Object3D | null }
        // The start light tree beside the line (a 0.22 x 0.62 x 0.16 box on a post) turned its lamps
        // up the strip: the drivers only ever saw its plain black back.
        const bx = (o as { geometry?: { type: string; parameters: Record<string, number> } }).geometry
        if (bx?.type === 'BoxGeometry' && Math.abs(bx.parameters.width - 0.22) < 1e-6 && Math.abs(bx.parameters.height - 0.62) < 1e-6 && o.parent) {
          o.parent.rotation.y = Math.PI
          // (And out from behind the START banner's post, which hid its lamps from the drivers.)
          o.parent.position.x -= 0.31
          o.parent.updateMatrix()
          o.parent.updateMatrixWorld(true)
        }
        // The street lamps' heads (a bare 0.16 x 0.07 x 0.22 bulb): under a hood, below.
        if (bx?.type === 'BoxGeometry' && Math.abs(bx.parameters.width - 0.16) < 1e-6 && Math.abs(bx.parameters.height - 0.07) < 1e-6 && Math.abs(bx.parameters.depth - 0.22) < 1e-6 && o.parent) bulbs.push(o as Mesh)
        if (im.isInstancedMesh && im.count === 90 && im.parent && Math.abs(im.parent.scale.x - 1.3) < 1e-6) im.parent.visible = false
        // Sunset Boardwalk's umbrellas (an 8-sided cone canopy on a pole), palms (RaceVenues Palm:
        // a 6-sided trunk 0.07 thick at the foot): client/VenueDress draws detailed ones in their spots.
        if (v.id === 'beach' && (o as { isMesh?: boolean }).isMesh && o.parent) {
          const g = (o as unknown as { geometry: { type: string; parameters: Record<string, number> } }).geometry
          const P = g.parameters
          if (g.type === 'ConeGeometry' && Math.abs(P.radius - 0.62) < 1e-6 && Math.abs(P.height - 0.32) < 1e-6) o.parent.visible = false
          if (g.type === 'CylinderGeometry' && Math.abs(P.radiusTop - 0.07) < 1e-6 && P.radialSegments === 6) o.parent.visible = false
          // And its dune grass (3-sided spikes scattered on the sand): drawn as tufts of blades.
          if (g.type === 'ConeGeometry' && Math.abs(P.radius - 0.05) < 1e-6 && Math.abs(P.height - 0.32) < 1e-6 && P.radialSegments === 3) o.visible = false
        }
        // Meadowbrook Farm's box cows (a 0.36 x 0.32 x 0.7 body), its scarecrow (a 0.4 x 0.42 x 0.18 blue
        // shirt) and round hay bales (10-sided, 0.28 round): client/VenueDress draws the farms' own
        // detailed ones. In winter its corn is stubble (stalks 0.3 high under 4-sided cones 0.2 round),
        // which came out as rows of little pyramids on posts: here it's last summer's corn still
        // standing, dry stalks with drooping leaves, and client/VenueDress lays snow along its furrows.
        if (v.id === 'farm' && (o as { isMesh?: boolean }).isMesh && o.parent) {
          const g = (o as unknown as { geometry: { type: string; parameters: Record<string, number> } }).geometry
          const P = g.parameters
          const near = (a: number, b: number) => Math.abs(a - b) < 1e-6
          if (g.type === 'BoxGeometry' && near(o.scale.x, 0.36) && near(o.scale.y, 0.32) && near(o.scale.z, 0.7)) o.parent.visible = false
          if (g.type === 'BoxGeometry' && near(o.scale.x, 0.4) && near(o.scale.y, 0.42) && near(o.scale.z, 0.18)) o.parent.visible = false
          if (g.type === 'CylinderGeometry' && near(P.radiusTop, 0.28) && near(P.height, 0.5) && P.radialSegments === 10) o.visible = false
          // (Every other plant of the rows nearest the street: thousands of them, all in a few draws.)
          const corn = o as unknown as InstancedMesh
          if (g.type === 'ConeGeometry' && near(P.radius, 0.2) && near(P.height, 0.21) && P.radialSegments === 4) {
            corn.geometry = dryCornLeaves()
            thin(corn)
          }
          if (g.type === 'BoxGeometry' && near(P.width, 0.07) && near(P.height, 0.3) && near(P.depth, 0.07)) {
            corn.geometry = new BoxGeom(0.028, 0.95, 0.028).translate(0, 0.33, 0)
            thin(corn)
          }
          // Its winter grass (3-sided spikes, snow grey) read as rows of tank traps: dry tufts instead.
          if (g.type === 'ConeGeometry' && near(P.radius, 0.06) && near(P.height, 0.28) && P.radialSegments === 3) {
            corn.geometry = grassTuft()
            const straw = ['#b9a878', '#a8976a', '#c6b88c', '#9c9468']
            const tint = new Color()
            for (let i = 0; i < corn.count; i++) corn.setColorAt(i, tint.set(straw[i % straw.length]))
          }
        }
        // Frostpeak's saplings (6-sided cones 0.16 round, 0.38 high, no trunk): little pines in tiers.
        if (v.id === 'snow') {
          // Its peaks' snow caps lay exactly on the rock's own slopes and flickered: a little proud.
          const cap = o as unknown as Mesh & { geometry: { type: string; parameters: Record<string, number> } }
          if (cap.geometry?.type === 'ConeGeometry' && cap.geometry.parameters.radialSegments === 6 && cap.geometry.parameters.radius > 3 && (cap.material as MeshStandardMaterial).color.getHex() === 0xffffff) {
            cap.scale.set(1.1, 1.05, 1.1)
          }
          // The cabins' windows (0.5 x 0.4) lay level with the logs, which cut through them.
          if (cap.geometry?.type === 'PlaneGeometry' && Math.abs(cap.geometry.parameters.width - 0.5) < 1e-6 && Math.abs(cap.geometry.parameters.height - 0.4) < 1e-6 && Math.abs(cap.position.y - 0.6) < 1e-6) panes.push(cap)
          const sap = o as unknown as InstancedMesh & { geometry: { type: string; parameters: Record<string, number> } }
          if (sap.geometry?.type === 'ConeGeometry' && Math.abs(sap.geometry.parameters.radius - 0.16) < 1e-6 && Math.abs(sap.geometry.parameters.height - 0.38) < 1e-6) {
            sap.geometry = joined([[0.17, 0.2, 0], [0.135, 0.18, 0.13], [0.09, 0.17, 0.25]].map(([rr, h, y]) => new CylinderGeom(0, rr, h, 7).translate(0, y + h / 2 - 0.12, 0))) as typeof sap.geometry
          }
        }
        // Harbour Docks' containers (plain boxes 1 x 1.05 x 2.4; the web paints their ribs): real
        // corrugated walls and a frame on the ones the street sees, in place of smooth blocks.
        if (v.id === 'docks' && (o as { isMesh?: boolean }).isMesh) {
          const c = o as unknown as Mesh
          if (c.geometry.type === 'BoxGeometry' && Math.abs(c.scale.x - 1) < 1e-6 && Math.abs(c.scale.y - 1.05) < 1e-6 && Math.abs(c.scale.z - 2.4) < 1e-6) {
            c.geometry = container()
            const wall = (c.material as MeshStandardMaterial).clone()
            wall.color.multiplyScalar(0.62)
            walls.push([c, wall])
          }
        }
        // Dusty Mesa's saguaros (a smooth 8-sided tube 0.12 round, arms in the same group): drawn as
        // the towns' ribbed saguaros in their spots (shared/VenueDress.desert).
        if (v.id === 'desert' && (o as { isMesh?: boolean }).isMesh && o.parent) {
          const g = (o as unknown as { geometry: { type: string; parameters: Record<string, number> } }).geometry
          const P = g.parameters
          if (g.type === 'CylinderGeometry' && Math.abs(P.radiusTop - 0.12) < 1e-6 && P.radialSegments === 8) o.parent.visible = false
        }
      })
      // Each cabin window: a warm pane in a wooden frame with a cross bar, standing off the logs.
      for (const w of panes) {
        const out = Math.sign(Math.sin(w.rotation.y)) // (which way it faces along x)
        const wood = (w.material as MeshStandardMaterial).clone()
        wood.emissive.set('#000000')
        wood.emissiveMap = wood.map = null
        wood.color.set('#4e2e1a')
        const pane = wood.clone()
        pane.color.set('#ffdf9e')
        w.material = pane
        w.position.x += out * 0.04
        const bar = (x: number, y: number, z: number, sy: number, sz: number, d: number) => {
          const b = new Mesh(new BoxGeom(d, sy, sz), wood)
          b.position.set(w.position.x + out * x, w.position.y + y, w.position.z + z)
          w.parent!.add(b)
        }
        bar(-0.025, 0, 0, 0.5, 0.6, 0.03)
        bar(0.005, 0, 0, 0.4, 0.03, 0.03)
        bar(0.005, 0, 0, 0.03, 0.5, 0.03)
        w.parent!.updateMatrixWorld(true)
      }
      // Each container's walls behind its ribs.
      for (const [c, material] of walls) {
        const wall = new Mesh(new BoxGeom(0.92, 0.86, 0.92), material)
        wall.scale.copy(c.scale)
        wall.position.copy(c.position)
        c.parent!.add(wall)
        c.parent!.updateMatrixWorld(true)
      }
      // Each lamp: a dark tapered hood over the bulb, which shows as the lens under it.
      for (const b of bulbs) {
        // (None behind the start line: one hung in the corner of the race camera's view.)
        if (b.getWorldPosition(new Vector3()).z < -3) {
          b.parent!.visible = false
          continue
        }
        b.scale.set(1, 0.6, 0.9)
        const pole = b.parent!.children.find((c) => c !== b && (c as Mesh).isMesh) as Mesh
        const hood = new Mesh(new CylinderGeom(0.06, 0.15, 0.09, 12), pole.material)
        hood.scale.set(0.85, 1, 1.1)
        hood.position.copy(b.position).add(new Vector3(0, 0.07, 0))
        b.parent!.add(hood)
        // (The street's batch is frozen: its matrices aren't worked out again by themselves.)
        b.parent!.updateMatrixWorld(true)
      }
      // Dusty Mesa's mesas on the +x side stand back off its railway line (shared/VenueDress.RAIL_X,
      // 8.8 here; client/VenueDress runs a freight along it). A mesa: a group whose lowest box is the
      // bottom band (1.08 wide, #b5532f), turned a little.
      if (v.id === 'desert') {
        root.traverse((o) => {
          const m = o as Mesh
          const g = o.parent
          if (!m.isMesh || m.geometry.type !== 'BoxGeometry' || !g || g.position.x < 8 || o.position.x !== 0 || Math.abs(o.position.y - o.scale.y / 2) > 1e-6) return
          if ('#' + (m.material as MeshStandardMaterial).color.getHexString() !== '#b5532f') return
          const reach = (o.scale.x * Math.cos(g.rotation.y) + o.scale.z * Math.abs(Math.sin(g.rotation.y))) / 2 + 0.6
          g.position.x = Math.max(g.position.x, 10.2 + reach)
        })
        root.updateMatrixWorld(true)
      }
      const z0 = cam.now!.position.z
      const first = walk(root, geos, geoList)
      // Down the road a way, and drawn again.
      me.current.dist = them.current.dist = TRACK * 0.6
      for (const o of racers) o.visible = true
      frame(300)
      for (const o of racers) o.visible = false
      const dz = cam.now!.position.z - z0
      const second = walk(root, geos, geoList)
      if (first.length !== second.length) throw new Error(`${id}: ${first.length} pieces, then ${second.length}`)
      if (Math.abs(dz) < 1) throw new Error(`${id}: the camera didn't move`)
      const near: Piece[] = [], far: Piece[] = []
      first.forEach((p, i) => {
        const q = second[i]
        // The sky dome: Roblox draws its own sky.
        const g = geoList[p.g]
        if (p.look.basic && g.type === 'SphereGeometry' && (g.params.radius as number) > 50) return
        // Pools of lamplight on the ground (LightPool): see-through glows that brighten at night.
        if (p.look.o < 1 && (g.type === 'PlaneGeometry' || g.type === 'CircleGeometry')) return
        const moved = q.m[14] - p.m[14]
        const rides = q.g === p.g && Math.abs(moved - dz) < 0.05 && [12, 13].every((k) => Math.abs(q.m[k] - p.m[k]) < 1e-3)
        if (rides) far.push({ ...p, m: p.m.map((x, k) => (k === 14 ? r4(x - z0) : x)) })
        else near.push(p)
      })
      models.push({ id, kind: 'race', pieces: near })
      if (dist === 'quarter') models.push({ id: `race:${v.id}:far`, kind: 'race', pieces: far })
      console.log(`${id}: ${near.length} pieces, ${far.length} far`)
      await r.unmount()
    }
    batching.off = false
  }
  // Rusty's search lot at each spot (RescueScene.tsx), laid out for 8 to 11 spots as the tow
  // truck's levels give them, on a wide screen (a Roblox phone is held sideways): the ground, the
  // dirt loop, the spots' pads, the yard round it and the spot's own scenery (RescueYard,
  // LotScenery) and Rusty himself, as "rescue:<spot>:<n>". What moves is drawn by the game
  // (client/RescueLot): each spot's tarp ("rescue:tarp:<spot>:<k>", one per tarp shape, in the
  // spot's colours), the tow truck with its crane post ("rescue:truck") and the small finds
  // ("rescue:loot:<kind>").
  if (on('scenes', 'rescue')) await rescues()
  async function rescues() {
    const { RescueScene } = await import('./scene/RescueScene')
    const { RESCUE_SPOTS, TRUCK } = await import('./game/data')
    const counts = [...new Set(TRUCK.map((t: { pins: number }) => t.pins))]
    const scene = async (spot: string, pins: unknown[], revealed: boolean[]) => {
      const search = { spot, pins, revealed, truckAt: null, flatAt: null, flat: false }
      const r = await ReactThreeTestRenderer.create(
        <RescueScene search={search as never} magnet={false} fast={false} auto={false} leaving={false} onArrive={() => {}} onFound={() => {}} onLeft={() => {}} onBusy={() => {}} />,
        { width: 1280, height: 800 },
      )
      await r.advanceFrames(2, 1 / 60)
      return r
    }
    const isMesh = (o: Object3D, type: string) => ((o as Mesh).geometry as { type?: string } | undefined)?.type === type
    const has = (o: Object3D, test: (c: Object3D) => boolean) => {
      let found = false
      o.traverse((c) => void (found ||= test(c)))
      return found
    }
    // A search spot: its first child is the big invisible tap target.
    const isSpot = (o: Object3D) => isMesh(o.children[0] ?? o, 'CylinderGeometry') && (((o.children[0] as Mesh).geometry as { parameters?: { radiusTop?: number } }).parameters?.radiusTop === 1.3)
    // The tow truck: the group with the flashing amber beacons on its cab roof.
    const isTruck = (o: Object3D) => has(o, (c) => isMesh(c, 'BoxGeometry') && ((c as Mesh).geometry as BoxGeometry).parameters.width === 0.12 && ((c as Mesh).geometry as BoxGeometry).parameters.height === 0.07)
    const count = (o: Object3D) => {
      let n = 0
      o.traverse(() => n++)
      return n
    }
    batching.off = true
    for (const sp of RESCUE_SPOTS) {
      for (const n of counts) {
        const r = await scene(sp.id, Array.from({ length: n }, () => ({ kind: 'nothing' })), Array.from({ length: n }, () => false))
        const root = r.scene.instance as Object3D
        const kids = root.children
        // The lot itself: the biggest group (everything merged into a few draws in the web game).
        const yard = kids.reduce((a, b) => (count(b) > count(a) ? b : a))
        const ground = kids.find((o) => isMesh(o, 'PlaneGeometry') && ((o as Mesh).geometry as PlaneGeometry).parameters.width >= 100)
        const rusty = kids.find((o) => o !== yard && !isSpot(o) && has(o, (c) => isMesh(c, 'CapsuleGeometry')))
        const keep = new Set([yard, ground, rusty].filter(Boolean))
        const shown = kids.map((o) => o.visible)
        kids.forEach((o) => (o.visible = keep.has(o)))
        const pieces = walk(root, geos, geoList)
        kids.forEach((o, i) => (o.visible = shown[i]))
        models.push({ id: `rescue:${sp.id}:${n}`, kind: 'race', pieces })
        if (n === counts[0]) {
          // The tarps, each without its turn to face the road (the game turns it).
          const spots = kids.filter(isSpot)
          for (let k = 0; k < 3; k++) {
            const turned = spots[k].children[1].children[0]
            models.push({ id: `rescue:tarp:${sp.id}:${k}`, kind: 'piece', pieces: walk(turned, geos, geoList) })
          }
          if (sp === RESCUE_SPOTS[0]) {
            // The truck with an empty bed, without the soft shadow under it.
            const truck = kids.find(isTruck)!
            truck.traverse((c) => {
              if (isMesh(c, 'PlaneGeometry')) c.visible = false
            })
            models.push({ id: 'rescue:truck', kind: 'piece', pieces: walk(truck, geos, geoList) })
          }
        }
        console.log(`rescue:${sp.id}:${n}: ${pieces.length} pieces`)
        await r.unmount()
      }
    }
    // The small finds, as they ride in the truck's bed (found before the scene came up, so loaded
    // at once): each bed slot holds one, drawn at half size.
    const smalls = ['coins', 'parts', 'fuel', 'trophy'] as const
    const pins = [...smalls.map((kind) => (kind === 'trophy' ? { kind } : { kind, n: 1 })), ...Array.from({ length: counts[0] - smalls.length }, () => ({ kind: 'nothing' }))]
    const r = await scene(RESCUE_SPOTS[0].id, pins, pins.map((_, i) => i < smalls.length))
    const truck = (r.scene.instance as Object3D).children.find(isTruck)!
    const scaled = truck.children[0]
    const slots = scaled.children.filter((o) => !(o as Mesh).isMesh && Math.abs(o.scale.x - 0.5) < 1e-6)
    if (slots.length !== smalls.length) throw new Error(`rescue loot: ${slots.length} bed slots`)
    slots.forEach((slot, i) => models.push({ id: `rescue:loot:${smalls[i]}`, kind: 'piece', pieces: walk(slot, geos, geoList) }))
    await r.unmount()
    batching.off = false
  }
  // Each car's size in town traffic (townCarSize.ts): drawn smaller so it fits its lane.
  // A model drawn to its own length and width (tools/workshop) goes by those, not its body's, or it
  // would be wider than its lane.
  const { townSize, bodyScale, townScale } = await import('./scene/townCarSize')
  const { MODEL_SHAPE: SHAPES } = (await import('./scene/carLooks')) as { MODEL_SHAPE: Record<string, { shape: { len?: number; wid?: number } }> }
  const townSizes: Record<string, [number, number, number]> = {}
  for (const c of ALL_CARS) {
    const own = SHAPES[c.id]?.shape
    const k = own?.len && own.wid ? townScale(own.wid) : bodyScale(c.body)
    const s = own?.len && own.wid ? { len: own.len * k, wid: own.wid * k } : townSize(c.body)
    townSizes[c.id] = [r4(s.len), r4(s.wid), r4(k)]
  }
  // Season-only pieces (decorProps.ts). The town's trees, hedges and wild land were drawn above in
  // today's season (SEASON). Each is drawn again in every season, piece by piece, and compared with
  // today's: what another season adds (bare twigs and snow in winter, blossom along the hedge in
  // spring and summer) becomes a model of its own, "season:<model>:<season>", which the players'
  // screens put on in that season (client/SeasonLook); a look today's draws that another season
  // doesn't (the oak's canopy in winter, its fallen leaves outside the fall) is listed on its
  // pieces (hide: the seasons it's left out in), for SeasonLook to hide then. Last, as it reloads
  // the scene's modules.
  mark(7)
  if (on('buildings')) await seasonPieces(models, geos, geoList)
  // The shapes go in a file of their own, one per line: all of them in one string is more than
  // JavaScript can hold (build.mjs loadModels reads them back).
  const fd = openSync(`${OUT}.geos`, 'w')
  for (const g of geoList) writeSync(fd, JSON.stringify(g) + '\n')
  closeSync(fd)
  if (cabins && !Object.keys(cabins).length && on('cars', 'cars')) throw new Error("no car has a driver's seat: CABIN is empty")
  writeFileSync(OUT, JSON.stringify({ geosFile: `${basename(OUT)}.geos`, models, cabins: cabins ?? {}, hatSpots: hatSpotOf, modDrops, modRedraws, wheelsOf, rimsOf, spinsOf, stanceOf, panelDrops, trimOf, townSizes, turbines, city, season: SEASON, grass: PAL.grass, ground: PAL.ground, greens, textures, ...(part ? { marks, incomplete } : {}) }))
  // (Two hours at most: it took 48 to 52 minutes in the publishes of 2026-12-27, a little more with
  // every new car.)
}, 7_200_000)

// Keep these referenced so tree-shaking type checks don't complain.
void Quaternion
