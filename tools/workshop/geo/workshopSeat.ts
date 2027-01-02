// Garage mods on the lofted bodies (Roblox only; tools/workshop/apply.mjs copies this file to the web
// game's src/scene/workshopSeat.ts and has CarMods.tsx call seatMods). The game's mods are drawn for a
// box car's flat hood; these hoods fall away to the nose and the sides, so each hood mod is brought down
// onto the hood and leant with it.
import { CylinderGeometry, type BufferGeometry } from 'three'

// (back: where the hood's shut line runs in front of the windshield)
type Top = { y: (x: number, z: number) => number; back: number ; r?: number }

// The top of each lofted body, by car, as it was last drawn.
export const TOPS: Record<string, Top> = {}

// Where custom paint panels (the hood, the doors and the roof in colors of their own) part from the
// body, by car: each panel is one or more solids, a solid the inside of planes [x, y, z, d] (x * px +
// y * py + z * pz <= d). They follow the shut lines, so a panel ends where its line is drawn.
export type Plane = [number, number, number, number]
export type Solids = { hood: Plane[][]; doors: Plane[][]; roof: Plane[][] }
export const SOLIDS: Record<string, Solids> = {}

// The usual car's: a hood from z = za (at the windshield, half as wide as xa) to zb (xb), doors from
// d0 back to d1 between two heights, leaning back by `lean`, and a roof from `roof` up (an open car has
// none: `lid`, the panel over its tail, takes that color, from z = za to zb and as wide each side as xa
// and xb there).
export function solids(o: { za: number; xa: number; zb: number; xb: number; under: number; d0: number; d1: number; y0: number; y1: number; lean: number; roof?: number; lid?: { za: number; xa: number; zb: number; xb: number } }): Solids {
  const top = (p: { za: number; xa: number; zb: number; xb: number }): Plane[] => {
    const k = (p.xb - p.xa) / (p.zb - p.za)
    return [[0, 0, 1, p.zb], [0, 0, -1, -p.za], [0, -1, 0, -o.under], [1, 0, -k, p.xa - k * p.za], [-1, 0, -k, p.xa - k * p.za]]
  }
  const s = o.lean / (o.y1 - o.y0)
  return {
    hood: [top(o)],
    doors: [1, -1].map((sd) => [[-sd, 0, 0, -0.1], [0, 1, 0, o.y1], [0, -1, 0, -o.y0], [0, s, 1, o.d0 + s * o.y0], [0, -s, -1, -o.d1 - s * o.y0]] as Plane[]),
    roof: [o.lid ? top(o.lid) : [[0, -1, 0, -o.roof!]]],
  }
}

// Slats lie on the hood one by one; anything taller stays in one piece.
const LAID = ['vented', 'louvres']

export function seatMods(model: string | undefined, id: string, slot: string | undefined, hoodTop: number, parts: Record<string, BufferGeometry[]>) {
  const S = model ? TOPS[model] : undefined
  // Tail pipes get a dark bore (the game's own are drawn with closed ends).
  if (S && (id === 'twintips' || id === 'quadtips')) for (const g of parts.chrome) {
    g.computeBoundingBox()
    const { min, max } = g.boundingBox!
    parts.carbon.push(new CylinderGeometry((max.x - min.x) * 0.38, (max.x - min.x) * 0.38, 0.003, 16).rotateX(Math.PI / 2).translate((min.x + max.x) / 2, (min.y + max.y) / 2, min.z - 0.0008))
  }
  if (!S || slot !== 'hood') return
  const all = Object.values(parts).flat()
  // On a short hood it moves up to clear the wipers behind the hood's back edge.
  const rear = Math.min(...all.map((g) => { g.computeBoundingBox(); return g.boundingBox!.min.z }))
  if (rear < S.back + 0.006) for (const g of all) g.translate(0, 0, S.back + 0.006 - rear)
  for (const list of LAID.includes(id) ? all.map((g) => [g]) : [all]) {
    if (!list.length) continue
    const lo = [Infinity, Infinity], hi = [-Infinity, -Infinity]
    for (const g of list) {
      g.computeBoundingBox()
      const b = g.boundingBox!
      lo[0] = Math.min(lo[0], b.min.x), lo[1] = Math.min(lo[1], b.min.z)
      hi[0] = Math.max(hi[0], b.max.x), hi[1] = Math.max(hi[1], b.max.z)
    }
    const x = (lo[0] + hi[0]) / 2, z = (lo[1] + hi[1]) / 2
    // How the hood leans under it, front to back and side to side.
    const pitch = Math.atan2(S.y(x, hi[1]) - S.y(x, lo[1]), hi[1] - lo[1])
    const roll = Math.atan2(S.y(hi[0], z) - S.y(lo[0], z), hi[0] - lo[0])
    // (A wide one sits as low as the hood under its sides, so no gap opens there.)
    const y = Math.min(S.y(x, z), (S.y(lo[0], z) + S.y(hi[0], z)) / 2)
    for (const g of list) g.translate(-x, -hoodTop, -z).rotateX(-pitch).rotateZ(roll).translate(x, y, z)
  }
}
