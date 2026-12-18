// The Lucky Roll's own cars (Roblox only, Kegan's pick 2026-12-11): never sold, never in a
// crate, only pulled from the Lucky Roll. Each has a body of its own, drawn in geo/<body>.ts.
//
// tools/rollcars/apply.mjs adds them to a checkout of the web game before it is converted, so
// the rules (src/shared/Game), the 3D models and the golden test data all know them. Their odds
// are in src/shared/RollOdds.luau. PI = round(power * 0.6 + grip * 0.3 + (100 - weight) * 0.1).
//
// shape: CarModel.tsx's Shape numbers, which place the wheels (z = ±len * 0.33, x = wid / 2 - 0.02
// or track) and the bolt-on mods. cls: the car class (game/classes.ts), oddball if left out.
export const ROLL_CARS = [
  {
    id: 'keibox', name: 'Kipper Kei Box', body: 'keibox', geo: 'keiboxGeo', cls: 'compact', price: 6000, unlockLevel: 4,
    power: 44, grip: 52, weight: 58, skill: 'launch', likes: ['market', 'pizza', 'lube'], colors: ['#f5f5f5', '#1e88e5', '#fbc02d'],
    shape: { len: 1.0, wid: 0.64, body: 0.3, lift: 0.12, cabinLen: 0.36, cabinH: 0.3, cabinZ: 0.28, taper: 1, hood: 0, wheel: 0.13, drop: 0, nose: 0.02 },
  },
  {
    id: 'lowrider', name: 'Lakeside Lowrider', body: 'lowrider', geo: 'lowriderGeo', cls: 'muscle', price: 8500, unlockLevel: 6,
    power: 51, grip: 50, weight: 56, skill: 'smooth', likes: ['diner', 'burger', 'cinema'], colors: ['#6a1b9a', '#00897b', '#c62828'],
    shape: { len: 1.5, wid: 0.72, body: 0.18, lift: 0.05, cabinLen: 0.6, cabinH: 0.15, cabinZ: -0.14, taper: 0.85, hood: 0, wheel: 0.12, drop: 0.01, nose: 0.03 },
  },
  {
    id: 'paddle', name: 'Harbor Paddle', body: 'paddle', geo: 'paddleGeo', price: 14000, unlockLevel: 10,
    power: 55, grip: 56, weight: 52, skill: 'slipstream', likes: ['icecream', 'motel', 'diner'], colors: ['#0277bd', '#d32f2f', '#f9a825'],
    shape: { len: 1.4, wid: 0.74, body: 0.24, lift: 0.1, cabinLen: 0.5, cabinH: 0.1, cabinZ: -0.1, taper: 0.7, hood: 0, wheel: 0.15, drop: 0, nose: 0.1, open: true },
  },
  {
    id: 'stretch', name: 'Grandview Stretch', body: 'stretch', geo: 'stretchGeo', price: 21000, unlockLevel: 12,
    power: 62, grip: 58, weight: 62, skill: 'smooth', likes: ['hq', 'club', 'cinema'], colors: ['#212121', '#fafafa', '#880e4f'],
    shape: { len: 2.0, wid: 0.72, body: 0.25, lift: 0.1, cabinLen: 1.16, cabinH: 0.2, cabinZ: -0.15, taper: 0.9, hood: 0, wheel: 0.15, drop: 0.01, nose: 0.03 },
  },
  {
    id: 'fireline', name: 'Ferro Fireline', body: 'fireline', geo: 'firelineGeo', cls: 'offroad', price: 42000, unlockLevel: 18,
    power: 77, grip: 66, weight: 62, skill: 'torque', likes: ['firehouse', 'hospital', 'lube'], colors: ['#d32f2f', '#fdd835', '#eceff1'],
    shape: { len: 1.44, wid: 0.76, body: 0.34, lift: 0.14, cabinLen: 1.12, cabinH: 0.26, cabinZ: -0.1, taper: 0.98, hood: 0, wheel: 0.18, drop: 0, nose: 0.02 },
  },
  {
    id: 'sunskate', name: 'Solenne Sunskate', body: 'sunskate', geo: 'sunskateGeo', cls: 'super', price: 66000, unlockLevel: 22,
    power: 78, grip: 72, weight: 40, skill: 'slipstream', likes: ['academy', 'glasstower', 'market'], colors: ['#fafafa', '#ffb300', '#00acc1'],
    shape: { len: 1.4, wid: 0.86, body: 0.1, lift: 0.09, cabinLen: 0.3, cabinH: 0.12, cabinZ: 0.03, taper: 0.5, hood: 0, wheel: 0.13, drop: 0, nose: 0.03 },
  },
  {
    id: 'nightwing', name: 'Vesper Nightwing', body: 'nightwing', geo: 'nightwingGeo', cls: 'sport', price: 120000, unlockLevel: 28,
    power: 87, grip: 80, weight: 42, skill: 'nitro', likes: ['haunted', 'club', 'cinema'], colors: ['#1a1a2e', '#4a148c', '#b71c1c'],
    shape: { len: 1.4, wid: 0.78, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.12, cabinZ: -0.16, taper: 0.5, fastback: 0.5, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'jetsetter', name: 'Atomo Jetsetter', body: 'jetsetter', geo: 'jetsetterGeo', price: 170000, unlockLevel: 32,
    power: 92, grip: 83, weight: 40, skill: 'launch', likes: ['diner', 'funfair', 'motel'], colors: ['#80deea', '#f48fb1', '#fff59d'],
    shape: { len: 1.46, wid: 0.76, body: 0.24, lift: 0.09, cabinLen: 0.6, cabinH: 0.22, cabinZ: -0.04, taper: 0.7, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.05 },
  },
  {
    id: 'hover', name: 'Halcyon Hover', body: 'hover', geo: 'hoverGeo', cls: 'super', price: 280000, unlockLevel: 36,
    power: 95, grip: 90, weight: 32, skill: 'smooth', likes: ['glasstower', 'helipad', 'hq'], colors: ['#eceff1', '#263238', '#00bcd4'],
    shape: { len: 1.36, wid: 0.86, body: 0.24, lift: 0.04, cabinLen: 0.6, cabinH: 0.16, cabinZ: -0.06, taper: 0.5, hood: 0, wheel: 0.12, drop: 0, nose: 0.06, track: 0.33 },
  },
  {
    id: 'lancer', name: 'Saltflat Lancer', body: 'lancer', geo: 'lancerGeo', cls: 'super', price: 340000, unlockLevel: 38,
    power: 98, grip: 90, weight: 30, skill: 'slipstream', likes: ['stadium', 'racefab', 'dynolab'], colors: ['#ffffff', '#1565c0', '#ff6f00'],
    shape: { len: 1.7, wid: 0.72, body: 0.24, lift: 0.07, cabinLen: 0.3, cabinH: 0.1, cabinZ: -0.15, taper: 0.3, hood: 0, wheel: 0.14, drop: 0, nose: 0.1, track: 0.3, tyre: 0.12, open: true },
  },
  {
    id: 'orbita', name: 'Orbita Comet', body: 'comet', geo: 'cometGeo', cls: 'super', price: 480000, unlockLevel: 40,
    power: 100, grip: 92, weight: 30, skill: 'nitro', likes: ['helipad', 'academy', 'glasstower'], colors: ['#fafafa', '#d32f2f', '#3949ab'],
    shape: { len: 1.56, wid: 0.78, body: 0.42, lift: 0.08, cabinLen: 0.4, cabinH: 0.14, cabinZ: 0.0, taper: 0.4, hood: 0, wheel: 0.14, drop: 0, nose: 0.1, track: 0.33, open: true },
  },
  {
    id: 'prism', name: 'Aether Prism', body: 'prism', geo: 'prismGeo', cls: 'super', price: 800000, unlockLevel: 42,
    power: 102, grip: 96, weight: 30, skill: 'slipstream', likes: ['glasstower', 'hq', 'club'], colors: ['#b3e5fc', '#ce93d8', '#fafafa'],
    shape: { len: 1.4, wid: 0.82, body: 0.2, lift: 0.06, cabinLen: 0.6, cabinH: 0.14, cabinZ: -0.05, taper: 0.4, fastback: 0.6, hood: 0, wheel: 0.145, drop: 0.02, nose: 0.1 },
  },
  {
    id: 'singularity', name: 'Nova Singularity', body: 'singularity', geo: 'singularityGeo', cls: 'super', price: 1200000, unlockLevel: 44,
    power: 103, grip: 97, weight: 28, skill: 'oil', likes: ['helipad', 'glasstower', 'academy'], colors: ['#212121', '#311b92', '#fafafa'],
    shape: { len: 1.4, wid: 1.0, track: 0.38, body: 0.2, lift: 0.07, cabinLen: 0.6, cabinH: 0.13, cabinZ: -0.07, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.145, drop: 0.02, nose: 0.08 },
  },
  {
    id: 'paradox', name: 'Zenon Paradox', body: 'paradox', geo: 'paradoxGeo', cls: 'super', price: 2000000, unlockLevel: 45,
    power: 104, grip: 98, weight: 26, skill: 'freeze', likes: ['hq', 'glasstower', 'haunted'], colors: ['#eceff1', '#00e5ff', '#212121'],
    shape: { len: 1.4, wid: 0.8, body: 0.2, lift: 0.07, cabinLen: 0.58, cabinH: 0.17, cabinZ: -0.09, taper: 0.5, hood: 0, wheel: 0.145, drop: 0.02, nose: 0.07 },
  },
  // The December event car (Roblox only): the Void Crown Championship's 10,000-point prize
  // (shared/EventDefs.MONTH.car). Never rolled, sold or in a crate (not in RollOdds' pools).
  {
    id: 'voidmonarch', name: 'Void Monarch', body: 'monarch', geo: 'monarchGeo', cls: 'super', price: 600000, unlockLevel: 1, event: true,
    power: 100, grip: 94, weight: 30, skill: 'nitro', likes: ['glasstower', 'club', 'haunted'], colors: ['#2a0b4a', '#120a1e', '#6a1bb0'],
    shape: { len: 1.46, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.6, cabinH: 0.14, cabinZ: -0.1, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // The Catacombs' prizes (Roblox only, Kegan's pick 2026-12-15; shared/SideQuests cata2, cata4):
  // the Bonecrusher for clearing the Drowned Crypts, the Hellhound for the Inferno Gate. Never
  // rolled, sold or in a crate (not in RollOdds' pools); event: nothing sells them.
  {
    id: 'bonecrusher', name: 'Bonecrusher', body: 'hearse', geo: 'hearseGeo', cls: 'muscle', price: 52000, unlockLevel: 1, event: true,
    power: 72, grip: 64, weight: 64, skill: 'torque', likes: ['haunted', 'cinema', 'club'], colors: ['#121014', '#2a1f33', '#3b0f12'],
    shape: { len: 1.7, wid: 0.74, body: 0.25, lift: 0.1, cabinLen: 1.0, cabinH: 0.22, cabinZ: -0.2, taper: 0.95, hood: 0, wheel: 0.15, drop: 0.01, nose: 0.03 },
  },
  {
    id: 'hellhound', name: 'Hellhound', body: 'hellhound', geo: 'hellhoundGeo', cls: 'super', price: 640000, unlockLevel: 1, event: true,
    power: 101, grip: 95, weight: 28, skill: 'nitro', likes: ['haunted', 'glasstower', 'club'], colors: ['#140606', '#2b0a0a', '#0a0a0a'],
    shape: { len: 1.46, wid: 0.86, body: 0.2, lift: 0.07, cabinLen: 0.56, cabinH: 0.13, cabinZ: -0.1, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // The Sky Climb's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests skyclimb): the
  // hardest secret's car, PI 145, the top of the secret cars' 120-145. Never rolled, sold or in a
  // crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'stratos', name: 'Stratos', body: 'stratos', geo: 'stratosGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 158, grip: 138, weight: 12, skill: 'nitro', likes: ['glasstower', 'club', 'cinema'], colors: ['#f4f1ea', '#e3c873', '#dbe8f5'],
    shape: { len: 1.5, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.14, cabinZ: -0.06, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
]
