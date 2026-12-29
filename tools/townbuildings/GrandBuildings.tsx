import type { ReactNode } from 'react'
import { BoxGeometry, BufferGeometry, CatmullRomCurve3, ExtrudeGeometry, Float32BufferAttribute, LatheGeometry, Matrix4, Path, Quaternion, Shape, ShapeGeometry, TubeGeometry, Vector2, Vector3 } from 'three'
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js'
import { levelLift, type BuildingDef } from '../game/data'
import { growthStage } from '../game/growth'
import { signTexture } from './signTexture'
import { PAL } from './season'
import { asphaltTex, brickTex, concreteTex, grassTex, paverTex, shingleTex } from './textures'
import { Box, Cyl, Sign, Pool, Bulbs, Flag, BlockCar, GOLD, SNOW, type Mat, type V3 } from './NewBuildings'
import { Bench, Glass, GlassBlock, LitSign, Planter, RoofPlant, glassMat } from './OfficeBuildings'
import { Facade, Upright } from './mergeScale'
import { PEOPLE_SIZED } from './keepShape'
import { doorTag } from './doors'

// The late game's landmarks (Roblox only, tools/townbuildings/apply.mjs; Kegan 2026-12-28): the
// Grand Hotel, Aquarium, Planetarium, Symphony Hall and Space Center, one every few levels from 35
// to 50. Lots face +z like the rest of the town. Each grows taller with every level, gains its next
// form at 4 and 7 (names in game/growth.ts) and picks up the town's upgrade trims on the way:
// cornice (3), bulbs (5), flags (8), gold (9), star (10).

export const GRAND_MODELS = new Set(['grandhotel', 'aquarium', 'planetarium', 'symphony', 'spacecenter'])

// A group the game moves (client/LandmarkLife), about its own middle: what kind of thing it is.
const moves = (kind: string) => ({ rbxLive: kind })

type Props = { def: BuildingDef; ghost?: boolean; m: Mat; win: ReactNode; bulb: ReactNode; level?: number }

const STONE = '#efe6d5'
const TRIM = '#fbf7ee'
const BRASS = '#e0b04a'
const snowy = (c: string) => (SNOW ? '#f4f8fb' : c)

// ---- Shapes of our own, each made once ----

const made = new Map<string, BufferGeometry>()
const once = (key: string, f: () => BufferGeometry) => {
  let g = made.get(key)
  if (!g) made.set(key, (g = f()))
  return g
}
function Shaped({ m, geo, at, rot, c, k = 1, shadow = true, children }: { m: Mat; geo: BufferGeometry; at?: V3; rot?: V3; c: string; k?: number | V3; shadow?: boolean; children?: ReactNode }) {
  return (
    <mesh position={at} rotation={rot} scale={k} geometry={geo} castShadow={shadow} receiveShadow>
      {children ?? m(c)}
    </mesh>
  )
}

// A hipped roof with a flat top (a mansard): w by d at the foot, drawn in by `inset` at the top.
const mansard = (w: number, d: number, h: number, inset: number) => once(`man|${w}|${d}|${h}|${inset}`, () => {
  const a = [[-w / 2, 0, d / 2], [w / 2, 0, d / 2], [w / 2, 0, -d / 2], [-w / 2, 0, -d / 2]]
  const b = a.map(([x, , z]) => [x - Math.sign(x) * inset, h, z - Math.sign(z) * inset])
  const p: number[] = [], uv: number[] = []
  for (let i = 0; i < 4; i++) {
    const j = (i + 1) % 4
    const L = Math.hypot(a[j][0] - a[i][0], a[j][2] - a[i][2])
    for (const [q, u, v] of [[a[i], 0, 0], [a[j], L, 0], [b[j], L - inset, h], [a[i], 0, 0], [b[j], L - inset, h], [b[i], inset, h]] as [number[], number, number][]) {
      p.push(...q)
      uv.push(u, v)
    }
  }
  for (const q of [b[0], b[1], b[2], b[0], b[2], b[3]]) { p.push(...q); uv.push(q[0], q[2]) }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(p, 3))
  g.setAttribute('uv', new Float32BufferAttribute(uv, 2))
  g.computeVertexNormals()
  return g
})

// A smooth body along a path: each ring is [z, y, half width, half height] (fish, dolphins, whales).
const loft = (key: string, rings: [number, number, number, number][], seg = 12) => once(`loft|${key}`, () => {
  const p: number[] = [], idx: number[] = []
  for (const [z, y, rx, ry] of rings) for (let i = 0; i < seg; i++) {
    const a = (i / seg) * Math.PI * 2
    p.push(Math.sin(a) * rx, y + Math.cos(a) * ry, z)
  }
  for (let r = 0; r + 1 < rings.length; r++) for (let i = 0; i < seg; i++) {
    const a = r * seg + i, b = r * seg + ((i + 1) % seg), c = a + seg, d = b + seg
    idx.push(a, c, b, b, c, d)
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(p, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((p.length / 3) * 2).fill(0), 2))
  g.setIndex(idx)
  g.computeVertexNormals()
  return g
})
const lathe = (key: string, pts: [number, number][], seg = 20) => once(`lathe|${key}`, () => new LatheGeometry(pts.map(([r, y]) => new Vector2(r, y)), seg))
const slab = (key: string, pts: [number, number][], depth: number) => once(`slab|${key}`, () => {
  const s = new Shape(pts.map(([x, y]) => new Vector2(x, y)))
  return new ExtrudeGeometry(s, { depth, bevelEnabled: false, curveSegments: 10 })
})

// Straight rods (from, to, thickness) welded into one piece: a lattice mast is one mesh, not a hundred.
type Rod = [V3, V3, number]
const rods = (key: string, list: () => Rod[]) => once(`rods|${key}`, () => {
  const up = new Vector3(0, 1, 0)
  return mergeGeometries(list().map(([a, b, t]) => {
    const A = new Vector3(...a), B = new Vector3(...b)
    const dir = B.clone().sub(A)
    const g = new BoxGeometry(t, dir.length(), t)
    g.applyMatrix4(new Matrix4().compose(A.add(B).multiplyScalar(0.5), new Quaternion().setFromUnitVectors(up, dir.normalize()), new Vector3(1, 1, 1)))
    return g
  }))!
})
const mast = (w: number, h: number, bay = 0.36, t = 0.035) => rods(`mast|${w}|${h}|${bay}|${t}`, () => {
  const out: Rod[] = []
  const s = w / 2
  const c: [number, number][] = [[-s, -s], [s, -s], [s, s], [-s, s]]
  const n = Math.max(2, Math.round(h / bay))
  for (const [x, z] of c) out.push([[x, 0, z], [x, h, z], t * 1.3])
  for (let i = 0; i <= n; i++) {
    const y = Math.min(h - t / 2, (h * i) / n + t / 2)
    c.forEach(([x, z], k) => {
      const [x2, z2] = c[(k + 1) % 4]
      out.push([[x, y, z], [x2, y, z2], t])
      if (i < n) out.push(i % 2 ? [[x, (h * i) / n, z], [x2, (h * (i + 1)) / n, z2], t * 0.8] : [[x2, (h * i) / n, z2], [x, (h * (i + 1)) / n, z], t * 0.8])
    })
  }
  return out
})

// A five-pointed star, flat and a little thick.
const star = (r: number, depth = 0.03) => slab(`star|${r}|${depth}`, Array.from({ length: 10 }, (_, i): [number, number] => {
  const a = (i / 10) * Math.PI * 2 + Math.PI / 2, k = i % 2 ? r * 0.42 : r
  return [Math.cos(a) * k, Math.sin(a) * k]
}), depth)

// ---- Street furniture the five share ----

function Tree({ m, at, s = 1 }: { m: Mat; at: V3; s?: number }) {
  return (
    <group position={at} scale={s}>
      <Cyl m={m} at={[0, 0.3, 0]} r={0.06} r2={0.1} h={0.6} c="#7b5034" seg={7} />
      {([[0, 0.85, 0, 0.36], [0.2, 0.7, 0.08, 0.25], [-0.2, 0.72, -0.05, 0.27], [0.03, 1.08, -0.03, 0.24]] as const).map(([x, y, z, r], i) => (
        <mesh key={i} position={[x, y, z]} castShadow>
          <icosahedronGeometry args={[r, 1]} />
          <meshStandardMaterial color={PAL.leaves[i]} flatShading />
        </mesh>
      ))}
    </group>
  )
}

// A lamp post, its head leaning over the path.
function Lamp({ m, bulb, at }: { m: Mat; bulb: ReactNode; at: V3 }) {
  return (
    <group position={at}>
      <Cyl m={m} at={[0, 0.4, 0]} r={0.018} r2={0.026} h={0.8} c="#37474f" seg={8} />
      <Box m={m} at={[0, 0.81, 0.05]} s={[0.06, 0.03, 0.15]} c="#37474f" shadow={false} />
      <mesh position={[0, 0.79, 0.085]}><boxGeometry args={[0.045, 0.02, 0.07]} />{bulb}</mesh>
    </group>
  )
}

// A clipped cone in a stone pot, a gold ball on top.
function Topiary({ m, at }: { m: Mat; at: V3 }) {
  return (
    <group position={at}>
      <Cyl m={m} at={[0, 0.07, 0]} r={0.1} r2={0.075} h={0.14} c="#cfc6b4" seg={10} />
      <mesh position={[0, 0.33, 0]} castShadow><coneGeometry args={[0.095, 0.4, 10]} />{m(snowy(PAL.bush[0]))}</mesh>
      <mesh position={[0, 0.54, 0]}><sphereGeometry args={[0.025, 8, 6]} />{m(GOLD)}</mesh>
    </group>
  )
}

// A round basin of water with a stone rim.
function Basin({ m, at, r, h = 0.12, rim = '#d8dde0' }: { m: Mat; at: V3; r: number; h?: number; rim?: string }) {
  return (
    <group position={at}>
      <Cyl m={m} at={[0, h / 2, 0]} r={r} h={h} c={rim} seg={28} />
      <Cyl m={m} at={[0, h / 2 + 0.012, 0]} r={r - 0.05} h={h} c="#3fb3e6" seg={28} />
    </group>
  )
}

function Ball({ m, at, r, c, k }: { m: Mat; at: V3; r: number; c: string; k?: V3 }) {
  return <mesh position={at} scale={k} castShadow><sphereGeometry args={[r, 18, 12]} />{m(c)}</mesh>
}

function Glassy({ c, o }: { c: string; o: number }) {
  return <meshStandardMaterial color={c} transparent opacity={o} roughness={0.1} depthWrite={false} />
}

// Glass double doors in a brass frame, the way in. `z` is the wall they stand on.
function Doors({ m, at, w = 0.52, h = 0.62, frame = BRASS, open = true }: { m: Mat; at: V3; w?: number; h?: number; frame?: string; open?: boolean }) {
  return (
    <group position={at}>
      <Box m={m} at={[0, h / 2 + 0.02, 0.01]} s={[w + 0.09, h + 0.04, 0.03]} c={frame} shadow={false} />
      <mesh position={[0, h / 2, 0.03]} userData={open ? doorTag('double') : undefined}><planeGeometry args={[w, h]} />{m('#274b63')}</mesh>
      <Box m={m} at={[0, h / 2, 0.031]} s={[0.018, h, 0.006]} c={frame} shadow={false} />
      {[-0.06, 0.06].map((x) => <Box key={x} m={m} at={[x, h * 0.48, 0.033]} s={[0.014, 0.16, 0.006]} c={TRIM} shadow={false} />)}
    </group>
  )
}

// The trims every building earns: a flag either side (8), and the star over the door (10).
function Flags({ at, lvl, color, gap }: { at: V3; lvl: number; color: string; gap: number }) {
  if (lvl < 8) return null
  return <group position={at}>{[-1, 1].map((sd) => <Flag key={sd} at={[(sd * gap) / 2, 0, 0]} color={color} tall={0.7} star={lvl >= 10} />)}</group>
}

// ---- Grand Hotel ----

