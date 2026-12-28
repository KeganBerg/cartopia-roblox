// More on the few cars that were the plainest up close (Roblox only, tools/coachwork): the ice cream
// truck, the parcel van, the monster truck, the open-wheel racer and the land-speed car. Each is
// placed by the numbers its own drawing uses (oddballCars.ts, formulaGeo, lancer.ts).
import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from './CarModel'
import { box3, tri } from './coach'
import { box, disc, honey, poly } from './exoticCars'
import { SIDES, beam, rbox, tube, type V3 } from './rollCars/kit'

const cyl = (r: number, h: number, seg = 16, r1 = r) => new CylinderGeometry(r, r1, h, seg)
const steps = (n: number) => Array.from({ length: n + 1 }, (_, i) => i / n)

// A van's nose and tail: lamp rims, a hood shut line with its latches, lit plates, hinges.
function van(k: Kit, o: { hw: number; front: number; hoodY: number; hoodZ: number; lampX: number; lampY: number; lampR: number; mid: number; top: number }) {
  const { hw, front, hoodY, hoodZ, lampX, lampY, lampR } = o
  for (const sd of SIDES) {
    // A deep chrome bucket and a ringed lens in each headlamp.
    k.add('chrome', cyl(lampR * 1.32, 0.016, 28, lampR * 1.42), [sd * lampX, lampY, front + 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(lampR * 1.1, 28), [sd * lampX, lampY, front + 0.0125])
    k.add('lamp', new SphereGeometry(lampR * 0.98, 24, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * lampX, lampY, front + 0.012], [Math.PI / 2, 0, 0], [1, 0.3, 1])
    k.add('chrome', new TorusGeometry(lampR * 0.45, 0.002, 5, 24), [sd * lampX, lampY, front + 0.0245])
    // The hood's shut line along its sides, and a rubber latch on each.
    k.add('black', box(0.003, 0.0035, front - hoodZ - 0.075), [sd * (hw + 0.0008), hoodY - 0.06, (front + hoodZ) / 2 - 0.025])
    k.add('black', rbox(0.01, 0.036, 0.016, 0.004), [sd * (hw + 0.003), hoodY - 0.06, front - 0.1])
    // A tow eye under the bumper, a mud flap behind each back wheel.
    k.add('chrome', new TorusGeometry(0.011, 0.004, 6, 16), [sd * 0.16, 0.158, front + 0.026], [0, Math.PI / 2, 0])
  }
  k.add('black', box(hw * 1.6, 0.003, 0.003), [0, hoodY - 0.055, front + 0.0008])
  // Rain gutters along the roof.
  for (const sd of SIDES) k.add('chrome', rbox(0.008, 0.008, o.top, 0.003), [sd * (hw + 0.004), 0.852, o.mid])
}

const EXTRAS: Record<string, (k: Kit) => void> = {
  scoops(k) {
    van(k, { hw: 0.37, front: 0.71, hoodY: 0.42, hoodZ: 0.46, lampX: 0.25, lampY: 0.32, lampR: 0.042, mid: -0.24, top: 0.82 })
    // The side below the stripes in pressed ribs, chrome trim over and under the stripes.
    for (const sd of SIDES) {
      for (const y of [0.336, 0.444]) k.add('chrome', rbox(0.006, 0.006, 1.14, 0.0025), [sd * 0.379, y, -0.12])
      for (let i = 0; i < 5; i++) k.add('paint', rbox(0.012, 0.012, 0.44, 0.005), [sd * 0.372, 0.22 + i * 0.021, -0.02])
      // Little bulbs all along under the roof's edge.
      for (let i = 0; i < 12; i++) k.add(i % 2 ? 'amber' : 'lamp', new SphereGeometry(0.0095, 10, 8), [sd * 0.378, 0.842, 0.18 - i * 0.076])
      k.add('chrome', rbox(0.02, 0.012, 0.16, 0.004), [sd * 0.378, 0.166, 0.32])
    }
    for (let i = 0; i < 8; i++) k.add(i % 2 ? 'amber' : 'lamp', new SphereGeometry(0.0095, 10, 8), [-0.28 + i * 0.08, 0.842, 0.226])
    // Sprinkles on the big scoop, a wafer stuck in it, and a drip of sauce round the top one.
    const c: V3 = [0, 1.15, -0.28]
    for (let i = 0; i < 22; i++) {
      const a = i * 2.4, u = 0.1 + 0.8 * ((i * 0.618) % 1), r = 0.0965
      k.add((['mint', 'tail', 'amber', 'cream'] as Part[])[i % 4], cyl(0.0035, 0.018, 6), [c[0] + Math.cos(a) * r * Math.sqrt(1 - u * u * 0.6), c[1] + r * u * 0.62, c[2] + Math.sin(a) * r * Math.sqrt(1 - u * u * 0.6)], [a, i, a * 2])
    }
    k.add('waffle', rbox(0.055, 0.15, 0.012, 0.004), [0.075, 1.29, -0.25], [0, 0.3, -0.45])
    for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; k.add('wood', new SphereGeometry(0.02, 12, 8), [Math.cos(a) * 0.052, 1.306 - (i % 2) * 0.012, -0.28 + Math.sin(a) * 0.052], [0, 0, 0], [1, 1.5, 1]) }
    k.add('wood', new SphereGeometry(0.058, 18, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, 1.3, -0.28], [0, 0, 0], [1, 0.62, 1])
  },
  courier(k) {
    van(k, { hw: 0.353, front: 0.68, hoodY: 0.42, hoodZ: 0.44, lampX: 0.24, lampY: 0.31, lampR: 0.04, mid: -0.13, top: 1.0 })
    honey(k, 0, 0.3, 0.6845, 0.28, 0.1, 0.008, 1)
    for (const sd of SIDES) {
      // The box's walls: pressed ribs, a rivet line under the roof, a step and a fuel door.
      // (Clear of the parcel picture, and of the open door on the kerb side.)
      for (const z of sd > 0 ? [-0.54, -0.6] : [0.06, -0.02, -0.1, -0.18, -0.54, -0.6]) k.add('paint', rbox(0.012, 0.36, 0.018, 0.005), [sd * 0.361, 0.62, z])
      for (let i = sd > 0 ? 8 : 0; i < 26; i++) k.add('dark', new SphereGeometry(0.0045, 6, 5), [sd * 0.3612, 0.832, 0.36 - i * 0.039])
      k.add('chrome', rbox(0.014, 0.008, sd > 0 ? 0.62 : 1.02, 0.003), [sd * 0.366, 0.385, sd > 0 ? -0.33 : -0.13])
    }
    // A roof hatch, an air vent and an aerial.
    k.add('dark', rbox(0.26, 0.02, 0.3, 0.008), [0, 0.908, -0.1]); k.add('black', rbox(0.2, 0.026, 0.06, 0.008), [0, 0.912, -0.42])
    k.add('black', cyl(0.0025, 0.2, 6), [-0.28, 1.0, 0.34])
  },
  crusher(k) {
    const deck = 0.7
    // Hood: its shut lines, two pins and a badge; a bug guard over the grille.
    for (const sd of SIDES) {
      k.add('black', box(0.0035, 0.002, 0.26), [sd * 0.27, deck + 0.1305, 0.48])
      k.add('chrome', cyl(0.011, 0.008, 16), [sd * 0.22, deck + 0.133, 0.6])
      // Door shut lines and handles, a step rail along the sill, rivets round the bed.
      for (const z of [0.325, -0.01]) k.add('black', box(0.003, 0.13, 0.0035), [sd * 0.3415, deck - 0.065, z])
      k.add('chrome', rbox(0.01, 0.012, 0.05, 0.004), [sd * 0.345, deck - 0.02, 0.05])
      tube(k, 'chrome', [[sd * 0.33, 0.57, 0.36], [sd * 0.385, 0.545, 0.32], [sd * 0.385, 0.545, 0.0], [sd * 0.33, 0.57, -0.04]], 0.013, 20, 8)
      for (let i = 0; i < 12; i++) k.add('chrome', new SphereGeometry(0.0055, 8, 6), [sd * 0.342, deck + 0.092, -0.09 - i * 0.047])
      k.add('chrome', rbox(0.046, 0.01, 0.6, 0.004), [sd * 0.32, deck + 0.114, -0.35])
      // Braided brake lines and a steering damper on each axle.
      for (const e of [1, -1]) tube(k, 'chrome', [[sd * 0.18, 0.5, e * 0.36], [sd * 0.22, 0.42, e * 0.42], [sd * 0.29, 0.34, e * 0.45]], 0.006, 12, 6)
    }
    k.add('black', box(0.55, 0.002, 0.0035), [0, deck + 0.1305, 0.61])
    // Six more lamps along the tube bumper's top, and a winch.
    for (const x of [-0.2, -0.07, 0.07, 0.2]) {
      k.add('black', cyl(0.03, 0.035, 20, 0.024), [x, deck - 0.1, 0.7], [Math.PI / 2, 0, 0])
      k.add('chrome', new TorusGeometry(0.0285, 0.004, 6, 22), [x, deck - 0.1, 0.718])
      k.add('lamp', new SphereGeometry(0.026, 18, 6, 0, Math.PI * 2, 0, Math.PI / 2), [x, deck - 0.1, 0.715], [Math.PI / 2, 0, 0], [1, 0.3, 1])
    }
    // Diff covers with their bolts.
    for (const e of [1, -1]) for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; k.add('chrome', new SphereGeometry(0.006, 8, 6), [Math.cos(a) * 0.05, 0.27 + Math.sin(a) * 0.05, e * (0.462 + 0.056)]) }
    // A spare lying in the bed.
    k.add('black', new TorusGeometry(0.1, 0.045, 10, 26), [0, deck + 0.05, -0.4], [Math.PI / 2, 0, 0]); k.add('chrome', cyl(0.066, 0.05, 20), [0, deck + 0.05, -0.4])
  },
  monoposto(k) {
    const f = 0.7 // (half its length, near enough: the wings stand at the ends)
    for (const sd of SIDES) {
      // The front wing: two more flaps over its plane, a curled foot on each endplate, turning vanes.
      for (const [i, y] of [0.077, 0.092].entries()) k.add(i ? 'black' : 'paint', rbox(0.2, 0.006, 0.05 - i * 0.012, 0.003), [sd * 0.18, y, f - 0.075 - i * 0.03], [0.42 + i * 0.2, 0, 0])
      k.add('paint', rbox(0.045, 0.006, 0.15, 0.003), [sd * 0.262, 0.036, f - 0.04])
      for (const dz of [0, 0.05]) k.add('black', rbox(0.004, 0.07, 0.07, 0.002), [sd * (0.115 + dz * 0.4), 0.115, 0.27 - dz], [0, sd * 0.35, 0])
      // The side pods: a black mouth with a lip, a fin in it, cooling gills and a floor under them.
      k.add('black', rbox(0.115, 0.075, 0.012, 0.012), [sd * 0.18, 0.15, 0.131]); k.add('paint', rbox(0.006, 0.07, 0.03, 0.002), [sd * 0.18, 0.15, 0.13])
      for (let i = 0; i < 5; i++) k.add('black', rbox(0.004, 0.042, 0.009, 0.002), [sd * 0.2455, 0.15, -0.1 - i * 0.03], [0.4, 0, 0])
      k.add('black', rbox(0.19, 0.01, 0.56, 0.004), [sd * 0.17, 0.077, -0.07])
      tube(k, 'black', [[sd * 0.26, 0.082, 0.2], [sd * 0.268, 0.1, 0.0], [sd * 0.262, 0.1, -0.33]], 0.004, 14, 6)
      // Mirrors on stalks, push-rods to the wheels, a brake duct inside each.
      tube(k, 'black', [[sd * 0.09, 0.225, 0.15], [sd * 0.13, 0.262, 0.155], [sd * 0.165, 0.272, 0.15]], 0.004, 10, 6)
      k.add('paint', rbox(0.055, 0.026, 0.022, 0.008), [sd * 0.18, 0.277, 0.15]); k.add('glass', box(0.045, 0.018, 0.003), [sd * 0.18, 0.277, 0.138])
      for (const e of [1, -1]) {
        beam(k, 'black', [sd * 0.09, 0.215, e * 0.4], [sd * 0.3, 0.12, e * 0.455], 0.009)
        beam(k, 'black', [sd * 0.08, 0.19, e * 0.4 + 0.07], [sd * 0.32, 0.19, e * 0.455], 0.009, 0.014)
      }
      // The rear wing's slots, and strakes under the tail.
      for (let i = 0; i < 3; i++) k.add('black', rbox(0.004, 0.006, 0.075, 0.002), [sd * 0.2735, 0.41 + i * 0.013, -f + 0.05])
      for (const x of [0.05, 0.11]) k.add('black', rbox(0.005, 0.055, 0.16, 0.002), [sd * x, 0.1, -f + 0.17], [0.2, 0, 0])
      // The number on the rear wing's ends.
      k.add('lamp', disc(0.036, 26), [sd * 0.2752, 0.365, -f + 0.045], [0, (sd * Math.PI) / 2, 0]); k.add('black', box(0.002, 0.038, 0.01), [sd * 0.2758, 0.365, -f + 0.045])
    }
    k.add('paint', rbox(0.01, 0.09, 0.3, 0.004), [0, 0.315, -0.42])
    // A tee camera, headrest, harness, a rain lamp and the dash's little screen.
    k.add('amber', rbox(0.075, 0.012, 0.026, 0.005), [0, 0.375, -0.17]); k.add('black', rbox(0.012, 0.02, 0.02, 0.003), [0, 0.364, -0.17])
    k.add('seat', rbox(0.15, 0.05, 0.05, 0.018), [0, 0.275, -0.075])
    k.add('black', rbox(0.27, 0.008, 0.18, 0.003), [0, 0.128, -f + 0.17], [0.2, 0, 0]); k.add('black', rbox(0.06, 0.05, 0.05, 0.004), [0, 0.13, -f + 0.04]); for (let i = 0; i < 3; i++) k.add('tail', rbox(0.045, 0.009, 0.006, 0.002), [0, 0.116 + i * 0.014, -f + 0.0125])
    k.add('chrome', new TorusGeometry(0.0135, 0.0025, 6, 20), [0, 0.158, 0.675]); // (its badge on the nose's tip)
    // A white band round the nose.
    k.add('lamp', cyl(0.0475, 0.02, 24, 0.0492), [0, 0.14, 0.56], [Math.PI / 2, 0, 0], [1.4, 1, 0.8])
  },
  lancer(k) {
    // Panel joints ringed with rivets round the fuselage, vents behind the cockpit, tow hook, decals.
    const w = (z: number) => { const P: [number, number, number, number][] = [[0.66, 0.075, 0.068, 0.23], [0.45, 0.115, 0.1, 0.235], [0.2, 0.14, 0.12, 0.24], [-0.1, 0.15, 0.13, 0.245], [-0.4, 0.14, 0.12, 0.25], [-0.65, 0.11, 0.095, 0.255], [-0.8, 0.075, 0.07, 0.26]]; const i = Math.max(1, P.findIndex((p) => p[0] <= z)), a = P[i - 1], b = P[i], t = (a[0] - z) / (a[0] - b[0]); return [1, 2, 3].map((n) => a[n] + (b[n] - a[n]) * t) }
    for (const z of [0.6, 0.38, -0.24, -0.5, -0.74]) {
      const [a, b, y] = w(z), at = (q: number, dz: number, o: number): V3 => [Math.cos(q) * (a + o), y + Math.sin(q) * (b + o), z + dz]
      tube(k, 'black', steps(36).map((t) => at(t * Math.PI * 2, 0, 0.0012)), 0.002, 48, 4)
      for (let i = 0; i < 20; i++) for (const dz of [0.012, -0.012]) k.add('chrome', new SphereGeometry(0.0032, 6, 5), at((i / 20) * Math.PI * 2, dz, 0.0015))
    }
    for (const sd of SIDES) {
      for (let i = 0; i < 5; i++) { const z = -0.29 - i * 0.034, [a, b, y] = w(z); k.add('black', rbox(0.006, 0.05, 0.013, 0.002), [sd * (a * 0.93 + 0.004), y + b * 0.36, z], [0, 0, sd * 0.42]) }
      for (const e of [1, -1]) {
        // A spat's access panel and its wheel nut, and a pin at each corner.
        const x = sd * (0.29 + 0.1235)
        k.add('black', new TorusGeometry(0.048, 0.0022, 4, 36), [x + sd * 0.002, 0.17, e * 0.5 + (e > 0 ? 0.03 : 0.08)], [0, Math.PI / 2, 0]); k.add('chrome', cyl(0.016, 0.008, 6), [x + sd * 0.001, 0.17, e * 0.5 + (e > 0 ? 0.03 : 0.08)], [0, 0, Math.PI / 2])
      }
      const [a, , y] = w(0.45); k.add('tail', poly([[-0.09, -0.012], [0.09, 0], [-0.09, 0.012]].map(([p, q]) => [-sd * p, q]) as [number, number][]), [sd * (a + 0.0045), y, 0.45], [0, (sd * Math.PI) / 2, 0])
    }
    k.add('chrome', new TorusGeometry(0.014, 0.004, 6, 16), [0, 0.185, -0.85], [0, Math.PI / 2, 0])
  },
}


