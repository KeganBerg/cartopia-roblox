// The taxi and courier shifts' rank 7 paint skins (Roblox only; Kegan approved the jobs plan's
// prizes 2026-12-23, shared/Jobs PRIZES/COURIER_PRIZES [7]). Adds them to the web game's skins
// (src/game/data.ts SKINS, src/scene/skins.ts SKIN_GLSL) before the game is converted, as the
// other Roblox-only pieces are:
//   Checkered Cab (n 40): a black-and-cream checker deep under the coat, a gold glint running
//     over it, the car's own paint still showing through.
//   Express Stripe (n 41): twin cream racing stripes with red pinlines down the car, amber speed
//     streaks racing backwards under the coat.
// unlock: { event: 'taxi' | 'courier' }: never in a crate or for sale (crates.ts), only the rank
// prize gives it (server/Jobs through Jobs.due). client/SkinShop names where it comes from.
//
//   node tools/jobskins/apply.mjs <web repo>   (publish.yml runs it before the conversion)
//   node tools/models/skins.mjs <web repo>     (after it, to bake the Roblox tiles: committed)
//
// Safe to run twice.

import { readFileSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const MARK = '// jobskins (Roblox only, tools/jobskins/apply.mjs)'

const GLSL = `  } else if (id == 40) { ${MARK}
    // Checkered Cab (taxi rank 7): a black-and-cream checker deep under the coat with the
    // paint still showing through, a gold glint sweeping across the cream squares.
    vec2 cd = skAt(p, n, v, 0.05) * 9.0;
    vec2 cc = floor(cd);
    float chk = mod(cc.x + cc.y, 2.0);
    vec2 cf = abs(fract(cd) - 0.5);
    float inner = smoothstep(0.5, 0.45, max(cf.x, cf.y));
    vec3 tile = mix(vec3(0.03, 0.03, 0.035), vec3(0.96, 0.93, 0.84), chk);
    col = mix(col, tile, 0.78 * inner);
    float sweep = pow(max(0.0, sin(dot(uv0, vec2(1.0, 0.7)) * 2.6 - t * 1.4)), 18.0);
    glow += vec3(1.0, 0.8, 0.32) * sweep * chk * inner * 0.55;
    glow += vec3(1.0, 0.85, 0.4) * rim * 0.12;
    rough = 0.3;
  } else if (id == 41) { ${MARK}
    // Express Stripe (courier rank 7): twin cream racing stripes edged in red down the car's
    // length, amber speed streaks racing backwards under the coat.
    bool top = abs(n.y) > max(abs(n.x), abs(n.z));
    vec2 ul = top ? uv0.yx : uv0;
    float sy = fract(ul.y * 2.5);
    float sa = abs(sy - 0.42), sb = abs(sy - 0.58);
    float stripe = smoothstep(0.052, 0.046, min(sa, sb));
    float pin = smoothstep(0.072, 0.066, min(sa, sb)) * (1.0 - stripe);
    col = mix(col, vec3(0.97, 0.94, 0.86), stripe * 0.92);
    col = mix(col, vec3(0.78, 0.08, 0.06), pin * 0.9);
    vec2 sd = skAt(p, n, v, 0.06);
    sd = (top ? sd.yx : sd) * vec2(3.0, 26.0) + vec2(t * 1.8, 0.0);
    vec2 sc = floor(sd);
    float sh = skH(vec2(sc.y, 3.0));
    float streak = step(0.55, sh) * smoothstep(0.5, 0.15, abs(fract(sd.y) - 0.5)) * pow(fract(sd.x + sh * 7.0), 5.0);
    glow += vec3(1.0, 0.62, 0.12) * streak * 0.75 * (1.0 - stripe);
    rough = 0.28;
`

const DEFS = `  // The taxi and courier shifts' rank 7 prizes. ${MARK}
  { id: 'checkeredcab', n: 40, name: 'Checkered Cab', tier: 'epic', blurb: 'Taxi rank 7 prize: a deep checker with a gold glint', unlock: { event: 'taxi' },
    swatch: 'conic-gradient(#121214 0 25%, #f4eedc 0 50%, #121214 0 75%, #f4eedc 0) 0 0 / 14px 14px' },
  { id: 'expressstripe', n: 41, name: 'Express Stripe', tier: 'epic', blurb: 'Courier rank 7 prize: racing stripes over amber speed streaks', unlock: { event: 'courier' },
    swatch: 'linear-gradient(90deg, transparent 0 34%, #c8160f 34% 37%, #f6efe0 37% 46%, transparent 46% 54%, #f6efe0 54% 63%, #c8160f 63% 66%, transparent 66%), repeating-linear-gradient(0deg, #ffa024 0 1px, transparent 1px 7px), #b71c1c' },
`

// The Blueprint wrap (n 42): the Track Lab's prize for 1,000 races by others on your tracks
// (server/TrackLab WRAP_AT; Kegan approved its look 2026-12-24). A deep blueprint blue over the
// paint with a white grid, wheel circles and dimension lines glowing softly. Its Roblox tiles are
// drawn by tools/models/skins-roblox/blueprint.py (skin42-*.png, kept in tools/models/skins/).
const TRACK_MARK = '// trackskins (Roblox only, tools/jobskins/apply.mjs)'

const TRACK_GLSL = `  } else if (id == 42) { ${TRACK_MARK}
    // Blueprint (Track Lab, 1,000 races): blueprint blue, a soft white grid (every fourth line
    // stronger), wheel circles and dimension lines glowing softly in white.
    vec2 gm = abs(fract(uv0 * 16.0) - 0.5);
    float minor = smoothstep(0.46, 0.5, max(gm.x, gm.y));
    vec2 gM = abs(fract(uv0 * 4.0) - 0.5);
    float major = smoothstep(0.48, 0.5, max(gM.x, gM.y));
    col = mix(vec3(0.063, 0.188, 0.463), vec3(0.8, 0.88, 1.0), max(minor * 0.16, major * 0.3));
    vec2 cw = fract(uv0 * 2.0) - 0.5;
    float ring = smoothstep(0.012, 0.0, abs(length(cw) - 0.3)) + 0.5 * smoothstep(0.01, 0.0, abs(length(cw) - 0.13));
    glow += vec3(0.92, 0.96, 1.0) * ring * (0.45 + 0.25 * sin(t * 1.5));
    rough = 0.35;
`

const TRACK_DEFS = `  // The Track Lab's 1,000-race prize. ${TRACK_MARK}
  { id: 'blueprint', n: 42, name: 'Blueprint', tier: 'epic', blurb: 'Track Lab prize: 1,000 races on your tracks', unlock: { event: 'tracks' },
    swatch: 'linear-gradient(0deg, transparent 47%, #cfe0ff 47% 53%, transparent 53%) 0 0 / 12px 12px, linear-gradient(90deg, transparent 47%, #cfe0ff 47% 53%, transparent 53%) 0 0 / 12px 12px, #10307a' },
`

// The Coral Reef wrap (n 43): Mango Key's prize for all 30 seashells (shared/IslandShells; Kegan
// approved the prize 2026-12-23). Lagoon blue to turquoise with coral sprigs and little fish, and
// sunlight rippling over it. Its Roblox tiles are drawn by tools/models/skins-roblox/coralreef.py
// (skin43-*.png, kept in tools/models/skins/).
const CORAL_MARK = '// shellskins (Roblox only, tools/jobskins/apply.mjs)'

const CORAL_GLSL = `  } else if (id == 43) { ${CORAL_MARK}
    // Coral Reef (Mango Key, all 30 seashells): lagoon blue to turquoise, coral dots, and soft
    // caustic ripples of sunlight drifting over it.
    float band = 0.5 - 0.5 * cos(uv0.y * 6.2832);
    col = mix(vec3(0.031, 0.29, 0.478), vec3(0.086, 0.667, 0.698), band);
    vec2 cc = fract(uv0 * 5.0) - 0.5;
    float coral = smoothstep(0.16, 0.1, length(cc));
    col = mix(col, vec3(1.0, 0.44, 0.55), coral * 0.8);
    vec2 w = uv0 * 6.2832 * 3.0;
    float a = sin(w.x + 2.0 * sin(w.y * 0.66 + t * 0.6)) + sin(w.y + 2.0 * sin(w.x * 0.66 - t * 0.6));
    float ripple = pow(max(0.0, 1.0 - abs(a) * 1.1), 3.0);
    glow += vec3(0.84, 0.98, 1.0) * ripple * 0.5;
    rough = 0.3;
`

const CORAL_DEFS = `  // Mango Key's prize for all 30 seashells. ${CORAL_MARK}
  { id: 'coralreef', n: 43, name: 'Coral Reef', tier: 'epic', blurb: 'Mango Key prize: find all 30 seashells', unlock: { event: 'shells' },
    swatch: 'radial-gradient(circle at 30% 35%, #ff708c 0 9%, transparent 11%) 0 0 / 18px 18px, radial-gradient(circle at 70% 70%, #ff9646 0 8%, transparent 10%) 0 0 / 18px 18px, linear-gradient(180deg, #16aab2, #084a7a)' },
`

// The Desert Copper wrap (n 44): the Sundown Badlands' prize for all 25 gold nuggets
// (shared/DesertNuggets; Kegan approved the prize 2026-12-25). Beaten copper in wavy layers like the
// canyon's rock, raw gold along some of them, blue-green patina, a low-sun sheen sliding over it. Its
// Roblox tiles are drawn by tools/models/skins-roblox/desertcopper.py (skin44-*.png, kept in
// tools/models/skins/).
const COPPER_MARK = '// nuggetskins (Roblox only, tools/jobskins/apply.mjs)'

const COPPER_GLSL = `  } else if (id == 44) { ${COPPER_MARK}
    // Desert Copper (Sundown Badlands, all 25 gold nuggets): copper beds bent like canyon rock, a
    // vein of gold, patina in the seams, and a warm sheen sliding along them.
    float h = (uv0.y + 0.05 * sin(6.2832 * uv0.x) + 0.022 * sin(6.2832 * (3.0 * uv0.x + uv0.y))) * 9.0;
    float bed = mod(floor(h), 9.0);
    float f = fract(h);
    float tone = 0.3 + 0.5 * fract(sin(bed * 12.99) * 43.76) + 0.2 * (0.5 - f);
    col = mix(vec3(0.34, 0.13, 0.08), vec3(0.93, 0.6, 0.4), tone);
    float seam = exp(-pow(min(f, 1.0 - f) / 0.06, 2.0));
    col *= 1.0 - 0.45 * seam;
    float vein = step(0.5, mod(bed, 3.0)) * step(mod(bed, 3.0), 1.5);
    float gold = vein * smoothstep(0.12, 0.04, abs(f - 0.5 - 0.2 * sin(12.566 * uv0.x + bed)));
    col = mix(col, vec3(0.96, 0.72, 0.2), gold);
    float pat = smoothstep(0.55, 1.0, sin(uv0.x * 18.85 + bed) * sin(uv0.y * 12.566 + 1.0)) * (0.3 + 0.7 * seam);
    col = mix(col, vec3(0.21, 0.62, 0.56), pat * (1.0 - gold));
    float wave = 0.5 + 0.5 * cos(6.2832 * (uv0.x + uv0.y - t * 0.25));
    glow += vec3(1.0, 0.84, 0.59) * (pow(wave, 7.0) * 0.3 + gold * wave * wave * 0.4);
    rough = 0.28;
`

const COPPER_DEFS = `  // The Sundown Badlands' prize for all 25 gold nuggets. ${COPPER_MARK}
  { id: 'desertcopper', n: 44, name: 'Desert Copper', tier: 'epic', blurb: 'Sundown Badlands prize: find all 25 gold nuggets', unlock: { event: 'nuggets' },
    swatch: 'linear-gradient(172deg, transparent 0 46%, #f6b834 47% 52%, transparent 53%) 0 0 / 40px 22px, radial-gradient(circle at 72% 30%, #36a08e 0 10%, transparent 16%) 0 0 / 34px 34px, repeating-linear-gradient(176deg, #7a321c 0 7px, #e28652 7px 14px, #b8582e 14px 21px)' },
`

// The Glacier Pearl wrap (n 45): Snowcrest Peaks' prize for all 25 snow globes (shared/SnowGlobes;
// Kegan approved the prize 2026-12-26). Mother of pearl like deep clean ice, frost over it and a slow
// northern-lights sheen. Its Roblox tiles are drawn by tools/models/skins-roblox/glacierpearl.py
// (skin45-*.png, kept in tools/models/skins/).
const PEARL_MARK = '// globeskins (Roblox only, tools/jobskins/apply.mjs)'

const PEARL_GLSL = `  } else if (id == 45) { ${PEARL_MARK}
    // Glacier Pearl (Snowcrest Peaks, all 25 snow globes): milky white folding into glacier blue,
    // blush and mint on the bends, and slow curtains of northern lights over it.
    float fold = sin(6.2832 * (uv0.x + uv0.y + 0.16 * sin(6.2832 * uv0.y)));
    float fold2 = sin(6.2832 * (2.0 * uv0.x - uv0.y + 0.2 * sin(6.2832 * (uv0.x + uv0.y))));
    float d = 0.52 + 0.26 * fold + 0.14 * fold2;
    col = mix(vec3(0.36, 0.62, 0.82), vec3(0.98, 0.99, 1.0), clamp(d, 0.0, 1.0));
    col += (0.5 + 0.5 * sin(d * 106.8)) * 0.03;
    col = mix(col, vec3(1.0, 0.81, 0.89), 0.25 * pow(max(0.0, cos(d * 10.68 + 0.5)), 2.0));
    col = mix(col, vec3(0.69, 0.96, 0.89), 0.25 * pow(max(0.0, cos(d * 10.68 + 3.46)), 2.0));
    float wave = 0.5 + 0.5 * cos(6.2832 * (uv0.x - uv0.y + 0.14 * sin(6.2832 * uv0.y) - t * 0.25));
    glow += mix(vec3(0.47, 1.0, 0.84), vec3(0.8, 0.7, 1.0), 0.5 + 0.5 * fold) * pow(wave, 4.0) * 0.28;
    rough = 0.2;
`

const PEARL_DEFS = `  // Snowcrest Peaks' prize for all 25 snow globes. ${PEARL_MARK}
  { id: 'glacierpearl', n: 45, name: 'Glacier Pearl', tier: 'epic', blurb: 'Snowcrest Peaks prize: find all 25 snow globes', unlock: { event: 'globes' },
    swatch: 'radial-gradient(circle at 28% 30%, #ffffff 0 14%, transparent 34%) 0 0 / 40px 40px, radial-gradient(circle at 76% 68%, #c9f4e6 0 10%, transparent 34%) 0 0 / 46px 46px, linear-gradient(135deg, #f4fafe, #a9d3ec 45%, #dcd3f8 70%, #7fb8dc)' },
`

// The Seafoam 1955 wrap (n 46): Velora 1955's prize for all 20 vintage postcards (shared/PastCards;
// Kegan approved the prize 2026-12-27). A 1950s two-tone: seafoam enamel, long cream sweeps edged in
// chrome, a diner counter's boomerangs, and a showroom light sliding over it. Its Roblox tiles are
// drawn by tools/models/skins-roblox/seafoam55.py (skin46-*.png, kept in tools/models/skins/).
const SEAFOAM_MARK = '// postcardskins (Roblox only, tools/jobskins/apply.mjs)'

const SEAFOAM_GLSL = `  } else if (id == 46) { ${SEAFOAM_MARK}
    // Seafoam 1955 (Velora 1955, all 20 postcards): seafoam and cream in long sweeps, a chrome
    // moulding between them, and a soft bar of showroom light sliding along the car.
    float p55 = (uv0.y + 0.028 * sin(6.2832 * uv0.x) + 0.009 * sin(6.2832 * (2.0 * uv0.x + 0.2))) * 3.0;
    float band55 = mod(floor(p55), 3.0);
    float off55 = abs(fract(p55) - 0.5) - 0.15 - 0.06 * sin(6.2832 * (uv0.x + 0.3333 * band55 + 0.1));
    vec3 sea55 = mix(vec3(0.68, 0.91, 0.83), vec3(0.36, 0.72, 0.64), clamp(off55 / 0.35, 0.0, 1.0));
    col = mix(vec3(0.99, 0.95, 0.86), sea55, smoothstep(-0.004, 0.004, off55));
    float bead55 = smoothstep(0.027, 0.023, abs(off55));
    col = mix(col, mix(vec3(0.95, 0.98, 1.0), vec3(0.38, 0.46, 0.5), smoothstep(0.012, 0.0, abs(off55))), bead55);
    float wave55 = 0.5 + 0.5 * cos(6.2832 * (uv0.x - t * 0.25));
    glow += vec3(0.96, 1.0, 0.98) * (pow(wave55, 8.0) * 0.25 + bead55 * pow(wave55, 3.0) * 0.4);
    rough = 0.22;
`

const SEAFOAM_DEFS = `  // Velora 1955's prize for all 20 vintage postcards. ${SEAFOAM_MARK}
  { id: 'seafoam55', n: 46, name: 'Seafoam 1955', tier: 'epic', blurb: 'Secret prize: find all 20 vintage postcards', unlock: { event: 'postcards' },
    swatch: 'linear-gradient(174deg, transparent 0 34%, #7f949c 35% 38%, #fff8e4 39% 60%, #7f949c 61% 64%, transparent 65%) 0 0 / 60px 34px, radial-gradient(circle at 70% 82%, #f89680 0 6%, transparent 9%) 0 0 / 34px 34px, linear-gradient(180deg, #a6e4cf, #62bba5)' },
`

// The Jailbird Stripes wrap (n 47): Blackgull Prison's prize for all 15 of Ferris Vane's stashes
// (shared/PrisonStashes; Kegan approved the prize 2026-12-27). An inmate's shirt as paint: broad
// black and cream bands brushed on by hand, tally marks and gulls scratched into the black, a
// searchlight sliding over it. Its Roblox tiles are drawn by
// tools/models/skins-roblox/jailbird.py (skin47-*.png, kept in tools/models/skins/).
const JAILBIRD_MARK = '// stashskins (Roblox only, tools/jobskins/apply.mjs)'

const JAILBIRD_GLSL = `  } else if (id == 47) { ${JAILBIRD_MARK}
    // Jailbird Stripes (Blackgull Prison, all 15 stashes): broad black and cream bands with edges
    // that wander like a hand's, and a round pool of searchlight crossing the car.
    float p47 = (uv0.y + 0.0026 * sin(6.2832 * (uv0.x + 0.2)) + 0.0016 * sin(6.2832 * (3.0 * uv0.x + 0.7))) * 9.0;
    float ink47 = smoothstep(0.01, -0.01, abs(fract(p47) - 0.5) - 0.25);
    col = mix(vec3(0.97, 0.94, 0.86), vec3(0.13, 0.145, 0.17), ink47);
    float pool47 = length(vec2(fract(uv0.x - t * 0.25 + 0.5) - 0.5, fract(uv0.y) - 0.5));
    glow += vec3(1.0, 0.94, 0.77) * smoothstep(0.26, 0.2, pool47) * (0.12 + 0.24 * ink47);
    rough = 0.4;
`

const JAILBIRD_DEFS = `  // Blackgull Prison's prize for all 15 stashes. ${JAILBIRD_MARK}
  { id: 'jailbird', n: 47, name: 'Jailbird Stripes', tier: 'epic', blurb: 'Secret prize: find all 15 prison stashes', unlock: { event: 'stashes' },
    swatch: 'radial-gradient(circle at 68% 40%, rgba(255, 240, 196, .55) 0 22%, transparent 30%), repeating-linear-gradient(180deg, #f7f0dc 0 9px, #22252c 9px 18px)' },
`

// The Geode wrap (n 48): Canary Deep's prize for all 12 gem veins (shared/MineVeins; Kegan approved
// the prize 2026-12-28). Dark mine rock broken open on geodes: a pale rind, bands of agate, a heart
// of cut violet and pink crystal. Its Roblox tiles are drawn by tools/models/skins-roblox/geode.py
// (skin48-*.png, kept in tools/models/skins/).
const GEODE_MARK = '// veinskins (Roblox only, tools/jobskins/apply.mjs)'

const GEODE_GLSL = `  } else if (id == 48) { ${GEODE_MARK}
    // Geode (Canary Deep, all 12 gem veins): round geodes in dark rock, banded in plum and rose
    // round a crystal heart, a glint sliding over them.
    vec2 g48 = fract(uv0 * 2.0) - 0.5;
    float d48 = length(g48) + 0.02 * sin(6.0 * atan(g48.y, g48.x));
    vec3 band48 = mix(vec3(0.42, 0.18, 0.54), vec3(0.95, 0.7, 0.88), 0.5 + 0.5 * sin(d48 * 90.0));
    vec3 heart48 = mix(vec3(0.5, 0.26, 0.92), vec3(1.0, 0.47, 0.84), step(0.5, fract(sin(dot(floor(uv0 * 40.0), vec2(12.9, 78.2))) * 43758.5)));
    col = mix(mix(heart48, band48, step(0.22, d48)), vec3(0.18, 0.155, 0.23), smoothstep(0.4, 0.41, d48));
    float glint48 = fract(uv0.x + uv0.y - t * 0.25) - 0.5;
    glow += vec3(1.0, 0.88, 1.0) * exp(-glint48 * glint48 / 0.01) * step(d48, 0.4) * 0.3;
    rough = 0.3;
`

const GEODE_DEFS = `  // Canary Deep's prize for all 12 gem veins. ${GEODE_MARK}
  { id: 'geode', n: 48, name: 'Geode', tier: 'epic', blurb: 'Secret prize: find all 12 gem veins', unlock: { event: 'veins' },
    swatch: 'radial-gradient(circle at 48% 48%, #b06bff 0 16%, #ff8ad8 17% 24%, #7a3aa6 25% 32%, #f3c0e2 33% 38%, #5d2a80 39% 46%, #f6e2d6 47% 50%, #2c2638 51%)' },
`

// The Sunrise wrap (n 49): the Coast to Coast race's prize for Gold in all four forecasts
// (shared/CoastRace; Kegan approved the prize 2026-12-29). The sky at the end of the road: stars going
// out over violet and rose, clouds lit from under, the sun coming up behind the mesas. Its Roblox
// tiles are drawn by tools/models/skins-roblox/sunrise.py (skin49-*.png, kept in tools/models/skins/).
const SUNRISE_MARK = '// coastskins (Roblox only, tools/jobskins/apply.mjs)'

const SUNRISE_GLSL = `  } else if (id == 49) { ${SUNRISE_MARK}
    // Sunrise (Coast to Coast, Gold in all four forecasts): two dawns down a car's length, night
    // overhead to gold at the ground, a half sun with its rays, and first light running out along it.
    float v49 = fract((1.0 - uv0.y) * 2.0 + 0.25);
    float row49 = floor((1.0 - uv0.y) * 2.0 + 0.25);
    float x49 = fract(uv0.x + 0.5 * row49) - 0.5;
    col = mix(vec3(0.02, 0.01, 0.08), vec3(0.2, 0.02, 0.26), smoothstep(0.0, 0.32, v49));
    col = mix(col, vec3(0.9, 0.12, 0.12), smoothstep(0.3, 0.6, v49));
    col = mix(col, vec3(1.0, 0.6, 0.12), smoothstep(0.58, 0.78, v49));
    vec2 s49 = vec2(x49, (0.78 - v49) * 0.5);
    col = mix(col, vec3(1.0, 0.9, 0.55), smoothstep(0.05, 0.046, length(s49)));
    col = mix(col, vec3(0.06, 0.01, 0.1), smoothstep(0.79, 0.8, v49 + 0.02 * sin(x49 * 44.0)));
    float run49 = 0.5 + 0.5 * cos(6.2832 * (abs(x49) * 2.0 - t * 0.5));
    glow += vec3(1.0, 0.7, 0.3) * run49 * run49 * smoothstep(0.3, 0.7, v49) * (1.0 - step(0.78, v49)) * 0.25;
    rough = 0.3;
`

const SUNRISE_DEFS = `  // Coast to Coast's prize for Gold in all four forecasts. ${SUNRISE_MARK}
  { id: 'sunrise', n: 49, name: 'Sunrise', tier: 'epic', blurb: 'Coast to Coast prize: Gold in all 4 forecasts', unlock: { event: 'coast' },
    swatch: 'radial-gradient(circle at 50% 80%, #fff3c4 0 13%, transparent 14%), linear-gradient(180deg, #1e164e, #7a288a 32%, #f6624c 60%, #ffcd5c 80%, #58185a 81%, #1e164e)' },
`

function edit(file, find, put, mark = MARK) {
  let s = readFileSync(file, 'utf8')
  if (s.includes(mark)) return 0
  if (s.split(find).length !== 2) throw new Error(`jobskins: expected one ${JSON.stringify(find)} in ${file}`)
  writeFileSync(file, s.replace(find, put + find))
  return 1
}

export function apply(web) {
  const root = resolve(web)
  let n = 0
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', GLSL)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', DEFS)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', TRACK_GLSL, TRACK_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', TRACK_DEFS, TRACK_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', CORAL_GLSL, CORAL_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', CORAL_DEFS, CORAL_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', COPPER_GLSL, COPPER_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', COPPER_DEFS, COPPER_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', PEARL_GLSL, PEARL_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', PEARL_DEFS, PEARL_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', SEAFOAM_GLSL, SEAFOAM_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', SEAFOAM_DEFS, SEAFOAM_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', JAILBIRD_GLSL, JAILBIRD_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', JAILBIRD_DEFS, JAILBIRD_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', GEODE_GLSL, GEODE_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', GEODE_DEFS, GEODE_MARK)
  n += edit(join(root, 'src/scene/skins.ts'), '  } else if (id == 33) {', SUNRISE_GLSL, SUNRISE_MARK)
  n += edit(join(root, 'src/game/data.ts'), ']\nexport const skinDef', SUNRISE_DEFS, SUNRISE_MARK)
  return n
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const n = apply(process.argv[2] ?? '../web')
  console.log(n ? `jobskins: ${n} edits (Checkered Cab, Express Stripe, Blueprint, Coral Reef, Desert Copper, Glacier Pearl, Seafoam 1955, Jailbird Stripes, Geode, Sunrise)` : 'jobskins: already there')
}