// One stone wing: rusticated foot, a row of balconied windows per floor, a cornice and a mansard.
function HotelWing({ m, win, lvl, x, z, w, d, h, roof, back, sides = [-1, 1] }: { m: Mat; win: ReactNode; lvl: number; x: number; z: number; w: number; d: number; h: number; roof: number; back?: boolean; sides?: number[] }) {
  const rows: number[] = []
  for (let y = 1.12; y + 0.26 <= h; y += 0.52) rows.push(y)
  const cols = (L: number) => Array.from({ length: Math.max(1, Math.round((L - 0.12) / 0.52)) }, (_, i, a = Math.max(1, Math.round((L - 0.12) / 0.52))) => ((i + 0.5) / a - 0.5) * (L - 0.12))
  const face = (L: number, iron: boolean) => (
    <group>
      {cols(L).flatMap((cx) => rows.map((y) => (
        <group key={`${cx}${y}`} position={[cx, y, 0]}>
          <mesh position={[0, 0, 0.01]}><planeGeometry args={[0.27, 0.34]} />{win}</mesh>
          <Box m={m} at={[0, 0.2, 0.02]} s={[0.34, 0.045, 0.05]} c={TRIM} shadow={false} />
          {iron
            ? (
              <group position={[0, -0.19, 0.045]}>
                <Box m={m} at={[0, 0, 0]} s={[0.35, 0.03, 0.1]} c={TRIM} shadow={false} />
                <Shaped m={m} geo={rods('balcony', () => [[[-0.17, 0.112, 0], [0.17, 0.112, 0], 0.016], ...[-0.155, -0.08, 0, 0.08, 0.155].map((x): Rod => [[x, 0.01, 0], [x, 0.112, 0], 0.012])])} at={[0, 0, 0.038]} c="#2b3a42" shadow={false} />
              </group>
            )
            : <Box m={m} at={[0, -0.19, 0.025]} s={[0.34, 0.035, 0.06]} c={TRIM} shadow={false} />}
        </group>
      )))}
      {cols(L).map((cx) => (
        <group key={cx} position={[cx, 0.42, 0]}>
          <mesh position={[0, 0, 0.036]}><planeGeometry args={[0.3, 0.44]} />{win}</mesh>
          <Box m={m} at={[0, 0.245, 0.04]} s={[0.38, 0.05, 0.05]} c={TRIM} shadow={false} />
        </group>
      ))}
    </group>
  )
  return (
    <group position={[x, 0, z]}>
      <Box m={m} at={[0, h / 2, 0]} s={[w, h, d]} c={STONE} />
      {/* The ground floor stands a touch proud, under a string course. */}
      <Box m={m} at={[0, 0.4, 0]} s={[w + 0.05, 0.8, d + 0.05]} c="#d9cbb0" t={brickTex(Math.max(1, Math.round(w)), 1)} />
      <Box m={m} at={[0, 0.82, 0]} s={[w + 0.1, 0.06, d + 0.1]} c={TRIM} />
      <Facade at={[0, 0, d / 2]} len={w}>{(L) => face(L, true)}</Facade>
      {back && <Facade at={[0, 0, -d / 2]} ry={Math.PI} len={w}>{(L) => face(L, false)}</Facade>}
      {sides.map((sd) => <Facade key={sd} at={[(sd * w) / 2, 0, 0]} ry={(sd * Math.PI) / 2} len={d}>{(L) => face(L, false)}</Facade>)}
      <Box m={m} at={[0, h + 0.03, 0]} s={[w + 0.14, 0.1, d + 0.14]} c={TRIM} />
      {lvl >= 9 && <Box m={m} at={[0, h + 0.092, 0]} s={[w + 0.17, 0.03, d + 0.17]} c={GOLD} shadow={false} />}
      <Shaped m={m} geo={mansard(w + 0.04, d + 0.04, roof, 0.16)} at={[0, h + 0.075, 0]} c="">{m(snowy('#4f8d7f'), shingleTex(4, 4))}</Shaped>
      <Box m={m} at={[0, h + roof + 0.085, 0]} s={[w - 0.24, 0.04, d - 0.24]} c="#3d6f64" shadow={false} />
      {lvl >= 3 && <Box m={m} at={[0, h + roof + 0.075, 0]} s={[w - 0.2, 0.034, d - 0.2]} c={BRASS} shadow={false} />}
      {/* Dormers looking out of the roof. */}
      <Facade at={[0, h + 0.08, d / 2]} len={w}>
        {(L) => cols(L).map((cx) => (
          <group key={cx} position={[cx, 0, 0]}>
            <Box m={m} at={[0, 0.14, -0.1]} s={[0.2, 0.28, 0.2]} c={TRIM} />
            <mesh position={[0, 0.14, 0.004]}><planeGeometry args={[0.13, 0.17]} />{win}</mesh>
            <Box m={m} at={[0, 0.295, -0.1]} s={[0.26, 0.04, 0.26]} c={snowy('#3d6f64')} />
          </group>
        ))}
      </Facade>
    </group>
  )
}

function GrandHotel({ m, win, bulb, ghost, lvl }: { m: Mat; win: ReactNode; bulb: ReactNode; ghost?: boolean; lvl: number }) {
  const st = growthStage(lvl)
  const h = 1.95 + levelLift(lvl)
  const live = !ghost
  const top = h + 0.42
  const zf = -0.36
  return (
    <group>
      <Box m={m} at={[0, 0.03, 0]} s={[3.9, 0.06, 3.9]} c="#ffffff" t={grassTex(2, 2)} shadow={false} />
      {/* Forecourt: a paved terrace, and the turning circle guests are driven round. */}
      <Box m={m} at={[0, 0.036, -0.25]} s={[3.86, 0.072, 0.9]} c="#ffffff" t={paverTex(6, 2)} shadow={false} />
      {/* Across the front and out either side: the horseshoe guests are driven round. */}
      <Box m={m} at={[0, 0.034, 0.56]} s={[3.86, 0.068, 0.66]} c="#ffffff" t={asphaltTex()} shadow={false} />
      {[-1, 1].map((sd) => <Box key={sd} m={m} at={[sd * 1.675, 0.0325, 1.415]} s={[0.5, 0.065, 1.06]} c="#ffffff" t={asphaltTex()} shadow={false} />)}
      {/* The walk up to the doors, red carpet all the way. */}
      <Box m={m} at={[0, 0.037, 1.395]} s={[0.94, 0.074, 1.1]} c="#ffffff" t={paverTex(2, 2)} shadow={false} />
      <Box m={m} at={[0, 0.041, 0.87]} s={[0.46, 0.082, 2.12]} c="#b3202c" shadow={false} />
      {live && <BlockCar m={m} at={[-1.0, 0.07, 0.56]} c="#14181b" rot={Math.PI / 2} />}
      {live && lvl >= 6 && <BlockCar m={m} at={[1.0, 0.07, 0.56]} c="#f3e9d2" rot={Math.PI / 2} />}
      {/* A tiered fountain in a clipped garden either side of it. */}
      {[-1, 1].map((sd) => (
        <group key={sd} position={[sd * 0.95, 0, 1.4]}>
          <Upright>
            <Basin m={m} at={[0, 0.06, 0]} r={0.32} h={0.1} rim={TRIM} />
            <Cyl m={m} at={[0, 0.28, 0]} r={0.04} r2={0.07} h={0.3} c={TRIM} seg={10} />
            <Cyl m={m} at={[0, 0.42, 0]} r={0.17} r2={0.07} h={0.06} c={TRIM} seg={18} />
            <Cyl m={m} at={[0, 0.456, 0]} r={0.145} h={0.02} c="#3fb3e6" seg={18} />
            <Cyl m={m} at={[0, 0.54, 0]} r={0.02} r2={0.035} h={0.16} c={BRASS} seg={8} />
            <group position={[0, 0.64, 0]} userData={moves('fountain')}><Ball m={m} at={[0, 0, 0]} r={0.05} c={BRASS} /></group>
          </Upright>
          {[-0.45, 0.45].map((z) => <Box key={z} m={m} at={[0, 0.13, z]} s={[0.84, 0.14, 0.1]} c={PAL.bush[0]} />)}
          {live && ([[-0.33, 0.3, '#e84a5f'], [-0.33, -0.3, '#ffd166'], [0.33, 0.3, '#ffd166'], [0.33, -0.3, '#e84a5f']] as const).map(([x, z, c]) => (
            <group key={`${x}${z}`} position={[x, 0.06, z]}>
              <Ball m={m} at={[0, 0.03, 0]} r={0.08} c="#4e8f3f" k={[1, 0.7, 1]} />
              {[[-0.03, 0.03], [0.035, 0.01], [0, -0.04]].map(([a, b]) => <Ball key={a} m={m} at={[a, 0.075, b]} r={0.028} c={c} />)}
            </group>
          ))}
        </group>
      ))}

      <HotelWing m={m} win={win} lvl={lvl} x={0} z={-1.1} w={3.5} d={1.36} h={h} roof={0.34} back />
      {[-1, 1].map((sd) => <HotelWing key={sd} m={m} win={win} lvl={lvl} x={sd * 1.36} z={-0.27} w={0.92} d={0.5} h={h - 0.26} roof={0.26} />)}

      {/* The middle bay runs up past the roof to a clock and a domed lantern. */}
      <group position={[0, 0, zf]}>
        <Box m={m} at={[0, (top + 0.3) / 2, -0.1]} s={[1.2, top + 0.3, 0.5]} c={TRIM} />
        {[-0.56, 0.56].map((x) => <Box key={x} m={m} at={[x, (top + 0.2) / 2, 0.17]} s={[0.1, top + 0.2, 0.06]} c="#e6d9bf" shadow={false} />)}
        {Array.from({ length: Math.max(1, Math.floor((top - 0.2 - 1.17) / 0.52) + 1) }, (_, i) => (
          <group key={i} position={[0, 1.36 + i * 0.52, 0.15]}>
            {[-0.25, 0.25].map((x) => (
              <group key={x}>
                <mesh position={[x, 0, 0.008]}><planeGeometry args={[0.34, 0.38]} />{win}</mesh>
                <Box m={m} at={[x, -0.215, 0.03]} s={[0.42, 0.035, 0.07]} c={BRASS} shadow={false} />
              </group>
            ))}
          </group>
        ))}
        <Box m={m} at={[0, top + 0.33, -0.1]} s={[1.34, 0.08, 0.64]} c={TRIM} />
        <Upright>
          <mesh position={[0, top + 0.02, 0.155]} rotation-x={Math.PI / 2}><cylinderGeometry args={[0.17, 0.17, 0.03, 24]} />{m(BRASS)}</mesh>
          <mesh position={[0, top + 0.02, 0.174]}><circleGeometry args={[0.14, 24]} />{bulb}</mesh>
          <group position={[0, top + 0.02, 0.18]} userData={moves('hour')}><Box m={m} at={[0, 0.03, 0]} s={[0.02, 0.07, 0.006]} c="#263238" shadow={false} /></group>
          <group position={[0, top + 0.02, 0.184]} userData={moves('minute')}><Box m={m} at={[0, 0.045, 0]} s={[0.014, 0.11, 0.006]} c="#263238" shadow={false} /></group>
          {/* Lantern: columns round a lit core under a dome, gold once it's a palace. */}
          <group position={[0, top + 0.37, -0.1]}>
            <Cyl m={m} at={[0, 0.03, 0]} r={0.3} h={0.06} c={TRIM} seg={20} />
            <mesh position={[0, 0.19, 0]}><cylinderGeometry args={[0.17, 0.17, 0.28, 14]} />{bulb}</mesh>
            {Array.from({ length: 8 }, (_, i) => <Cyl key={i} m={m} at={[Math.sin((i * Math.PI) / 4) * 0.24, 0.19, Math.cos((i * Math.PI) / 4) * 0.24]} r={0.026} h={0.28} c={TRIM} seg={8} />)}
            <Cyl m={m} at={[0, 0.35, 0]} r={0.31} h={0.05} c={TRIM} seg={20} />
            <mesh position={[0, 0.37, 0]} scale={[1, st === 3 ? 1.25 : 1, 1]} castShadow><sphereGeometry args={[0.27, 20, 10, 0, Math.PI * 2, 0, Math.PI / 2]} />{m(st === 3 ? GOLD : '#4f8d7f')}</mesh>
            <Cyl m={m} at={[0, st === 3 ? 0.78 : 0.71, 0]} r={0.012} r2={0.02} h={0.2} c={BRASS} seg={6} />
          </group>
        </Upright>
      </group>

      {/* Round turrets on the wings' corners once it's a resort. */}
      {st >= 2 && [-1, 1].map((sd) => (
        <group key={sd} position={[sd * 1.72, 0, -0.06]}>
          <Upright>
            <Cyl m={m} at={[0, (h + 0.12) / 2, 0]} r={0.2} h={h + 0.12} c={STONE} seg={18} />
            <Cyl m={m} at={[0, h + 0.14, 0]} r={0.235} h={0.06} c={TRIM} seg={18} />
            <mesh position={[0, h + 0.4, 0]} castShadow><coneGeometry args={[0.24, 0.46, 18]} />{m(snowy('#4f8d7f'))}</mesh>
            <Ball m={m} at={[0, h + 0.65, 0]} r={0.035} c={BRASS} />
            {[1.05, 1.65, 2.25, 2.85, 3.45].filter((y) => y < h - 0.1).map((y) => <mesh key={y} position={[0, y, 0.203]}><planeGeometry args={[0.11, 0.26]} />{win}</mesh>)}
          </Upright>
        </group>
      ))}

      {/* The way in: brass doors under a long red canopy hung from the wall. */}
      <Doors m={m} at={[0, 0.07, zf + 0.156]} w={0.6} h={0.6} />
      <Upright>
      <Box m={m} at={[0, 0.86, 0.095]} s={[1.3, 0.09, 0.62]} c="#a81e2a" />
      <Box m={m} at={[0, 0.808, 0.09]} s={[1.34, 0.025, 0.66]} c={GOLD} shadow={false} />
      {[-0.58, 0.58].map((x) => <Box key={x} m={m} at={[x, 1.07, 0.1]} rot={[-0.92, 0, 0]} s={[0.016, 0.72, 0.016]} c={BRASS} shadow={false} />)}
      {live && (
        <group position={[0, 1.04, 0.37]}>
          <Box m={m} at={[0, 0, 0]} s={[1.12, 0.31, 0.04]} c={GOLD} shadow={false} />
          <LitSign m={m} text="GRAND HOTEL" w={1.04} at={[0, 0, 0.024]} bg="#6d121b" fg="#ffe6a3" />
        </group>
      )}
      {live && lvl >= 5 && <Bulbs from={[-0.6, 0.775, 0.4]} to={[0.6, 0.775, 0.4]} n={9} sag={0} />}
      </Upright>
      {/* The bell captain's stand and a loaded luggage cart. */}
      <group position={[0.92, 0.072, 0.0]} userData={PEOPLE_SIZED}>
        <Box m={m} at={[0, 0.022, 0]} s={[0.3, 0.025, 0.17]} c="#a81e2a" />
        {[-0.14, 0.14].map((x) => <Box key={x} m={m} at={[x, 0.2, 0]} s={[0.016, 0.36, 0.016]} c={BRASS} shadow={false} />)}
        <Box m={m} at={[0, 0.375, 0]} s={[0.296, 0.016, 0.016]} c={BRASS} shadow={false} />
        <Box m={m} at={[-0.05, 0.09, 0]} s={[0.15, 0.11, 0.11]} c="#8d5a3b" />
        <Box m={m} at={[0.075, 0.08, 0.01]} s={[0.09, 0.09, 0.1]} c="#2f6690" />
        <Box m={m} at={[-0.045, 0.18, 0]} s={[0.12, 0.07, 0.09]} c="#d9a441" />
      </group>
      {[-1, 1].map((sd) => <Topiary key={sd} m={m} at={[sd * 0.46, 0.072, -0.08]} />)}
      {lvl >= 2 && [-1, 1].map((sd) => <Topiary key={sd} m={m} at={[sd * 0.4, 0.07, 1.0]} />)}
      {live && <Flags at={[0, h + 0.4, -0.95]} lvl={lvl} color="#a81e2a" gap={2.7} />}
      {live && [-1, 1].map((sd) => <Lamp key={sd} m={m} bulb={bulb} at={[sd * 0.42, 0.07, 1.86]} />)}
      {live && <Pool r={0.8} z={0.35} />}
    </group>
  )
}

