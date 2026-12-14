// Appended by tools/wheelfit/dump.mjs after export.test.tsx's mocks (everything above its `it`):
// draws each car with its front wheels turned by each angle in WF_ANGLES (radians) and writes
// every mesh in world space to <WF_OUT>/<car>@<angle>.json for tools/wheelfit/shot.mjs.
import type { WheelRig } from './scene/CarModel'

it('dumps turned wheels', async () => {
  const { CarModel } = await import('./scene/CarModel')
  const { isBike } = await import('./game/data')
  const angles = (process.env.WF_ANGLES ?? '0,0.209').split(',').map(Number)
  const only = process.env.WF_CARS?.split(',')
  const mods = process.env.WF_MODS?.split(',') ?? null
  const dir = process.env.WF_OUT ?? '/tmp/wheelfit'
  mkdirSync(dir, { recursive: true })
  for (const c of CARS) {
    if (isBike(c.body) || (only && !only.includes(c.id))) continue
    const rig: WheelRig = { steer: [], spin: [], radius: 0, base: 0 }
    const paint = process.env.WF_PAINT ?? c.colors[0]
    const r = await ReactThreeTestRenderer.create(<CarModel body={c.body} model={c.id} color={paint} rig={rig} mods={mods} />)
    const root = r.scene.instance as Object3D
    const wheel = new Set<Object3D>()
    for (const g of rig.spin) g?.traverse((o) => void wheel.add(o))
    if (!wheel.size) {
      await r.unmount()
      continue
    }
    for (const a of angles) {
      for (const g of rig.steer) if (g) g.rotation.y = a
      root.updateMatrixWorld(true)
      const meshes: { p: number[]; c: string; w: boolean }[] = []
      root.traverse((o) => {
        const m = o as Mesh
        if (!m.isMesh || !m.visible || (m as InstancedMesh).isInstancedMesh) return
        const g = m.geometry.index ? m.geometry.toNonIndexed() : m.geometry
        const pos = g.getAttribute('position')
        const p: number[] = []
        const v = new Vector3()
        for (let k = 0; k < pos.count; k++) {
          v.fromBufferAttribute(pos, k).applyMatrix4(m.matrixWorld)
          p.push(+v.x.toFixed(4), +v.y.toFixed(4), +v.z.toFixed(4))
        }
        const mt = (Array.isArray(m.material) ? m.material[0] : m.material) as MeshStandardMaterial
        meshes.push({ p, c: '#' + (mt?.color?.getHexString() ?? '888888'), w: wheel.has(o) })
      })
      writeFileSync(join(dir, `${c.id}@${a}.json`), JSON.stringify(meshes))
    }
    await r.unmount()
  }
}, 1800000)
