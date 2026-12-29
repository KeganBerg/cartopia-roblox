// A car after the crusher, for the stacks in the scrapyards (TrailerJunkyard, RustysYard,
// RescueYard) and, less squashed, the one waiting under the Crusher: a buckled body with its glass,
// lamps, bumpers and flattened tyres, in a few hundred triangles (a yard holds a dozen of them).
// Along x, its nose toward +x, centred on its middle.
import { BoxGeometry, BufferGeometry, CircleGeometry, CylinderGeometry, Float32BufferAttribute } from 'three'
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js'

export type Crushed = { [colour: string]: BufferGeometry }
type P = [number, number, number]

export const RUST = '#8d4a24'
// (Four colours in all, so four pieces: the glass is as dark as the tyres.)
const GLASS = '#2b353c', BLACK = GLASS, CHROME = '#b4bcc1', RED = RUST, LAMP = CHROME

// Tail to nose: how far along, half width, top (of 1), and whether the glass starts here.
const LINE: [number, number, number][] = [
  [0, 0.43, 0.46], [0.03, 0.47, 0.58], [0.13, 0.49, 0.62], [0.24, 0.5, 0.64], [0.31, 0.5, 0.67], [0.39, 0.5, 0.95],
  [0.5, 0.5, 1], [0.6, 0.5, 0.96], [0.7, 0.5, 0.68], [0.8, 0.5, 0.6], [0.9, 0.485, 0.57], [0.97, 0.46, 0.5], [1, 0.42, 0.4],
]
const made = new Map<string, Crushed>()

// `paint` is its colour, `crumple` how buckled it is (1: flat out of the press).
export function crushed(paint: string, len: number, hgt: number, wid: number, seed: number, crumple = 1): Crushed {
  const id = [paint, len, hgt, wid, seed, crumple].join()
  const had = made.get(id)
  if (had) return had
  const rnd = (a: number, b: number) => { const v = Math.sin(a * 127.1 + b * 311.7 + seed * 74.7) * 43758.5453; return (v - Math.floor(v)) * 2 - 1 }
  const tris: Record<string, number[]> = {}
  const put = (colour: string, ...ps: P[]) => (tris[colour] ??= []).push(...ps.flat())
  const rings = LINE.map(([t, w, top], i) => {
    const half: [number, number][] = [[0.55, 0.1], [0.93, 0.13], [1, 0.3], [1, Math.min(0.5, top * 0.8)], [0.93, Math.min(0.62, top)], [top > 0.8 ? 0.76 : 0.8, top], [0.35, top + 0.02]]
    const end = i === 0 || i === LINE.length - 1
    const pt = (sd: number, [x, y]: [number, number], k: number): P => {
      const a = crumple * (end ? 0.4 : 1), n = k + (sd < 0 ? 20 : 0)
      return [(t - 0.5 + rnd(i, n) * 0.012 * a) * len, (y - 0.5 + rnd(i + 40, n) * (k > 3 ? 0.075 : 0.02) * a) * hgt, sd * (x * w + rnd(i + 80, n) * 0.014 * a) * wid]
    }
    return [...half.map((h, k) => pt(1, h, k)), ...half.map((h, k) => pt(-1, h, k)).reverse()]
  })
  const N = rings[0].length
  for (let i = 0; i < rings.length - 1; i++) for (let k = 0; k < N; k++) {
    const a = rings[i][k], b = rings[i][(k + 1) % N], c = rings[i + 1][(k + 1) % N], d = rings[i + 1][k]
    const seg = Math.min(k, N - 2 - k) // the same count up both sides; the roof's middle strip is 6
    const cabin = i >= 4 && i <= 7, screen = i === 4 || i === 7
    const colour = k === N - 1 ? BLACK
      : (cabin && seg === 4) || (screen && seg >= 5) ? GLASS
      : rnd(i * 3 + 7, k) > 0.86 ? RUST : paint
    put(colour, a, d, c, a, c, b)
  }
  for (const [r, flip] of [[rings[0], false], [rings[rings.length - 1], true]] as const) for (let k = 1; k < N - 1; k++) put(paint, r[0], flip ? r[k] : r[k], flip ? r[k + 1] : r[k + 1])
  const parts: Record<string, BufferGeometry[]> = {}
  for (const [colour, pos] of Object.entries(tris)) {
    const g = new BufferGeometry()
    g.setAttribute('position', new Float32BufferAttribute(pos, 3))
    ;(parts[colour] ??= []).push(g)
  }
  const bit = (colour: string, g: BufferGeometry, at: P, rot: P = [0, 0, 0]) => {
    const q = g.index ? g.toNonIndexed() : g
    q.deleteAttribute('uv'); q.deleteAttribute('normal')
    q.rotateX(rot[0]); q.rotateY(rot[1]); q.rotateZ(rot[2]); q.translate(...at)
    ;(parts[colour] ??= []).push(q)
  }
  const y = (v: number) => (v - 0.5) * hgt
  for (const e of [1, -1]) {
    // Bumpers, knocked askew; the nose's grille and lamps, the tail's lamps.
    bit(CHROME, new BoxGeometry(0.022 * len, 0.13 * hgt, 0.9 * wid), [e * 0.507 * len, y(0.2), 0], [rnd(e, 1) * 0.08 * crumple, rnd(e, 2) * 0.05 * crumple, 0])
    if (e > 0) bit(BLACK, new BoxGeometry(0.012 * len, 0.16 * hgt, 0.36 * wid), [0.499 * len, y(0.34), 0])
    for (const s of [1, -1]) bit(e > 0 ? LAMP : RED, new BoxGeometry(0.014 * len, 0.14 * hgt, 0.13 * wid), [e * 0.499 * len, y(0.35), s * 0.3 * wid], [rnd(e, s + 5) * 0.2 * crumple, 0, 0])
    // Tyres, splayed and squashed with the rest, and their hubs.
    for (const s of [1, -1]) {
      const rx = 0.098 * len, ry = Math.min(rx, 0.36 * hgt), x = e * 0.31 * len
      for (const [colour, k, w, out] of [[BLACK, 1, 0.09, 0.475], [CHROME, 0.55, 0.012, 0.525]] as const) {
        const g = k < 1 ? new CircleGeometry(rx * k, 10).rotateY(s > 0 ? 0 : Math.PI) : new CylinderGeometry(rx, rx, w * wid, 10).rotateX(Math.PI / 2)
        g.scale(1, ry / rx, 1)
        bit(colour, g, [x, y(0) + ry * 0.98, s * out * wid])
      }
    }
  }
  const out: Crushed = {}
  for (const [colour, list] of Object.entries(parts)) {
    out[colour] = list.length > 1 ? mergeGeometries(list)! : list[0]
    out[colour].computeVertexNormals()
  }
  made.set(id, out)
  return out
}