// ---- Aquarium ----

function Fish({ m, at, c, c2 = TRIM, s = 1, flip }: { m: Mat; at: V3; c: string; c2?: string; s?: number; flip?: boolean }) {
  return (
    <group position={at} scale={s} rotation-y={flip ? Math.PI : 0}>
      <mesh scale={[1, 0.62, 0.42]}><sphereGeometry args={[0.1, 14, 10]} />{m(c)}</mesh>
      <mesh scale={[0.32, 0.66, 0.46]} position={[0.01, 0, 0]}><sphereGeometry args={[0.1, 12, 8]} />{m(c2)}</mesh>
      <Shaped m={m} geo={slab('fishtail', [[0, 0], [-0.09, 0.07], [-0.065, 0], [-0.09, -0.07]], 0.016)} at={[-0.075, 0, -0.008]} c={c} shadow={false} />
      <Shaped m={m} geo={slab('fishfin', [[0.04, 0], [-0.05, 0], [-0.06, 0.06]], 0.014)} at={[0, 0.045, -0.007]} c={c2} shadow={false} />
      {[-1, 1].map((sd) => <mesh key={sd} position={[0.062, 0.016, sd * 0.03]}><sphereGeometry args={[0.013, 6, 5]} />{m('#16222b')}</mesh>)}
    </group>
  )
}

// A leaping dolphin, nose to +z: a smooth arched body, flukes, fins and a pale belly.
const DOLPHIN: [number, number, number, number][] = [[-0.44, -0.2, 0.006, 0.006], [-0.36, -0.1, 0.024, 0.03], [-0.22, 0.02, 0.055, 0.065], [-0.04, 0.085, 0.085, 0.095], [0.12, 0.07, 0.085, 0.09], [0.25, -0.005, 0.066, 0.066], [0.31, -0.055, 0.03, 0.03], [0.38, -0.105, 0.02, 0.018], [0.395, -0.115, 0.004, 0.004]]
function Dolphin({ m, at, ry = 0, s = 1, c = '#5f8fb0' }: { m: Mat; at: V3; ry?: number; s?: number; c?: string }) {
  return (
    <group position={at} rotation-y={ry} scale={s} userData={moves('dolphin')}>
      <Shaped m={m} geo={loft('dolphin', DOLPHIN, 14)} c={c} />
      <Shaped m={m} geo={loft('dolphinbelly', DOLPHIN.slice(2, 6).map(([z, y, a, b]) => [z, y - 0.018, a * 0.86, b * 0.86]), 14)} c="#dfeaf0" shadow={false} />
      <Shaped m={m} geo={slab('fluke', [[0, 0.03], [0.15, -0.08], [0.05, -0.05], [0, -0.03], [-0.05, -0.05], [-0.15, -0.08]], 0.016)} at={[0, -0.165, -0.42]} rot={[-0.9 - Math.PI / 2 + Math.PI, 0, 0]} c={c} />
      <Shaped m={m} geo={slab('dorsal', [[0.07, 0], [-0.07, 0], [-0.1, 0.12]], 0.016)} at={[0.008, 0.165, -0.03]} rot={[0, -Math.PI / 2, 0]} c={c} />
      {[-1, 1].map((sd) => <mesh key={sd} position={[sd * 0.1, 0.0, 0.1]} rotation={[0.5, 0, sd * 0.7]} scale={[0.09, 0.016, 0.045]}><sphereGeometry args={[1, 10, 6]} />{m(c)}</mesh>)}
      {[-1, 1].map((sd) => <mesh key={sd} position={[sd * 0.056, 0.015, 0.245]}><sphereGeometry args={[0.012, 6, 5]} />{m('#16222b')}</mesh>)}
    </group>
  )
}

// A humpback breaching, nose up: dark back, grooved pale throat, long fins and flukes.
const WHALE: [number, number, number, number][] = [[-0.9, 0.12, 0.02, 0.02], [-0.72, 0.05, 0.06, 0.07], [-0.42, 0, 0.17, 0.18], [0, 0, 0.29, 0.29], [0.35, 0.02, 0.29, 0.27], [0.62, 0.05, 0.2, 0.18], [0.78, 0.07, 0.09, 0.09], [0.83, 0.075, 0.01, 0.01]]
function Whale({ m, at, s = 1, tilt = -0.5 }: { m: Mat; at: V3; s?: number; tilt?: number }) {
  return (
    <group position={at} rotation={[0, Math.PI / 2, 0]} scale={s}>
      <group rotation-x={tilt}>
        <Shaped m={m} geo={loft('whale', WHALE, 18)} c="#2f5f86" />
        <Shaped m={m} geo={loft('whalebelly', WHALE.slice(2, 7).map(([z, y, a, b]) => [z, y - 0.05, a * 0.9, b * 0.9]), 18)} c="#e9f1f4" shadow={false} />
        <Shaped m={m} geo={slab('whalefluke', [[0, 0.08], [0.24, -0.1], [0.42, -0.2], [0.16, -0.17], [0, -0.09], [-0.16, -0.17], [-0.42, -0.2], [-0.24, -0.1]], 0.035)} at={[0, 0.13, -0.84]} rot={[Math.PI / 2 + 0.1, 0, 0]} c="#2f5f86" />
        <Shaped m={m} geo={slab('whaledorsal', [[0.1, 0], [-0.12, 0], [-0.13, 0.1]], 0.03)} at={[0.015, 0.2, -0.32]} rot={[0, -Math.PI / 2, 0]} c="#2f5f86" />
        {[-1, 1].map((sd) => <mesh key={sd} position={[sd * 0.4, -0.08, 0.22]} rotation={[0.2, sd * 0.5, sd * -0.45]} scale={[0.28, 0.025, 0.085]} castShadow><sphereGeometry args={[1, 14, 8]} />{m('#2f5f86')}</mesh>)}
        {[-1, 1].map((sd) => <mesh key={sd} position={[sd * 0.212, 0.03, 0.56]}><sphereGeometry args={[0.028, 8, 6]} />{m('#10181d')}</mesh>)}
      </group>
    </group>
  )
}

function Penguin({ m, at, ry = 0 }: { m: Mat; at: V3; ry?: number }) {
  return (
    <group position={at} rotation-y={ry} userData={{ ...PEOPLE_SIZED, ...moves('penguin') }}>
      <Shaped m={m} geo={lathe('penguin', [[0, 0], [0.05, 0.005], [0.066, 0.06], [0.058, 0.12], [0.036, 0.165], [0.04, 0.195], [0.028, 0.225], [0, 0.235]], 12)} c="#263238" />
      <mesh position={[0, 0.078, 0.021]} scale={[0.05, 0.068, 0.05]}><sphereGeometry args={[1, 10, 8]} />{m('#fafafa')}</mesh>
      <mesh position={[0, 0.195, 0.045]} rotation-x={Math.PI / 2}><coneGeometry args={[0.011, 0.035, 6]} />{m('#ffa726')}</mesh>
      {[-1, 1].map((sd) => <mesh key={sd} position={[sd * 0.066, 0.095, 0]} rotation-z={sd * 0.3} scale={[0.012, 0.048, 0.024]}><sphereGeometry args={[1, 8, 6]} />{m('#1c262b')}</mesh>)}
      {[-0.024, 0.024].map((x) => <Box key={x} m={m} at={[x, 0.006, 0.045]} s={[0.034, 0.012, 0.05]} c="#ffa726" shadow={false} />)}
    </group>
  )
}

// Coral and weed on the floor of a tank.
function Reef({ m, at, s = 1 }: { m: Mat; at: V3; s?: number }) {
  return (
    <group position={at} scale={s}>
      {[[-0.1, 0.13, '#ff7a6b', 0.02], [0, 0.2, '#ff9e80', 0.024], [0.09, 0.12, '#f06292', 0.02]].map(([x, h, c, r]) => (
        <group key={Number(x)}>
          <Cyl m={m} at={[Number(x), Number(h) / 2, 0]} r={Number(r)} r2={Number(r) * 1.3} h={Number(h)} c={String(c)} seg={7} />
          <Ball m={m} at={[Number(x), Number(h), 0]} r={Number(r) * 1.7} c={String(c)} />
        </group>
      ))}
      <Ball m={m} at={[0.2, 0.02, 0]} r={0.07} c="#ba68c8" k={[1, 0.8, 0.7]} />
      {[-0.22, -0.18].map((x, i) => <Box key={x} m={m} at={[x, 0.1 + i * 0.03, 0]} rot={[0, 0, i ? -0.12 : 0.14]} s={[0.025, 0.24 + i * 0.06, 0.014]} c="#43a047" shadow={false} />)}
    </group>
  )
}

// A breaking wave cut out as a slab: a swell running up to a curling crest at the left.
const wave = (w: number, base: number, crest: number, depth: number) => once(`wave|${w}|${base}|${crest}|${depth}`, () => {
  const s = new Shape()
  const L = -w / 2, R = w / 2
  s.moveTo(L + 0.12, 0)
  s.lineTo(R, 0)
  s.lineTo(R, base)
  s.bezierCurveTo(R - w * 0.12, base + 0.12, R - w * 0.2, base + 0.1, R - w * 0.32, base)
  s.bezierCurveTo(R - w * 0.42, base - 0.06, R - w * 0.5, base + 0.1, R - w * 0.62, base + (crest - base) * 0.62)
  s.bezierCurveTo(R - w * 0.72, crest, L + w * 0.1, crest + 0.06, L, crest - 0.3)
  s.bezierCurveTo(L + 0.02, crest - 0.12, L + 0.2, crest - 0.08, L + 0.3, crest - 0.24)
  s.bezierCurveTo(L + 0.42, crest - 0.45, L + 0.22, base * 0.5, L + 0.12, 0)
  return new ExtrudeGeometry(s, { depth, bevelEnabled: false, curveSegments: 10 })
})

// A round tank you can see into: a blue heart with fish swimming round it inside clear walls.
function TankTower({ m, at, r, h, lvl }: { m: Mat; at: V3; r: number; h: number; lvl: number }) {
  const cols = ['#ff8f3f', '#ffd54f', '#ef5350', '#ab47bc', '#ffffff', '#4dd0e1']
  const n = Math.max(6, Math.round(h * 5))
  return (
    <group position={at}>
      <Upright>
        <Cyl m={m} at={[0, 0.11, 0]} r={r + 0.07} h={0.22} c="#eceff1" seg={28} />
        <Cyl m={m} at={[0, 0.225, 0]} r={r + 0.02} h={0.03} c="#1f8fb5" seg={28} />
        <Cyl m={m} at={[0, 0.22 + h / 2, 0]} r={r - 0.11} h={h} c="#1d86bd" seg={24} />
        {Array.from({ length: n }, (_, i) => {
          const a = i * 2.4
          return (
            <group key={i} userData={moves(`${i % 4 === 1 ? 'fishback' : 'fish'}${i}`)}>
              <group position={[Math.sin(a) * (r - 0.1), 0.42 + ((h - 0.35) * i) / n, Math.cos(a) * (r - 0.1)]} rotation-y={a}>
                <Fish m={m} at={[0, 0, 0]} c={cols[i % 6]} c2={i % 2 ? TRIM : '#263238'} s={0.85 + (i % 3) * 0.2} flip={i % 4 === 1} />
              </group>
            </group>
          )
        })}
        {[0.4, 2.2, 4.1, 5.4].map((a) => <group key={a} position={[Math.sin(a) * (r - 0.09), 0.235, Math.cos(a) * (r - 0.09)]} rotation-y={a}><Reef m={m} at={[0, 0, 0]} s={0.7} /></group>)}
        <mesh position={[0, 0.22 + h / 2, 0]}><cylinderGeometry args={[r, r, h, 28, 1, true]} /><Glassy c="#a5e3ff" o={0.28} /></mesh>
        {Array.from({ length: 6 }, (_, i) => <Box key={i} m={m} at={[Math.sin((i * Math.PI) / 3 + 0.5) * r, 0.22 + h / 2, Math.cos((i * Math.PI) / 3 + 0.5) * r]} rot={[0, (i * Math.PI) / 3 + 0.5, 0]} s={[0.03, h, 0.03]} c="#eceff1" shadow={false} />)}
        <Cyl m={m} at={[0, h + 0.27, 0]} r={r + 0.09} h={0.1} c="#eceff1" seg={28} />
        {lvl >= 9 && <Cyl m={m} at={[0, h + 0.27, 0]} r={r + 0.105} h={0.035} c={GOLD} seg={28} />}
        <mesh position={[0, h + 0.31, 0]} scale={[1, 0.42, 1]} castShadow><sphereGeometry args={[r + 0.02, 24, 10, 0, Math.PI * 2, 0, Math.PI / 2]} />{m('#26a6c9')}</mesh>
      </Upright>
    </group>
  )
}

