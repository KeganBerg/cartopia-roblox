// Cars modelled in Blender (Roblox only: tools/coachwork/blend draws them, tools/coachwork/bodies holds
// what it drew). A piece named `part@slot` gives way to the garage mod in that slot.
import { BufferGeometry, Float32BufferAttribute } from 'three'
import type { Kit, Part } from './CarModel'
import type { ExoticFit, ExoticHelpers } from './exoticCars'
import { cabin } from './rollCars/kit'
import { TOPS } from './workshopSeat'
import { tops } from './coach'

export type Blended = { parts: Record<string, { p: number[]; n: number[] }>; wz: number; r: number; seat: { seatY: number; seatZ: number; dashZ: number; dashY: number; x: number }; back: number }

export function blendedGeo(id: string, B: Blended) {
  return (k: Kit, fit: ExoticFit, h: ExoticHelpers) => {
    for (const [name, { p, n }] of Object.entries(B.parts)) {
      const [part, slot] = name.split('@')
      if (slot && (fit as Record<string, unknown>)[slot]) continue
      const g = new BufferGeometry()
      g.setAttribute('position', new Float32BufferAttribute(p, 3))
      g.setAttribute('normal', new Float32BufferAttribute(n, 3))
      g.setAttribute('uv', new Float32BufferAttribute(new Array((p.length / 3) * 2).fill(0), 2))
      k.add(part as Part, g)
    }
    const top = tops(k as never)
    TOPS[id] = { y: (x, z) => top(x, z), back: B.back, r: B.r }
    cabin(k, h, B.seat)
  }
}
