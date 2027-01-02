// Catches city pieces that float or stick through each other in Velora City and Downtown
// Highvale (shared/Metro, shared/Downtown, shared/MetroEdge): a street-name blade hanging in the
// air four studs off its pole (2026-12-14) or a sign pushed through a signal pole. Also the shops'
// furnishings (shared/Interiors), tower floors (shared/Floors) and farm props (shared/FarmProps),
// each on its own floor: bottles in a fridge with no shelf, a monitor over its desk, a lantern with
// nothing to hang from.
//
// Every piece is placed as client/Farmland places it (spot frame SINK under the street's top,
// turned by the spot's yaw, then the piece's ry, rz, sail offset and rx) and checked two ways:
//
//   floating  each piece must reach the ground through pieces that touch (within TOUCH studs):
//             the street's top, a tower, the city's fixed ground, or one of the street models
//             (lamps, trees, cars...; boxed roughly, so the check only errs towards passing).
//   overlap   two different street objects (a bench and a lamp, a sign and a signal box) must not
//             push more than DEEP studs into each other. Pieces of one object (a lantern's post
//             and ring), the ground bands everything stands in, and a building's own parts are
//             expected to meet, so they're grouped into families first (FAMILY below).
//
//   node tools/check/cityfit.mjs [season]      (runs tools/check/citydump.luau with luau)

import { execFileSync } from 'node:child_process'
import { join } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')
const TOUCH = 0.5
const DEEP = 0.35
const SINK = 0.6 // a spot's frame sits this far under the street's top (FarmProps.SINK)

// ---- Geometry: Roblox CFrames as { p, R (row-major 3x3) } and oriented boxes --------------------
export const mul = (A, B) => {
  const r = new Array(9)
  for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) r[i * 3 + j] = A[i * 3] * B[j] + A[i * 3 + 1] * B[3 + j] + A[i * 3 + 2] * B[6 + j]
  return r
}
export const Ry = (a) => { const c = Math.cos(a), s = Math.sin(a); return [c, 0, s, 0, 1, 0, -s, 0, c] }
const Rz = (a) => { const c = Math.cos(a), s = Math.sin(a); return [c, -s, 0, s, c, 0, 0, 0, 1] }
const Rx = (a) => { const c = Math.cos(a), s = Math.sin(a); return [1, 0, 0, 0, c, -s, 0, s, c] }
export const I = [1, 0, 0, 0, 1, 0, 0, 0, 1]
const mv = (R, v) => [R[0] * v[0] + R[1] * v[1] + R[2] * v[2], R[3] * v[0] + R[4] * v[1] + R[5] * v[2], R[6] * v[0] + R[7] * v[1] + R[8] * v[2]]
const cmul = (a, b) => { const v = mv(a.R, b.p); return { p: [a.p[0] + v[0], a.p[1] + v[1], a.p[2] + v[2]], R: mul(a.R, b.R) } }

// client/Farmland's rest(): at (u, y, v), turned ry about up, rz about v, sail offset, then rx.
export function place(frame, p) {
  let cf = cmul(frame, { p: [p.u, p.y, p.v], R: mul(Ry(p.ry || 0), Rz(p.rz || 0)) })
  if (p.su || p.sy) cf = cmul(cf, { p: [p.su || 0, p.sy || 0, 0], R: I })
  if (p.rx) cf = cmul(cf, { p: [0, 0, 0], R: Rx(p.rx) })
  return cf
}

// The box a part fills (a cylinder lies along its x, as wide as its smaller other side).
// A "Model" piece (one of the towns' trees, client/TownTrees) stands on its foot at (u, y, v): its
// w x h x d box reaches from there up.
export function box(cf, p) {
  let w = p.w, h = p.h, d = p.d
  if (p.s === 'Model') cf = cmul(cf, { p: [0, h / 2, 0], R: I })
  if (p.s === 'Cylinder') { h = d = Math.min(h, d) }
  if (p.s === 'Ball') { w = h = d = Math.min(w, h, d) }
  const e = [w / 2, h / 2, d / 2], R = cf.R
  const ax = [[R[0], R[3], R[6]], [R[1], R[4], R[7]], [R[2], R[5], R[8]]]
  const ext = [0, 1, 2].map((i) => Math.abs(R[i * 3]) * e[0] + Math.abs(R[i * 3 + 1]) * e[1] + Math.abs(R[i * 3 + 2]) * e[2])
  return { c: cf.p, ax, e, min: cf.p.map((c, i) => c - ext[i]), max: cf.p.map((c, i) => c + ext[i]) }
}