function Aquarium({ m, win, bulb, ghost, lvl }: { m: Mat; win: ReactNode; bulb: ReactNode; ghost?: boolean; lvl: number }) {
  const st = growthStage(lvl)
  const lift = levelLift(lvl)
  const h = 1.3 + lift * 0.55
  const live = !ghost
  const x0 = -0.72, z0 = -0.95, w = 4.1, d = 1.75
  const zf = z0 + d / 2
  const rows: number[] = []
  for (let y = 1.52; y + 0.2 <= h; y += 0.42) rows.push(y)
  return (
    <group>
      <Box m={m} at={[0, 0.03, 0]} s={[5.9, 0.06, 3.9]} c="#ffffff" t={paverTex(9, 6)} shadow={false} />
      {/* Ripples of blue paving run out from the doors. */}
      <group position={[0.35, 0, 0.05]}>
      <Upright>
        {[['#4fb7dc', 1.3], ['#e8f6fb', 1.12], ['#7fd0ea', 0.94], ['#e8f6fb', 0.76]].map(([c, r], i) => (
          <mesh key={String(r)} position={[0, 0.034 + i * 0.004, 0]}><cylinderGeometry args={[Number(r), Number(r), 0.06, 32, 1, false, -Math.PI / 2, Math.PI]} />{m(String(c))}</mesh>
        ))}
      </Upright>
      </group>
      {/* The hall. */}
      <Box m={m} at={[x0, h / 2, z0]} s={[w, h, d]} c="#f2f7f9" />
      <Box m={m} at={[x0, 0.14, z0]} s={[w + 0.05, 0.28, d + 0.03]} c="#1c6e93" />
      {[-1, 1].map((sd) => <Glass key={sd} m={m} ghost={ghost} at={[x0 + sd * (w / 2 + 0.006), h * 0.55, z0]} w={d - 0.4} h={h * 0.5} ry={(sd * Math.PI) / 2} tint="#7fd0ea" />)}
      <Facade at={[x0, 0, z0 - d / 2]} ry={Math.PI} len={w}>
        {(L) => Array.from({ length: Math.round(L / 0.7) }, (_, i) => (
          <mesh key={i} position={[((i + 0.5) / Math.round(L / 0.7) - 0.5) * (L - 0.2), 0.75, 0.006]}><planeGeometry args={[0.36, 0.5]} />{win}</mesh>
        ))}
      </Facade>
      <Box m={m} at={[x0, h + 0.03, z0]} s={[w + 0.08, 0.08, d + 0.08]} c="#d5e4ea" />
      {lvl >= 9 && <Box m={m} at={[x0, h + 0.03, z0]} s={[w + 0.11, 0.035, d + 0.11]} c={GOLD} shadow={false} />}
      {/* Three waves break along the roof, the near one lowest, each with its foam. */}
      {([[-0.62, 1.0, 0.2, '#15618a'], [-0.28, 0.78, 0.16, '#1f8fb5'], [0.06, 0.56, 0.12, '#58c4de']] as const).map(([z, crest, base, c], i) => (
        <group key={c} position={[x0 + i * 0.1, h + 0.06, z0 + z]}>
          <Shaped m={m} geo={wave(w - 0.3 - i * 0.24, base, crest, 0.24)} c={c} />
          <Shaped m={m} geo={wave(w - 0.3 - i * 0.24, base, crest, 0.24)} at={[0, 0.028, 0.03]} k={[0.985, 1, 0.75]} c="#f4fbfd" shadow={false} />
        </group>
      ))}
      {/* A great window into the main tank: fish, coral and light behind thick glass. */}
      <group position={[-1.62, 0.76, zf]}>
        <Box m={m} at={[0, 0, 0.03]} s={[1.9, 0.94, 0.1]} c="#1c6e93" />
        <Box m={m} at={[0, 0, 0.05]} s={[1.8, 0.84, 0.08]} c="#2aa3d8" />
        <Box m={m} at={[0, -0.36, 0.08]} s={[1.8, 0.12, 0.07]} c="#e6cf9a" shadow={false} />
        <Fish m={m} at={[-0.55, 0.16, 0.1]} c="#ff8f3f" s={1.5} />
        <Fish m={m} at={[0.1, 0.26, 0.1]} c="#ffd54f" c2="#263238" s={1.2} flip />
        <Fish m={m} at={[0.52, 0.02, 0.1]} c="#ab47bc" s={1.6} flip />
        <Fish m={m} at={[-0.15, -0.05, 0.1]} c="#ef5350" s={1.25} />
        <Fish m={m} at={[-0.7, -0.14, 0.1]} c="#4dd0e1" c2="#1a237e" s={1.05} />
        <Fish m={m} at={[0.72, 0.3, 0.1]} c="#66bb6a" s={0.95} />
        {[-0.62, 0.0, 0.62].map((x, i) => <Reef key={x} m={m} at={[x, -0.31, 0.1]} s={i === 1 ? 1.25 : 1} />)}
        <mesh position={[0, 0, 0.17]}><planeGeometry args={[1.8, 0.84]} /><Glassy c="#a5e3ff" o={0.22} /></mesh>
        {[[-0.93, 0, 0.06, 0.96], [0.93, 0, 0.06, 0.96]].map(([x, y, a, b]) => <Box key={x} m={m} at={[x, y, 0.1]} s={[a, b, 0.18]} c="#eceff1" />)}
        {[0.45, -0.45].map((y) => <Box key={y} m={m} at={[0, y, 0.1]} s={[1.8, 0.06, 0.18]} c="#eceff1" />)}
      </group>
      {rows.map((y) => <Glass key={`b${y}`} m={m} ghost={ghost} at={[x0, y, z0 - d / 2 - 0.006]} w={w - 0.3} h={0.26} ry={Math.PI} tint="#7fd0ea" />)}
      {rows.map((y) => <Glass key={y} m={m} ghost={ghost} at={[x0, y, zf + 0.006]} w={w - 0.3} h={0.26} tint="#7fd0ea" />)}
      {/* The way in, under a shell-white porch with the name over it. */}
      <group position={[0.35, 0, zf]}>
        <Glass m={m} ghost={ghost} at={[0, 0.62, 0.012]} w={1.5} h={0.98} tint="#7fd0ea" />
        <Doors m={m} at={[0, 0.06, 0.012]} frame="#eceff1" />
        <Box m={m} at={[0, 1.0, 0.24]} s={[1.7, 0.08, 0.5]} c="#eceff1" />
        {[-0.78, 0.78].map((x) => <Cyl key={x} m={m} at={[x, 0.51, 0.42]} r={0.03} h={0.92} c="#1f8fb5" seg={10} />)}
        {live && lvl >= 5 && <Bulbs from={[-0.8, 0.94, 0.48]} to={[0.8, 0.94, 0.48]} n={9} sag={0} />}
        {live && (
          <group position={[0, 1.24, 0.3]}>
            <Box m={m} at={[0, 0, -0.025]} s={[1.5, 0.41, 0.05]} c="#1c6e93" />
            <LitSign m={m} text="AQUARIUM" w={1.4} at={[0, 0, 0.006]} bg="#0f4a66" fg="#aef0ff" />
          </group>
        )}
      </group>
      {/* The tank tower, a second one once it's an ocean park, and a whale breaching off the roof at its grandest. */}
      <TankTower m={m} at={[2.1, 0.04, -1.05]} r={0.62} h={1.35 + lift * 0.75} lvl={lvl} />
      {st >= 2 && <TankTower m={m} at={[2.4, 0.04, 0.02]} r={0.38} h={0.85 + lift * 0.45} lvl={lvl} />}
      {st === 3 && (
        <group position={[0.62, h, -1.05]}>
          <Upright>
            <Cyl m={m} at={[0, 0.3, 0]} r={0.06} r2={0.12} h={0.6} c="#eceff1" seg={12} />
            <Whale m={m} at={[0, 0.72, 0]} s={0.95} />
          </Upright>
        </group>
      )}
      {/* Dolphins leaping over their fountain. */}
      <group position={[-1.75, 0, 1.12]}>
      <Upright>
        <Basin m={m} at={[0, 0.06, 0]} r={0.62} h={0.14} />
        <group userData={moves('stand')}><Shaped m={m} geo={lathe('spout', [[0.12, 0], [0.09, 0.05], [0.05, 0.12], [0.035, 0.3], [0.05, 0.36], [0, 0.37]], 12)} at={[0, 0.18, 0]} c="#8fd8f0" /></group>
        <Dolphin m={m} at={[0, 0.5, 0]} ry={Math.PI / 2} s={1.15} />
        {lvl >= 2 && <Dolphin m={m} at={[-0.06, 0.36, 0.17]} ry={Math.PI / 2 + 0.5} s={0.8} c="#7aa7c4" />}
        {lvl >= 2 && <group userData={moves('stand')}><Cyl m={m} at={[-0.06, 0.28, 0.17]} r={0.02} r2={0.035} h={0.24} c="#8fd8f0" seg={8} /></group>}
      </Upright>
      </group>
      {/* The penguins' cove: a cold pool, ice shelves and a colony that grows. */}
      <group position={[1.75, 0.06, 1.12]}>
        <Upright>
          <Shaped m={m} geo={ring(0.69, 0.77, 0.15)} at={[0, 0.075, 0]} c="#cfd8dc" />
          <Cyl m={m} at={[0, 0.045, 0]} r={0.71} h={0.09} c="#63c6ec" seg={28} />
          {([[-0.3, -0.3, 0.32, 0.32], [0.08, -0.42, 0.24, 0.5], [0.36, -0.28, 0.24, 0.26], [-0.46, 0.06, 0.19, 0.18]] as const).map(([x, z, r, ih], i) => (
            <mesh key={i} position={[x, 0.06 + ih / 2, z]} rotation-y={i} castShadow><cylinderGeometry args={[r * 0.72, r, ih, 7]} />{m(i % 2 ? '#e3f4fb' : '#f7fcfe')}</mesh>
          ))}
          {([[-0.3, 0.38, -0.24, 0.3], [0.08, 0.56, -0.4, 0], [0.36, 0.32, -0.24, -0.4], [-0.46, 0.24, 0.08, 0.6], [-0.2, 0.38, -0.36, -0.2], [0.29, 0.32, -0.34, 0.5]] as const).slice(0, 3 + Math.floor(lvl / 3)).map(([x, y, z, r], i) => <Penguin key={i} m={m} at={[x, y, z]} ry={r} />)}
          {/* Low glass rail round the front. */}
          <mesh position={[0, 0.22, 0]}><cylinderGeometry args={[0.735, 0.735, 0.16, 28, 1, true, -Math.PI / 2, Math.PI]} /><Glassy c="#c9f1ff" o={0.35} /></mesh>
        </Upright>
      </group>
      {/* Tickets, banners, lamps and seats. */}
      <group position={[-0.62, 0.06, 0.95]} userData={PEOPLE_SIZED}>
        <Box m={m} at={[0, 0.2, 0]} s={[0.36, 0.4, 0.3]} c="#1f8fb5" />
        <mesh position={[0, 0.28, 0.153]}><planeGeometry args={[0.26, 0.17]} />{win}</mesh>
        <Box m={m} at={[0, 0.18, 0.17]} s={[0.32, 0.02, 0.07]} c={TRIM} shadow={false} />
        <Shaped m={m} geo={mansard(0.46, 0.4, 0.12, 0.14)} at={[0, 0.4, 0]} c={snowy('#ff8f3f')} />
        {live && <Sign text="TICKETS" w={0.3} at={[0, 0.115, 0.153]} bg="#ffffff" fg="#1c6e93" />}
      </group>
      {live && [-0.95, 0.75].map((x, i) => (
        <group key={x} position={[x, 0.06, 1.72]}>
          <Cyl m={m} at={[0, 0.5, 0]} r={0.02} r2={0.028} h={1} c="#37474f" seg={8} />
          <Box m={m} at={[0.13, 0.76, 0]} s={[0.24, 0.38, 0.014]} c={i ? '#ff8f3f' : '#1f8fb5'} shadow={false} />
          <Fish m={m} at={[0.13, 0.77, 0.008]} c={i ? '#ffffff' : '#ffd54f'} c2={i ? '#1c6e93' : '#ffffff'} s={0.85} />
        </group>
      ))}
      {live && [-2.7, 2.72].map((x) => <Lamp key={x} m={m} bulb={bulb} at={[x, 0.06, 1.75]} />)}
      {live && <Bench m={m} at={[0.0, 0.06, 1.6]} ry={Math.PI} />}
      {live && <Tree m={m} at={[-2.62, 0.06, 0.32]} s={0.62} />}
      {live && lvl >= 3 && [-0.62, 1.28].map((x) => <Planter key={x} m={m} at={[x, 0.06, 0.3]} />)}
      {live && <Flags at={[x0, h + 0.06, z0 + 0.72]} lvl={lvl} color="#1f8fb5" gap={3.8} />}
      {live && <Pool r={0.9} x={0.35} z={0.45} />}
    </group>
  )
}

