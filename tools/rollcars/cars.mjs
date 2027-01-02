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
  // Past the Paradox (Kegan, 2027-01-02: "more cars", the rarest at 1 in a quintillion): five cars with
  // odds from the billions to 1 in 1 Qi, each a build of its own (shared tools in geo/apex.ts).
  {
    id: 'clockwork', name: 'Valmere Clockwork', body: 'clockwork', geo: 'clockworkGeo', cls: 'super', price: 3000000, unlockLevel: 46,
    power: 111, grip: 101, weight: 30, skill: 'smooth', likes: ['cityhall', 'library', 'hq'], colors: ['#1f3f7a', '#e6e9ee', '#6d1426'],
    wheels: { rim: 'wire', rimColor: '#d39b55', caliper: '#b3121f', seat: '#6b3a22' },
    shape: { len: 1.56, wid: 0.86, body: 0.24, lift: 0.07, cabinLen: 0.6, cabinH: 0.14, cabinZ: -0.24, taper: 0.7, fastback: 0.6, hood: 0, wheel: 0.152, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'cathedral', name: 'Corvane Cathedral', body: 'cathedral', geo: 'cathedralGeo', cls: 'super', price: 4000000, unlockLevel: 47,
    power: 118, grip: 108, weight: 30, skill: 'torque', likes: ['haunted', 'cityhall', 'gallery'], colors: ['#16141c', '#e9e6ee', '#35205a'],
    wheels: { rim: 'split', rimColor: '#d39b55', caliper: '#8b45ff', seat: '#5a1426' },
    shape: { len: 1.6, wid: 0.86, body: 0.25, lift: 0.07, cabinLen: 0.7, cabinH: 0.17, cabinZ: -0.1, taper: 0.7, fastback: 0.6, hood: 0, wheel: 0.152, drop: 0.02, nose: 0.05 },
  },
  {
    id: 'phoenix', name: 'Ignara Phoenix', body: 'phoenix', geo: 'phoenixGeo', cls: 'super', price: 6000000, unlockLevel: 48,
    power: 128, grip: 115, weight: 25, skill: 'nitro', likes: ['firehouse', 'club', 'glasstower'], colors: ['#8a0a16', '#1c1216', '#f2f2ee'],
    wheels: { rim: 'turbine', rimColor: '#d39b55', caliper: '#ff5a14', seat: '#3a1a12' },
    shape: { len: 1.56, wid: 0.88, body: 0.22, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.07, taper: 0.5, fastback: 0.6, hood: 0, wheel: 0.152, drop: 0.02, nose: 0.08 },
  },
  {
    id: 'orrery', name: 'Astraea Orrery', body: 'orrery', geo: 'orreryGeo', cls: 'super', price: 8000000, unlockLevel: 49,
    power: 140, grip: 120, weight: 20, skill: 'slipstream', likes: ['academy', 'glasstower', 'library'], colors: ['#141c48', '#0f3b3a', '#e6e9ee'],
    wheels: { rim: 'wire', rimColor: '#d39b55', caliper: '#7fd0ff', seat: '#4a2330' },
    shape: { len: 1.6, wid: 0.88, body: 0.24, lift: 0.07, cabinLen: 0.6, cabinH: 0.15, cabinZ: 0.06, taper: 0.5, fastback: 0.5, hood: 0, wheel: 0.152, drop: 0.02, nose: 0.08 },
  },
  {
    id: 'seraph', name: 'Empyrean Seraph', body: 'seraph', geo: 'seraphGeo', cls: 'super', price: 12000000, unlockLevel: 50,
    power: 163, grip: 142, weight: 4, skill: 'nitro', likes: ['glasstower', 'helipad', 'cityhall'], colors: ['#f7f7fb', '#16161d', '#dbe8ff'],
    wheels: { rim: 'turbine', rimColor: '#d39b55', caliper: '#d39b55', seat: '#e6e9f2' },
    shape: { len: 1.6, wid: 0.88, body: 0.22, lift: 0.07, cabinLen: 0.7, cabinH: 0.14, cabinZ: -0.05, taper: 0.5, fastback: 0.6, hood: 0, wheel: 0.154, drop: 0.02, nose: 0.08 },
  },
  // Six more (Kegan, 2027-01-02: "more cars more animations"), filling the steps between the older ones.
  {
    id: 'fossil', name: 'Tarrock Fossil', body: 'fossil', geo: 'fossilGeo', cls: 'super', price: 420000, unlockLevel: 34,
    power: 74, grip: 66, weight: 38, skill: 'torque', likes: ['junkyard', 'library', 'gallery'], colors: ['#6b4a30', '#3c4a3a', '#7d2f22'],
    wheels: { rim: 'turbine', rimColor: '#3a3330', caliper: '#ff9a1f', seat: '#4a3626' },
    shape: { len: 1.56, wid: 0.88, body: 0.24, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.158, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'ronin', name: 'Kuroda Ronin', body: 'ronin', geo: 'roninGeo', cls: 'super', price: 900000, unlockLevel: 38,
    power: 88, grip: 84, weight: 34, skill: 'smooth', likes: ['gallery', 'cityhall', 'library'], colors: ['#8a1220', '#1d2b4f', '#2f4a36'],
    wheels: { rim: 'split', rimColor: '#d39b55', caliper: '#c1121f', seat: '#5a1420' },
    shape: { len: 1.56, wid: 0.88, body: 0.24, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.154, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'pharaoh', name: 'Anuket Pharaoh', body: 'pharaoh', geo: 'pharaohGeo', cls: 'super', price: 1600000, unlockLevel: 42,
    power: 96, grip: 90, weight: 32, skill: 'slipstream', likes: ['cityhall', 'gallery', 'hq'], colors: ['#12306e', '#f0ead8', '#14100c'],
    wheels: { rim: 'wire', rimColor: '#d39b55', caliper: '#2fd6c0', seat: '#d9c8a0' },
    shape: { len: 1.6, wid: 0.86, body: 0.24, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.152, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'kraken', name: 'Thalvara Kraken', body: 'kraken', geo: 'krakenGeo', cls: 'super', price: 2400000, unlockLevel: 45,
    power: 106, grip: 97, weight: 31, skill: 'torque', likes: ['marina', 'club', 'haunted'], colors: ['#0d4a54', '#4a1440', '#141826'],
    wheels: { rim: 'turbine', rimColor: '#2b3a40', caliper: '#ff5aa0', seat: '#20343a' },
    shape: { len: 1.58, wid: 0.88, body: 0.24, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.154, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'kintsugi', name: 'Shirogane Kintsugi', body: 'kintsugi', geo: 'kintsugiGeo', cls: 'super', price: 9000000, unlockLevel: 49,
    power: 148, grip: 128, weight: 14, skill: 'smooth', likes: ['gallery', 'library', 'glasstower'], colors: ['#f4f6fa', '#15161b', '#9fc3cf'],
    wheels: { rim: 'split', rimColor: '#d39b55', caliper: '#2f5fd0', seat: '#e9edf5' },
    shape: { len: 1.58, wid: 0.87, body: 0.24, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.154, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'dragon', name: 'Vorgath Dragon', body: 'dragon', geo: 'dragonGeo', cls: 'super', price: 10000000, unlockLevel: 50,
    power: 155, grip: 134, weight: 10, skill: 'nitro', likes: ['haunted', 'helipad', 'glasstower'], colors: ['#0c5a3a', '#6e0f1a', '#15151d'],
    wheels: { rim: 'turbine', rimColor: '#d39b55', caliper: '#ff5a14', seat: '#3a1412' },
    shape: { len: 1.6, wid: 0.88, body: 0.24, lift: 0.07, cabinLen: 0.66, cabinH: 0.14, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.158, drop: 0.02, nose: 0.06 },
  },
  // The Temple of the Sun's prize on Mango Key (Roblox only; look and 750,000 value OK'd by Kegan 2026-12-25).
  {
    id: 'sunscale', name: 'Sunscale', body: 'sunscale', geo: 'sunscaleGeo', cls: 'super', price: 750000, unlockLevel: 1, event: true,
    power: 151, grip: 123, weight: 18, skill: 'nitro', likes: ['glasstower', 'club', 'diner'], colors: ['#e8a917', '#1a1208', '#ff7a1a'],
    shape: { len: 1.48, wid: 0.86, body: 0.2, lift: 0.07, cabinLen: 0.6, cabinH: 0.14, cabinZ: -0.1, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // Mango Key's island racing prize (Roblox only, shared/IslandRaces: Gold on all three island
  // races, Kegan's approved plan 2026-12-23; look and 480,000 value OK'd 2026-12-25): a long-travel
  // desert racing buggy, PI 112. Never rolled, sold or in a crate.
  {
    id: 'dunerunner', name: 'Dune Runner', body: 'dunerunner', geo: 'dunerunnerGeo', cls: 'offroad', price: 480000, unlockLevel: 1, event: true,
    power: 120, grip: 110, weight: 30, skill: 'launch', likes: ['tires', 'waterpark', 'tacos'], colors: ['#ff7a1a', '#1fb5a8', '#ffd23f'],
    shape: { len: 1.36, wid: 0.9, body: 0.14, lift: 0.2, cabinLen: 0.5, cabinH: 0.3, cabinZ: -0.08, taper: 1, hood: 0, wheel: 0.2, drop: 0, nose: 0.04, open: true, track: 0.43, tyre: 0.17 },
  },
  // The Sundown Badlands' secret prize (Roblox only, shared/DesertSecret: Sandglass City's Hourglass
  // Vault; Kegan's approved plan 2026-12-25, PI 139, and its look and 800,000 value OK'd 2026-12-25):
  // a sand-scoured desert hypercar. Never rolled, sold or in a crate.
  {
    id: 'dunewraith', name: 'Dune Wraith', body: 'dunewraith', geo: 'dunewraithGeo', cls: 'super', price: 800000, unlockLevel: 1, event: true,
    power: 154, grip: 126, weight: 15, skill: 'nitro', likes: ['motel', 'diner', 'glasstower'], colors: ['#d9b77a', '#2b2420', '#ff9a3c'],
    shape: { len: 1.5, wid: 0.88, body: 0.2, lift: 0.07, cabinLen: 0.6, cabinH: 0.14, cabinZ: -0.12, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // The Sundown Badlands' rally prize (Roblox only: Gold on all three canyon rally stages and the
  // Sundown Championship, shared/DesertRally ALL_GOLD; Kegan's approved plan 2026-12-25, PI 114, and
  // its look and 520,000 value OK'd 2026-12-25): an eighties rally hatchback on long-travel springs.
  // Never rolled, sold or in a crate.
  {
    id: 'dustdevil', name: 'Dust Devil', body: 'dustdevil', geo: 'dustdevilGeo', cls: 'offroad', price: 520000, unlockLevel: 1, event: true,
    power: 121, grip: 115, weight: 28, skill: 'launch', likes: ['tires', 'lube', 'diner'], colors: ['#f2f2ee', '#1e5fbf', '#e8402a'],
    shape: { len: 1.12, wid: 0.8, body: 0.3, lift: 0.17, cabinLen: 0.6, cabinH: 0.26, cabinZ: -0.12, taper: 1, hood: 0, wheel: 0.16, drop: 0, nose: 0.02 },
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
    power: 152, grip: 135, weight: 20, skill: 'nitro', likes: ['haunted', 'glasstower', 'club'], colors: ['#140606', '#2b0a0a', '#0a0a0a'],
    shape: { len: 1.46, wid: 0.86, body: 0.2, lift: 0.07, cabinLen: 0.56, cabinH: 0.13, cabinZ: -0.1, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // The secrets' prize bundle cars (Roblox only, Kegan's OP secret prizes 2026-12-18; shared/
  // SideQuests prize.car): one each, PI 120 to 145 (harder secrets higher), above every car sold
  // or rolled. Never rolled, sold or in a crate; event: nothing sells them.
  {
    id: 'sludgecat', name: 'Sludgecat', body: 'sludgecat', geo: 'sludgecatGeo', cls: 'muscle', price: 700000, unlockLevel: 1, event: true,
    power: 139, grip: 124, weight: 26, skill: 'oil', likes: ['haunted', 'lube', 'club'], colors: ['#3fbf3a', '#1d2b1f', '#9be22d'],
    shape: { len: 1.44, wid: 0.84, inset: -0.02, body: 0.2, lift: 0.08, cabinLen: 0.62, cabinH: 0.14, cabinZ: -0.08, taper: 0.5, fastback: 0.5, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'glacier', name: 'Glacier', body: 'glacier', geo: 'glacierGeo', cls: 'super', price: 700000, unlockLevel: 1, event: true,
    power: 137, grip: 124, weight: 26, skill: 'freeze', likes: ['glasstower', 'icecream', 'hq'], colors: ['#bfe9ff', '#f4fbff', '#2a6bff'],
    shape: { len: 1.46, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.6, cabinH: 0.13, cabinZ: -0.1, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  {
    id: 'starseeker', name: 'Starseeker', body: 'starseeker', geo: 'starseekerGeo', cls: 'sport', price: 650000, unlockLevel: 1, event: true,
    power: 131, grip: 120, weight: 28, skill: 'slipstream', likes: ['academy', 'helipad', 'cinema'], colors: ['#2b1a5a', '#0e1030', '#5a3fa0'],
    shape: { len: 1.5, wid: 0.82, body: 0.2, lift: 0.08, cabinLen: 0.76, cabinH: 0.16, cabinZ: -0.13, taper: 0.5, fastback: 0.5, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.06 },
  },
  {
    id: 'skeletonkey', name: 'Skeleton Key', body: 'skeletonkey', geo: 'skeletonkeyGeo', cls: 'muscle', price: 650000, unlockLevel: 1, event: true,
    power: 130, grip: 119, weight: 28, skill: 'torque', likes: ['cityhall', 'library', 'hq'], colors: ['#b8862e', '#5a2a14', '#2b2b2b'],
    shape: { len: 1.5, wid: 0.8, body: 0.26, lift: 0.09, cabinLen: 0.48, cabinH: 0.14, cabinZ: -0.26, taper: 0.8, hood: 0, wheel: 0.15, drop: 0.01, nose: 0.02 },
  },
  {
    id: 'wisp', name: "Will-o'-Wisp", body: 'wisp', geo: 'wispGeo', cls: 'sport', price: 600000, unlockLevel: 1, event: true,
    power: 129, grip: 118, weight: 28, skill: 'smooth', likes: ['haunted', 'diner', 'motel'], colors: ['#cfe8e3', '#2a3a3a', '#e8fffb'],
    shape: { len: 1.48, wid: 0.8, body: 0.2, lift: 0.09, cabinLen: 0.5, cabinH: 0.13, cabinZ: -0.13, taper: 0.6, hood: 0, wheel: 0.15, drop: 0.01, nose: 0.05 },
  },
  // The Skyframe's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests skyframe): the
  // Highrise, out of the tower crane's cab. PI 135 (Kegan: secret cars 120 to 145, harder secrets
  // higher). Never rolled, sold or in a crate; event: nothing sells it.
  {
    id: 'highrise', name: 'Highrise', body: 'highrise', geo: 'highriseGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 148, grip: 128, weight: 24, skill: 'nitro', likes: ['glasstower', 'hq', 'helipad'], colors: ['#ffc61a', '#1c1c1c', '#ff8a00'],
    shape: { len: 1.48, wid: 0.86, body: 0.2, lift: 0.07, cabinLen: 0.56, cabinH: 0.13, cabinZ: -0.08, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // The Sky Climb's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests skyclimb): the
  // hardest secret's car, PI 145, the top of the secret cars' 120-145. Never rolled, sold or in a
  // crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'stratos', name: 'Stratos', body: 'stratos', geo: 'stratosGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 158, grip: 138, weight: 12, skill: 'nitro', likes: ['glasstower', 'club', 'cinema'], colors: ['#f4f1ea', '#e3c873', '#dbe8f5'],
    shape: { len: 1.5, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.14, cabinZ: -0.06, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // Hollow Pines Funland's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests funland):
  // a carnival hot rod under a striped tent top. Never rolled, sold or in a crate (not in
  // RollOdds' pools); event: nothing sells it.
  {
    id: 'phantom', name: 'Midway Phantom', body: 'phantom', geo: 'phantomGeo', cls: 'muscle', price: 380000, unlockLevel: 1, event: true,
    power: 138, grip: 116, weight: 24, skill: 'torque', likes: ['funfair', 'haunted', 'diner'], colors: ['#b3121f', '#f2e6c9', '#1a1a1a'],
    shape: { len: 1.5, wid: 0.8, body: 0.2, lift: 0.06, cabinLen: 0.5, cabinH: 0.2, cabinZ: -0.12, taper: 0.9, hood: 0, wheel: 0.15, drop: 0.01, nose: 0.03, tyre: 0.16 },
  },
  // The Midnight Museum's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests "museum"):
  // the car on the vault's turning stand, cut like dark glass. PI 138. Never rolled, sold or in a
  // crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'nightglass', name: 'Nightglass', body: 'nightglass', geo: 'nightglassGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 151, grip: 130, weight: 20, skill: 'slipstream', likes: ['gallery', 'glasstower', 'club'], colors: ['#141a33', '#0a0d1c', '#9fb4ff'],
    shape: { len: 1.48, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.13, cabinZ: -0.1, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  // The Phantom of the Highway's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests
  // "phantom"): Danny Vale's pale 1987 wedge, left by his memorial. PI 134. Never rolled, sold or
  // in a crate (not in RollOdds' pools); event: nothing sells it. (Funland's car owns "phantom".)
  {
    id: 'hwyphantom', name: 'Highway Phantom', body: 'hwyphantom', geo: 'hwyphantomGeo', cls: 'super', price: 800000, unlockLevel: 1, event: true,
    power: 149, grip: 122, weight: 24, skill: 'slipstream', likes: ['diner', 'haunted', 'garage'], colors: ['#eef6fa', '#16324a', '#9fe8ff'],
    shape: { len: 1.5, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.12, cabinZ: -0.12, taper: 0.5, fastback: 0.5, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.06 },
  },
  // Bunker 9's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests "bunker"): the
  // armoured staff car in the missile silo. PI 137. Never rolled, sold or in a crate (not in
  // RollOdds' pools); event: nothing sells it.
  {
    id: 'ironcurtain', name: 'Iron Curtain', body: 'ironcurtain', geo: 'ironcurtainGeo', cls: 'super', price: 850000, unlockLevel: 1, event: true,
    power: 154, grip: 124, weight: 30, skill: 'torque', likes: ['garage', 'cityhall', 'hq'], colors: ['#2e3430', '#14171a', '#b3261e'],
    shape: { len: 1.62, wid: 0.78, body: 0.25, lift: 0.1, cabinLen: 0.9, cabinH: 0.2, cabinZ: -0.12, taper: 0.95, hood: 0, wheel: 0.155, drop: 0.01, nose: 0.03 },
  },
  // The Shipwreck Cove's prize (Roblox only, Kegan's pick 2026-12-18; shared/SideQuests "cove"):
  // a pirate ship made into a hot rod. Never rolled, sold or in a crate (not in RollOdds' pools).
  {
    id: 'tidebreaker', name: 'Tidebreaker', body: 'tidebreaker', geo: 'tidebreakerGeo', cls: 'muscle', price: 520000, unlockLevel: 1, event: true,
    power: 145, grip: 118, weight: 22, skill: 'slipstream', likes: ['waterpark', 'haunted', 'market'], colors: ['#4a2c17', '#1b2a3a', '#c9a24a'],
    shape: { len: 1.6, wid: 0.86, body: 0.26, lift: 0.08, cabinLen: 0.4, cabinH: 0.1, cabinZ: -0.06, taper: 0.5, hood: 0, wheel: 0.16, drop: 0, nose: 0.08, track: 0.35, tyre: 0.15, open: true },
  },
  // The Keeper's Pipes' prize (Roblox only, Kegan's pick 2026-12-21; shared/SideQuests "gus"): Gus's
  // souped-up Velora Water Works service truck from its bay under the city. PI 123. Never
  // rolled, sold or in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'gusher', name: 'Gusher', body: 'gusher', geo: 'gusherGeo', cls: 'offroad', price: 600000, unlockLevel: 1, event: true,
    power: 135, grip: 118, weight: 34, skill: 'torque', likes: ['garage', 'diner', 'hq'], colors: ['#2f5f86', '#e9dcb5', '#b3261e'],
    shape: { len: 1.62, wid: 0.84, body: 0.3, lift: 0.12, cabinLen: 0.37, cabinH: 0.32, cabinZ: -0.05, taper: 0.95, hood: 0, wheel: 0.17, drop: 0, nose: 0.03, tyre: 0.15 },
  },
  // The Midnight Run's prize (Roblox only, Kegan's pick 2026-12-21; shared/SideQuests "midnight"):
  // the Hollow Peak crew's 1930s streamliner. PI 121. Never rolled, sold or in a crate (not in
  // RollOdds' pools); event: nothing sells it.
  {
    id: 'nightrunner', name: 'Night Runner', body: 'nightrunner', geo: 'nightrunnerGeo', cls: 'muscle', price: 550000, unlockLevel: 1, event: true,
    power: 131, grip: 117, weight: 29, skill: 'slipstream', likes: ['diner', 'garage', 'motel'], colors: ['#1b2444', '#0b0e1a', '#e9dcb5'],
    shape: { len: 1.52, wid: 0.8, body: 0.22, lift: 0.08, cabinLen: 0.46, cabinH: 0.12, cabinZ: -0.2, taper: 0.55, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.06 },
  },
  // The police chases' prize (Roblox only, Kegan's pick 2026-12-23; shared/Chase CAR): the
  // Vandal, Velora's most wanted getaway car, on a tenth five-star escape. PI 128. Never
  // rolled, sold or in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'vandal', name: 'Vandal', body: 'vandal', geo: 'vandalGeo', cls: 'muscle', price: 600000, unlockLevel: 1, event: true,
    power: 139, grip: 125, weight: 26, skill: 'nitro', likes: ['hq', 'club', 'garage'], colors: ['#0d0d10', '#1c1c22', '#2a2a30'],
    shape: { len: 1.48, wid: 0.82, body: 0.2, lift: 0.08, cabinLen: 0.6, cabinH: 0.12, cabinZ: -0.2, taper: 0.55, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.06 },
  },
  // The heists' prize (Roblox only, Kegan's "Build it as shown" 2026-12-24; shared/Heists CAR):
  // the Bullion, an armoured black-and-gold getaway coupe, kept after 20 getaways. PI 130.
  // Never rolled, sold or in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'bullion', name: 'Bullion', body: 'bullion', geo: 'bullionGeo', cls: 'muscle', price: 620000, unlockLevel: 1, event: true,
    power: 141, grip: 126, weight: 26, skill: 'torque', likes: ['glasstower', 'hq', 'garage'], colors: ['#111215', '#123a2a', '#c9a227'],
    shape: { len: 1.44, wid: 0.84, body: 0.24, lift: 0.09, cabinLen: 0.6, cabinH: 0.15, cabinZ: -0.16, taper: 0.85, hood: 0, wheel: 0.16, drop: 0.01, nose: 0.04 },
  },
  // The police chases' prize for player cops (Roblox only, Kegan's pick 2026-12-23; shared/Chase
  // CRUISER): the Velora PD Cruiser, kept after 25 busts on duty. PI 124. Never rolled, sold or
  // in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'pdcruiser', name: 'Velora PD Cruiser', body: 'pdcruiser', geo: 'pdcruiserGeo', cls: 'muscle', price: 550000, unlockLevel: 1, event: true,
    power: 134, grip: 122, weight: 30, skill: 'torque', likes: ['hq', 'cityhall', 'garage'], colors: ['#14171c', '#1b3f8f', '#f4f6f8'],
    shape: { len: 1.3, wid: 0.76, body: 0.27, lift: 0.13, cabinLen: 0.72, cabinH: 0.21, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.15, drop: 0, nose: 0.03 },
  },
  // The taxi shifts' rank 10 prize (Roblox only, Kegan's pick 2026-12-23; shared/Jobs
  // PRIZES): the Velora Cab, the city's flagship cab, kept at taxi rank 10. PI 120. Never
  // rolled, sold or in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'meridiancab', name: 'Velora Cab', body: 'meridiancab', geo: 'meridiancabGeo', cls: 'muscle', price: 500000, unlockLevel: 1, event: true,
    power: 129, grip: 118, weight: 31, skill: 'torque', likes: ['motel', 'cityhall', 'garage'], colors: ['#ffc928', '#14171c', '#f4f6f8'],
    shape: { len: 1.34, wid: 0.76, body: 0.28, lift: 0.13, cabinLen: 0.76, cabinH: 0.24, cabinZ: -0.06, taper: 0.92, hood: 0, wheel: 0.15, drop: 0, nose: 0.03 },
  },
  // The courier shifts' rank 10 prize (Roblox only, Kegan's pick 2026-12-23; shared/Jobs
  // COURIER_PRIZES): the Parcel Rocket, a parcel van built to fly, kept at courier rank 10. PI
  // 120. Never rolled, sold or in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'parcelrocket', name: 'Parcel Rocket', body: 'parcelrocket', geo: 'parcelrocketGeo', cls: 'muscle', price: 500000, unlockLevel: 1, event: true,
    power: 131, grip: 116, weight: 33, skill: 'nitro', likes: ['postoffice', 'garage', 'diner'], colors: ['#d7261e', '#14171c', '#f4f6f8'],
    shape: { len: 1.34, wid: 0.8, body: 0.4, lift: 0.13, cabinLen: 0.36, cabinH: 0.24, cabinZ: 0.3, taper: 0.96, hood: 0, wheel: 0.142, drop: 0, nose: 0.02, track: 0.4, tyre: 0.14 },
  },
  // The Explorer's Book's prize (Roblox only, Kegan's OK 2026-12-23; shared/ExplorerBook BOOK):
  // the Wayfinder, an expedition shooting brake for the one who filled every page. PI 146, one
  // above the Sky Climb's Stratos, as the book needs that too. Never rolled, sold or in a crate
  // (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'wayfinder', name: 'Wayfinder', body: 'wayfinder', geo: 'wayfinderGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 159, grip: 139, weight: 12, skill: 'slipstream', likes: ['glasstower', 'club', 'cinema'], colors: ['#1f6f6b', '#f2e6c9', '#14213d'],
    shape: { len: 1.5, wid: 0.84, body: 0.24, lift: 0.08, cabinLen: 0.8, cabinH: 0.12, cabinZ: -0.2, taper: 0.9, hood: 0, wheel: 0.155, drop: 0.01, nose: 0.04 },
  },
  // The Daily Treasure Hunt's 50-chest prize (Roblox only, Kegan's "Build it as planned"
  // 2026-12-23; shared/TreasureHunt MILESTONES): the Gold Rush, a prospector's off-roader trimmed
  // in gold. PI 125. Never rolled, sold or in a crate (not in RollOdds' pools); event: nothing
  // sells it.
  {
    id: 'goldrush', name: 'Gold Rush', body: 'goldrush', geo: 'goldrushGeo', cls: 'offroad', price: 600000, unlockLevel: 1, event: true,
    power: 137, grip: 120, weight: 30, skill: 'torque', likes: ['junkyard', 'diner', 'motel'], colors: ['#1d3b2a', '#14171c', '#5a1a14'],
    shape: { len: 1.46, wid: 0.8, body: 0.22, lift: 0.15, cabinLen: 0.42, cabinH: 0.18, cabinZ: 0.06, taper: 0.88, hood: 0, wheel: 0.18, drop: 0, nose: 0.03, tyre: 0.15 },
  },
  // The Endless Depths' milestone cars (Roblox only, Kegan's OK 2026-12-23; shared/Depths
  // MILESTONES): Gravewalker at floor 25 (PI 130), Abyss Wraith at floor 50 (PI 142) and The
  // Endless at floor 100 (PI 146). Never rolled, sold or in a crate (not in RollOdds' pools);
  // event: nothing sells them.
  {
    id: 'gravewalker', name: 'Gravewalker', body: 'gravewalker', geo: 'gravewalkerGeo', cls: 'offroad', price: 600000, unlockLevel: 1, event: true,
    power: 140, grip: 126, weight: 18, skill: 'torque', likes: ['haunted', 'garage', 'diner'], colors: ['#2f4038', '#3a2f3d', '#6b1f1a'],
    shape: { len: 1.46, wid: 0.8, body: 0.22, lift: 0.15, cabinLen: 0.42, cabinH: 0.14, cabinZ: 0.06, taper: 0.88, hood: 0, wheel: 0.18, drop: 0, nose: 0.03, tyre: 0.15 },
  },
  {
    id: 'abysswraith', name: 'Abyss Wraith', body: 'abysswraith', geo: 'abysswraithGeo', cls: 'super', price: 850000, unlockLevel: 1, event: true,
    power: 155, grip: 136, weight: 18, skill: 'slipstream', likes: ['haunted', 'club', 'cinema'], colors: ['#3a1d5c', '#10222e', '#4a0f24'],
    shape: { len: 1.52, wid: 0.88, body: 0.2, lift: 0.07, cabinLen: 0.6, cabinH: 0.13, cabinZ: -0.1, taper: 0.5, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },
  {
    id: 'endless', name: 'The Endless', body: 'endless', geo: 'endlessGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 160, grip: 139, weight: 17, skill: 'nitro', likes: ['glasstower', 'club', 'haunted'], colors: ['#191d2e', '#2a1030', '#e8e2d2'],
    shape: { len: 1.48, wid: 0.92, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.13, cabinZ: 0.06, taper: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.05 },
  },
  // The story's last prize (Roblox only, Kegan's OK 2026-12-24; shared/Story Chapter 5): the
  // Kingsway GT, Victor Steele's grand tourer, won in the midnight race. PI 136. Never rolled,
  // sold or in a crate (not in RollOdds' pools); event: nothing sells it.
  {
    id: 'kingsway', name: 'Kingsway GT', body: 'kingsway', geo: 'kingswayGeo', cls: 'sport', price: 700000, unlockLevel: 1, event: true,
    power: 150, grip: 128, weight: 22, skill: 'slipstream', likes: ['hq', 'club', 'glasstower'], colors: ['#2a1238', '#111114', '#c0c4cc'],
    shape: { len: 1.56, wid: 0.84, body: 0.2, lift: 0.07, cabinLen: 0.5, cabinH: 0.12, cabinZ: -0.24, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.155, drop: 0.02, nose: 0.05 },
  },
  // Barn finds' 30-car prize (Roblox only, shared/BarnFinds MILESTONES, Kegan's "Build it as
  // planned" 2026-12-24): a 1930s roadster, PI 120. Never rolled, sold or in a crate.
  {
    id: 'hayloft', name: 'Hayloft Special', body: 'hayloft', geo: 'hayloftGeo', cls: 'muscle', price: 550000, unlockLevel: 1, event: true,
    power: 132, grip: 116, weight: 36, skill: 'smooth', likes: ['diner', 'motel', 'garage'], colors: ['#8e1b1b', '#1f3d2b', '#f2e6c9'],
    shape: { len: 1.46, wid: 0.78, body: 0.2, lift: 0.18, cabinLen: 0.44, cabinH: 0.1, cabinZ: -0.08, taper: 0.7, hood: 0, wheel: 0.17, drop: 0, nose: 0.05, open: true },
  },
  // Fishing's MASTER ANGLER prize, every one of the 24 fish (Roblox only, shared/Fishing
  // MILESTONES; Kegan OK'd the model 2026-12-24): the Reel Rover, a fishing pickup with rods on the
  // roof and a cooler in the bed. PI 120. Never rolled, sold or in a crate; event: nothing sells it.
  {
    id: 'reelrover', name: 'Reel Rover', body: 'reelrover', geo: 'reelroverGeo', cls: 'offroad', price: 600000, unlockLevel: 1, event: true,
    power: 134, grip: 112, weight: 40, skill: 'torque', likes: ['market', 'diner', 'motel'], colors: ['#1f6fa8', '#f4f1e8', '#0f3b5c'],
    shape: { len: 1.46, wid: 0.8, body: 0.22, lift: 0.15, cabinLen: 0.42, cabinH: 0.18, cabinZ: 0.06, taper: 0.88, hood: 0, wheel: 0.18, drop: 0, nose: 0.03, tyre: 0.15 },
  },
  // After Dark's boss prize, beating Nova (Roblox only, shared/AfterDark; Kegan's approved plan
  // 2026-12-24, model shown to him before it goes in): the Nocturne, the Night Owls' leader's
  // mid-engine coupe with owl-eye lamps. PI 132. Never rolled, sold or in a crate.
  {
    id: 'nocturne', name: 'Nocturne', body: 'nocturne', geo: 'nocturneGeo', cls: 'super', price: 650000, unlockLevel: 1, event: true,
    power: 145, grip: 124, weight: 26, skill: 'nitro', likes: ['club', 'diner', 'cinema'], colors: ['#141a3a', '#9b5cff', '#29d8ff'],
    shape: { len: 1.44, wid: 0.86, body: 0.2, lift: 0.064, cabinLen: 0.56, cabinH: 0.12, cabinZ: -0.05, taper: 0.5, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.05 },
  },
  // Storm chasing's TORNADO LEGEND prize, 100 probe hits (Roblox only, shared/Storms; Kegan's
  // approved plan 2026-12-25, model shown to him before it goes in): the Doppler, an olive armoured
  // storm-interceptor pickup with a roof radar dome. PI 130. Never rolled, sold or in a crate.
  {
    id: 'doppler', name: 'Doppler', body: 'doppler', geo: 'dopplerGeo', cls: 'offroad', price: 600000, unlockLevel: 1, event: true,
    power: 147, grip: 120, weight: 46, skill: 'torque', likes: ['market', 'diner', 'motel'], colors: ['#5b6b3a', '#f4f1e8', '#2d3520'],
    shape: { len: 1.5, wid: 0.82, body: 0.22, lift: 0.16, cabinLen: 0.42, cabinH: 0.18, cabinZ: 0.06, taper: 0.9, hood: 0, wheel: 0.19, drop: 0, nose: 0.03, tyre: 0.16 },
  },

  // The Scrapyard Bowl's DERBY LEGEND prize, 100 derby wins (Roblox only, shared/DerbyRules; Kegan's
  // approved plan 2026-12-25, model shown to him before it goes in): the Ironjaw, a long old derby
  // sedan with a toothed steel jaw on the nose and its motor through the hood. PI 128. Never
  // rolled, sold or in a crate.
  {
    id: 'ironjaw', name: 'Ironjaw', body: 'ironjaw', geo: 'ironjawGeo', cls: 'muscle', price: 580000, unlockLevel: 1, event: true,
    power: 146, grip: 120, weight: 58, skill: 'torque', likes: ['diner', 'motel', 'market'], colors: ['#b71c1c', '#3a3f47', '#d4a017'],
    shape: { len: 1.56, wid: 0.84, body: 0.2, lift: 0.1, cabinLen: 0.58, cabinH: 0.17, cabinZ: -0.04, taper: 0.95, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },

  // Snowcrest Peaks' ice racing prize (Roblox only, shared/Snowcrest: Gold on all three ice races
  // and the Championship; Kegan's approved plan 2026-12-26, look approved the same day): an ice-rally
  // hatch with a lamp pod and skis on the roof. PI 114. Never rolled, sold or in a crate.
  {
    id: 'spindrift', name: 'Spindrift', body: 'spindrift', geo: 'spindriftGeo', cls: 'offroad', price: 500000, unlockLevel: 1, event: true,
    power: 122, grip: 114, weight: 34, skill: 'launch', likes: ['tires', 'diner', 'market'], colors: ['#5fb8e6', '#f4f7fa', '#1c3d5a'],
    shape: { len: 1.3, wid: 0.84, body: 0.22, lift: 0.1, cabinLen: 0.84, cabinH: 0.22, cabinZ: -0.16, taper: 0.95, hood: 0, wheel: 0.16, drop: 0, nose: 0.04 },
  },
  // Snowcrest Peaks' secret (Roblox only, the Comet Vault under Hollowmere Lodge; Kegan's approved
  // plan 2026-12-26, look approved the same day): Augustin Vale's 1931 silver
  // streamliner. PI 141. Never rolled, sold or in a crate.
  {
    id: 'silvercomet', name: 'Silver Comet', body: 'silvercomet', geo: 'silvercometGeo', cls: 'super', price: 850000, unlockLevel: 1, event: true,
    power: 157, grip: 129, weight: 20, skill: 'smooth', likes: ['library', 'cinema', 'glasstower'], colors: ['#c9ced6', '#1b2a3a', '#bfe9ff'],
    shape: { len: 1.62, wid: 0.8, body: 0.24, lift: 0.08, cabinLen: 0.6, cabinH: 0.18, cabinZ: -0.2, taper: 0.7, fastback: 0.8, hood: 0, wheel: 0.16, drop: 0, nose: 0.06, track: 0.335, tyre: 0.1 },
  },

  // Station 13's prize (Roblox only, shared/LineZero; Kegan's approved plan 2026-12-27, look shown
  // to him before it goes in): Express Zero, a low wide coupe in ribbed stainless steel, one great
  // round headlamp and Line Zero's green lit along each side. PI 140. Never rolled, sold or in a crate.
  {
    id: 'expresszero', name: 'Express Zero', body: 'expresszero', geo: 'expresszeroGeo', cls: 'super', price: 850000, unlockLevel: 1, event: true,
    power: 155, grip: 129, weight: 21, skill: 'smooth', likes: ['subway', 'cinema', 'glasstower'], colors: ['#b0b7bd', '#23262b', '#1fd873'],
    shape: { len: 1.6, wid: 0.88, body: 0.24, lift: 0.08, cabinLen: 0.62, cabinH: 0.15, cabinZ: -0.1, taper: 0.75, fastback: 0.7, hood: 0, wheel: 0.145, drop: 0, nose: 0.04, track: 0.4, tyre: 0.13 },
    wheels: { rim: 'turbine', rimColor: '#d3d8dc', caliper: '#1fd873', seat: '#1f3b2e' },
  },

  // Grimsworth Manor's prize (Roblox only, Kegan's approved plan 2026-12-25, model and value shown
  // to him before it goes in; shared/SideQuests "manor"): Lord Cornelius's pearl-white brass-era
  // grand tourer, coach lanterns and a glowing ghost line. PI 142. Never rolled, sold or in a crate.
  {
    id: 'phantasm', name: 'Phantasm', body: 'phantasm', geo: 'phantasmGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 158, grip: 130, weight: 20, skill: 'smooth', likes: ['haunted', 'library', 'cinema'], colors: ['#f2efe6', '#c9d4dc', '#bfe9ff'],
    shape: { len: 1.6, wid: 0.78, body: 0.22, lift: 0.12, cabinLen: 0.6, cabinH: 0.3, cabinZ: -0.3, taper: 0.95, hood: 0, wheel: 0.17, drop: 0, nose: 0.02, tyre: 0.1 },
  },

  // The secret lab in the south cliffs' prize (Roblox only, shared/CliffLab; Kegan's approved plan
  // 2026-12-27, look shown to him before it goes in): the Upside, Dr. Ines Halloran's sixth car,
  // a white 1986 test wedge with orange stripes and glowing violet magnet wheels. PI 143. Never
  // rolled, sold or in a crate.
  {
    id: 'upside', name: 'The Upside', body: 'upside', geo: 'upsideGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 159, grip: 131, weight: 20, skill: 'smooth', likes: ['library', 'glasstower', 'cinema'], colors: ['#f4f3ee', '#23262b', '#7a4dff'],
    shape: { len: 1.52, wid: 0.88, body: 0.2, lift: 0.08, cabinLen: 0.62, cabinH: 0.13, cabinZ: -0.1, taper: 0.8, fastback: 0.6, hood: 0, wheel: 0.142, drop: 0, nose: 0.02, track: 0.4, tyre: 0.14 },
    // Its wheels: turbine blades that glow violet (carTrim's STYLES).
    wheels: { rim: 'turbine', glow: true, caliper: '#ff6a1a', seat: '#23262b' },
  },

  // The businesses' MAGNATE prize, 2,500,000 coins taken (Roblox only, shared/Business MILESTONES;
  // Kegan's approved plan 2026-12-25, model shown to him before it goes in): the Magnate, a tall
  // gold-trimmed stretch limousine. PI 125. Never rolled, sold or in a crate.
  {
    id: 'magnate', name: 'Magnate', body: 'magnate', geo: 'magnateGeo', cls: 'sport', price: 650000, unlockLevel: 1, event: true,
    power: 146, grip: 112, weight: 64, skill: 'smooth', likes: ['hq', 'glasstower', 'club'], colors: ['#111215', '#f4f1e8', '#4a0e1e'],
    shape: { len: 2.1, wid: 0.76, body: 0.27, lift: 0.1, cabinLen: 1.2, cabinH: 0.2, cabinZ: -0.2, taper: 0.9, hood: 0, wheel: 0.16, drop: 0.01, nose: 0.03 },
  },

  // Velora 1955's prize (Roblox only, shared/PastCase; Kegan's approved plan 2026-12-27, look and
  // numbers shown to him before it goes in): Dottie Quill's 1955 dream car, a jet's nose, two
  // bubbles and rocket fins. PI 143. Never rolled, sold or in a crate.
  {
    id: 'tomorrow', name: 'The Tomorrow', body: 'tomorrow', geo: 'tomorrowGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 159, grip: 131, weight: 20, skill: 'nitro', likes: ['diner', 'cinema', 'motel'], colors: ['#2fb5ae', '#f4ead2', '#c8372d'],
    shape: { len: 1.74, wid: 0.88, body: 0.2, lift: 0.08, cabinLen: 0.5, cabinH: 0.14, cabinZ: -0.12, taper: 0.8, hood: 0, wheel: 0.155, drop: 0, nose: 0.06, track: 0.397, tyre: 0.1 },
    // (Its rims, seats and whitewalls: carTrim.ts's CarStyle, put in by tools/rollcars/apply.mjs; the white band is drawn by servicecars'.)
    wheels: { rim: 'classic', band: true, seat: '#c8372d' },
  },

  // The Temple of the Stone Serpent's prize (Roblox only, Kegan's approved plan 2026-12-27; shown to
  // him before the valley opens; shared/SideQuests "stoneserpent"): a low jade serpent of a supercar.
  // PI 144. Never rolled, sold or in a crate.
  {
    id: 'basilisk', name: 'Basilisk', body: 'basilisk', geo: 'basiliskGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 160, grip: 132, weight: 18, skill: 'nitro', likes: ['glasstower', 'club', 'library'], colors: ['#148a5f', '#14342b', '#e8d9a8'],
    shape: { len: 1.52, wid: 0.86, track: 0.404, body: 0.2, lift: 0.07, cabinLen: 0.62, cabinH: 0.13, cabinZ: -0.08, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  },

  // Fathom's prize (Roblox only, shared/Fathom; Kegan's approved plan 2026-12-27, look shown to him
  // before the sea gate opens): the Maelstrom, a deep blue manta ray of a supercar fitted out like a
  // bathysphere. PI 144. Never rolled, sold or in a crate.
  {
    id: 'maelstrom', name: 'Maelstrom', body: 'maelstrom', geo: 'maelstromGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 160, grip: 132, weight: 18, skill: 'nitro', likes: ['glasstower', 'club', 'waterpark'], colors: ['#1450a8', '#0c2347', '#e8d9a8'],
    shape: { len: 1.54, wid: 0.88, track: 0.406, body: 0.2, lift: 0.07, cabinLen: 0.62, cabinH: 0.14, cabinZ: -0.06, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
    wheels: { rim: 'turbine', rimColor: '#c8923f', caliper: '#8fdcff', seat: '#d8c9a4' },
  },
  // Blackgull Prison's prize (Roblox only, Kegan's approved plan 2026-12-27; shown to him before the
  // gate opens; shared/SideQuests "blackgull"): the car inmate 313 built under the coal store, cell
  // bars, searchlights and number plates. PI 144. Never rolled, sold or in a crate.
  {
    id: 'contraband', name: 'Contraband', body: 'contraband', geo: 'contrabandGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 162, grip: 129, weight: 20, skill: 'nitro', likes: ['police', 'hq', 'club'], colors: ['#ece8dc', '#8f9aa4', '#d9792b'],
    shape: { len: 1.56, wid: 0.86, track: 0.402, body: 0.24, lift: 0.07, cabinLen: 0.62, cabinH: 0.14, cabinZ: -0.16, taper: 0.55, fastback: 0.6, hood: 0, wheel: 0.155, drop: 0, nose: 0.03 },
    wheels: { rim: 'classic', seat: '#ece8dc' },
  },
  // Canary Deep's prize (Roblox only, shared/Mine; Kegan's approved plan 2026-12-28): Birdie
  // Pettibone's 1928 record car. PI 142. Never rolled, sold or in a crate; event: nothing sells it.
  {
    id: 'motherlode', name: 'The Motherlode', body: 'motherlode', geo: 'motherlodeGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 160, grip: 127, weight: 20, skill: 'nitro', likes: ['garage', 'hq', 'club'], colors: ['#c9682f', '#2b2e33', '#3f8f86'],
    shape: { len: 1.62, wid: 0.92, track: 0.375, body: 0.2, lift: 0.12, cabinLen: 0.4, cabinH: 0.12, cabinZ: -0.11, taper: 0.7, hood: 0, wheel: 0.182, drop: 0, nose: 0.05, open: true },
    wheels: { rim: 'wire', rimColor: '#d39b55', seat: '#6b3a22' },
  },
  // The Velora Motor Museum's prize (Roblox only, shared/MotorNight; Kegan's approved plan
  // 2026-12-28): the show car hidden on its own plinth since 1974. PI 143. Never rolled, sold or in
  // a crate; event: nothing sells it.
  {
    id: 'masquerade', name: 'Masquerade', body: 'masquerade', geo: 'masqueradeGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 160, grip: 130, weight: 20, skill: 'nitro', likes: ['club', 'hq', 'garage'], colors: ['#3f1770', '#8f1d3f', '#14524a'],
    shape: { len: 1.44, wid: 0.84, track: 0.38, body: 0.24, lift: 0.07, cabinLen: 0.6, cabinH: 0.18, cabinZ: -0.12, taper: 0.6, fastback: 0.6, hood: 0, wheel: 0.16, drop: 0, nose: 0.03 },
    wheels: { rim: 'wire', rimColor: '#d39b55', caliper: '#1c1712', seat: '#7a1f3a' },
  },
  {
    id: 'breakaway', name: 'Breakaway', body: 'breakaway', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 158, grip: 138, weight: 12, skill: 'slipstream', likes: ['garage', 'diner', 'motel'], colors: ['#a3170e', '#14171c', '#c9ced6'],
    shape: { len: 1.7, wid: 0.87, body: 0.288, lift: 0.06, cabinLen: 0.84, cabinH: 0.142, cabinZ: -0.33, taper: 0.4, fastback: 0.64, hood: 0, wheel: 0.146, drop: 0, nose: 0.02 },
    wheels: { rim: 'five', rimColor: '#c8923f', caliper: '#14171c', seat: '#6b3a22' },
  },
  // The Coast to Coast race's prize for a first Gold (Roblox only, shared/CoastRace; Kegan's approved
  // plan 2026-12-29, look shown to him before it goes in): a long grand tourer with a sun in its
  // mouth and another in its tail. PI 128. Never rolled, sold or in a crate; event: nothing sells it.
  {
    id: 'sunchaser', name: 'Sunchaser', body: 'sunchaser', geo: 'sunchaserGeo', cls: 'super', price: 700000, unlockLevel: 1, event: true,
    power: 143, grip: 116, weight: 28, skill: 'slipstream', likes: ['motel', 'diner', 'garage'], colors: ['#f57a12', '#2f2a6b', '#0f7d86'],
    shape: { len: 1.62, wid: 0.88, track: 0.408, body: 0.22, lift: 0.07, cabinLen: 0.7, cabinH: 0.17, cabinZ: -0.12, taper: 0.55, fastback: 0.6, hood: 0, wheel: 0.16, drop: 0, nose: 0.05 },
    wheels: { rim: 'wire', rimColor: '#d39b55', caliper: '#c8372d', seat: '#6b3a22' },
  },
  // The prize of the forge under Mount Ember (Roblox only, shared/Forge; Kegan's approved plan
  // 2026-12-29, look shown to him before the forge opens): a wedge of black volcanic glass, molten in
  // its cracks. PI 143. Never rolled, sold or in a crate; event: nothing sells it.
  {
    id: 'caldera', name: 'Caldera', body: 'caldera', geo: 'calderaGeo', cls: 'super', price: 900000, unlockLevel: 1, event: true,
    power: 162, grip: 126, weight: 20, skill: 'nitro', likes: ['glasstower', 'club', 'firehouse'], colors: ['#1b181d', '#5c1712', '#39424d'],
    shape: { len: 1.56, wid: 0.88, track: 0.406, body: 0.2, lift: 0.07, cabinLen: 0.62, cabinH: 0.13, cabinZ: -0.06, taper: 0.45, fastback: 0.6, hood: 0, wheel: 0.152, drop: 0.02, nose: 0.08 },
    wheels: { rim: 'split', rimColor: '#2a262c', caliper: '#ff5a14', seat: '#3a1a12' },
  },
  // The City rank's prize (Roblox only, shared/TownRanks; the plan is Kegan's OK 2027-01-02, the model
  // shown to him before it goes in): an open parade car. PI 112. Never rolled, sold or in a crate.
  {
    id: 'marshal', name: 'Grand Marshal', body: 'marshal', geo: 'marshalGeo', cls: 'sport', price: 600000, unlockLevel: 1, event: true,
    power: 130, grip: 104, weight: 72, skill: 'smooth', likes: ['hq', 'library', 'stadium'], colors: ['#eef0f2', '#16254d', '#7a0f1e'],
    shape: { len: 1.94, wid: 0.84, body: 0.24, lift: 0.08, cabinLen: 0.76, cabinH: 0.15, cabinZ: -0.07, taper: 0.8, hood: 0, wheel: 0.165, drop: 0, nose: 0.05, open: true },
    wheels: { rim: 'mesh', rimColor: '#d9dde1', seat: '#8e1524' },
  },
]
