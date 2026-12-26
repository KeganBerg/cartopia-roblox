# Loading screen art, side on

The loading screen (src/first/LoadingScreen.luau) drives the player's car side on past Main
Street and Meridian's skyline. These pictures are made from the web game's own models.

Setup: copy this folder into the web repo as `scripts/side/`, `npm ci` there and run
`npx vite --port 5173`.

Cars (every car in the web's CARS list):

    node scripts/side/shoot.mjs /tmp/side            # body, paint mask, wheels + meta.json
    node tools/splash/art/side/pack.mjs /tmp/side    # (in this repo) -> cars/<id>.webp, cars.json

Skyline, one per season (towers row, trees between):

    ROW="glasstower:8,offices:8,hq:6,glasstower:6,hospital:6,offices:6,glasstower:8,hq:8,offices:7,glasstower:7"
    node scripts/side/skyline.mjs /tmp/sky-winter.webp 4000 1400 "what=street&y=6&pitch=6&season=winter&row=$ROW&props=tree,tree,tree,tree,tree,tree,tree,tree,tree&gap=0.05"
    node tools/splash/art/side/haze.mjs /tmp/sky-winter.webp tools/splash/art/side/skyline-winter.webp

Main Street, one per season, from the web's own scene but with no cars parked in it (side on they
looked like they floated):

    npx vite --config scripts/side/vite.street.mjs &
    node scripts/side/street.mjs /tmp && cp /tmp/street-*.webp <this repo>/tools/splash/art/side/

tools/splash/build.mjs cuts them into tiles and uploads them with the car sheets.
