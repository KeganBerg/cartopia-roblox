// Promo renders for the Roblox game page: real game models (CarModel, BuildingModel) posed
// for action, plus ramps, buses, a blocky player figure. Spec comes as JSON in ?s=.
import { createRoot } from 'react-dom/client'
import { useLayoutEffect, useMemo, useRef } from 'react'
import { Canvas, useFrame, useThree } from '@react-three/fiber'
import { CanvasTexture, ExtrudeGeometry, Shape, NeutralToneMapping, PerspectiveCamera, SRGBColorSpace } from 'three'
import { BuildingModel } from '../../src/scene/BuildingModel'
import { CarModel } from '../../src/scene/CarModel'
import { SkyEnv } from '../../src/scene/SkyEnv'
import { Grounded } from '../../src/scene/ServiceVehicles'
import { applyNight } from '../../src/scene/dayNight'
import { lookFor } from '../../src/scene/look'
import { buildingDef, carDef } from '../../src/game/data'

type V3 = [number, number, number]
type Item =
  | { t: 'car'; model: string; color: string; p: V3; r?: V3; s?: number }
  | { t: 'bld'; id: string; level?: number; p: V3; r?: V3; s?: number }
  | { t: 'box'; p: V3; size: V3; color: string; r?: V3; emissive?: string; metal?: number }
  | { t: 'ramp'; p: V3; r?: V3; size: V3; color: string; stripe?: string }
  | { t: 'guy'; p: V3; r?: V3; s?: number; shirt: string; pants: string; skin?: string; pose?: string; face?: string; hair?: string; cap?: string }
type Cone = { t: 'cone'; p: V3; r?: V3; size: [number, number]; color: string; opacity?: number }
type Spec = { cam: { p: V3; at: V3; fov: number }; items: (Item | Cone)[]; light?: number }
const spec: Spec = (window as unknown as { __spec: Spec }).__spec
const look = lookFor(0, 0)
applyNight(0)
const D = Math.PI / 180
const rot = (r?: V3): V3 => (r ? [r[0] * D, r[1] * D, r[2] * D] : [0, 0, 0])

function Cam() {
  const { camera, size } = useThree()
  useLayoutEffect(() => {
    const c = camera as PerspectiveCamera
    c.fov = spec.cam.fov
    c.aspect = size.width / size.height
    c.position.set(...spec.cam.p)
    c.lookAt(...spec.cam.at)
    c.near = 0.05; c.far = 500
    c.updateProjectionMatrix()
  }, [camera, size])
  return null
}

function faceTex(kind = 'wow') {
  const c = document.createElement('canvas'); c.width = c.height = 256
  const x = c.getContext('2d')!
  x.fillStyle = '#ffd43b'; x.fillRect(0, 0, 256, 256)
  x.fillStyle = '#1b1b1b'
  // eyes: big ovals with shine
  for (const ex of [82, 174]) {
    x.beginPath(); x.ellipse(ex, 96, 22, 34, 0, 0, Math.PI * 2); x.fill()
    x.fillStyle = '#fff'; x.beginPath(); x.arc(ex + 7, 84, 8, 0, Math.PI * 2); x.fill(); x.fillStyle = '#1b1b1b'
  }
  // brows
  x.lineWidth = 12; x.lineCap = 'round'; x.strokeStyle = '#1b1b1b'
  x.beginPath(); x.moveTo(56, 44); x.lineTo(104, 36); x.stroke()
  x.beginPath(); x.moveTo(152, 36); x.lineTo(200, 44); x.stroke()
  if (kind === 'wow') {
    x.beginPath(); x.ellipse(128, 188, 40, 46, 0, 0, Math.PI * 2); x.fill()
    x.fillStyle = '#e8505b'; x.beginPath(); x.ellipse(128, 206, 26, 22, 0, 0, Math.PI * 2); x.fill()
  } else if (kind === 'sad') {
    x.lineWidth = 14; x.beginPath(); x.arc(128, 230, 50, Math.PI * 1.2, Math.PI * 1.8); x.stroke()
    x.fillStyle = '#4fc3f7'; x.beginPath(); x.ellipse(70, 150, 10, 18, 0, 0, Math.PI * 2); x.fill()
  } else {
    x.beginPath(); x.moveTo(62, 160); x.quadraticCurveTo(128, 250, 194, 160); x.closePath(); x.fill()
    x.fillStyle = '#e8505b'; x.beginPath(); x.ellipse(128, 200, 30, 14, 0, 0, Math.PI * 2); x.fill()
  }
  const t = new CanvasTexture(c); t.colorSpace = SRGBColorSpace; return t
}