// Pieces that stood clear of the car they're on (found by measuring every one against the rest):
// the bracket each wants, from the piece to the body, [part, from, to, thick]. x mirrored when `both`.
type Mount = [Part, V3, V3, number, 'both'?]
const MOUNTS: Record<string, Mount[]> = {
  courier: [['black', [0.375, 0.64, 0.432], [0.33, 0.64, 0.405], 0.012]],
  dunerunner: [['black', [0.36, 0.2, -0.6], [0.43, 0.185, -0.672], 0.014, 'both']],
  dustdevil: [['black', [0.195, 0.53, -0.476], [0.182, 0.5, -0.45], 0.022, 'both']],
  goldrush: [['black', [0.0, 0.575, -0.262], [0.0, 0.597, -0.25], 0.014]],
  gusher: [['black', [0.08, 0.28, -0.822], [0.115, 0.297, -0.795], 0.012, 'both'], ['chrome', [0.42, 0.545, -0.165], [0.36, 0.525, -0.16], 0.01, 'both'], ['chrome', [0.42, 0.545, -0.135], [0.36, 0.52, -0.13], 0.01, 'both'], ['black', [0.405, 0.42, -0.05], [0.37, 0.42, -0.05], 0.03]],
  ironjaw: [['black', [0, 0.59, -0.19], [0, 0.53, -0.198], 0.016]],
  keibox: [['black', [0, 0.24, -0.505], [0, 0.29, -0.5], 0.03]],
  magnate: [['black', [0.383, 0.4, -0.72], [0.335, 0.4, -0.72], 0.02, 'both']],
  nocturne: [['black', [0.197, 0.085, -0.73], [0.195, 0.084, -0.69], 0.014, 'both']],
  paradox: [['black', [0.17, 0.08, -0.69], [0.165, 0.12, -0.665], 0.02, 'both'], ['black', [0.22, 0.355, -0.69], [0.235, 0.28, -0.68], 0.018, 'both']],
  parcelrocket: [['black', [0.41, 0.462, 0.472], [0.39, 0.415, 0.478], 0.014, 'both']],
  pdcruiser: [['black', [0.392, 0.43, 0.238], [0.375, 0.395, 0.232], 0.014, 'both']],
  phantasm: [['chrome', [0.2, 0.12, -0.88], [0.2, 0.17, -0.79], 0.014, 'both']],
  spindrift: [['black', [0.39, 0.15, -0.638], [0.385, 0.16, -0.59], 0.014, 'both']],
  starseeker: [['chrome', [0.158, 0.36, -0.675], [0.145, 0.345, -0.635], 0.014, 'both'], ['chrome', [0, 0.345, -0.605], [0, 0.34, -0.55], 0.014]],
  sunscale: [['black', [0.145, 0.45, -0.685], [0.15, 0.4, -0.625], 0.018, 'both']],
  'bike:baron': [['chrome', [0.075, 0.19, 0.22], [0.1, 0.225, 0.19], 0.012], ['chrome', [-0.075, 0.19, 0.22], [-0.1, 0.225, 0.19], 0.012]],
  'svc:garbage': [['black', [0.27, 0.22, -0.86], [0.26, 0.232, -0.79], 0.03, 'both'], ['black', [0.39, 0.22, -0.86], [0.38, 0.232, -0.79], 0.03, 'both']],
  'svc:milkvan55': [['black', [0.2, 0.15, 0.72], [0.2, 0.17, 0.66], 0.03, 'both']],
  'svc:truck55': [['black', [0.33, 0.2, 0.04], [0.33, 0.2, 0.12], 0.03, 'both'], ['black', [0.33, 0.27, 0.02], [0.33, 0.27, 0.09], 0.03, 'both'], ['black', [0.33, 0.28, -0.985], [0.32, 0.215, -0.97], 0.02, 'both'], ['black', [0.17, 0.215, -0.94], [0.17, 0.26, -0.85], 0.04, 'both']],
  tusker: [['black', [0.212, 0.415, 0.768], [0.18, 0.395, 0.715], 0.01, 'both']],
}
// Bits that lay on a fender the car no longer has: gone. [low corner, high corner], x mirrored.
const GONE: Record<string, [V3, V3][]> = {
  sturm: [[[0.385, 0.34, 0.23], [0.45, 0.37, 0.32]]],
  basilisk: [[[0.36, 0.18, 0.66], [0.46, 0.31, 0.73]]],
  gusher: [[[0.415, 0.4, -0.27], [0.435, 0.44, -0.23]]],
  masquerade: [[[0.41, 0.08, -0.35], [0.47, 0.28, -0.29]], [[0.41, 0.08, -0.66], [0.47, 0.28, -0.6]], [[0.41, 0.08, 0.6], [0.47, 0.28, 0.66]], [[0.41, 0.08, 0.29], [0.47, 0.28, 0.35]]],
  keibox: [[[-0.06, 0.06, -0.39], [0.06, 0.19, -0.27]]],
}

export function extras(k: Kit, id: string) {
  EXTRAS[id]?.(k)
  for (const [lo, hi] of GONE[id] ?? []) for (const [part, list] of k.parts) {
    const left = list.filter((g) => {
      const b = box3(tri(g))
      return ![1, -1].some((s) => { const x = s > 0 ? [b.lo[0], b.hi[0]] : [-b.hi[0], -b.lo[0]]; return x[0] > lo[0] && x[1] < hi[0] && b.lo[1] > lo[1] && b.hi[1] < hi[1] && b.lo[2] > lo[2] && b.hi[2] < hi[2] })
    })
    if (left.length) k.parts.set(part, left); else k.parts.delete(part)
  }
  for (const [part, a, b, w, both] of MOUNTS[id] ?? []) for (const s of both ? [1, -1] : [1]) beam(k, part, [a[0] * s, a[1], a[2]], [b[0] * s, b[1], b[2]], w)
}