// ---- Planetarium ----

const PLANETS: [number, number, string, number][] = [[0.24, 0.045, '#c58b5a', 0.6], [0.36, 0.06, '#4fa3e0', 2.6], [0.49, 0.052, '#e0633a', 4.4], [0.63, 0.085, '#e6c088', 5.6]]

// The gold ring round the planet dome: a flat annulus with a thin lip, tilted.
const ring = (r1: number, r2: number, t: number) => once(`ring|${r1}|${r2}|${t}`, () => {
  const s = new Shape()
  s.absarc(0, 0, r2, 0, Math.PI * 2, false)
  const hole = new Path()
  hole.absarc(0, 0, r1, 0, Math.PI * 2, true)
  s.holes.push(hole)
  const g = new ExtrudeGeometry(s, { depth: t, bevelEnabled: false, curveSegments: 40 })
  g.rotateX(-Math.PI / 2)
  g.translate(0, -t / 2, 0)
  return g
})

function Planetarium({ m, win, bulb, ghost, lvl }: { m: Mat; win: ReactNode; bulb: ReactNode; ghost?: boolean; lvl: number }) {
  const st = growthStage(lvl)
  const lift = levelLift(lvl)
  const live = !ghost
  const h = 0.95 + lift * 0.42
  const R = 1.08, cy = h + 0.62, zc = -0.5
  const stars = Array.from({ length: 34 }, (_, i): [number, number, number] => {
    const y = 0.93 - (i / 34) * 1.25, a = i * 2.39996
    return [Math.sqrt(1 - y * y) * Math.sin(a), y, Math.sqrt(1 - y * y) * Math.cos(a)]
  })
  const NAVY = '#27307a'
  return (
    <group>
      <Box m={m} at={[0, 0.03, 0]} s={[3.9, 0.06, 3.9]} c="#ffffff" t={grassTex(2, 2)} shadow={false} />
      <Box m={m} at={[0, 0.036, 1.3]} s={[3.5, 0.072, 1.2]} c="#ffffff" t={paverTex(5, 2)} shadow={false} />
      {/* A night-blue compass star set in the paving. */}
      <group position={[0, 0, 1.42]}>
      <Upright>
        <Cyl m={m} at={[0, 0.04, 0]} r={0.46} h={0.08} c={NAVY} seg={32} />
        <Shaped m={m} geo={star(0.36, 0.008)} at={[0, 0.079, 0]} rot={[-Math.PI / 2, 0, 0]} c={GOLD} shadow={false} />
      </Upright>
      </group>
      {/* The drum: a stone ring of columns, tall windows between them. */}
      <group position={[0, 0, zc]}>
        <Upright>
          <Cyl m={m} at={[0, 0.06, 0]} r={1.4} h={0.12} c="#d9d2c4" seg={36} />
          <Cyl m={m} at={[0, 0.1, 0]} r={1.33} h={0.12} c="#e8e2d5" seg={36} />
          <Cyl m={m} at={[0, h / 2, 0]} r={1.12} h={h} c={STONE} seg={36} />
          {Array.from({ length: 16 }, (_, i) => {
            const a = ((i + 0.5) / 16) * Math.PI * 2
            const front = Math.cos(a) > 0.9
            return (
              <group key={i}>
                {!front && <Cyl m={m} at={[Math.sin(a) * 1.23, 0.15 + (h - 0.2) / 2, Math.cos(a) * 1.23]} r={0.052} r2={0.062} h={h - 0.2} c={TRIM} seg={10} />}
                {!front && <Box m={m} at={[Math.sin(a) * 1.23, 0.175, Math.cos(a) * 1.23]} rot={[0, a, 0]} s={[0.15, 0.05, 0.15]} c={TRIM} shadow={false} />}
                {!front && <Box m={m} at={[Math.sin(a) * 1.23, h - 0.07, Math.cos(a) * 1.23]} rot={[0, a, 0]} s={[0.15, 0.05, 0.15]} c={TRIM} shadow={false} />}
                <mesh position={[Math.sin((i / 16) * Math.PI * 2) * 1.122, 0.2 + (h - 0.35) / 2, Math.cos((i / 16) * Math.PI * 2) * 1.122]} rotation-y={(i / 16) * Math.PI * 2}>
                  <planeGeometry args={[0.2, Math.min(h - 0.4, 0.95)]} />
                  {win}
                </mesh>
              </group>
            )
          })}
          <Cyl m={m} at={[0, h, 0]} r={1.33} h={0.12} c={TRIM} seg={36} />
          <Cyl m={m} at={[0, h + 0.09, 0]} r={1.24} h={0.08} c="#d9d2c4" seg={36} />
          {lvl >= 9 && <Cyl m={m} at={[0, h + 0.02, 0]} r={1.345} h={0.04} c={GOLD} seg={36} />}
          {/* The dome is a planet: night blue, sown with stars, ringed in gold. */}
          <mesh position={[0, cy, 0]} castShadow><sphereGeometry args={[R, 40, 24]} />{m(NAVY)}</mesh>
          {Array.from({ length: 6 }, (_, i) => <mesh key={i} position={[0, cy, 0]} rotation={[0, (i * Math.PI) / 6, 0]}><torusGeometry args={[R + 0.002, 0.016, 6, 48]} />{m('#5561c4')}</mesh>)}
          {live && stars.map(([x, y, z], i) => <mesh key={i} position={[x * (R + 0.004), cy + y * (R + 0.004), z * (R + 0.004)]}><octahedronGeometry args={[i % 5 ? 0.024 : 0.042, 0]} />{bulb}</mesh>)}
          <group position={[0, cy, 0]} rotation={[0.24, 0, 0.2]}>
            <Shaped m={m} geo={ring(R - 0.06, 1.38, 0.045)} c={BRASS} />
            {st >= 2 && <Shaped m={m} geo={ring(1.36, 1.41, 0.07)} c={GOLD} />}
            {st === 3 && <group userData={moves('moons')}>{([[0.8, 0.13, '#e0633a'], [2.9, 0.1, '#4fa3e0'], [4.7, 0.15, '#e6c088']] as const).map(([a, r, c]) => <Ball key={c} m={m} at={[Math.sin(a) * 1.3, 0.04, Math.cos(a) * 1.3]} r={r} c={c} />)}</group>}
          </group>
          {/* A crescent moon on the crown. */}
          <Cyl m={m} at={[0, cy + R + 0.06, 0]} r={0.02} r2={0.05} h={0.2} c={BRASS} seg={8} />
          <Shaped m={m} geo={once('moon', () => {
            const s = new Shape()
            s.absarc(0, 0, 0.17, 0.7, Math.PI * 2 - 0.7, false)
            s.absarc(0.085, 0, 0.12, Math.PI * 2 - 1.15, 1.15, true)
            const g = new ExtrudeGeometry(s, { depth: 0.045, bevelEnabled: false, curveSegments: 18 })
            g.translate(0, 0, -0.0225)
            return g
          })} at={[0, cy + R + 0.29, 0]} c={GOLD} />
        </Upright>
      </group>
      {/* The porch: columns, a starry pediment board and brass doors. */}
      <group position={[0, 0, 0.74]}>
        <Box m={m} at={[0, 0.06, 0.1]} s={[1.25, 0.12, 0.5]} c="#d9d2c4" />
        <Box m={m} at={[0, 0.03, 0.42]} s={[0.9, 0.09, 0.2]} c="#e8e2d5" shadow={false} />
        <Box m={m} at={[0, 0.5, -0.09]} s={[1.1, 0.8, 0.3]} c={STONE} />
        <Doors m={m} at={[0, 0.12, 0.06]} h={0.56} />
        {[-0.5, 0.5].map((x) => <Cyl key={x} m={m} at={[x, 0.5, 0.24]} r={0.05} r2={0.06} h={0.78} c={TRIM} seg={12} />)}
        <Box m={m} at={[0, 0.93, 0.08]} s={[1.24, 0.1, 0.52]} c={TRIM} />
        {live && (
          <group position={[0, 1.13, 0.26]}>
            <Box m={m} at={[0, 0, -0.03]} s={[1.27, 0.34, 0.06]} c={BRASS} />
            <LitSign m={m} text="PLANETARIUM" w={1.14} at={[0, 0, 0.006]} bg="#161c4d" fg="#ffe082" />
          </group>
        )}
        {live && lvl >= 10 && <Shaped m={m} geo={star(0.16, 0.05)} at={[0, 1.42, 0.212]} c={GOLD} />}
        {live && lvl >= 5 && <Bulbs from={[-0.55, 0.86, 0.33]} to={[0.55, 0.86, 0.33]} n={7} sag={0} />}
      </group>
      {/* The observatory: a tower with a split dome and its telescope looking out. */}
      <group position={[1.52, 0.06, -1.48]}>
        <Upright>
          <Cyl m={m} at={[0, (1.25 + lift) / 2, 0]} r={0.3} r2={0.34} h={1.25 + lift} c={STONE} seg={20} />
          {[0.5, 1.1, 1.7, 2.3, 2.9].filter((y) => y < 1.1 + lift).map((y) => <Cyl key={y} m={m} at={[0, y, 0]} r={0.345} h={0.04} c={TRIM} seg={20} />)}
          {[0.8, 1.4, 2.0, 2.6, 3.2].filter((y) => y < 1.1 + lift).map((y) => <mesh key={y} position={[0, y, 0.325]}><planeGeometry args={[0.13, 0.26]} />{win}</mesh>)}
          <Cyl m={m} at={[0, 1.27 + lift, 0]} r={0.4} h={0.08} c={BRASS} seg={22} />
          <mesh position={[0, 1.3 + lift, 0]} castShadow><sphereGeometry args={[0.35, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2]} />{m(snowy('#dfe5ea'))}</mesh>
          <group userData={moves('scope')}>
            <Box m={m} at={[0, 1.52 + lift, 0.17]} rot={[-0.72, 0, 0]} s={[0.17, 0.36, 0.1]} c="#1b2140" shadow={false} />
            <group position={[0, 1.52 + lift, 0.18]} rotation-x={0.85}>
              <Cyl m={m} at={[0, 0.12, 0]} r={0.06} r2={0.05} h={0.36} c={TRIM} seg={14} />
              <Cyl m={m} at={[0, 0.31, 0]} r={0.075} h={0.05} c={BRASS} seg={14} />
            </group>
          </group>
        </Upright>
      </group>
      {/* An orrery out front: a sun and its planets on brass rings. (They go round: nothing else may stand within 0.65 of its middle.) */}
      <group position={[-1.2, 0.07, 1.24]} scale={0.88}>
        <Upright>
          <Cyl m={m} at={[0, 0.06, 0]} r={0.26} r2={0.3} h={0.12} c="#d9d2c4" seg={20} />
          <Cyl m={m} at={[0, 0.32, 0]} r={0.03} r2={0.06} h={0.42} c={BRASS} seg={10} />
          <mesh position={[0, 0.62, 0]}><sphereGeometry args={[0.13, 18, 12]} />{bulb}</mesh>
          {PLANETS.slice(0, st + 1).map(([d, r, c, a], i) => (
            <group key={c} position={[0, 0.5 + i * 0.012, 0]} userData={moves(`orbit${i + 1}`)}>
              <Shaped m={m} geo={ring(d - 0.012, d + 0.012, 0.018)} c={BRASS} />
              <Box m={m} at={[Math.sin(a) * d / 2, 0, Math.cos(a) * d / 2]} rot={[0, a, 0]} s={[0.016, 0.014, d]} c={BRASS} shadow={false} />
              <Ball m={m} at={[Math.sin(a) * d, r * 0.8, Math.cos(a) * d]} r={r} c={c} />
            </group>
          ))}
        </Upright>
      </group>
      {/* A brass telescope on its tripod for anyone passing. */}
      <group position={[1.15, 0.07, 1.25]} userData={PEOPLE_SIZED}>
        <Shaped m={m} geo={rods('tripod', () => [[[0, 0.34, 0], [0.14, 0, 0.08], 0.018], [[0, 0.34, 0], [-0.14, 0, 0.08], 0.018], [[0, 0.34, 0], [0, 0, -0.16], 0.018]])} c="#6d4c41" />
        <group position={[0, 0.36, 0]} rotation={[0.9, 0.5, 0]}>
          <Cyl m={m} at={[0, 0.06, 0]} r={0.035} h={0.4} c={BRASS} seg={14} />
          <Cyl m={m} at={[0, 0.27, 0]} r={0.048} h={0.06} c="#27307a" seg={14} />
          <Cyl m={m} at={[0, -0.16, 0]} r={0.022} h={0.07} c="#263238" seg={10} />
        </group>
      </group>
      {live && [[-1.65, 0.2, 0.62], [1.6, 0.15, 0.68], [-1.62, -1.6, 0.7]].map(([x, z, s]) => <Tree key={`${x}${z}`} m={m} at={[x, 0.06, z]} s={s} />)}
      {live && [-1, 1].map((sd) => <Lamp key={sd} m={m} bulb={bulb} at={[sd * 0.72, 0.07, 1.8]} />)}
      {live && lvl >= 2 && <Bench m={m} at={[1.45, 0.07, 1.68]} ry={Math.PI} />}
      {live && lvl >= 3 && [-0.82, 0.82].map((x) => <Planter key={x} m={m} at={[x, 0.07, 0.62]} />)}
      {live && lvl >= 8 && [-1, 1].map((sd) => <Flag key={sd} at={[sd * 1.72, 0.07, 0.62]} color={NAVY} tall={1.3} star={lvl >= 10} />)}
      {live && <Pool r={0.8} z={1.3} />}
    </group>
  )
}