function Guy({ it }: { it: Extract<Item, { t: 'guy' }> }) {
  const face = useMemo(() => faceTex(it.face), [it.face])
  const skin = it.skin ?? '#ffd43b'
  const up = it.pose !== 'stand'
  // R6-like proportions: head 1.2, torso 2x2x1, limbs 1x2x1 (scaled by s)
  const arm = (side: number) => (
    <group position={[side * 1.0, 3.9, 0]} rotation={[up ? -0.4 : 0, 0, up ? side * 2.5 : 0]}>
      <mesh position={[side * 0.5, -0.9, 0]} castShadow><boxGeometry args={[0.98, 2, 0.98]} /><meshStandardMaterial color={skin} roughness={0.6} /></mesh>
    </group>
  )
  return (
    <group position={it.p} rotation={rot(it.r)} scale={it.s ?? 0.25}>
      <mesh position={[-0.5, 1, 0]}><boxGeometry args={[0.98, 2, 0.98]} /><meshStandardMaterial color={it.pants} roughness={0.7} /></mesh>
      <mesh position={[0.5, 1, 0]}><boxGeometry args={[0.98, 2, 0.98]} /><meshStandardMaterial color={it.pants} roughness={0.7} /></mesh>
      <mesh position={[0, 3, 0]}><boxGeometry args={[2, 2, 1]} /><meshStandardMaterial color={it.shirt} roughness={0.6} /></mesh>
      {arm(-1)}{arm(1)}
      <mesh position={[0, 4.62, 0]}><boxGeometry args={[1.25, 1.2, 1.2]} /><meshStandardMaterial color={skin} roughness={0.55} /></mesh>
      <mesh position={[0, 4.62, 0.601]}><planeGeometry args={[1.2, 1.15]} /><meshStandardMaterial map={face} roughness={0.55} /></mesh>
      {it.hair && !it.cap && (<>
        <mesh position={[0, 5.3, -0.05]}><boxGeometry args={[1.4, 0.38, 1.36]} /><meshStandardMaterial color={it.hair} roughness={0.8} /></mesh>
        <mesh position={[0.2, 5.25, 0.55]} rotation={[0.3, 0, -0.2]}><boxGeometry args={[0.9, 0.3, 0.4]} /><meshStandardMaterial color={it.hair} roughness={0.8} /></mesh>
        <mesh position={[0, 4.75, -0.62]}><boxGeometry args={[1.38, 1.0, 0.18]} /><meshStandardMaterial color={it.hair} roughness={0.8} /></mesh>
      </>)}
      {it.cap && (<>
        <mesh position={[0, 5.32, 0]}><boxGeometry args={[1.36, 0.42, 1.32]} /><meshStandardMaterial color={it.cap} roughness={0.5} /></mesh>
        <mesh position={[0, 5.16, 0.85]}><boxGeometry args={[1.3, 0.1, 0.65]} /><meshStandardMaterial color={it.cap} roughness={0.5} /></mesh>
        <mesh position={[0, 5.42, 0.67]}><boxGeometry args={[0.5, 0.25, 0.02]} /><meshStandardMaterial color="#ffffff" /></mesh>
      </>)}
    </group>
  )
}

function stripeTex(a: string, b: string) {
  const c = document.createElement('canvas'); c.width = 256; c.height = 256
  const x = c.getContext('2d')!
  x.fillStyle = a; x.fillRect(0, 0, 256, 256)
  x.fillStyle = b
  for (let i = -256; i < 512; i += 64) { x.beginPath(); x.moveTo(i, 0); x.lineTo(i + 32, 0); x.lineTo(i + 32 + 256, 256); x.lineTo(i + 256, 256); x.fill() }
  const t = new CanvasTexture(c); t.colorSpace = SRGBColorSpace; return t
}