const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
// How far two boxes push into each other (separating-axis test): negative is the gap between them.
export function depth(A, B, stopBelow = -Infinity) {
  const T = [B.c[0] - A.c[0], B.c[1] - A.c[1], B.c[2] - A.c[2]]
  const axes = [...A.ax, ...B.ax]
  for (const a of A.ax) for (const b of B.ax) {
    const c = cross(a, b), l = Math.hypot(...c)
    if (l > 1e-6) axes.push(c.map((x) => x / l))
  }
  let least = Infinity
  for (const L of axes) {
    const ra = A.e[0] * Math.abs(dot(A.ax[0], L)) + A.e[1] * Math.abs(dot(A.ax[1], L)) + A.e[2] * Math.abs(dot(A.ax[2], L))
    const rb = B.e[0] * Math.abs(dot(B.ax[0], L)) + B.e[1] * Math.abs(dot(B.ax[1], L)) + B.e[2] * Math.abs(dot(B.ax[2], L))
    const o = ra + rb - Math.abs(dot(T, L))
    if (o < least) least = o
    if (o < stopBelow) return o
  }
  return least
}

// ---- Families: pieces of one street object, which are meant to meet ------------------------------
// Ground the furniture stands in (anything may sink into it).
const GROUND = new Set(['Kerb', 'Bricks', 'Paving', 'Cobbles', 'Lawn', 'Edging', 'Path', 'Drain', 'Zebra', 'Centre', 'TreeGrate', 'Manhole', 'ManholeRim', 'Mat'])
const FAMILY = [
  [/^(Lantern|Banner|Festoon|Basket|Flowers|Wreath)/, 'lantern'],
  [/^(Dock|Bike(Tyre|Rim|Hub|Frame|Fork|Saddle|Bars|Basket|Guard))/, 'bike dock'],
  [/^Scooter/, 'scooters'],
  [/^Cabinet/, 'street cabinet'],
  [/^Phone/, 'payphone'],
  [/^Map[A-Z]/, 'map board'],
  [/^(Snowman|Hay|Pumpkin|Gourd|Corn|Tulip)/, 'seasonal'],
  [/^(Sign|SignPost)$/, 'gate sign'],
  [/^(StreetSign|Sign(Frame|Bracket|Clamp)|Light(Pole|Box|Collar|Cap|Finial)|Signal)$/, 'signal'],
  [/^Sign(Pier|Plinth|Lantern|Finial|Cap|Line|Spot)|^Bed(Edge|Earth|Hedge|Snow|Bloom|Leaf)$|^LawnFlower/, 'town sign'], // Highvale's beds and wildflowers (shared/Downtown), grown in among each other
  [/^(Path|PathEdge|Plaza|PlazaEdge|Edging)$/, 'square paving'],
  [/^(Shelter|BusStop)/, 'shelter'],
  [/^Subway/, 'subway'],
  [/^Garage/, 'garage'],
  [/^Bench/, 'bench'],
  [/^Bin[A-Z]/, 'district bin'],
  [/^Clock/, 'street clock'],
  [/^(Dumpster|Crate|BinBag)/, 'alley clutter'],
  [/^Escape/, 'fire escape'],
  [/^Bollard/, 'bollard'],
  [/^(Planter|PlanterLip|Soil|Shrub)$/, 'planter'],
  [/^(Basin|Water|Column|Bowl|Spout)$|^Fountain/, 'fountain'],
  [/^(Hedge|HedgeSnow)$/, 'hedge'],
  [/^(Barrier|Cone(Base|Body|Mid|Band|Tip)|Trench|RoadPlate|Spoil|Shovel|Digger|SignLeg|SignBoard|SignRim|SignText|Pipe(Bearer|Stack|Snow))/, 'roadworks'],
  [/^(Case(Post|PostFoot|PostRing)|NewsTwine|Newspapers|Evidence(Box|Lid|Label))$/, 'case board'], // Detective Quill's: rings on its posts, twine round its newspapers
  [/^(Cart|Sausage|Bottle|Espresso|Cup|Pretzel|Mustard|Napkins|Fruit|Steamer|Wok|Lantern(Pole|Arm)|Roaster|Chestnut|PaperCone|FlowerStep|Bucket|Stems|Bloom|Urn|Mug|Marshmallow|Freezer|ConeSign|Scoop|Cherry)/, 'vendor cart'],
  [/^(Table|TableLeg|Chair|ChairBack|Umbrella|Parasol)/, 'cafe seats'],
  [/^Gate/, 'chinatown gate'],
  [/^Bull/, 'bull statue'],
  // The harbour (shared/Harbour): each kind of thing on the quays is one object's parts.
  [/^Boat/, 'boat'],
  [/^(Pier|RingPost|RingBuoy)/, 'pier'],
  [/^Jetty/, 'jetty'],
  [/^Anchor/, 'anchor'],
  [/^Light(Base|Tower|Door|Window|Gallery|Rail|Room|Lamp|Dome|Vane)$/, 'lighthouse'],
  [/^Crane/, 'crane'],
  [/^(Hall|Stall)/, 'fish hall'],
  [/^Gull/, 'gull'],
  [/^Office/, 'harbour office'],
  [/^Box(Body|Post|Rail|Word|Door|Bar|Snow|Far)$/, 'container'],
  [/^Ship/, 'container ship'],
  [/^Stacker/, 'reach stacker'],
  [/^Truck/, 'box truck'],
  [/^Store/, 'cold store'],
  [/^Cruz/, 'cruz customs'],
  [/^Buoy/, 'buoy'],
  [/^Mast(Pole|Foot|Head|Lamp)$/, 'floodlight mast'],
  [/^Quay(Weed|Wash|Stripe)$|^YardLine$/, 'quay paint'],
  [/^Port(Post|Sign)$/, 'port sign'],
  [/^MooringBollard$/, 'mooring bollard'],
  [/^Ferry/, 'ferry'],
  [/^Terminal/, 'ferry terminal'],
]
function family(name) {
  for (const [re, f] of FAMILY) if (re.test(name)) return f
  return name
}

