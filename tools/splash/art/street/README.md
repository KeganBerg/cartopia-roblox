# The loading screen's street and cars

`street-<season>.webp`: the avenue in Velora, drawn once per season from the game's own buildings,
lamps and trees. `cars/<id>.webp`: one sheet per car, two layers that go over any of the streets:

- **base**: the car with its shadow and its reflection on the road, without its paint's brightness;
- **paint**: how much paint each pixel shows, in white. The screen tints it with the player's colour.

`cars.json` says where each layer is in its sheet (`rect`, pixels), where it goes on the street
(`at`, shares of the street picture) and where the car itself stands (`solid`, without its shadow;
`tools/emulate/loadingmeasure.luau` reads it).

`street-halloween.webp` (over fall) and `street-december.webp` (over winter) are the same street dressed
up; `tilesFor` in `src/first/LoadingScreen.luau` says on which days.

`more/<id>.webp`, `more.json`: each car's second sheet: what its headlights add when they're on
(`lamps`; the cars whose lamps are hidden have none), and the car parked at the left and the right kerb
(`Lbase`, `Lpaint`, `Rbase`, `Rpaint`), behind the one in the road.

`node tools/splash/build.mjs <web repo>` cuts this up into what gets uploaded and writes
`src/first/SplashImages.luau`.

## Drawing them again (`source/`)

Blender Cycles through `pip install bpy`, 4 cores: about 3 minutes a street, 45 seconds a car. The
scripts expect to sit in `/root/hero`, write to `/root/w`, and read these:

1. `RBX_ONLY=cars` and `RBX_ONLY=buildings RBX_SEASON=<season>` runs of `tools/models/build.mjs`, their
   `build/meshes.json` merged into `/root/keep/all.json`.
2. `zzcars.luau` (in `tools/emulate`) with every car in `ffffff` and in `000000`: `/tmp/cw.json`, `/tmp/ck.json`.
   What differs between the two is the paint.
3. `zzb.luau` per season: `/tmp/bld-<season>.json`.
4. `/root/cars.txt`: the car ids, separated by commas.

Then `bg.py <season> 2048 36` (also `winter-december`, `fall-halloween`), `carpass.py 2048 16 <ids>`,
`pack.py 2048 <this folder>`. For the second sheets: `bg.py winter 1600 36`, `extras.py lamps 1024 24 <ids>`,
`extras.py kerb 1600 16 <ids>`, `pack2.py 2048 <this folder> <ids>` (it writes a `more.json` of those cars
alone: merge it into the one here).
`sheet.py 2048 <ids> <columns> <season>` puts many cars on one picture: look at every car before
it goes in. A new car needs its own sheet, or the screen shows the Hot Shot instead.
