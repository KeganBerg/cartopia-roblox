// Sparkplug Customs, the build-your-own car workshop (Roblox only, Kegan's pick 2026-12-25).
//
// A player's build is one of these base cars (a body with one of its three roofs) with a front
// and a back of its own fitted on (tools/models/export.test.tsx draws each front and back as a
// model of its own, "kit:<car>:front:<id>" / "kit:<car>:back:<id>", and takes them off the base
// car's own drawing, so any front goes with any back). The engine, tyres and panels only change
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
// The BACK step.
export const BACKS = {
  clean: {},
  ducktail: { ducktail: true },
  lightbar: { lightbar: true },
  wing: { wing: true },
}

// The eight bodies, each with its three roofs (n, f, l) and its three fronts besides its own.
export const BODIES = [
  { key: 'hatch', body: 'hatch', fronts: ['round', 'slim', 'quad'],
    roofs: { n: {}, f: { cabinLen: 0.72, taper: 0.6, fastback: 0.88 }, l: { cabinH: 0.18, taper: 0.72 } } },
  { key: 'pickup', body: 'truck', fronts: ['slim', 'quad', 'hidden'],
    roofs: { n: {}, f: { cabinLen: 0.64, cabinZ: 0.13 }, l: { cabinH: 0.23, taper: 0.78 } } },
  { key: 'coupe', body: 'coupe', fronts: ['round', 'slim', 'quad'],
    roofs: { n: {}, f: { cabinLen: 0.64, cabinZ: -0.12, taper: 0.5, fastback: 0.9 }, l: { cabinH: 0.14, taper: 0.5 } } },
  { key: 'roadster', body: 'roadster', fronts: ['round', 'slim', 'quad'],
    roofs: { n: {}, f: { rollbar: true }, l: { open: false, cabinLen: 0.46, cabinH: 0.14, taper: 0.62, fastback: 0.78 } } },
  { key: 'muscle', body: 'muscle', fronts: ['round', 'slim', 'quad'],
    roofs: { n: {}, f: { cabinLen: 0.64, cabinZ: -0.12, taper: 0.6, fastback: 0.9 }, l: { cabinH: 0.15, taper: 0.62 } } },
  { key: 'rally', body: 'rally', fronts: ['round', 'slim', 'quad'],
    roofs: { n: {}, f: { cabinLen: 0.68, taper: 0.56, fastback: 0.88 }, l: { cabinH: 0.18, taper: 0.64 } } },
  { key: 'wedge', body: 'wedge', fronts: ['round', 'quad', 'hidden'],
    roofs: {
      n: { body: 0.18, cabinZ: -0.07, cabinLen: 0.5, cabinH: 0.17, taper: 0.56, fastback: 0.6, drop: 0, nose: 0.1 },
      f: { body: 0.17, cabinZ: -0.04, cabinLen: 0.62, cabinH: 0.15, taper: 0.55, fastback: 0.78, drop: 0.02, nose: 0.06 },
      l: { body: 0.18, cabinZ: -0.06, cabinLen: 0.5, cabinH: 0.14, taper: 0.4, fastback: 0.55, drop: 0, nose: 0.08 },
    } },
  { key: 'super', body: 'super', fronts: ['round', 'quad', 'hidden'],
    roofs: {
      n: { body: 0.21, cabinZ: -0.03, cabinLen: 0.48, cabinH: 0.15, taper: 0.46, fastback: 0.62, hood: 0.02, drop: 0.055, nose: 0.1 },
      f: { body: 0.19, cabinZ: -0.03, cabinLen: 0.58, cabinH: 0.14, taper: 0.58, fastback: 0.78, drop: 0.02, nose: 0.06 },
      l: { body: 0.19, cabinZ: -0.06, cabinLen: 0.5, cabinH: 0.14, taper: 0.4, fastback: 0.55, hood: 0.02, drop: 0.03, nose: 0.07 },
    } },
]

// The base cars: "cw_<body>_<roof>".
export const WORKSHOP_CARS = BODIES.flatMap((b) => Object.entries(b.roofs).map(([roof, shape]) => ({
  id: `cw_${b.key}_${roof}`,
  key: b.key,
  roof,
  body: b.body,
  shape: { ...CLEAN, ...shape },
  fronts: ['stock', ...b.fronts],
  backs: Object.keys(BACKS),
})))
