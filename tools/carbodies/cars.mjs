// The cars tools/carbodies redraws: model id and the body it's on (unchanged). Each is drawn in
// geo/<id>.ts. Left as they were: the tank, school bus, dog van, Tusker, Bumble Bubble and dune
// buggy, which already have shapes no other car shares.
const LIST = {
  stallion: 'muscle', charger: 'muscle', bandit: 'muscle', rattler: 'muscle',
  hotshot: 'hatch', ridgeback: 'suv', gtr: 'coupe', kitsune: 'coupe', gullwing: 'coupe',
  pip: 'compact', civic: 'sedan', kreis: 'sedan', trail: 'truck', stomper: 'truck', hauler: 'truck',
  miata: 'roadster', speedster: 'roadster', rally: 'rally', vette: 'sports', hellcat: 'widebody',
  camper: 'van', current: 'ev', salon: 'luxury', zenith: 'super', hyper: 'super', ringmeister: 'super',
  sovereign: 'super', lemans: 'super', lambo: 'wedge', wraith: 'wedge', nightfall: 'wedge',
  bergmeister: 'rearengine', cottonmouth: 'longnose', raiden: 'prototype', woodie: 'wagon', cruiser: 'classic',
}
import { existsSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const GEO = join(dirname(fileURLToPath(import.meta.url)), 'geo')
// Only the ones drawn so far (a car with no file yet keeps its old look).
export const BODIES = Object.entries(LIST).filter(([id]) => existsSync(join(GEO, `${id}.ts`))).map(([id, body]) => ({ id, body, file: id }))
