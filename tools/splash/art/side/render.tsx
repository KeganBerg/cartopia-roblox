// Side-on car pictures for the Roblox loading screen (cartopia-roblox tools/splash/art/side).
// ?model=<id>&part=full|body|mask|wheels&pitch=<deg>
//   full: the whole car (only its box is used, to crop the others); body: the car in white paint
//   without its wheels; mask: its paint mask; wheels: the wheels only. Straight side on (pitch 0)
//   so the far wheels hide exactly behind the near ones, which turn.
// __out also gives each wheel's centre and radius in pixels of the cropped picture.
import { createRoot } from 'react-dom/client'
import { useLayoutEffect, useMemo, useRef } from 'react'
import { Canvas, useFrame, useThree } from '@react-three/fiber'
import { MeshBasicMaterial, NeutralToneMapping, Vector3, type Group, type Mesh, type Object3D, type OrthographicCamera } from 'three'
import { CarModel, wheelRig } from '../../src/scene/CarModel'
import { SkyEnv } from '../../src/scene/SkyEnv'
import { applyNight } from '../../src/scene/dayNight'
import { lookFor } from '../../src/scene/look'
import { CARS, carDef } from '../../src/game/data'

const q = new URLSearchParams(location.search)
const part = q.get('part') ?? 'body'
const PITCH = (+(q.get('pitch') ?? 0) * Math.PI) / 180
const look = lookFor(0, 0)
applyNight(0)
const WIDTH = 3

function Frame() {
  const { camera, size } = useThree()
  useLayoutEffect(() => {
    const c = camera as OrthographicCamera
    const d = 60
    c.position.set(0, 0.5 + Math.sin(PITCH) * d, Math.cos(PITCH) * d)
    c.lookAt(0, 0.5, 0)
    c.zoom = size.width / WIDTH
    c.updateProjectionMatrix()
  }, [camera, size])
  return null
}

const inSpin = (o: Object3D, spins: Set<Object3D>) => {
  for (let p: Object3D | null = o; p; p = p.parent) if (spins.has(p)) return true
  return false
}

function Car() {
  const model = q.get('model') ?? 'hotshot'
  const body = carDef(model).body
  const rig = useMemo(() => wheelRig(body), [body])
  const g = useRef<Group>(null)
  useLayoutEffect(() => {
    if (!g.current) return
    const spins = new Set(rig.spin.filter(Boolean) as Object3D[])
    const white = new MeshBasicMaterial({ color: '#ffffff' })
    const black = new MeshBasicMaterial({ color: '#000000' })
    g.current.traverse((o) => {
      const m = o as Mesh
      if (!m.isMesh) return
      const wheel = inSpin(m, spins)
      if (part === 'wheels') m.visible = wheel
      else if (wheel && part !== 'full') m.visible = false
      if (part === 'mask') {
        const mat = Array.isArray(m.material) ? m.material[0] : m.material
        const c = (mat as { color?: { r: number; g: number; b: number } }).color
        m.material = c && c.r > 0.95 && c.g < 0.05 && c.b > 0.95 ? white : black
      }
    })
  })
  return (
    <>
      <group ref={g} rotation-y={Math.PI / 2}>
        <CarModel body={body} model={model} color={part === 'mask' ? '#ff00ff' : '#ffffff'} rig={rig} />
      </group>
      <Frame />
      <Export rig={rig} />
    </>
  )
}

function Export({ rig }: { rig: ReturnType<typeof wheelRig> }) {
  const n = useRef(0)
  const { gl, camera } = useThree()
  useFrame(() => {
    if (++n.current !== 40) return
    const src = gl.domElement
    const W = src.width, H = src.height
    const c = document.createElement('canvas')
    c.width = W; c.height = H
    const x = c.getContext('2d')!
    x.drawImage(src, 0, 0)
    const px = x.getImageData(0, 0, W, H)
    const d = px.data
    let x0 = W, y0 = H, x1 = 0, y1 = 0
    for (let y = 0; y < H; y++) for (let i = 0; i < W; i++) if (d[(y * W + i) * 4 + 3] > 8) { x0 = Math.min(x0, i); x1 = Math.max(x1, i); y0 = Math.min(y0, y); y1 = Math.max(y1, y) }
    const crop = q.get('crop')?.split(',').map(Number)
    if (crop) [x0, y0, x1, y1] = crop
    if (part === 'mask') {
      for (let i = 0; i < d.length; i += 4) { d[i + 3] = Math.round((d[i] * d[i + 3]) / 255); d[i] = d[i + 1] = d[i + 2] = 255 }
      x.putImageData(px, 0, 0)
    }
    const o = document.createElement('canvas')
    o.width = x1 - x0 + 1; o.height = y1 - y0 + 1
    o.getContext('2d')!.drawImage(c, x0, y0, o.width, o.height, 0, 0, o.width, o.height)
    const zoom = (camera as OrthographicCamera).zoom
    const wheels = rig.spin.filter(Boolean).map((s) => {
      const v = new Vector3()
      ;(s as Object3D).getWorldPosition(v)
      v.project(camera)
      return { x: ((v.x + 1) / 2) * W - x0, y: ((1 - v.y) / 2) * H - y0 }
    })
    ;(window as unknown as { __out: unknown }).__out = { data: o.toDataURL('image/png'), w: o.width, h: o.height, box: [x0, y0, x1, y1].join(','), wheels, radius: rig.radius * zoom }
  })
  return null
}

if (q.get('what') === 'list') (window as unknown as { __out: unknown }).__out = CARS.map((c) => c.id)
else createRoot(document.getElementById('root')!).render(
  <Canvas orthographic gl={{ toneMapping: NeutralToneMapping, alpha: true, preserveDrawingBuffer: true }} dpr={1} camera={{ near: 1, far: 200 }}>
    <hemisphereLight args={[look.sky, look.ground, look.hemiIntensity]} />
    <directionalLight position={[-20, 40, 30]} intensity={look.sunIntensity} color={look.sun} />
    <SkyEnv />
    <Car />
  </Canvas>,
)
