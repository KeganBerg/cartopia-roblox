// The everyday, dealer and prize cars that used the web game's plain box body, on the workshop's
// lofted bodies (Kegan 2026-12-28: every car halfway to a set of realistic ones, "if you do a few all
// need to be updated to the standard"). A row is a car's proportions and character; its own pieces
// (racks, roundels, wings) are in geo/everyday.ts. Ids, names, prices and numbers stay as they are.
//   body: the car's body in the web game's data; base, key: the workshop body it's drawn on.
import { BODIES } from './cars.mjs'

// None of the box bodies' own flags carry over.
const OFF = Object.fromEntries(['spoiler', 'wing', 'roofwing', 'ducktail', 'lightbar', 'round', 'wood', 'fins', 'scoop', 'quad', 'flares', 'vee', 'spare', 'ornament', 'bus', 'dog', 'frog', 'bubbles', 'lmp', 'open', 'bed', 'armor', 'rollbar'].map((f) => [f, false]))
const car = (id, body, key, shape, style = {}) => {
  const b = BODIES.find((q) => q.key === (key === 'wagon' ? 'offroad' : key))
  return { id, body, key, base: b.body, style, shape: { ...OFF, inset: 0, bonnet: 'flat', ...(key === 'pickup' && { bed: true }), ...(key === 'roadster' && { open: true }), ...b.own, ...shape } }
}
// Side windows all the way back between painted posts, and a wide back window.
const WAGON = { post: 0.9, posts: [0.34, 0.62], rear: [{ u: [-0.8, 0.8], v: [0.2, 0.82] }] }
const CAMPER = { post: 0.34, windows: [{ z: [0.38, 0.61], v: [0.26, 0.82] }, { z: [0.67, 0.9], v: [0.26, 0.82] }], rear: [{ u: [-0.8, 0.8], v: [0.26, 0.82] }] }
const BUS = { post: 0.24, windows: Array.from({ length: 7 }, (_, i) => ({ z: [0.27 + i * 0.099, 0.348 + i * 0.099], v: [0.24, 0.8] })), rear: [{ u: [-0.86, -0.36], v: [0.28, 0.8] }, { u: [-0.26, 0.26], v: [0.28, 0.8] }, { u: [0.36, 0.86], v: [0.28, 0.8] }] }

