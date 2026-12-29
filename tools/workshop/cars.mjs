// Sparkplug Customs, the build-your-own car workshop (Roblox only, Kegan's pick 2026-12-25).
//
// A player's build is one of these base cars (a body with one of its three roofs) with a front,
// a back and a hood of its own fitted on (tools/models/export.test.tsx draws each as a model of its
// own, "kit:<car>:front:<id>", "kit:<car>:back:<id>" and "kit:<car>:hood:<id>", and takes them off
// the base car's own drawing, so any front goes with any back and any hood). The engine, tyres and panels only change
// the numbers (src/shared/Workshop.luau), not the drawing.
//
// The base cars are drawn by the web game's own parametric car code: `body` is a body every
// player already knows, and `shape` (carLooks MODEL_SHAPE numbers, like the Ronin GT's or the
// Hyperion's) gives each roof its own cabin. tools/workshop/apply.mjs adds them to a checkout of
// the web game before it is converted, as pack + roll cars, so no shop, crate or roll offers them.

// Every base car starts with a clean back (the BACK step adds the wing, ducktail or light bar)
// and the body's own front.
export const CLEAN = { spoiler: false, wing: false, roofwing: false, ducktail: false, lightbar: false }

// The FRONT step: the body's own front plus three others, by the shape flags that draw them.
// Some bodies already draw one of these as their own (the pickup's round lamps, the wedge's and
// the super's slim ones), so those take the hidden lamps instead.
export const FRONTS = {
  stock: {},
  round: { lamps: 'round', grille: 'big' },
  slim: { lamps: 'strip', grille: 'none' },
  quad: { quad: true, grille: 'none' },
  hidden: { lamps: 'hidden' },
}
// The HOOD step: the body's own hood, or one of these.
export const HOODS = {
  flat: { bonnet: 'flat' },
  scoop: { bonnet: 'scoop' },
  vents: { bonnet: 'vents' },
  engine: { bonnet: 'engine' },
}
// The TWO-TONE step: what of the car the second colour is painted on. Drawn as thin pieces over the
// paint, like the racing stripes ("kit:<car>:tone:<id>").
export const TONES = {
  roof: { tone: 'roof' },
  stripes: { tone: 'stripes' },
  split: { tone: 'split' },
  hood: { tone: 'hood' },
}
// The BACK step.
export const BACKS = {
  clean: {},
  ducktail: { ducktail: true },
  lightbar: { lightbar: true },
  wing: { wing: true },
}