// ---- Symphony Hall ----

// Half an ellipse, w wide and h tall, as points from right to left.
const arc = (w: number, h: number, n = 26): [number, number][] => Array.from({ length: n + 1 }, (_, i) => [(Math.cos((i / n) * Math.PI) * w) / 2, Math.sin((i / n) * Math.PI) * h])
// A concert shell: an arch t thick running `d` deep.
const shell = (w: number, h: number, d: number, t: number) => slab(`shell|${w}|${h}|${d}|${t}`, [...arc(w, h), ...arc(w - t * 2, h - t).reverse()], d)
const lunette = (w: number, h: number) => once(`lun|${w}|${h}`, () => {
  const g = new ShapeGeometry(new Shape(arc(w, h).map(([x, y]) => new Vector2(x, y))))
  const uv = g.getAttribute('uv')
  for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) / 0.72, uv.getY(i) / 1.2)
  return g
})
const CLEF: [number, number][] = [[0.02, 0.34], [-0.08, 0.38], [-0.08, 0.49], [0.04, 0.53], [0.16, 0.44], [0.14, 0.28], [-0.02, 0.21], [-0.19, 0.3], [-0.22, 0.5], [-0.07, 0.7], [0.08, 0.86], [0.11, 1.02], [0.04, 1.1], [-0.04, 0.99], [-0.02, 0.76], [0.03, 0.4], [0.07, 0.1], [0.02, -0.02], [-0.08, 0], [-0.07, 0.08]]

function SymphonyHall({ m, win, bulb, ghost, lvl }: { m: Mat; win: ReactNode; bulb: ReactNode; ghost?: boolean; lvl: number }) {
  const st = growthStage(lvl)
  const lift = levelLift(lvl)
  const live = !ghost
  const h = 0.98 + lift * 0.4
  const w = 5.0, d = 2.2, z0 = -0.72
  const zf = z0 + d / 2
  const tall = 0.85 + lift * 0.42
  // Shells from the front one back, each wider and taller: a crescendo.
  const shells = Array.from({ length: st + 2 }, (_, i, n = st + 2) => {
    const k = 0.52 + (0.48 * i) / (n - 1)
    const deep = (d - 0.14) / n
    return { w: 4.7 * k, h: tall * (0.6 + (0.75 * i) / (n - 1)), z: zf - 0.07 - deep * (i + 1), deep }
  })
  const RED = '#8e1b2d'
  const keys = (L: number) => {
    const n = Math.round(L / 0.16)
    const k = L / n
    return (
      <group>
        <Box m={m} at={[0, 0, 0.01]} s={[L, 0.18, 0.06]} c="#fdfbf4" shadow={false} />
        {Array.from({ length: n - 1 }, (_, i) => {
          const x = -L / 2 + k * (i + 1)
          return i % 7 === 2 || i % 7 === 6
            ? <Box key={i} m={m} at={[x, 0, 0.043]} s={[0.01, 0.18, 0.006]} c="#8a8578" shadow={false} />
            : <Box key={i} m={m} at={[x, 0.032, 0.05]} s={[0.08, 0.11, 0.035]} c="#1b1b1f" shadow={false} />
        })}
      </group>
    )
  }
  return (
    <group>
      <Box m={m} at={[0, 0.03, 0]} s={[5.9, 0.06, 3.9]} c="#ffffff" t={paverTex(9, 6)} shadow={false} />
      {/* Broad steps up to the terrace the hall stands on. */}
      {[0, 1, 2].map((i) => <Box key={i} m={m} at={[0, 0.0425 + i * 0.0075, -0.36 - i * 0.045]} s={[5.6 - i * 0.12, 0.085 + i * 0.015, 3.02 - i * 0.1]} c={i % 2 ? '#d9d0be' : '#e6decd'} shadow={false} />)}
      <Box m={m} at={[0, 0.0595, 1.14]} s={[0.7, 0.119, 1.52]} c={RED} shadow={false} />
      {/* The body: warm stone, with slim piers and tall windows down the sides and back. */}
      <Box m={m} at={[0, h / 2, z0]} s={[w, h, d]} c={STONE} />
      <Box m={m} at={[0, 0.27, z0]} s={[w + 0.04, 0.24, d + 0.03]} c="#b99b6b" />
      {[-1, 1].map((sd) => (
        <Facade key={sd} at={[(sd * w) / 2, 0, z0]} ry={(sd * Math.PI) / 2} len={d}>
          {(L) => Array.from({ length: Math.round(L / 0.44) }, (_, i, n = Math.round(L / 0.44)) => (
            <group key={i} position={[((i + 0.5) / n - 0.5) * L, 0, 0]}>
              <mesh position={[0, 0.35 + (h - 0.5) / 2, 0.006]}><planeGeometry args={[0.2, Math.max(0.4, h - 0.6)]} />{win}</mesh>
              <Box m={m} at={[0.21, h / 2, 0.025]} s={[0.06, h, 0.05]} c={TRIM} shadow={false} />
            </group>
          ))}
        </Facade>
      ))}
      <Facade at={[0, 0, z0 - d / 2]} ry={Math.PI} len={w}>
        {(L) => Array.from({ length: Math.round(L / 0.62) }, (_, i, n = Math.round(L / 0.62)) => (
          <mesh key={i} position={[((i + 0.5) / n - 0.5) * L, 0.35 + (h - 0.5) / 2, 0.006]}><planeGeometry args={[0.26, Math.max(0.4, h - 0.6)]} />{win}</mesh>
        ))}
      </Facade>
      {/* A keyboard runs right along the front, under the cornice. */}
      <Facade at={[0, h - 0.13, zf]} len={w - 0.1}>{(L) => keys(L)}</Facade>
      <Box m={m} at={[0, h + 0.03, z0]} s={[w + 0.12, 0.08, d + 0.12]} c={TRIM} />
      {lvl >= 9 && <Box m={m} at={[0, h + 0.03, z0]} s={[w + 0.15, 0.035, d + 0.15]} c={GOLD} shadow={false} />}
      {/* The shells, gold-lipped, glass set back in each mouth. */}
      {shells.map((s, i) => (
        <group key={i} position={[0, h + 0.06, s.z]}>
          <Shaped m={m} geo={shell(s.w, s.h, s.deep + 0.12, 0.07)} c={snowy(i % 2 ? '#fdfaf2' : '#f5efe1')} />
          <Shaped m={m} geo={shell(s.w + 0.05, s.h + 0.025, 0.05, 0.1)} at={[0, 0, s.deep + 0.1]} c={BRASS} />
          <mesh position={[0, 0, s.deep + 0.02]} geometry={lunette(s.w - 0.12, s.h - 0.06)}>{ghost ? m('#8ecbe6') : <primitive object={glassMat('#8ecbe6')} attach="material" dispose={null} />}</mesh>
          {i === shells.length - 1 && <Shaped m={m} geo={slab(`back|${s.w}|${s.h}`, arc(s.w - 0.1, s.h - 0.05), 0.05)} at={[0, 0, 0.005]} c={STONE} />}
          {i === shells.length - 1 && (
            <group rotation-y={Math.PI}>
              <mesh position={[0, 0.04, 0.012]} geometry={lunette(s.w * 0.62, s.h * 0.66)}>{ghost ? m('#8ecbe6') : <primitive object={glassMat('#8ecbe6')} attach="material" dispose={null} />}</mesh>
              <Shaped m={m} geo={shell(s.w * 0.66, s.h * 0.69, 0.05, 0.07)} at={[0, 0.04, -0.01]} c={BRASS} />
              {[-0.6, 0, 0.6].map((a) => <Box key={a} m={m} at={[Math.sin(a) * s.w * 0.15, 0.04 + Math.cos(a) * s.h * 0.32, 0.018]} rot={[0, 0, -Math.atan2(Math.sin(a) * s.w * 0.3, Math.cos(a) * s.h * 0.64)]} s={[0.04, Math.hypot(Math.sin(a) * s.w * 0.3, Math.cos(a) * s.h * 0.64), 0.03]} c={BRASS} shadow={false} />)}
            </group>
          )}
        </group>
      ))}
      {/* Organ pipes rank up the front either side of the doors. */}
      <Facade at={[0, 0, zf]} len={w}>
        {(L) => [-1, 1].flatMap((sd) => Array.from({ length: Math.round((L / 2 - 1.0) / 0.13) }, (_, i, n = Math.round((L / 2 - 1.0) / 0.13)) => {
          const top = (h - 0.41) * (0.62 + 0.36 * Math.abs(Math.sin((i / Math.max(1, n - 1)) * Math.PI)))
          const x = sd * (1.0 + i * 0.13)
          return (
            <group key={`${sd}${i}`} position={[x, 0.113, 0.07]}>
              <Cyl m={m} at={[0, top / 2 + 0.06, 0]} r={0.05} h={top - 0.12} c={i % 2 ? '#d9a63c' : '#efc866'} seg={12} />
              <Cyl m={m} at={[0, 0.06, 0]} r={0.05} r2={0.018} h={0.12} c="#b8892c" seg={12} />
              <Box m={m} at={[0, 0.2, 0.046]} s={[0.045, 0.035, 0.012]} c="#4a3512" shadow={false} />
            </group>
          )
        }))}
      </Facade>
      {/* The foyer: a glass front between marble columns, brass doors, a red canopy. */}
      <group position={[0, 0, zf]}>
        <Glass m={m} ghost={ghost} at={[0, 0.14 + (h - 0.4) / 2, 0.012]} w={1.6} h={h - 0.4} tint="#8ecbe6" />
        <Doors m={m} at={[0, 0.113, 0.012]} w={0.56} h={0.58} />
        {[-0.8, -0.42, 0.42, 0.8].map((x) => (
          <group key={x} position={[x, 0, 0.16]}>
            <Cyl m={m} at={[0, 0.105 + (h - 0.255) / 2, 0]} r={0.045} r2={0.055} h={h - 0.255} c={TRIM} seg={12} />
            <Box m={m} at={[0, 0.135, 0]} s={[0.14, 0.05, 0.14]} c={BRASS} shadow={false} />
          </group>
        ))}
        <Box m={m} at={[0, h - 0.13, 0.15]} s={[1.85, 0.07, 0.36]} c={RED} />
        {live && lvl >= 5 && <Bulbs from={[-0.85, h - 0.18, 0.33]} to={[0.85, h - 0.18, 0.33]} n={11} sag={0} />}
        {live && (
          <group position={[0, h + 0.13, 0.27]}>
            <Box m={m} at={[0, 0, -0.03]} s={[1.72, 0.46, 0.06]} c={BRASS} />
            <LitSign m={m} text="SYMPHONY HALL" w={1.6} at={[0, 0, 0.006]} bg="#4d0f1b" fg="#ffe6a3" />
          </group>
        )}
      </group>
      {/* A treble clef in gold on a black plinth. */}
      <group position={[-2.05, 0.06, 1.35]}>
        <Upright>
          <Cyl m={m} at={[0, 0.07, 0]} r={0.36} h={0.14} c="#23232a" seg={28} />
          <Cyl m={m} at={[0, 0.15, 0]} r={0.31} h={0.03} c={BRASS} seg={28} />
          <Shaped m={m} geo={once('clef', () => new TubeGeometry(new CatmullRomCurve3(CLEF.map(([x, y]) => new Vector3(x, y, 0))), 90, 0.034, 8))} at={[0, 0.17, 0]} k={0.98} c={GOLD} />
          <group userData={moves('clef')}><Ball m={m} at={[-0.068, 0.245, 0]} r={0.055} c={GOLD} /></group>
        </Upright>
      </group>
      {/* A grand piano under the stars. */}
      <group position={[1.95, 0.06, 1.28]} rotation-y={-0.5} userData={PEOPLE_SIZED}>
        {[[-0.2, 0.12], [0.2, 0.12], [-0.05, -0.32]].map(([x, z]) => <Cyl key={`${x}${z}`} m={m} at={[x, 0.09, z]} r={0.018} r2={0.012} h={0.18} c="#121216" seg={8} />)}
        <Shaped m={m} geo={slab('piano', [[-0.26, -0.18], [0.26, -0.18], [0.26, 0.04], [0.2, 0.16], [0.08, 0.24], [0.04, 0.38], [-0.08, 0.46], [-0.2, 0.42], [-0.26, 0.3]], 0.09)} at={[0, 0.18, 0]} rot={[-Math.PI / 2, 0, 0]} c="#1b1b21" />
        <Box m={m} at={[0, 0.215, 0.235]} s={[0.52, 0.05, 0.12]} c="#1b1b21" />
        <Box m={m} at={[0, 0.245, 0.24]} s={[0.44, 0.014, 0.09]} c="#fdfbf4" shadow={false} />
        {[-0.18, -0.12, -0.03, 0.03, 0.09, 0.17].map((x) => <Box key={x} m={m} at={[x, 0.256, 0.225]} s={[0.022, 0.014, 0.05]} c="#101014" shadow={false} />)}
        <group position={[-0.25, 0.275, 0]} rotation-z={0.62}>
          <Shaped m={m} geo={slab('pianolid', [[0, -0.16], [0.5, -0.16], [0.5, 0.04], [0.45, 0.16], [0.33, 0.24], [0.3, 0.38], [0.18, 0.46], [0.06, 0.42], [0, 0.3]], 0.016)} rot={[-Math.PI / 2, 0, 0]} c="#1b1b21" />
        </group>
        <Box m={m} at={[0.17, 0.375, -0.06]} rot={[0, 0, 0.12]} s={[0.012, 0.23, 0.012]} c={BRASS} shadow={false} />
        <Box m={m} at={[0, 0.09, 0.42]} s={[0.26, 0.18, 0.12]} c={RED} />
      </group>
      {/* Tonight's programme. */}
      {live && [-1.05, 1.05].map((x, i) => (
        <group key={x} position={[x, 0.06, 1.45]} userData={PEOPLE_SIZED}>
          <Box m={m} at={[0, 0.3, 0]} s={[0.34, 0.6, 0.09]} c="#23232a" />
          <Box m={m} at={[0, 0.615, 0]} s={[0.38, 0.04, 0.13]} c={BRASS} shadow={false} />
          <mesh position={[0, 0.32, 0.048]}><planeGeometry args={[0.28, 0.5]} /><meshBasicMaterial map={signTexture(i ? 'ENCORE' : 'TONIGHT', i ? '#1f3a5f' : '#8e1b2d', '#ffe6a3', 0.28 / 0.5)} toneMapped={false} /></mesh>
        </group>
      ))}
      {live && [[-2.7, 0.66], [2.7, 0.72]].map(([x, z]) => <Tree key={x} m={m} at={[x, 0.06, z + 0.6]} s={0.62} />)}
      {live && [-0.62, 0.62].map((x) => <Lamp key={x} m={m} bulb={bulb} at={[x, 0.06, 1.8]} />)}
      {live && lvl >= 2 && [-2.05, 2.05].map((x) => <Bench key={x} m={m} at={[x, 0.06, 1.82]} ry={Math.PI} />)}
      {live && lvl >= 3 && [-1.5, 1.5].map((x) => <Topiary key={x} m={m} at={[x, 0.06, 1.3]} />)}
      {live && <Flags at={[0, h + 0.05, zf - 0.02]} lvl={lvl} color={RED} gap={4.6} />}
      {live && <Pool r={1} z={0.9} />}
    </group>
  )
}