function Ramp({ it }: { it: Extract<Item, { t: 'ramp' }> }) {
  // A wedge rising toward +z: l long, h high, w wide.
  const [w, h, l] = it.size
  const tex = useMemo(() => (it.stripe ? stripeTex(it.color, it.stripe) : null), [it.color, it.stripe])
  const ang = Math.atan2(h, l)
  const len = Math.hypot(h, l)
  const geo = useMemo(() => {
    const sh = new Shape(); sh.moveTo(-l / 2, 0); sh.lineTo(l / 2, 0); sh.lineTo(l / 2, h); sh.closePath()
    const g = new ExtrudeGeometry(sh, { depth: w, bevelEnabled: false }); g.translate(0, 0, -w / 2); return g
  }, [w, h, l])
  return (
    <group position={it.p} rotation={rot(it.r)}>
      <mesh geometry={geo} rotation={[0, -Math.PI / 2, 0]}><meshStandardMaterial color={(it as { side?: string }).side ?? "#eceff1"} roughness={0.6} /></mesh>
      <mesh position={[0, h / 2 + 0.03, 0]} rotation={[-ang, 0, 0]}>
        <boxGeometry args={[w, 0.05, len]} />
        <meshStandardMaterial color={tex ? '#fff' : it.color} map={tex ?? undefined} roughness={0.45} />
      </mesh>
      {[-1, 1].map((sd) => (
        <mesh key={sd} position={[sd * (w / 2 + 0.04), h / 2 + 0.05, 0]} rotation={[-ang, 0, 0]}><boxGeometry args={[0.08, 0.14, len]} /><meshStandardMaterial color="#ffc107" roughness={0.35} metalness={0.4} /></mesh>
      ))}
    </group>
  )
}

function Items() {
  return (
    <>
      {spec.items.map((it, i) => {
        if (it.t === 'car') return (
          <group key={i} position={it.p} rotation={[...rot(it.r), 'YXZ']} scale={it.s ?? 1}>
            <CarModel body={carDef(it.model).body} model={it.model} color={it.color} />
          </group>)
        if (it.t === 'bld') return (
          <group key={i} position={it.p} rotation={rot(it.r)} scale={it.s ?? 1}>
            <Grounded.Provider value><BuildingModel def={buildingDef(it.id)} level={it.level ?? 1} /></Grounded.Provider>
          </group>)
        if (it.t === 'box') return (
          <mesh key={i} position={it.p} rotation={rot(it.r)}><boxGeometry args={it.size} /><meshStandardMaterial color={it.color} emissive={it.emissive ?? '#000'} metalness={it.metal ?? 0} roughness={(it as {rough?: number}).rough ?? 0.55} /></mesh>)
        if (it.t === 'cone') return (
          <mesh key={i} position={it.p} rotation={rot(it.r)}><coneGeometry args={[it.size[0], it.size[1], 20]} /><meshBasicMaterial color={it.color} transparent opacity={it.opacity ?? 0.9} toneMapped={false} /></mesh>)
        if (it.t === 'ramp') return <Ramp key={i} it={it} />
        if (it.t === 'guy') return <Guy key={i} it={it} />
        return null
      })}
    </>
  )
}

function Shadows() {
  const scene = useThree((t) => t.scene)
  useFrame(() => scene.traverse((o) => { const m = o as unknown as { isMesh?: boolean; castShadow: boolean; receiveShadow: boolean }; if (m.isMesh) { m.castShadow = true; m.receiveShadow = true } }))
  return null
}

function Export() {
  const n = useRef(0)
  const gl = useThree((t) => t.gl)
  useFrame(() => {
    if (++n.current !== 40) return
    ;(window as unknown as { __out: unknown }).__out = gl.domElement.toDataURL('image/png')
  })
  return null
}

createRoot(document.getElementById('root')!).render(
  <Canvas shadows gl={{ toneMapping: NeutralToneMapping, alpha: true, preserveDrawingBuffer: true, antialias: true }} dpr={1}>
    <hemisphereLight args={[look.sky, look.ground, look.hemiIntensity * 1.1 * (spec.light ?? 1)]} />
    <directionalLight position={[-12, 30, 18]} intensity={look.sunIntensity * (spec.light ?? 1)} color={look.sun} castShadow shadow-mapSize={[4096, 4096]} shadow-bias={-0.0004} shadow-normalBias={0.02} shadow-camera-left={-14} shadow-camera-right={14} shadow-camera-top={14} shadow-camera-bottom={-14} shadow-camera-far={80} />
    <directionalLight position={[20, 14, -30]} intensity={2.6} color="#bfe6ff" />
    <directionalLight position={[-25, 8, -20]} intensity={1.4} color="#ffd9a0" />
    <SkyEnv />
    <Cam />
    <Items />
    <Shadows />
    <Export />
  </Canvas>,
)