// The street models, boxed roughly round their trunk/post/body (width, height); cars at 0.8 scale.
const MODEL = { 'prop:lamp': [0.8, 17], 'prop:hydrant': [1.2, 2.5], 'prop:bin': [1.8, 3.5], 'prop:meter': [0.6, 4.5], 'prop:news': [1.8, 3.5], 'prop:bikes': [5, 3], 'prop:planter': [3, 3], 'prop:mail': [1.8, 4], 'tree@1': [1.0, 7], 'pine@1': [1.0, 5], car: [5, 4] }

export function check(city) {
  const items = []
  const add = (b, meta) => { b.meta = meta; items.push(b) }
  for (const [src, list, yawed] of [['Velora', city.metro, true], ['Highvale', city.downtown, false]]) {
    list.forEach((s, si) => {
      const frame = { p: [s.x, s.y - SINK, s.z], R: yawed ? Ry(s.yaw) : I }
      for (const p of s.pieces) {
        if (p.t !== undefined && p.t >= 0.99) continue
        if (p.who) continue // (a vendor's or customer's spot: shared/Vendors)
        // A building's own parts (shopfronts, ledges, roof plant) all belong to it.
        add(box(place(frame, p), p), { src, si, n: p.n, text: p.text, ground: s.y, family: s.lot ? `building ${src} lot ${s.lot}` : s.tall > 0 ? `building ${src} ${si}` : family(p.n), isGround: GROUND.has(p.n) })
      }
    })
  }
  for (const list of [city.metroFixed, city.edgeFixed, city.streetFixed]) {
    for (const p of list) {
      if (p.hidden) continue
      add(box(place({ p: [0, 0, 0], R: I }, { u: p.x, y: p.y, v: p.z, ry: p.ry, rx: p.rx }), p), { src: 'fixed', n: p.n, anchor: true, isGround: true })
    }
  }
  for (const t of city.towers) add(box({ p: [t[0], t[1], t[2]], R: Ry(t[6]) }, { w: t[3], h: t[4], d: t[5] }), { src: 'tower', n: 'Tower', anchor: true, isGround: true })
  for (const list of [city.metroProps, city.downtownProps]) {
    for (const q of list) {
      const m = MODEL[q.name]
      if (!m) continue
      const k = (q.scale || 1) * (q.name === 'car' ? 0.8 : 1)
      add(box({ p: [q.x, q.y + (m[1] * k) / 2, q.z], R: Ry(q.yaw) }, { w: m[0] * k, h: m[1] * k, d: q.name === 'car' ? 11 * k : m[0] * k }), { src: 'model', n: q.name, anchor: true, model: true })
    }
  }

  // Neighbours by a 24-stud grid.
  const CELL = 24, grid = new Map()
  items.forEach((o, i) => {
    for (let x = Math.floor(o.min[0] / CELL); x <= Math.floor(o.max[0] / CELL); x++)
      for (let z = Math.floor(o.min[2] / CELL); z <= Math.floor(o.max[2] / CELL); z++) {
        const k = `${x},${z}`
        let a = grid.get(k)
        if (!a) grid.set(k, (a = []))
        a.push(i)
      }
  })
  const parent = items.map((_, i) => i)
  const root = (i) => { while (parent[i] !== i) { parent[i] = parent[parent[i]]; i = parent[i] } return i }
  const seen = new Set()
  const overlaps = new Map()
  for (const a of grid.values()) {
    for (let x = 0; x < a.length; x++) for (let y = x + 1; y < a.length; y++) {
      const i = a[x], j = a[y], A = items[i], B = items[j]
      if (A.min[0] > B.max[0] + TOUCH || B.min[0] > A.max[0] + TOUCH || A.min[1] > B.max[1] + TOUCH || B.min[1] > A.max[1] + TOUCH || A.min[2] > B.max[2] + TOUCH || B.min[2] > A.max[2] + TOUCH) continue
      const key = i < j ? `${i},${j}` : `${j},${i}`
      if (seen.has(key)) continue
      seen.add(key)
      const fa = A.meta.family, fb = B.meta.family
      const judge = fa && fb && fa !== fb && !A.meta.isGround && !B.meta.isGround && !A.meta.model && !B.meta.model && !A.meta.anchor && !B.meta.anchor
      if (!judge && root(i) === root(j)) continue
      const g = depth(A, B, judge ? -TOUCH : -TOUCH)
      if (g >= -TOUCH) parent[root(i)] = root(j)
      if (judge && g > DEEP) {
        const pair = [fa, fb].sort().join(' + ')
        const list = overlaps.get(pair) || []
        list.push({ a: A, b: B, g })
        overlaps.set(pair, list)
      }
    }
  }
  const grounded = new Set()
  items.forEach((o, i) => {
    if (o.meta.anchor || (o.meta.ground !== undefined && o.min[1] <= o.meta.ground + TOUCH)) grounded.add(root(i))
  })
  const floating = new Map()
  items.forEach((o, i) => {
    if (grounded.has(root(i))) return
    const k = root(i)
    const list = floating.get(k) || []
    list.push(o)
    floating.set(k, list)
  })
  return { items: items.length, all: items, floating: [...floating.values()], overlaps }
}