// ---- Space Center ----

const WHITE = '#f6f8fa'
const ORANGE = '#ef6c2f'
const NASA = '#1c4fa0'

// A rocket h tall on its engines; `fat` widens it. Black checks, bands, a capsule and escape tower.
function Rocket({ m, at, h, r, c = WHITE, band = ORANGE, engines = 4, tower = true }: { m: Mat; at: V3; h: number; r: number; c?: string; band?: string; engines?: number; tower?: boolean }) {
  const body = h * 0.66
  const e = r * 0.7
  return (
    <group position={at}>
      {engines > 1
        ? [0, 1, 2, 3].map((i) => <Cyl key={i} m={m} at={[Math.sin((i * Math.PI) / 2 + 0.785) * r * 0.52, e / 2, Math.cos((i * Math.PI) / 2 + 0.785) * r * 0.52]} r={r * 0.2} r2={r * 0.36} h={e + 0.02} c="#546069" seg={12} />)
        : <Cyl m={m} at={[0, e / 2, 0]} r={r * 0.35} r2={r * 0.62} h={e + 0.02} c="#546069" seg={14} />}
      <Cyl m={m} at={[0, e + body / 2, 0]} r={r} h={body} c={c} seg={22} />
      <Cyl m={m} at={[0, e + 0.05, 0]} r={r + 0.012} h={0.1} c="#2c3439" seg={22} />
      {[0.34, 0.72].map((k) => <Cyl key={k} m={m} at={[0, e + body * k, 0]} r={r + 0.008} h={0.07} c={band} seg={22} />)}
      <Cyl m={m} at={[0, e + body * 0.72 + 0.1, 0]} r={r + 0.006} h={0.05} c="#2c3439" seg={22} />
      {/* Fins at the foot. */}
      {[0, 1, 2, 3].map((i) => (
        <group key={i} rotation-y={(i * Math.PI) / 2}>
          <Shaped m={m} geo={slab(`fin|${r}|${h}`, [[r - 0.02, e + 0.02], [r * 1.75, e - r * 0.35], [r * 1.75, e + r * 0.35], [r - 0.02, e + r * 1.7]], 0.03)} at={[0, 0, -0.015]} c={band} />
        </group>
      ))}
      {/* Upper stage, capsule and escape tower. */}
      <Shaped m={m} geo={lathe(`nose|${r}|${h}`, [[r, 0], [r * 0.72, r * 0.6], [r * 0.72, h * 0.13], [r * 0.66, h * 0.16], [r * 0.3, h * 0.235], [0, h * 0.25]], 22)} at={[0, e + body - 0.001, 0]} c={c} />
      <Cyl m={m} at={[0, e + body + h * 0.115, 0]} r={r * 0.73} h={0.05} c="#2c3439" seg={22} />
      {tower && <Cyl m={m} at={[0, e + body + h * 0.28, 0]} r={r * 0.07} r2={r * 0.12} h={h * 0.12} c={band} seg={8} />}
      {tower && <Ball m={m} at={[0, e + body + h * 0.34, 0]} r={r * 0.12} c="#2c3439" />}
    </group>
  )
}

function Dish({ m, at, r, ry = 0, tilt = 0.8 }: { m: Mat; at: V3; r: number; ry?: number; tilt?: number }) {
  return (
    <group position={at} rotation-y={ry}>
      <Cyl m={m} at={[0, r * 0.45, 0]} r={r * 0.14} r2={r * 0.24} h={r * 0.9} c="#b0bec5" seg={10} />
      <group userData={moves('dish')}>
      <group position={[0, r * 0.95, 0]} rotation-x={tilt}>
        <Shaped m={m} geo={lathe(`dish|${r}`, [[0, 0], [r * 0.5, r * 0.08], [r * 0.85, r * 0.26], [r, r * 0.42], [r * 0.95, r * 0.42], [r * 0.8, r * 0.31], [r * 0.48, r * 0.14], [0, r * 0.06]], 24)} c={WHITE} />
        <Shaped m={m} geo={rods(`feed|${r}`, () => [0, 1, 2].map((i): Rod => [[Math.sin(i * 2.094) * r * 0.7, r * 0.24, Math.cos(i * 2.094) * r * 0.7], [0, r * 0.72, 0], r * 0.05]))} c="#78909c" />
        <Ball m={m} at={[0, r * 0.72, 0]} r={r * 0.1} c={ORANGE} />
      </group>
      </group>
    </group>
  )
}