// The bodies, each with its three roofs (n, f, l), its three fronts besides its own, and the hood
// it comes with (`bonnet`: one of HOODS).
// `own` is the body's own proportions (Kegan 2026-12-26: the built cars must stand next to the best
// cars in the game): longer and lower than the everyday bodies, on smaller wheels that tuck under
// a straight shoulder, each with a cabin where its kind of car has it.
export const BODIES = [
  { key: 'hatch', body: 'hatch', bonnet: 'flat', fronts: ['round', 'slim', 'quad'],
    own: { len: 1.26, wid: 0.72, wheel: 0.129, lift: 0.075, body: 0.25, hood: 0.02, drop: 0.03, cabinLen: 0.8, cabinZ: -0.17, cabinH: 0.215, taper: 0.62, fastback: 0.34 },
    roofs: { n: {}, f: { cabinLen: 0.82, cabinZ: -0.18, taper: 0.46, fastback: 0.6 }, l: { cabinH: 0.165 } } },
  { key: 'pickup', body: 'truck', bonnet: 'flat', fronts: ['slim', 'quad', 'hidden'],
    own: { len: 1.6, wid: 0.8, wheel: 0.162, lift: 0.14, body: 0.28, hood: 0, drop: 0.02, cabinLen: 0.56, cabinZ: 0.1, cabinH: 0.24, taper: 0.66, fastback: 0.2 },
    roofs: { n: {}, f: { cabinLen: 0.74, cabinZ: 0.01, taper: 0.74 }, l: { cabinH: 0.185 } } },
  { key: 'coupe', body: 'coupe', bonnet: 'flat', fronts: ['round', 'slim', 'quad'],
    own: { len: 1.46, wid: 0.78, wheel: 0.132, lift: 0.06, body: 0.235, hood: 0.02, drop: 0.02, cabinLen: 0.76, cabinZ: -0.18, cabinH: 0.165, taper: 0.4, fastback: 0.54 },
    roofs: { n: {}, f: { cabinLen: 0.86, cabinZ: -0.23, taper: 0.38, fastback: 0.68 }, l: { cabinH: 0.13 } } },
  { key: 'roadster', body: 'roadster', bonnet: 'flat', fronts: ['round', 'slim', 'quad'],
    own: { len: 1.36, wid: 0.74, wheel: 0.129, lift: 0.06, body: 0.225, hood: 0.02, drop: 0.015, cabinLen: 0.46, cabinZ: -0.13, cabinH: 0.15 },
    roofs: { n: {}, f: { rollbar: true }, l: { open: false, cabinLen: 0.58, cabinZ: -0.17, cabinH: 0.145, taper: 0.46, fastback: 0.5 } } },
  { key: 'muscle', body: 'muscle', bonnet: 'scoop', fronts: ['round', 'slim', 'quad'],
    own: { len: 1.58, wid: 0.8, wheel: 0.143, lift: 0.07, body: 0.255, hood: 0.03, drop: 0.012, cabinLen: 0.68, cabinZ: -0.2, cabinH: 0.175, taper: 0.5, fastback: 0.5 },
    roofs: { n: {}, f: { cabinLen: 0.88, cabinZ: -0.3, taper: 0.4, fastback: 0.72 }, l: { cabinH: 0.135 } } },
  { key: 'rally', body: 'rally', bonnet: 'scoop', fronts: ['round', 'slim', 'quad'],
    own: { len: 1.36, wid: 0.76, wheel: 0.139, lift: 0.095, body: 0.25, hood: 0.02, drop: 0.03, cabinLen: 0.76, cabinZ: -0.13, cabinH: 0.205, taper: 0.56, fastback: 0.44 },
    roofs: { n: {}, f: { cabinLen: 0.86, cabinZ: -0.18, taper: 0.44, fastback: 0.64 }, l: { cabinH: 0.16 } } },
  { key: 'wedge', body: 'wedge', bonnet: 'vents', fronts: ['round', 'quad', 'hidden'],
    own: { len: 1.5, wid: 0.84, wheel: 0.132, lift: 0.05, body: 0.225, hood: 0, drop: 0, cabinLen: 0.84, cabinZ: -0.04, cabinH: 0.15, taper: 0.32, fastback: 0.52 },
    roofs: { n: {}, f: { cabinLen: 0.98, cabinZ: -0.11, taper: 0.32, fastback: 0.64 }, l: { cabinH: 0.12 } } },
  { key: 'super', body: 'super', bonnet: 'vents', fronts: ['round', 'quad', 'hidden'],
    own: { len: 1.48, wid: 0.84, wheel: 0.136, lift: 0.05, body: 0.235, hood: 0.02, drop: 0, cabinLen: 0.74, cabinZ: 0.02, cabinH: 0.16, taper: 0.36, fastback: 0.52 },
    roofs: { n: {}, f: { cabinLen: 0.92, cabinZ: -0.07, taper: 0.34, fastback: 0.66 }, l: { cabinH: 0.13 } } },
  { key: 'van', body: 'van', bonnet: 'flat', fronts: ['slim', 'quad', 'hidden'],
    own: { len: 1.52, wid: 0.8, wheel: 0.141, lift: 0.1, body: 0.3, hood: 0, drop: 0.02, cabinLen: 1.2, cabinZ: -0.135, cabinH: 0.27, taper: 0.82, fastback: 0.12, vee: false },
    roofs: { n: {}, f: { cabinH: 0.36, hightop: true }, l: { cabinH: 0.2 } } },
  { key: 'offroad', body: 'suv', bonnet: 'flat', fronts: ['slim', 'quad', 'hidden'],
    own: { len: 1.36, wid: 0.78, wheel: 0.186, lift: 0.2, body: 0.27, hood: 0, drop: 0.01, cabinLen: 0.8, cabinZ: -0.255, cabinH: 0.25, taper: 0.86, fastback: 0.14, spare: false },
    roofs: { n: {}, f: { rack: true }, l: { open: true, rollbar: true, cabinH: 0.2 } } },
  { key: 'hotrod', body: 'highboy', bonnet: 'engine', fronts: ['slim', 'quad', 'hidden'],
    own: { len: 1.4, wid: 0.8, wheel: 0.155, lift: 0.11, body: 0.24, hood: 0, drop: 0, cabinLen: 0.5, cabinZ: -0.16, cabinH: 0.2, taper: 0.8, fastback: 0.5, open: false },
    roofs: { n: {}, f: { open: true, cabinH: 0.17 }, l: { cabinH: 0.145 } } },
]

// The base cars: "cw_<body>_<roof>".
export const WORKSHOP_CARS = BODIES.flatMap((b) => Object.entries(b.roofs).map(([roof, shape]) => ({
  id: `cw_${b.key}_${roof}`,
  key: b.key,
  roof,
  body: b.body,
  shape: { ...CLEAN, ...b.own, ...shape },
  fronts: ['stock', ...b.fronts],
  backs: Object.keys(BACKS),
  hoods: Object.keys(HOODS),
  bonnet: b.bonnet,
  tones: Object.keys(TONES),
})))
