// The rare cars redrawn on the workshop's bodies (geo/rares.ts): each one's own proportions, over
// its parametric body's (its id, body, price and numbers stay as they are).
import { BODIES, CLEAN } from './cars.mjs'

// (tailWing: garage wings go on the tail, though the fastback's glass runs nearly to it.)
const from = (key) => ({ ...CLEAN, ...BODIES.find((b) => b.key === key).own })
export const RARE_CARS = [
  { id: 'kitsune', body: 'coupe', shape: { ...from('coupe'), len: 1.44, lift: 0.052, body: 0.225, cabinLen: 0.84, cabinZ: -0.2, cabinH: 0.15, taper: 0.4, fastback: 0.66, wheel: 0.136, lamps: 'strip', grille: 'none', ducktail: true, tailWing: true } },
  { id: 'charger', body: 'muscle', shape: { ...from('muscle'), len: 1.64, wid: 0.82, body: 0.262, cabinLen: 0.84, cabinZ: -0.28, cabinH: 0.155, taper: 0.42, fastback: 0.68, scoop: false, bonnet: 'flat', lamps: 'hidden', lightbar: true, tailWing: true } },
  { id: 'ridgeback', body: 'suv', shape: { ...from('offroad'), rack: true, lift: 0.22, wheel: 0.196, cabinH: 0.24 } },
  { id: 'wraith', body: 'wedge', shape: { ...from('wedge'), len: 1.54, wid: 0.86, lift: 0.042, body: 0.215, cabinLen: 0.8, cabinZ: 0.0, cabinH: 0.145, taper: 0.3, fastback: 0.56, wheel: 0.138 } },
]