function SpaceCenter({ m, win, bulb, ghost, lvl }: { m: Mat; win: ReactNode; bulb: ReactNode; ghost?: boolean; lvl: number }) {
  const st = growthStage(lvl)
  const lift = levelLift(lvl)
  const live = !ghost
  const px = 1.15, pz = -1.2, py = 0.36
  const rh = 2.5 + lift * 0.7
  const rr = 0.2 + st * 0.025
  const gh = rh * 0.92
  const ah = 1.75 + lift * 0.5
  const bays = Math.floor(gh / 0.7)
  return (
    <group>
      <Box m={m} at={[0, 0.03, 0]} s={[5.9, 0.06, 5.9]} c="#ffffff" t={grassTex(3, 3)} shadow={false} />
      {/* Aprons, and the crawler's double track from the hangar to the pad. */}
      <Box m={m} at={[-0.2, 0.034, -1.25]} s={[5.26, 0.068, 2.9]} c="#ffffff" t={concreteTex(4, 2)} shadow={false} />
      {[-0.17, 0.17].map((z) => <Box key={z} m={m} at={[-0.45, 0.037, pz + z]} s={[2.0, 0.074, 0.2]} c="#a98f68" shadow={false} />)}
      <Box m={m} at={[0, 0.034, 1.98]} s={[5.86, 0.068, 0.62]} c="#ffffff" t={asphaltTex()} shadow={false} />
      <Box m={m} at={[0, 0.036, 2.55]} s={[0.9, 0.072, 0.62]} c="#ffffff" t={asphaltTex()} shadow={false} />
      <Box m={m} at={[-1.5, 0.038, 1.45]} s={[0.55, 0.076, 0.62]} c="#ffffff" t={paverTex(1, 1)} shadow={false} />
      {/* The assembly hangar: a white giant with a door as tall as the rocket. */}
      <group position={[-1.95, 0, -1.65]}>
        <Box m={m} at={[0, ah / 2, 0]} s={[1.7, ah, 1.9]} c={WHITE} />
        <Box m={m} at={[0, ah + 0.05, 0]} s={[1.78, 0.12, 1.98]} c="#90a4ae" />
        {lvl >= 9 && <Box m={m} at={[0, ah - 0.05, 0]} s={[1.76, 0.05, 1.96]} c={GOLD} shadow={false} />}
        {lvl >= 3 && <RoofPlant m={m} at={[-0.3, ah + 0.11, -0.4]} big />}
        {[-0.6, 0, 0.6].map((z) => <Box key={z} m={m} at={[-0.86, ah / 2, z]} s={[0.05, ah, 0.14]} c="#cfd8dc" shadow={false} />)}
        {/* Side door, facing the pad: leaves that slide up, one stripe each. */}
        <group position={[0.852, 0, 0.42]} rotation-y={Math.PI / 2}>
          <Box m={m} at={[0, (ah - 0.25) / 2, 0]} s={[0.98, ah - 0.25, 0.04]} c="#607d8b" shadow={false} />
          {Array.from({ length: Math.floor((ah - 0.35) / 0.24) }, (_, i) => <Box key={i} m={m} at={[0, 0.18 + i * 0.24, 0.022]} s={[0.88, 0.2, 0.02]} c={i % 2 ? '#b0bec5' : '#cfd8dc'} shadow={false} />)}
        </group>
        {/* Front: a blue band, the badge and tall glazing by the stairs. */}
        <Box m={m} at={[0, ah - 0.34, 0.955]} s={[1.69, 0.36, 0.02]} c={NASA} shadow={false} />
        <Box m={m} at={[0, ah - 0.34, -0.955]} s={[1.69, 0.36, 0.02]} c={NASA} shadow={false} />
        {[-0.55, 0, 0.55].map((x) => <Box key={x} m={m} at={[x, (ah - 0.55) / 2, -0.965]} s={[0.14, ah - 0.55, 0.05]} c="#cfd8dc" shadow={false} />)}
        {live && <LitSign m={m} text="LAUNCHPOINT" w={1.32} at={[0, ah - 0.34, 0.971]} bg={NASA} fg="#ffffff" />}
        <Upright>
          <mesh position={[0, ah - 0.86, 0.965]} rotation-x={Math.PI / 2}><cylinderGeometry args={[0.27, 0.27, 0.03, 28]} />{m(NASA)}</mesh>
          <Shaped m={m} geo={star(0.19, 0.02)} at={[0, ah - 0.86, 0.978]} c={WHITE} shadow={false} />
          <Shaped m={m} geo={ring(0.3, 0.335, 0.02)} at={[0, ah - 0.86, 0.985]} rot={[Math.PI / 2, 0, 0]} k={[1, 1, 0.42]} c={ORANGE} shadow={false} />
        </Upright>
        {[-0.68, 0.68].map((x) => <Glass key={x} m={m} ghost={ghost} at={[x, 0.75 + (ah - 1.75) / 2, 0.956]} w={0.2} h={ah - 0.85} tint="#90caf9" />)}
        <Box m={m} at={[0, 0.24, 0.955]} s={[0.36, 0.4, 0.02]} c="#546e7a" shadow={false} />
      </group>
      {/* Mission control: a glass front under a swept roof, dishes listening above it. */}
      <group position={[-1.5, 0, 0.62]}>
        <GlassBlock m={m} ghost={ghost} x={0} z={0} w={2.3} d={0.95} h={0.72 + lift * 0.28} tint="#90caf9" frame={WHITE} />
        <Box m={m} at={[0, 0.72 + lift * 0.28 + 0.13, 0.04]} rot={[0.06, 0, 0]} s={[2.5, 0.08, 1.2]} c={WHITE} />
        <Box m={m} at={[0, 0.1, 0]} s={[2.4, 0.2, 1.03]} c={NASA} />
        <Doors m={m} at={[0, 0.068, 0.518]} w={0.48} h={0.52} frame={WHITE} open={false} />
        <Box m={m} at={[0, 0.66, 0.62]} s={[0.86, 0.05, 0.3]} c={ORANGE} />
        {live && <Sign text="MISSION CONTROL" w={0.76} at={[0, 0.79, 0.7]} bg={NASA} fg="#ffffff" />}
        {live && <Box m={m} at={[0, 0.785, 0.672]} s={[0.82, 0.22, 0.05]} c={WHITE} shadow={false} />}
        <Dish m={m} at={[-0.72, 0.87 + lift * 0.28, -0.02]} r={0.24} ry={0.5} />
        {lvl >= 2 && <Dish m={m} at={[0.72, 0.87 + lift * 0.28, -0.06]} r={0.18} ry={-0.6} tilt={0.6} />}
        {lvl >= 6 && <Shaped m={m} geo={mast(0.12, 0.8, 0.2, 0.016)} at={[0.1, 0.86 + lift * 0.28, -0.15]} c={ORANGE} />}
        {live && lvl >= 5 && <Bulbs from={[-1.12, 0.77 + lift * 0.28, 0.62]} to={[1.12, 0.77 + lift * 0.28, 0.62]} n={13} sag={0} />}
      </group>
      {/* The pad: a stepped mound with a flame trench, clamps and floodlights. */}
      <group position={[px, 0, pz]}>
        <mesh position={[0, 0.11, 0]} rotation-y={Math.PI / 8} castShadow receiveShadow><cylinderGeometry args={[1.12, 1.3, 0.22, 8]} />{m('#a7afb3')}</mesh>
        <mesh position={[0, 0.25, 0]} rotation-y={Math.PI / 8} castShadow receiveShadow><cylinderGeometry args={[0.98, 1.08, 0.12, 8]} />{m('#c3cacd')}</mesh>
        <Box m={m} at={[0, 0.262, 0.52]} s={[0.4, 0.11, 0.92]} c="#3a4146" shadow={false} />
        {[-0.225, 0.225].map((x) => <Box key={x} m={m} at={[x, 0.285, 0.52]} s={[0.05, 0.09, 0.92]} c="#ffca28" shadow={false} />)}
        <Box m={m} at={[0, 0.335, 0]} s={[0.82, 0.05, 0.82]} c="#7d878c" />
        {[0, 1, 2, 3].map((i) => <group key={i} rotation-y={(i * Math.PI) / 2 + Math.PI / 4}><Box m={m} at={[0, 0.42, rr + 0.06]} rot={[-0.35, 0, 0]} s={[0.06, 0.2, 0.05]} c={ORANGE} shadow={false} /></group>)}
        <group position={[0, py, 0]} userData={moves('rocket')}>
        <Rocket m={m} at={[0, 0, 0]} h={rh} r={rr} />
        {/* Strap-on boosters once it's a spaceport, four of them for deep space. */}
        {st >= 2 && (st === 3 ? [0.785, 2.356, 3.927, 5.498] : [0, Math.PI]).map((a) => {
          const br = rr * 0.52, bh = rh * 0.52, k = rr + br - 0.01
          return (
            <group key={a} position={[Math.sin(a) * k, 0, Math.cos(a) * k]}>
              <Cyl m={m} at={[0, 0.06, 0]} r={br * 0.5} r2={br * 0.85} h={0.13} c="#546069" seg={12} />
              <Cyl m={m} at={[0, 0.1 + bh / 2, 0]} r={br} h={bh} c={ORANGE} seg={16} />
              <mesh position={[0, 0.1 + bh + br * 1.1, 0]} castShadow><coneGeometry args={[br, br * 2.2, 16]} />{m(WHITE)}</mesh>
              {[0.2, 0.8].map((q) => <Cyl key={q} m={m} at={[0, 0.1 + bh * q, 0]} r={br + 0.006} h={0.05} c={WHITE} seg={16} />)}
            </group>
          )
        })}
        </group>
        {/* The gantry: a red lattice mast with a lift core, swing arms and a crane on top. */}
        <group position={[-0.72, 0.31, 0]}>
          <Shaped m={m} geo={mast(0.34, gh)} c="#d1362b" />
          <Box m={m} at={[0, gh / 2, 0]} s={[0.13, gh, 0.13]} c="#8b979d" />
          {Array.from({ length: bays }, (_, i) => <Box key={i} m={m} at={[0, 0.7 * (i + 1) - 0.037, 0]} s={[0.42, 0.03, 0.42]} c="#b0bec5" shadow={false} />)}
          <group userData={moves('arm')}>
          {[0.36, 0.66].map((k) => (
            <group key={k} position={[0, gh * k, 0]}>
              <Box m={m} at={[0.17 + (0.72 - 0.17 - rr) / 2, 0, 0]} s={[0.72 - 0.17 - rr + 0.03, 0.05, 0.1]} c="#d1362b" />
              <Box m={m} at={[0.17 + (0.72 - 0.17 - rr) / 2, 0.09, 0.045]} s={[0.72 - 0.17 - rr, 0.012, 0.012]} c={WHITE} shadow={false} />
            </group>
          ))}
          {/* The white room at the crew's hatch. */}
          <Box m={m} at={[0.72 - rr * 0.72 - 0.1, gh * 0.865, 0]} s={[0.2, 0.17, 0.2]} c={WHITE} />
          <Box m={m} at={[0.27, gh * 0.835, 0]} s={[0.34, 0.05, 0.11]} c="#d1362b" />
          </group>
          <Box m={m} at={[0, gh + 0.05, 0]} s={[0.4, 0.1, 0.4]} c="#d1362b" />
          <group userData={moves('arm')}><Box m={m} at={[0.18, gh + 0.15, 0]} s={[0.8, 0.06, 0.07]} c="#ffca28" /></group>
          <Cyl m={m} at={[0, gh + 0.36, 0]} r={0.012} r2={0.022} h={0.54} c="#eceff1" seg={6} />
          <mesh position={[0, gh + 0.64, 0]}><sphereGeometry args={[0.035, 8, 6]} />{m('#ff1744')}</mesh>
        </group>
        {/* Floodlights, and lightning masts at its grandest. */}
        {[[0.95, 0.72], [0.95, -0.72]].map(([x, z]) => (
          <group key={z} position={[x, 0, z]}>
            <Cyl m={m} at={[0, 0.62, 0]} r={0.022} r2={0.035} h={1.24} c="#90a4ae" seg={8} />
            <group position={[0, 1.27, 0]} rotation-y={Math.atan2(-x, -z)}>
              <Box m={m} at={[0, 0, 0]} s={[0.3, 0.17, 0.05]} c="#455a64" />
              <mesh position={[0, 0, 0.028]}><planeGeometry args={[0.26, 0.13]} />{bulb}</mesh>
            </group>
          </group>
        ))}
        {st === 3 && [[1.38, 0], [0.2, -1.38]].map(([x, z]) => <Shaped key={x} m={m} geo={mast(0.16, rh + 0.3, 0.3, 0.02)} at={[x, 0.05, z]} c={WHITE} />)}
      </group>
      {/* Fuel farm: frosted spheres on legs, piped to the pad. */}
      {[0, 1].slice(0, lvl >= 4 ? 2 : 1).map((i) => (
        <group key={i} position={[2.35 - i * 0.78, 0.06, 0.62]}>
          {[0.785, 2.356, 3.927, 5.498].map((a) => <Cyl key={a} m={m} at={[Math.sin(a) * 0.23, 0.17, Math.cos(a) * 0.23]} r={0.022} h={0.34} c="#90a4ae" seg={8} />)}
          <mesh position={[0, 0.5, 0]} castShadow><sphereGeometry args={[0.32, 22, 14]} />{m(WHITE)}</mesh>
          <mesh position={[0, 0.5, 0]}><cylinderGeometry args={[0.326, 0.326, 0.06, 22]} />{m(i ? ORANGE : NASA)}</mesh>
          <Cyl m={m} at={[0, 0.85, 0]} r={0.04} h={0.08} c="#78909c" seg={10} />
          <Box m={m} at={[0, 0.08, -0.52]} s={[0.05, 0.05, 1.0]} c="#b0bec5" shadow={false} />
          <Box m={m} at={[0, 0.145, -0.06]} s={[0.05, 0.13, 0.05]} c="#b0bec5" shadow={false} />
        </group>
      ))}
      {/* The rocket garden by the gate: retired rockets among the flower beds. */}
      <Cyl m={m} at={[0.55, 0.075, 1.18]} r={0.34} h={0.05} c="#d7dde0" seg={24} />
      <Rocket m={m} at={[0.55, 0.095, 1.18]} h={1.15} r={0.1} c="#eceff1" band="#c62828" engines={1} />
      {lvl >= 3 && <Cyl m={m} at={[1.32, 0.075, 1.4]} r={0.25} h={0.05} c="#d7dde0" seg={24} />}
      {lvl >= 3 && <Rocket m={m} at={[1.32, 0.095, 1.4]} h={0.85} r={0.085} c="#ffe0b2" band={NASA} engines={1} tower={false} />}
      {/* The road, the staff's cars and the bus stop for tours. */}
      {[-2.4, -1.6, -0.8, 0.8, 1.6, 2.4].map((x) => <Box key={x} m={m} at={[x, 0.0365, 1.98]} s={[0.36, 0.069, 0.035]} c="#fafafa" shadow={false} />)}
      {live && <BlockCar m={m} at={[1.6, 0.068, 1.83]} c="#ffffff" rot={Math.PI / 2} />}
      {live && lvl >= 4 && <BlockCar m={m} at={[-2.2, 0.068, 2.13]} c={ORANGE} rot={-Math.PI / 2} />}
      {/* Gate: two rocket-finned pylons and the name between them, a fence either side. */}
      <group position={[0, 0.06, 2.72]}>
        {[-1, 1].map((sd) => (
          <group key={sd}>
            <Box m={m} at={[sd * 0.66, 0.6, 0]} s={[0.2, 1.2, 0.2]} c={WHITE} />
            <Box m={m} at={[sd * 0.66, 0.3, 0]} s={[0.22, 0.1, 0.22]} c={ORANGE} shadow={false} />
            <mesh position={[sd * 0.66, 1.33, 0]} castShadow><coneGeometry args={[0.13, 0.28, 16]} />{m(ORANGE)}</mesh>
            <Shaped m={m} geo={rods('fence', () => [
              ...Array.from({ length: 8 }, (_, i): Rod => [[-1.0 + (i * 2) / 7, 0, 0], [-1.0 + (i * 2) / 7, 0.38, 0], 0.03]),
              [[-1.0, 0.36, 0], [1.0, 0.36, 0], 0.022], [[-1.0, 0.2, 0], [1.0, 0.2, 0], 0.016], [[-1.0, 0.07, 0], [1.0, 0.07, 0], 0.016],
              ...Array.from({ length: 28 }, (_, i): Rod => [[-0.97 + (i * 1.94) / 27, 0.07, 0], [-0.97 + (i * 1.94) / 27, 0.36, 0], 0.008]),
            ])} at={[sd * 1.8, 0, 0]} c="#90a4ae" />
          </group>
        ))}
        <mesh position={[0, 0.02, 0]} receiveShadow userData={doorTag('gate')}><boxGeometry args={[0.9, 0.01, 0.2]} />{m('#cfd8dc')}</mesh>
        <Box m={m} at={[0, 1.03, 0]} s={[1.16, 0.33, 0.08]} c={NASA} />
        {live && <LitSign m={m} text="SPACE CENTER" w={1.1} at={[0, 1.03, 0.046]} bg="#0f2f66" fg="#ffffff" />}
      </group>
      {/* The countdown board. */}
      {live && (
        <group position={[2.35, 0.06, 1.42]} rotation-y={-0.35}>
          {[-0.24, 0.24].map((x) => <Box key={x} m={m} at={[x, 0.24, 0]} s={[0.04, 0.48, 0.04]} c="#455a64" shadow={false} />)}
          <Box m={m} at={[0, 0.58, 0]} s={[0.72, 0.24, 0.08]} c="#1c2226" />
          <group userData={moves('board')}><LitSign m={m} text="T-00:10:00" w={0.64} at={[0, 0.58, 0.046]} bg="#101417" fg="#ffb300" /></group>
        </group>
      )}
      {live && [[-2.65, 2.45], [2.65, 2.45], [-2.62, 1.5], [2.62, -2.62]].map(([x, z]) => <Tree key={`${x}${z}`} m={m} at={[x, 0.06, z]} s={0.62} />)}
      {live && [-0.68, 0.62].map((x) => <Lamp key={x} m={m} bulb={bulb} at={[x - 0.02, 0.06, 2.42]} />)}
      {live && lvl >= 2 && [-2.25, -0.75].map((x) => <Planter key={x} m={m} at={[x, 0.06, 1.42]} big />)}
      {live && lvl >= 8 && [-2.0, -1.0].map((x) => <Flag key={x} at={[x, 0.06, 1.55]} color={x < -1.5 ? NASA : ORANGE} tall={1.35} star={lvl >= 10} />)}
      {live && <Pool r={1.3} x={px} z={pz + 0.9} />}
      <Box m={m} at={[2.72, 0.2, -2.0]} s={[0.24, 0.28, 0.4]} c="#cfd8dc" />
      <mesh position={[2.596, 0.22, -2.0]} rotation-y={-Math.PI / 2}><planeGeometry args={[0.24, 0.14]} />{win}</mesh>
    </group>
  )
}

export function GrandModel({ def, level = 1, ...p }: Props) {
  const lvl = Math.min(10, Math.max(1, Math.floor(level) || 1))
  switch (def.id) {
    case 'grandhotel': return <GrandHotel {...p} lvl={lvl} />
    case 'aquarium': return <Aquarium {...p} lvl={lvl} />
    case 'planetarium': return <Planetarium {...p} lvl={lvl} />
    case 'symphony': return <SymphonyHall {...p} lvl={lvl} />
    case 'spacecenter': return <SpaceCenter {...p} lvl={lvl} />
  }
  return null
}
