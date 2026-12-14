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
]