export const EVERYDAY_CARS = [
  // Small cars.
  car('pip', 'compact', 'hatch', { len: 1.16, wid: 0.7, wheel: 0.124, body: 0.265, cabinLen: 0.76, cabinZ: -0.12, cabinH: 0.235, taper: 0.66, fastback: 0.3, lamps: 'round', grille: 'small' }, { nose: 0.76, plan: 0.13, round: 0.1, haunch: 0.016, tails: 'round' }),
  car('bug', 'bubble', 'hatch', { len: 1.2, wid: 0.72, wheel: 0.129, body: 0.27, drop: 0.045, cabinLen: 0.78, cabinZ: -0.08, cabinH: 0.23, taper: 0.46, fastback: 0.44, lamps: 'round', grille: 'none' }, { nose: 0.6, tail: 0.62, endW: 0.7, plan: 0.22, haunch: 0.04, pinch: 0.004, fall: 0.06, round: 0.15, pillar: 0.12, tails: 'round', chrome: true, arc: 0.9 }),
  car('hotshot', 'hatch', 'hatch', { len: 1.3, wid: 0.76, wheel: 0.134, cabinLen: 0.84, cabinZ: -0.18, taper: 0.6, fastback: 0.32, roofwing: true, grille: 'small' }, { nose: 0.8, plan: 0.06, haunch: 0.022, round: 0.05, fall: 0.025, crisp: true, lamps: 'square', tails: 'block', skirts: true }),
  // Family cars.
  car('civic', 'sedan', 'coupe', { len: 1.46, wid: 0.76, body: 0.25, lift: 0.07, cabinLen: 0.88, cabinZ: -0.1, cabinH: 0.19, taper: 0.5, fastback: 0.42 }, { nose: 0.7, tail: 0.92, endW: 0.88, plan: 0.09, haunch: 0.012, fall: 0.035, round: 0.06, roof: 0.4, pillar: 0.16, four: true, skirts: false }),
  car('kreis', 'sedan', 'muscle', { len: 1.48, wid: 0.78, wheel: 0.139, body: 0.25, lift: 0.06, hood: 0.01, cabinLen: 0.82, cabinZ: -0.12, cabinH: 0.185, taper: 0.56, fastback: 0.36, quad: true, grille: 'small' }, { nose: 0.9, haunch: 0.022, roof: 0.4, pillar: 0.15, chrome: false, skirts: true, tails: 'block', four: true }),
  car('current', 'ev', 'coupe', { len: 1.5, wid: 0.8, wheel: 0.138, body: 0.25, lift: 0.065, hood: 0, cabinLen: 1.06, cabinZ: -0.07, cabinH: 0.185, taper: 0.4, fastback: 0.46, lamps: 'strip', grille: 'none', lightbar: true }, { nose: 0.7, tail: 0.95, plan: 0.13, round: 0.09, haunch: 0.018, roof: 0.4, pillar: 0.2, four: true, arc: 0.45 }),
  car('salon', 'luxury', 'muscle', { len: 1.72, wid: 0.82, wheel: 0.145, body: 0.285, lift: 0.08, hood: 0, cabinLen: 0.9, cabinZ: -0.2, cabinH: 0.195, taper: 0.58, fastback: 0.34, lamps: 'round', grille: 'none' }, { nose: 0.95, tail: 0.95, haunch: 0.01, roof: 0.4, pillar: 0.17, tails: 'tall', four: true }),
  car('woodie', 'wagon', 'wagon', { len: 1.6, wid: 0.78, wheel: 0.139, body: 0.26, lift: 0.085, cabinLen: 1.12, cabinZ: -0.2, cabinH: 0.215, taper: 0.8, fastback: 0.16, lamps: 'round', grille: 'big' }, { nose: 0.86, plan: 0.07, haunch: 0.014, round: 0.06, chrome: true, four: true, cab: WAGON }),
  car('cruiser', 'classic', 'muscle', { len: 1.76, wid: 0.82, wheel: 0.141, body: 0.27, lift: 0.08, cabinLen: 0.78, cabinZ: -0.12, cabinH: 0.185, taper: 0.56, fastback: 0.44, quad: true, grille: 'big' }, { nose: 0.86, tail: 0.9, plan: 0.07, round: 0.07, haunch: 0.008, crisp: false, pillar: 0.12, tails: 'round' }),
  // Trucks, vans and off-roaders.
  car('trail', 'truck', 'pickup', { grille: 'big' }, { lamps: 'square', tails: 'tall' }),
  car('hauler', 'truck', 'pickup', { len: 1.5, wid: 0.78, wheel: 0.158, body: 0.29, cabinLen: 0.5, cabinZ: 0.08, cabinH: 0.25, taper: 0.62, grille: 'big' }, { nose: 0.84, plan: 0.13, endW: 0.86, haunch: 0.034, fall: 0.03, round: 0.11, crisp: false, lamps: 'round', tails: 'round' }),
  car('stomper', 'truck', 'pickup', { len: 1.62, wid: 0.82, wheel: 0.186, lift: 0.2, hood: 0.02, cabinLen: 0.74, cabinZ: 0.02, cabinH: 0.23, taper: 0.72, lamps: 'strip', grille: 'small' }, { nose: 0.95, haunch: 0.02, chrome: false }),
  car('camper', 'van', 'van', { lamps: 'round', grille: 'none' }, { plan: 0.08, round: 0.07, cab: CAMPER }),
  car('shaggy', 'dogvan', 'van', { len: 1.46, cabinLen: 1.14, cabinZ: -0.13, cabinH: 0.28, lamps: 'round', grille: 'none' }, { plan: 0.09, round: 0.08 }),
  car('schoolbus', 'bus', 'van', { len: 1.96, wid: 0.86, wheel: 0.158, body: 0.33, lift: 0.13, drop: 0.05, cabinLen: 1.5, cabinZ: -0.2, cabinH: 0.33, taper: 0.93, fastback: 0.1, lamps: 'round', grille: 'big' }, { nose: 0.86, plan: 0.07, round: 0.06, roof: 0.46, cab: BUS }),
  car('buggy', 'offroad', 'offroad', { len: 1.2, wid: 0.74, wheel: 0.177, body: 0.22, lift: 0.19, cabinLen: 0.56, cabinZ: -0.16, cabinH: 0.18, open: true, rollbar: true, lamps: 'round', grille: 'none' }, { nose: 0.72, plan: 0.12, round: 0.1, fall: 0.03, haunch: 0.012 }),
  // Open cars.
  car('miata', 'roadster', 'roadster', { lamps: 'hidden', grille: 'none' }, { nose: 0.66, chrome: false, skirts: true }),
  car('speedster', 'roadster', 'roadster', { len: 1.42, cabinZ: -0.16, cabinLen: 0.42, cabinH: 0.12, grille: 'small' }, { nose: 0.56, tail: 0.7, endW: 0.68, plan: 0.2, haunch: 0.036, pinch: 0.014, round: 0.13 }),
  // Muscle.
  car('stallion', 'muscle', 'muscle', { len: 1.58, cabinLen: 0.86, cabinZ: -0.26, taper: 0.44, fastback: 0.66, bonnet: 'scoop', lamps: 'round', grille: 'big', tailWing: true }, { nose: 0.88, haunch: 0.02 }),
  car('bandit', 'muscle', 'muscle', { body: 0.25, len: 1.6, wid: 0.82, cabinLen: 0.7, cabinZ: -0.3, cabinH: 0.16, taper: 0.42, fastback: 0.36, bonnet: 'scoop', quad: true, grille: 'none', ducktail: true, tailWing: true }, { nose: 0.7, plan: 0.09, fall: 0.03, round: 0.07, haunch: 0.026, chrome: false, skirts: true }),
  car('rattler', 'muscle', 'muscle', { len: 1.56, wid: 0.82, wheel: 0.145, body: 0.24, cabinLen: 0.84, cabinZ: -0.31, cabinH: 0.168, taper: 0.38, fastback: 0.72, lamps: 'round', grille: 'small', ducktail: true, tailWing: true }, { nose: 0.7, endW: 0.84, plan: 0.13, haunch: 0.036, pinch: 0.014, fall: 0.045, round: 0.1, crisp: false, tails: 'round', chrome: false }),
  car('hellcat', 'widebody', 'muscle', { len: 1.62, wid: 0.86, wheel: 0.153, body: 0.29, cabinLen: 0.86, cabinZ: -0.2, cabinH: 0.198, taper: 0.46, fastback: 0.36, bonnet: 'scoop', quad: true, grille: 'small', ducktail: true, lightbar: true }, { nose: 0.86, haunch: 0.024, chrome: false, skirts: true }),
  // Coupes and sports cars.
  car('gtr', 'coupe', 'coupe', { len: 1.5, wid: 0.82, wheel: 0.141, body: 0.25, cabinLen: 0.76, cabinZ: -0.16, cabinH: 0.175, taper: 0.46, fastback: 0.48, grille: 'small' }, { nose: 0.82, tail: 0.96, endW: 0.92, plan: 0.06, haunch: 0.026, fall: 0.022, round: 0.04, crisp: true, tails: 'round' }),
  car('vette', 'sports', 'coupe', { len: 1.54, wid: 0.82, wheel: 0.138, body: 0.235, cabinLen: 0.74, cabinZ: -0.27, cabinH: 0.15, taper: 0.38, fastback: 0.6, lamps: 'hidden', grille: 'none', wing: true, tailWing: true }, { nose: 0.52, tail: 0.94, plan: 0.12, haunch: 0.034, pinch: 0.02, fall: 0.07, round: 0.06, tails: 'round' }),
  car('gullwing', 'coupe', 'coupe', { len: 1.6, wid: 0.8, wheel: 0.139, body: 0.245, cabinLen: 0.6, cabinZ: -0.34, cabinH: 0.175, taper: 0.44, fastback: 0.6, lamps: 'round', grille: 'big' }, { nose: 0.72, tail: 0.6, endW: 0.76, plan: 0.17, haunch: 0.026, round: 0.13, fall: 0.03, tails: 'round', chrome: true, skirts: false, arc: 0.4 }),
  car('bergmeister', 'rearengine', 'coupe', { len: 1.4, wid: 0.8, wheel: 0.138, body: 0.235, cabinLen: 0.88, cabinZ: -0.13, cabinH: 0.175, taper: 0.36, fastback: 0.7, lamps: 'round', grille: 'none', ducktail: true, lightbar: true, tailWing: true }, { nose: 0.54, tail: 0.76, endW: 0.76, plan: 0.18, haunch: 0.04, pinch: 0.008, fall: 0.075, round: 0.12, pillar: 0.16, arc: 0.5 }),
  car('cottonmouth', 'longnose', 'coupe', { len: 1.64, wid: 0.86, wheel: 0.147, body: 0.24, cabinLen: 0.68, cabinZ: -0.32, cabinH: 0.15, taper: 0.4, fastback: 0.6, bonnet: 'vents', ducktail: true, grille: 'small', tailWing: true }, { nose: 0.6, tail: 0.88, plan: 0.15, haunch: 0.04, pinch: 0.024, fall: 0.06, round: 0.1, tails: 'round' }),
  car('rally', 'rally', 'rally', { grille: 'small', bonnet: 'vents', wing: true, tailWing: true }, { four: true }),
  // Supercars.
  car('lambo', 'wedge', 'wedge', { lamps: 'hidden', wing: true, tailWing: true }, {}),
  car('nightfall', 'wedge', 'wedge', { len: 1.56, wid: 0.86, cabinLen: 1, cabinZ: -0.13, cabinH: 0.135, fastback: 0.68, ducktail: true, lightbar: true, tailWing: true }, { nose: 0.34, haunch: 0.022, fall: 0.12, tails: 'strip' }),
  car('hyper', 'super', 'super', { body: 0.225, len: 1.5, cabinH: 0.128, cabinLen: 0.92, cabinZ: -0.07, taper: 0.34, fastback: 0.66, ducktail: true, tailWing: true }, { haunch: 0.036, lamps: 'swept', round: 0.07, tails: 'round' }),
  car('lemans', 'super', 'super', { len: 1.54, wid: 0.84, body: 0.235, cabinLen: 0.74, cabinZ: -0.06, cabinH: 0.13, taper: 0.4, fastback: 0.5, lamps: 'round', grille: 'none', tailWing: true }, { nose: 0.52, haunch: 0.04, plan: 0.12, round: 0.07, tails: 'round', hoodVents: false }),
  car('ringmeister', 'super', 'super', { len: 1.4, cabinLen: 0.9, cabinZ: -0.1, cabinH: 0.178, taper: 0.42, fastback: 0.8 }, { nose: 0.62, endW: 0.86, plan: 0.09, haunch: 0.02, fall: 0.05, lamps: 'swept', crisp: true, tails: 'strip', hoodVents: false }),
  car('sovereign', 'super', 'super', { len: 1.62, wid: 0.88, wheel: 0.143, body: 0.26, cabinLen: 0.74, cabinZ: 0.02, cabinH: 0.165, taper: 0.36, fastback: 0.56, lightbar: true, tailWing: true }, { nose: 0.6, haunch: 0.03, pinch: 0.022, plan: 0.16, fall: 0.06, round: 0.08, lamps: 'swept', hoodVents: false }),
  car('zenith', 'super', 'super', { len: 1.58, wid: 0.86, body: 0.22, cabinLen: 0.74, cabinZ: 0.09, cabinH: 0.14, taper: 0.32, fastback: 0.5, tailWing: true }, { nose: 0.38, haunch: 0.034, pinch: 0.026, fall: 0.1, lamps: 'blade', tails: 'strip' }),
  // The roaming car nobody can catch (tools/rollcars/cars.mjs, shared/Breakaway), a muscle car underneath.
  car('breakaway', 'breakaway', 'muscle', { len: 1.7, wid: 0.87, wheel: 0.146, lift: 0.06, body: 0.288, cabinLen: 0.84, cabinZ: -0.33, cabinH: 0.142, taper: 0.4, fastback: 0.64, lamps: 'none', grille: 'none', ducktail: true, tailWing: true }, { nose: 0.86, tail: 0.95, endW: 0.94, plan: 0.06, haunch: 0.03, pinch: 0.012, fall: 0.012, round: 0.04, chrome: false, lamps: 'none', tails: 'none' }),
  car('raiden', 'prototype', 'super', { len: 1.68, wid: 0.88, wheel: 0.139, body: 0.2, lift: 0.045, cabinLen: 0.56, cabinZ: 0.12, cabinH: 0.128, taper: 0.32, fastback: 0.52, tailWing: true }, { nose: 0.4, tail: 0.86, haunch: 0.05, pinch: 0.03, plan: 0.12, fall: 0.07, lamps: 'blade', tails: 'strip', hoodVents: false }),
]