// A furnished room or a farm's props on its own: every piece must reach the floor (ground) through
// pieces that touch. (Things hanging from a ceiling need their cord, chain or rod up to it.)
export function checkRoom(room) {
  const items = []
  for (const p of room.pieces) {
    if (!p.w || (p.t !== undefined && p.t >= 0.99)) continue
    const b = box(place({ p: [0, 0, 0], R: I }, p), p)
    b.meta = { src: room.name, n: p.n, text: p.text, ground: room.ground }
    items.push(b)
  }
  const parent = items.map((_, i) => i)
  const root = (i) => { while (parent[i] !== i) { parent[i] = parent[parent[i]]; i = parent[i] } return i }
  for (let i = 0; i < items.length; i++) for (let j = i + 1; j < items.length; j++) {
    const A = items[i], B = items[j]
    if (A.min[0] > B.max[0] + TOUCH || B.min[0] > A.max[0] + TOUCH || A.min[1] > B.max[1] + TOUCH || B.min[1] > A.max[1] + TOUCH || A.min[2] > B.max[2] + TOUCH || B.min[2] > A.max[2] + TOUCH) continue
    if (root(i) === root(j)) continue
    if (depth(A, B, -TOUCH) >= -TOUCH) parent[root(i)] = root(j)
  }
  const grounded = new Set()
  items.forEach((o, i) => { if (o.min[1] <= room.ground + TOUCH) grounded.add(root(i)) })
  const floating = new Map()
  items.forEach((o, i) => {
    if (grounded.has(root(i))) return
    const list = floating.get(root(i)) || []
    list.push(o)
    floating.set(root(i), list)
  })
  return [...floating.values()]
}

