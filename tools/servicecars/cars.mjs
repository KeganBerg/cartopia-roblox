// The city's service vehicles (Roblox only): never sold, never anyone's car. They drive the city
// as its fire engines, ambulances, police, buses, delivery and garbage trucks (client/WorldLife),
// and stand at the civic buildings (shared/CityServices). Each has a body of its own, drawn in
// geo/<body>.ts. tools/servicecars/apply.mjs adds the drawings to a checkout of the web game, and
// tools/models/export.test.tsx exports each as the model "svc:<id>", in its livery: paint is the
// body colour, stripe the livery's second colour.
//
// shape: CarModel.tsx's Shape numbers, which place the wheels (z = ±len * 0.33, x = wid / 2 - 0.02)
// and size them.
export const SERVICE_CARS = [
  {
    id: 'ambulance', body: 'svcambulance', geo: 'ambulanceGeo', file: 'ambulance', paint: '#f4f6f7', stripe: '#d32f2f',
    shape: { len: 1.5, wid: 0.78, body: 0.3, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.3, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  {
    id: 'police', body: 'svcpolice', geo: 'policeGeo', file: 'police', paint: '#15191f', stripe: '#1e5fd8',
    shape: { len: 1.24, wid: 0.7, body: 0.26, lift: 0.14, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.15, drop: 0, nose: 0.04 },
  },
  {
    id: 'garbage', body: 'svcgarbage', geo: 'garbageGeo', file: 'garbage', paint: '#2e7d32', stripe: '#fbc02d',
    shape: { len: 1.7, wid: 0.82, body: 0.4, lift: 0.22, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.6, taper: 1, hood: 0, wheel: 0.18, drop: 0, nose: 0.02 },
  },
  {
    id: 'bus', body: 'svcbus', geo: 'busGeo', file: 'bus', paint: '#1565c0', stripe: '#fbc02d',
    shape: { len: 2.2, wid: 0.84, body: 0.4, lift: 0.14, cabinLen: 1.9, cabinH: 0.4, cabinZ: 0, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  {
    id: 'boxtruck', body: 'svcboxtruck', geo: 'boxtruckGeo', file: 'boxtruck', paint: '#f2f2f2', stripe: '#ef6c00',
    shape: { len: 1.7, wid: 0.8, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  {
    id: 'snowplow', body: 'svcsnowplow', geo: 'snowplowGeo', file: 'snowplow', paint: '#ef6c00', stripe: '#fbc02d',
    shape: { len: 1.6, wid: 0.82, body: 0.4, lift: 0.24, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.3, taper: 1, hood: 0, wheel: 0.19, drop: 0, nose: 0.02 },
  },
  // Not in the traffic: the race teams' transporters (client/Raceway.transporter). Its stripe is a
  // colour nothing else on it has, so Raceway can find it.
  {
    id: 'transporter', body: 'svctransporter', geo: 'transporterGeo', file: 'transporter', paint: '#c62828', stripe: '#12a0d8',
    shape: { len: 6.818, wid: 0.74, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.19, drop: 0, nose: 0.02 },
  },
  // Nor in the traffic: the food trucks at the race places (shared/FoodTruck), in each one's colours.
  {
    id: 'foodtruck', body: 'svcfoodtruck', geo: 'foodtruckGeo', file: 'foodtruck', paint: '#e53935', stripe: '#ffd13b',
    shape: { len: 2, wid: 0.76, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.165, drop: 0, nose: 0.02 },
  },
  // ... and the rest that stand about the world or drive its islands, never in the city's traffic.
  {
    id: 'boxrig', body: 'svcboxrig', geo: 'boxrigGeo', file: 'transporter', paint: '#1f5aa6', stripe: '#d9dde2',
    shape: { len: 6.818, wid: 0.74, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.19, drop: 0, nose: 0.02 },
  },
  {
    id: 'towtruck', body: 'svctowtruck', geo: 'towtruckGeo', file: 'crewtrucks', paint: '#fdd835', stripe: '#d32f2f',
    shape: { len: 2, wid: 0.76, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  {
    id: 'watertruck', body: 'svcwatertruck', geo: 'watertruckGeo', file: 'crewtrucks', paint: '#f2f4f5', stripe: '#1565c0',
    shape: { len: 2.3, wid: 0.78, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  {
    id: 'stormvan', body: 'svcstormvan', geo: 'stormvanGeo', file: 'crewtrucks', paint: '#f3f4f2', stripe: '#f57c00',
    shape: { len: 1.7, wid: 0.74, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.15, drop: 0, nose: 0.02 },
  },
  {
    id: 'prisonvan', body: 'svcprisonvan', geo: 'prisonvanGeo', file: 'crewtrucks', paint: '#5d6f7d', stripe: '#d9b23a',
    shape: { len: 2, wid: 0.76, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  {
    id: 'islandbus', body: 'svcislandbus', geo: 'islandbusGeo', file: 'islanders', paint: '#1e9bd7', stripe: '#fbf7ec',
    shape: { len: 1.97, wid: 0.71, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.145, drop: 0, nose: 0.02 },
  },
  {
    id: 'tuktuk', body: 'svctuktuk', geo: 'tuktukGeo', file: 'islanders', paint: '#e53935', stripe: '#f6f1e4',
    shape: { len: 0.82, wid: 0.44, body: 0.4, lift: 0.2, cabinLen: 0.4, cabinH: 0.4, cabinZ: 0.4, taper: 1, hood: 0, wheel: 0.095, drop: 0, nose: 0.02 },
  },
  // The cars of 1955 Velora (geo/fifties.ts, geo/haulers55.ts): the past's traffic, its parked cars and the
  // ones a traveller borrows. wheels: their rims and seats (carTrim.ts's CarStyle), band: whitewalls.
  {
    id: 'hardtop55', body: 'svchardtop55', geo: 'hardtop55Geo', file: 'fifties', paint: '#2a9d9b', stripe: '#fff3d6',
    wheels: { rim: 'classic', band: true, seat: '#7b2f35' },
    shape: { len: 1.46, wid: 0.73, body: 0.26, lift: 0.12, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.135, drop: 0, nose: 0.04 },
  },
  {
    id: 'sedan55', body: 'svcsedan55', geo: 'sedan55Geo', file: 'fifties', paint: '#7fa8c9', stripe: '#fff3d6',
    wheels: { rim: 'classic', band: true, seat: '#5b4a3f' },
    shape: { len: 1.32, wid: 0.71, body: 0.26, lift: 0.12, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.135, drop: 0, nose: 0.04 },
  },
  {
    id: 'cab55', body: 'svccab55', geo: 'cab55Geo', file: 'fifties', paint: '#f2b61e', stripe: '#fff3d6',
    wheels: { rim: 'classic', band: true, seat: '#3e2723' },
    shape: { len: 1.32, wid: 0.71, body: 0.26, lift: 0.12, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.135, drop: 0, nose: 0.04 },
  },
  {
    id: 'patrol55', body: 'svcpatrol55', geo: 'patrol55Geo', file: 'fifties', paint: '#15181d', stripe: '#fff3d6',
    wheels: { rim: 'classic', band: true, seat: '#2b2b2b' },
    shape: { len: 1.32, wid: 0.71, body: 0.26, lift: 0.12, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.135, drop: 0, nose: 0.04 },
  },
  {
    id: 'wagon55', body: 'svcwagon55', geo: 'wagon55Geo', file: 'fifties', paint: '#8d2f2b', stripe: '#fff3d6',
    wheels: { rim: 'classic', band: true, seat: '#c8a27a' },
    shape: { len: 1.32, wid: 0.71, body: 0.26, lift: 0.12, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.9, hood: 0, wheel: 0.135, drop: 0, nose: 0.04 },
  },
  {
    id: 'pickup55', body: 'svcpickup55', geo: 'pickup55Geo', file: 'haulers55', paint: '#5f8f4e', stripe: '#fff3d6',
    wheels: { rim: 'classic', band: true, seat: '#6d4c35' },
    shape: { len: 1.36, wid: 0.74, body: 0.3, lift: 0.16, cabinLen: 0.4, cabinH: 0.3, cabinZ: 0.1, taper: 1, hood: 0, wheel: 0.145, drop: 0, nose: 0.02 },
  },
  {
    id: 'milkvan55', body: 'svcmilkvan55', geo: 'milkvan55Geo', file: 'haulers55', paint: '#f4efe2', stripe: '#3d7fb8',
    wheels: { rim: 'steel', rimColor: '#3d7fb8', seat: '#4e342e' },
    shape: { len: 1.34, wid: 0.72, body: 0.3, lift: 0.16, cabinLen: 0.4, cabinH: 0.3, cabinZ: 0.1, taper: 1, hood: 0, wheel: 0.14, drop: 0, nose: 0.02 },
  },
  {
    id: 'truck55', body: 'svctruck55', geo: 'truck55Geo', file: 'haulers55', paint: '#6b2a26', stripe: '#fff3d6',
    wheels: { rim: 'steel', rimColor: '#c9b48a', seat: '#3e2723' },
    shape: { len: 1.8, wid: 0.8, body: 0.3, lift: 0.16, cabinLen: 0.4, cabinH: 0.3, cabinZ: 0.1, taper: 1, hood: 0, wheel: 0.17, drop: 0, nose: 0.02 },
  },
  // Old Number One, the Velora Motor Museum's 1934 fire engine (geo/museum.ts): lent for the Ring Gallery's
  // chase after dark (server/MotorNight).
  {
    id: 'fire34', body: 'svcfire34', geo: 'fire34Geo', file: 'museum', paint: '#b3202a', stripe: '#d39b55',
    wheels: { rim: 'wire', rimColor: '#d39b55', band: true, seat: '#4a2418' },
    shape: { len: 1.72, wid: 0.78, body: 0.3, lift: 0.16, cabinLen: 0.4, cabinH: 0.3, cabinZ: 0.1, taper: 1, hood: 0, wheel: 0.165, drop: 0, nose: 0.02, open: true },
  },
]
