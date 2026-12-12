// Roblox-only proportions for cars that share a body, so each reads as its own car in the
// Collection. The web's own drawing (CarModel.tsx's parametric body, its lamps, grilles and
// trims) is kept: only the Shape numbers and feature flags that carLooks.ts already uses change.
// Ids, bodies, len/wid/wheel and stats are untouched. apply.mjs writes these over MODEL_SHAPE.
export const LOOKS = {
  // Bore Horse '68: a pony car. A hood scoop, the roof running in one long slope right down
  // to a kicked-up tail, round lamps in a big grille.
  stallion: { body: 'muscle', shape: { body: 0.22, cabinZ: -0.17, cabinLen: 0.64, cabinH: 0.17, taper: 0.62, fastback: 1, hood: 0.03, drop: 0.02, nose: 0.03, scoop: true, lamps: 'round', grille: 'big', ducktail: true } },
  // Brawler: a big slab-sided two-door built to race. Tall flat sides, a pointed nose with
  // hidden lamps, a low roof with an upright back window, a tall wing, one light across the back.
  charger: { body: 'muscle', shape: { body: 0.28, cabinZ: -0.12, cabinLen: 0.48, cabinH: 0.16, taper: 0.8, fastback: 0.2, hood: 0.02, drop: 0, nose: 0.07, scoop: false, lamps: 'hidden', lightbar: true, wing: true } },
  // Rattler GT: a low, wide road racer. A long falling hood, a small cabin far back, bolt-on
  // flares over every wheel, round lamps and a small mouth.
  rattler: { body: 'muscle', shape: { body: 0.19, lift: 0.08, cabinZ: -0.22, cabinLen: 0.4, cabinH: 0.15, taper: 0.42, fastback: 0.7, hood: 0.04, drop: 0.05, nose: 0.1, scoop: false, flares: true, ducktail: true, lamps: 'round', grille: 'small' } },
}