const where = (o) => `${o.meta.src} (${o.c[0].toFixed(1)}, ${o.c[1].toFixed(1)}, ${o.c[2].toFixed(1)})`
const label = (o) => (o.meta.text ? `${o.meta.n} "${o.meta.text}"` : o.meta.n)

if (import.meta.url === `file://${process.argv[1]}`) {
  let bad = 0
  for (const season of process.argv[2] ? [process.argv[2]] : ['summer', 'winter']) {
    const json = execFileSync('luau', [join(ROOT, 'tools/check/citydump.luau'), '-a', season], { cwd: ROOT, maxBuffer: 1 << 30 }).toString()
    const city = JSON.parse(json)
    const r = check(city)
    for (const room of city.rooms) r.floating.push(...checkRoom(room))
    // The homes' buy rings (client/HomeRings): each pad on open sidewalk, nothing standing in the
    // ring or its hoop, and a ground piece's top level with the pad under it.
    for (const g of city.homeRings || []) {
      const blocked = (x, z) => {
        const ring = box({ p: [x, g.y + 4, z], R: Ry(g.yaw) }, { w: 2 * g.r + 0.4, h: 7.6, d: 2 * g.r + 0.4 })
        return r.all.find((o) => !o.meta.isGround && o.max[0] > ring.min[0] && o.min[0] < ring.max[0] && o.max[1] > ring.min[1] && o.min[1] < ring.max[1] && o.max[2] > ring.min[2] && o.min[2] < ring.max[2] && depth(o, ring) > 0.05)
      }
      const groundTop = (x, z) => r.all.filter((o) => o.meta.isGround && o.min[0] < x && o.max[0] > x && o.min[2] < z && o.max[2] > z && o.max[1] <= g.y + 3).reduce((a, o) => Math.max(a, o.max[1]), -1e9)
      const fine = (x, z) => !blocked(x, z) // (client/HomeRings sets the pad on whatever ground is under it)
      if (fine(g.x, g.z)) continue
      const hit = blocked(g.x, g.z)
      const clear = g.tries.filter((t) => fine(t.x, t.z)).map((t) => t.a).sort((a, b) => Math.abs(a) - Math.abs(b))
      console.error(`${season}: home ring of tower ${g.key} at (${g.x.toFixed(1)}, ${g.y.toFixed(1)}, ${g.z.toFixed(1)}): ${label(hit)} (${where(hit)}) in it; clear with HomeTowers.RING_SHIFT ${clear.length ? clear[0] : 'none in -12..12'}`)
      if (process.env.RINGDEBUG) for (const t of g.tries) { const b = blocked(t.x, t.z); console.error(`   a=${t.a} ${b ? label(b) : 'clear'} top=${groundTop(t.x, t.z).toFixed(1)}`) }
      bad++
    }
    // The blue signs to the Mango Key ferry (server/Signposts): nothing in the way of their posts,
    // arms and panels, the trees' crowns and the lamps' arms too (boxed only round their trunks above).
    const CROWN = { 'tree@1': [13, 22, 6], 'pine@1': [11, 20, 6], 'prop:lamp': [7, 17.5, 0] }
    const crowns = city.metroProps.filter((q) => CROWN[q.name]).map((q) => {
      const [w, h, up] = CROWN[q.name], k = q.scale || 1
      const b = box({ p: [q.x, q.y + (up + h) / 2 * k, q.z], R: Ry(q.yaw) }, { w: w * k, h: (h - up) * k, d: w * k })
      b.meta = { src: 'model', n: `${q.name}'s top` }
      return b
    })
    const standing = r.all.filter((o) => !o.meta.isGround).concat(crowns)
    for (const f of city.ferrySigns) {
      const R = Ry(f.yaw), mid = f.y + f.low + f.h / 2
      const parts = [
        box({ p: [f.mx, mid, f.mz], R }, { w: f.w + 1, h: f.h + 1, d: 4 }),
        box({ p: [f.px, f.y + 15, f.pz], R }, { w: 4.4, h: 28, d: 4.4 }),
        box({ p: [(f.mx + f.px) / 2, mid, (f.mz + f.pz) / 2], R }, { w: Math.hypot(f.mx - f.px, f.mz - f.pz), h: f.h, d: 2.5 }),
      ]
      const hit = standing.find((o) => parts.some((q) => o.max[0] > q.min[0] && o.min[0] < q.max[0] && o.max[1] > q.min[1] && o.min[1] < q.max[1] && o.max[2] > q.min[2] && o.min[2] < q.max[2] && depth(o, q) > 0))
        || (city.homeRings || []).filter((g) => Math.hypot(g.x - f.px, g.z - f.pz) < g.r + 2.2).map((g) => ({ c: [g.x, g.y, g.z], meta: { src: 'ring', n: `ring of ${g.key}` } }))[0]
      if (hit) {
        console.error(`${season}: ferry sign ${f.i} (shared/Signposts.FERRY) stands in ${label(hit)} at ${where(hit)}`)
        bad++
      }
    }
    // Report each kind once with a few places, so one bad helper doesn't print hundreds of lines.
    const kinds = new Map()
    for (const group of r.floating) {
      const names = [...new Set(group.map((o) => o.meta.n))].sort().join(' + ')
      const list = kinds.get(names) || []
      list.push(group)
      kinds.set(names, list)
    }
    for (const [names, groups] of kinds) {
      const g = groups[0]
      const low = g.reduce((a, o) => (o.min[1] < a.min[1] ? o : a))
      const gap = low.meta.ground !== undefined ? ` (${(low.min[1] - low.meta.ground).toFixed(1)} studs over the floor)` : ''
      console.error(`${season}: ${groups.length} floating ${names}, touching nothing that reaches the ground, e.g. ${label(low)} at ${where(low)}${gap}`)
      bad++
    }
    for (const [pair, list] of r.overlaps) {
      const o = list.reduce((a, b) => (b.g > a.g ? b : a))
      console.error(`${season}: ${list.length} overlap(s) of ${pair}, e.g. ${label(o.a)} ${o.g.toFixed(2)} studs into ${label(o.b)} at ${where(o.a)}`)
      bad++
    }
    console.log(`${season}: ${r.items} city pieces checked`)
  }
  if (bad > 0) {
    console.error(`\n${bad} problem(s) in the city's pieces. A piece must touch something that reaches the ground, and street objects must not stick through each other.`)
    process.exit(1)
  }
}
