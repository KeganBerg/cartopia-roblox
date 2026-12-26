// Bakes the web game's currency icons (CoinIcon, BuckIcon, PartsIcon and FuelIcon in the web
// repo's src/ui/Icon.tsx) and the Drive button's car and town into one picture Roblox can show, so the HUD's coin, gem and parts pills
// draw the web's smooth vector art instead of emoji or shapes built from frames. Each icon is
// drawn ICON pixels square, side by side, with a pixel of clear space round it so neighbours
// never bleed in when Roblox scales it down.
// Writes build/icons/icons.png and build/icons/list.json for tools/models/upload.mjs
// ("icons:<name>"), and src/shared/IconImages.luau with the uploaded id from
// tools/models/assets.json. Run it again after uploading to fill the id in.
//
//   node tools/icons/build.mjs

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const OUT = join(ROOT, 'build/icons')
mkdirSync(OUT, { recursive: true })

const ICON = 128
const CELL = ICON + 4
// Seven to a row: Roblox shrinks any picture wider than 1024 pixels.
const COLS = 7

// The web's drop shadow under each icon (theme.css .cur: drop-shadow(0 1px 0 rgba(0,0,0,.25))),
// in the icon's own 24-unit grid.
const shadow = (body) => `<filter id="d" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="1" stdDeviation="0" flood-color="#000" flood-opacity=".25"/></filter><g filter="url(#d)">${body}</g>`

const teeth = [0, 45, 90, 135, 180, 225, 270, 315]
// Copied from src/ui/Icon.tsx in the web repo; keep them the same.
const SVG = {
  coin: `<circle cx="12" cy="12.8" r="10.5" fill="#b86e00"/>
<circle cx="12" cy="11.6" r="10.5" fill="#ffc533"/>
<circle cx="12" cy="11.6" r="7.6" fill="#ffd95c" stroke="#e8a20c" stroke-width="1.4"/>
<path d="M12.9 6.8v1a3 3 0 0 1 2.3 1.6l-1.5.8a1.6 1.6 0 0 0-1.6-.9c-.8 0-1.3.4-1.3.9 0 .6.6.8 1.7 1.1 1.7.4 3 1 3 2.7 0 1.3-1 2.3-2.6 2.5v1h-1.6v-1a3.2 3.2 0 0 1-2.6-1.8l1.5-.8a1.8 1.8 0 0 0 1.8 1.1c.9 0 1.4-.4 1.4-1s-.6-.8-1.8-1.1c-1.5-.4-2.8-1-2.8-2.6 0-1.2.9-2.2 2.4-2.5v-1Z" fill="#a35f00"/>`,
  bucks: `<path d="M7 3.5h10l5 6.2L12 21.8 2 9.7Z" fill="#0d5fb3" transform="translate(0 1)"/>
<path d="M7 3.5h10l5 6.2L12 21.8 2 9.7Z" fill="#35a8ff"/>
<path d="M7 3.5h10l5 6.2H2Z" fill="#8fd3ff"/>
<path d="m7 3.5 2.5 6.2L12 3.5l2.5 6.2L17 3.5M2 9.7h20M9.5 9.7 12 21.8l2.5-12.1" fill="none" stroke="#1676d2" stroke-width=".9" stroke-linejoin="round"/>
<path d="M8 5h2.3l-1.4 3.4L7 6.3Z" fill="#fff" opacity=".8"/>`,
  parts: `<g transform="translate(0 1)" fill="#4a5560">${teeth.map((a) => `<rect x="10" y="1" width="4" height="5" rx="1" transform="rotate(${a} 12 12)"/>`).join('')}<circle cx="12" cy="12" r="7.5"/></g>
<g fill="#a9b6c2">${teeth.map((a) => `<rect x="10" y="1" width="4" height="5" rx="1" transform="rotate(${a} 12 12)"/>`).join('')}<circle cx="12" cy="12" r="7.5"/></g>
<circle cx="12" cy="12" r="5.6" fill="#cfd8e0"/>
<circle cx="12" cy="12" r="2.8" fill="#4a5560"/>`,
  fuel: `<path d="M7 2.5h5l1.5 1.5H18a2 2 0 0 1 2 2V20a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8.5Z" fill="#9b1c1c" transform="translate(0 1)"/>
<path d="M7 2.5h5l1.5 1.5H18a2 2 0 0 1 2 2V20a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8.5Z" fill="#f04438"/>
<path d="M8.5 1.5h4v3h-4Z" fill="#3a4148"/>
<path d="M12 9.5c1.8 2.4 3 4 3 5.6a3 3 0 0 1-6 0c0-1.6 1.2-3.2 3-5.6Z" fill="#fff"/>
<path d="M6 9.2 8.6 6.5H17" stroke="#fff" stroke-opacity=".45" stroke-width="1.2" fill="none" stroke-linecap="round"/>`,
  // The HUD's Drive button (Roblox only, no web original): a red car side on, and the town it
  // takes you back to. Drawn here so they sit dead centre, which emoji glyphs don't (the car's
  // ink spans 2 to 22 across and 6 to 18 down, the town's 3 to 21 down: both centred).
  car: `<g transform="translate(-1 -1.85)"><path d="M3 15.2c0-1.3.7-2.2 1.9-2.5l2.2-.6 2.6-3.3c.5-.6 1.2-.9 2-.9h3.6c.8 0 1.5.4 2 1l2.3 3 1.6.4c1.1.3 1.8 1.2 1.8 2.3v1.8c0 .6-.4 1-1 1H4c-.6 0-1-.4-1-1Z" fill="#a3161c" transform="translate(0 1)"/>
<path d="M3 15.2c0-1.3.7-2.2 1.9-2.5l2.2-.6 2.6-3.3c.5-.6 1.2-.9 2-.9h3.6c.8 0 1.5.4 2 1l2.3 3 1.6.4c1.1.3 1.8 1.2 1.8 2.3v1.8c0 .6-.4 1-1 1H4c-.6 0-1-.4-1-1Z" fill="#ef3e3e"/>
<path d="M8.6 12.1 10.6 9.6c.3-.3.6-.5 1-.5h1.6v3Zm5.8 0v-3h1.3c.4 0 .8.2 1 .5l1.9 2.5Z" fill="#bfe6ff"/>
<path d="M5 13.4h14" stroke="#fff" stroke-opacity=".35" stroke-width=".9" stroke-linecap="round"/>
<circle cx="7.6" cy="17.3" r="2.5" fill="#263238"/><circle cx="7.6" cy="17.3" r="1.1" fill="#cfd8dc"/>
<circle cx="16.6" cy="17.3" r="2.5" fill="#263238"/><circle cx="16.6" cy="17.3" r="1.1" fill="#cfd8dc"/>
<rect x="19.6" y="13.6" width="1.6" height="1.2" rx=".5" fill="#ffe082"/></g>`,
  town: `<g transform="translate(0 -1)"><g transform="translate(0 1)" fill="#1f3358"><rect x="2.5" y="10" width="6" height="11" rx="1"/><rect x="8" y="4" width="7" height="17" rx="1"/><rect x="14.5" y="8" width="7" height="13" rx="1"/></g>
<rect x="2.5" y="10" width="6" height="11" rx="1" fill="#5aa9ff"/>
<rect x="8" y="4" width="7" height="17" rx="1" fill="#ffb547"/>
<rect x="14.5" y="8" width="7" height="13" rx="1" fill="#4fd1c5"/>
<g fill="#fff" opacity=".85"><rect x="4" y="12" width="1.4" height="1.4" rx=".3"/><rect x="6" y="12" width="1.4" height="1.4" rx=".3"/><rect x="4" y="15" width="1.4" height="1.4" rx=".3"/><rect x="6" y="15" width="1.4" height="1.4" rx=".3"/>
<rect x="9.6" y="6.5" width="1.5" height="1.5" rx=".3"/><rect x="12" y="6.5" width="1.5" height="1.5" rx=".3"/><rect x="9.6" y="9.5" width="1.5" height="1.5" rx=".3"/><rect x="12" y="9.5" width="1.5" height="1.5" rx=".3"/><rect x="9.6" y="12.5" width="1.5" height="1.5" rx=".3"/><rect x="12" y="12.5" width="1.5" height="1.5" rx=".3"/>
<rect x="16" y="10.5" width="1.5" height="1.5" rx=".3"/><rect x="18.5" y="10.5" width="1.5" height="1.5" rx=".3"/><rect x="16" y="13.5" width="1.5" height="1.5" rx=".3"/><rect x="18.5" y="13.5" width="1.5" height="1.5" rx=".3"/></g>
<rect x="10.4" y="17" width="2.2" height="4" rx=".4" fill="#7a4a00"/></g>`,
  // The Cars garage (client/GarageKit): its tabs, mod slots and the little marks on its rows,
  // so no emoji (some don't exist on every phone) can go missing there.
  tune: `<g transform="rotate(45 12 12)"><path d="M10.3 9.5h3.4v11a1.7 1.7 0 0 1-3.4 0Z" fill="#78909c"/><path d="M10.3 14.5h3.4v6a1.7 1.7 0 0 1-3.4 0Z" fill="#ff9f1a"/><path d="M7.6 2.6a5 5 0 0 0 1.6 7.9h5.6a5 5 0 0 0 1.6-7.9v3.6l-2.2 1.5h-4.4L7.6 6.2Z" fill="#b0bec5"/><path d="M8.6 4.2v2.4l1.8 1.1" stroke="#fff" stroke-opacity=".6" stroke-width=".9" fill="none" stroke-linecap="round"/></g>`,
  mods: `<rect x="5.6" y="10" width="2.6" height="7.5" fill="#37474f"/><rect x="15.8" y="9" width="2.6" height="8.5" fill="#37474f"/>
<path d="M2 7.6 22 4.8v4.6L2 12.2Z" fill="#a3161c" transform="translate(0 1)"/><path d="M2 7.6 22 4.8v4.6L2 12.2Z" fill="#ef3e3e"/><path d="M2.6 8.1 21.4 5.5" stroke="#fff" stroke-opacity=".5" stroke-width="1" stroke-linecap="round"/>
<rect x="2.5" y="16.5" width="19" height="5" rx="2.2" fill="#455a64"/><rect x="3.5" y="17.2" width="17" height="1.4" rx=".7" fill="#78909c"/>`,
  paint: `<path d="M12 2.5C6.4 2.5 2.5 6.6 2.5 11.9c0 5.2 4.1 9.6 9.3 9.6 1.6 0 2.5-.9 2.5-2.1 0-1.4-1.2-1.9-1.2-3.1 0-1 .8-1.8 2-1.8h2.7c2.7 0 4.7-2 4.7-4.9 0-4.1-4.6-7.1-10.5-7.1Z" fill="#c98a2e" transform="translate(0 1)"/>
<path d="M12 2.5C6.4 2.5 2.5 6.6 2.5 11.9c0 5.2 4.1 9.6 9.3 9.6 1.6 0 2.5-.9 2.5-2.1 0-1.4-1.2-1.9-1.2-3.1 0-1 .8-1.8 2-1.8h2.7c2.7 0 4.7-2 4.7-4.9 0-4.1-4.6-7.1-10.5-7.1Z" fill="#ffd38a"/>
<circle cx="6.8" cy="12.4" r="2" fill="#ef3e3e"/><circle cx="8.4" cy="7.3" r="2" fill="#2f7ff0"/><circle cx="13.6" cy="5.8" r="2" fill="#43c463"/><circle cx="18.2" cy="8.6" r="2" fill="#a05cf0"/>`,
  custom: `<g transform="rotate(40 12 12)"><rect x="10.5" y="1" width="3" height="11.5" rx="1.5" fill="#8d5a2b"/><rect x="11.1" y="2" width="1" height="9" rx=".5" fill="#c08550"/><rect x="9.8" y="12" width="4.4" height="3.6" rx=".6" fill="#cfd8dc"/><path d="M9.8 15.6h4.4c0 3.3-1.1 5.9-2.2 6.9-1.1-1-2.2-3.6-2.2-6.9Z" fill="#ff4f8b"/></g>`,
  trim: `<path d="M11 1.5c.9 4.8 2.6 6.5 7.4 7.4-4.8.9-6.5 2.6-7.4 7.4-.9-4.8-2.6-6.5-7.4-7.4 4.8-.9 6.5-2.6 7.4-7.4Z" fill="#ffc533" stroke="#e8a20c" stroke-width=".8" stroke-linejoin="round"/>
<path d="M18.5 13.2c.5 2.4 1.3 3.2 3.7 3.7-2.4.5-3.2 1.3-3.7 3.7-.5-2.4-1.3-3.2-3.7-3.7 2.4-.5 3.2-1.3 3.7-3.7Z" fill="#ffe066" stroke="#e8a20c" stroke-width=".6" stroke-linejoin="round"/>
<circle cx="5.5" cy="18.5" r="1.6" fill="#ffe066"/>`,
  hats: `<rect x="6.5" y="3" width="11" height="14" rx="1.6" fill="#263238"/><rect x="7.6" y="4" width="2" height="8" rx="1" fill="#546e7a"/><rect x="6.5" y="12" width="11" height="2.8" fill="#a05cf0"/>
<rect x="2" y="16.2" width="20" height="4" rx="2" fill="#11181c" transform="translate(0 .8)"/><rect x="2" y="16.2" width="20" height="4" rx="2" fill="#37474f"/>`,
  exhaust: `<circle cx="17.6" cy="11" r="3.2" fill="#b0bec5"/><circle cx="20" cy="6.6" r="2.5" fill="#cfd8dc"/><circle cx="15.6" cy="5.6" r="1.9" fill="#e3e9ee"/>
<rect x="1.5" y="13" width="12" height="6.4" rx="1.6" fill="#546e7a" transform="translate(0 1)"/><rect x="1.5" y="13" width="12" height="6.4" rx="1.6" fill="#90a4ae"/><rect x="2.5" y="14" width="9" height="1.3" rx=".6" fill="#fff" opacity=".5"/>
<circle cx="13.5" cy="16.2" r="3.9" fill="#cfd8dc"/><circle cx="13.5" cy="16.2" r="2.4" fill="#263238"/>`,
  kit: `<g transform="translate(0 -2.8)"><path d="M3 15.2c0-1.3.7-2.2 1.9-2.5l2.2-.6 2.6-3.3c.5-.6 1.2-.9 2-.9h3.6c.8 0 1.5.4 2 1l2.3 3 1.6.4c1.1.3 1.8 1.2 1.8 2.3v1.8c0 .6-.4 1-1 1H4c-.6 0-1-.4-1-1Z" fill="#1e4fbf" transform="translate(0 1)"/>
<path d="M3 15.2c0-1.3.7-2.2 1.9-2.5l2.2-.6 2.6-3.3c.5-.6 1.2-.9 2-.9h3.6c.8 0 1.5.4 2 1l2.3 3 1.6.4c1.1.3 1.8 1.2 1.8 2.3v1.8c0 .6-.4 1-1 1H4c-.6 0-1-.4-1-1Z" fill="#3d8bff"/>
<path d="M8.6 12.1 10.6 9.6c.3-.3.6-.5 1-.5h1.6v3Zm5.8 0v-3h1.3c.4 0 .8.2 1 .5l1.9 2.5Z" fill="#bfe6ff"/>
<path d="M2.6 16.4h18.8v1.6c0 .6-.4 1-1 1H3.6c-.6 0-1-.4-1-1Z" fill="#ff9f1a"/>
<circle cx="7.6" cy="17.8" r="2.4" fill="#263238"/><circle cx="7.6" cy="17.8" r="1" fill="#cfd8dc"/><circle cx="16.6" cy="17.8" r="2.4" fill="#263238"/><circle cx="16.6" cy="17.8" r="1" fill="#cfd8dc"/></g>`,
  hood: `<path d="M12 1.8c1.2 3.6 6 5.9 6 11.6a6 6 0 0 1-12 0c0-2.8 1.4-4.5 2.8-6.1.2 2 .9 3 2 3.6-.2-3.8.1-6.5 1.2-9.1Z" fill="#c43c00" transform="translate(0 1)"/>
<path d="M12 1.8c1.2 3.6 6 5.9 6 11.6a6 6 0 0 1-12 0c0-2.8 1.4-4.5 2.8-6.1.2 2 .9 3 2 3.6-.2-3.8.1-6.5 1.2-9.1Z" fill="#ff7a1a"/>
<path d="M12 11c1.4 2 2.9 3.3 2.9 5.4a2.9 2.9 0 0 1-5.8 0c0-1.7 1-2.9 2.9-5.4Z" fill="#ffd54f"/>`,
  rims: `<circle cx="12" cy="13" r="10" fill="#11181c"/><circle cx="12" cy="12" r="10" fill="#263238"/><circle cx="12" cy="12" r="7" fill="#cfd8dc"/><circle cx="12" cy="12" r="5.6" fill="#90a4ae"/>
<g fill="#eceff1">${[0, 72, 144, 216, 288].map((a) => `<rect x="11" y="5.6" width="2" height="6.4" rx="1" transform="rotate(${a} 12 12)"/>`).join('')}</g>
<circle cx="12" cy="12" r="2" fill="#455a64"/>`,
  tires: `<circle cx="11" cy="13.5" r="9.5" fill="#11181c" transform="translate(0 .8)"/><circle cx="11" cy="13.5" r="9.5" fill="#37474f"/>
<g fill="#263238">${teeth.map((a) => `<rect x="10" y="4" width="2" height="2.6" rx=".4" transform="rotate(${a + 22.5} 11 13.5)"/>`).join('')}</g>
<circle cx="11" cy="13.5" r="5" fill="#78909c"/><circle cx="11" cy="13.5" r="2.4" fill="#cfd8dc"/>
<path d="M19.5 1.2c1.7 2.4 2.8 3.8 2.8 5.2a2.8 2.8 0 0 1-5.6 0c0-1.4 1.1-2.8 2.8-5.2Z" fill="#35a8ff" stroke="#fff" stroke-width=".8"/>`,
  lights: `<circle cx="12" cy="10" r="8" fill="#fff3b0" opacity=".55"/><circle cx="12" cy="10" r="6.2" fill="#e8a20c" transform="translate(0 .8)"/><circle cx="12" cy="10" r="6.2" fill="#ffd54f"/><circle cx="10" cy="8" r="2" fill="#fff" opacity=".8"/>
<rect x="8.6" y="15.6" width="6.8" height="2.4" rx=".8" fill="#90a4ae"/><rect x="8.9" y="18" width="6.2" height="2.2" rx=".8" fill="#78909c"/><rect x="10.2" y="20.2" width="3.6" height="1.6" rx=".8" fill="#546e7a"/>`,
  stance: `<path d="M12 1.5 18 8h-3.8v8H18l-6 6.5L6 16h3.8V8H6Z" fill="#1e4fbf" transform="translate(0 .8)"/><path d="M12 1.5 18 8h-3.8v8H18l-6 6.5L6 16h3.8V8H6Z" fill="#3d8bff"/><path d="M12 3.4 15.6 7.2" stroke="#fff" stroke-opacity=".55" stroke-width="1" stroke-linecap="round"/>`,
  flag: `<rect x="3.6" y="2" width="2.2" height="20" rx="1.1" fill="#455a64"/>
<rect x="5.8" y="3" width="15" height="10.5" rx=".8" fill="#fff" stroke="#263238" stroke-width=".8"/>
<g fill="#263238"><rect x="5.8" y="3" width="3.75" height="3.5"/><rect x="13.3" y="3" width="3.75" height="3.5"/><rect x="9.55" y="6.5" width="3.75" height="3.5"/><rect x="17.05" y="6.5" width="3.75" height="3.5"/><rect x="5.8" y="10" width="3.75" height="3.5"/><rect x="13.3" y="10" width="3.75" height="3.5"/></g>`,
  star: `<path d="m12 2.2 2.9 6 6.6.9-4.8 4.6 1.2 6.6L12 17.2l-5.9 3.1 1.2-6.6L2.5 9.1l6.6-.9Z" fill="#b86e00" transform="translate(0 1)"/><path d="m12 2.2 2.9 6 6.6.9-4.8 4.6 1.2 6.6L12 17.2l-5.9 3.1 1.2-6.6L2.5 9.1l6.6-.9Z" fill="#ffc533" stroke="#e8a20c" stroke-width=".8" stroke-linejoin="round"/>`,
  heart: `<path d="M12 21.2s-9-5.4-9-11.5A5 5 0 0 1 12 6.6a5 5 0 0 1 9 3.1c0 6.1-9 11.5-9 11.5Z" fill="#a3164f" transform="translate(0 1)"/><path d="M12 21.2s-9-5.4-9-11.5A5 5 0 0 1 12 6.6a5 5 0 0 1 9 3.1c0 6.1-9 11.5-9 11.5Z" fill="#ff4f8b"/><path d="M6.2 8.6a2.6 2.6 0 0 1 2.4-1.8" stroke="#fff" stroke-opacity=".7" stroke-width="1.3" fill="none" stroke-linecap="round"/>`,
  lock: `<path d="M7.6 10.5V7.6a4.4 4.4 0 0 1 8.8 0v2.9" stroke="#90a4ae" stroke-width="2.8" fill="none"/>
<rect x="4" y="10" width="16" height="12" rx="2.6" fill="#b86e00" transform="translate(0 1)"/><rect x="4" y="10" width="16" height="12" rx="2.6" fill="#ffb300"/>
<circle cx="12" cy="15" r="1.8" fill="#7a4a00"/><rect x="11.1" y="15.5" width="1.8" height="3.8" rx=".8" fill="#7a4a00"/>`,
  bolt: `<path d="M14 1.5 4.5 13.6h6.3l-1.6 8.9 10.3-12.8h-6.6Z" fill="#b86e00" transform="translate(0 1)"/><path d="M14 1.5 4.5 13.6h6.3l-1.6 8.9 10.3-12.8h-6.6Z" fill="#ffd54f" stroke="#e8a20c" stroke-width=".8" stroke-linejoin="round"/>`,
  check: `<circle cx="12" cy="13" r="10" fill="#1b5e20"/><circle cx="12" cy="12" r="10" fill="#43a047"/><path d="m6.8 12.4 3.5 3.5 7-7.4" stroke="#fff" stroke-width="2.8" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`,
  trophy: `<g fill="none" stroke-width="2.2" stroke-linecap="round"><path d="M6.4 5.2H3.6v1.4a4 4 0 0 0 4 4" stroke="#b86e00" transform="translate(0 1)"/><path d="M17.6 5.2h2.8v1.4a4 4 0 0 1-4 4" stroke="#b86e00" transform="translate(0 1)"/><path d="M6.4 5.2H3.6v1.4a4 4 0 0 0 4 4" stroke="#ffc533"/><path d="M17.6 5.2h2.8v1.4a4 4 0 0 1-4 4" stroke="#ffc533"/></g>
<g transform="translate(0 1)" fill="#b86e00"><path d="M6 2.5h12v6a6 6 0 0 1-12 0Z"/><rect x="10.5" y="14" width="3" height="4"/><rect x="6.5" y="17.5" width="11" height="4" rx="1.2"/></g>
<path d="M6 2.5h12v6a6 6 0 0 1-12 0Z" fill="#ffc533" stroke="#e8a20c" stroke-width=".8" stroke-linejoin="round"/><rect x="10.5" y="14" width="3" height="4" fill="#e8a20c"/><rect x="6.5" y="17.5" width="11" height="4" rx="1.2" fill="#8d5a2b"/><rect x="8.5" y="18.8" width="7" height="1.4" rx=".7" fill="#ffc533"/><path d="M9 4.5v3.6a3 3 0 0 0 1.6 2.6" stroke="#fff" stroke-opacity=".7" stroke-width="1.2" fill="none" stroke-linecap="round"/>`,
  // The Daily Spin jackpot's crown: three points, a gem on each tip, a band with a ruby.
  crown: `<g transform="translate(0 1)" fill="#b86e00"><path d="M2.6 8.2 7.4 12 12 4.4 16.6 12l4.8-3.8-1.8 11.2H4.4Z"/><rect x="4.2" y="17.6" width="15.6" height="3.6" rx="1.4"/></g>
<path d="M2.6 8.2 7.4 12 12 4.4 16.6 12l4.8-3.8-1.8 11.2H4.4Z" fill="#ffc533" stroke="#e8a20c" stroke-width=".8" stroke-linejoin="round"/>
<rect x="4.2" y="17.6" width="15.6" height="3.6" rx="1.4" fill="#ffb300" stroke="#e8a20c" stroke-width=".8"/>
<circle cx="12" cy="4.4" r="1.9" fill="#35a8ff" stroke="#fff" stroke-width=".6"/><circle cx="2.6" cy="8.2" r="1.6" fill="#ff4f8b" stroke="#fff" stroke-width=".6"/><circle cx="21.4" cy="8.2" r="1.6" fill="#ff4f8b" stroke="#fff" stroke-width=".6"/>
<circle cx="12" cy="19.4" r="1.3" fill="#e53935"/><path d="M6.6 14.6c1.2-.6 2.4-.9 3.6-1" stroke="#fff" stroke-opacity=".6" stroke-width="1" stroke-linecap="round" fill="none"/>`,
  // The HUD's Warp key (Roblox only): a gold map pin dropping into a glowing portal, so it reads
  // "go to a place" at a glance (the 🌀 emoji was a blue swirl lost on the purple key, phone
  // play-through 2026-12-21; the right-hand keys carry no words, Kegan's rule).
  warp: `<ellipse cx="12" cy="18.6" rx="9.6" ry="3.9" fill="#1b0f3d" transform="translate(0 .8)"/>
<ellipse cx="12" cy="18.6" rx="9.6" ry="3.9" fill="#3a1c78" stroke="#5ef0ff" stroke-width="1.5"/>
<ellipse cx="12" cy="18.6" rx="6.2" ry="2.3" fill="#8f6bff"/><ellipse cx="12" cy="18.6" rx="3" ry="1.1" fill="#d9f9ff"/>
<path d="M12 1.6a6.2 6.2 0 0 1 6.2 6.2c0 4.2-6.2 10.4-6.2 10.4S5.8 12 5.8 7.8A6.2 6.2 0 0 1 12 1.6Z" fill="#b86e00" transform="translate(0 1)"/>
<path d="M12 1.6a6.2 6.2 0 0 1 6.2 6.2c0 4.2-6.2 10.4-6.2 10.4S5.8 12 5.8 7.8A6.2 6.2 0 0 1 12 1.6Z" fill="#ffc533" stroke="#e8a20c" stroke-width=".8" stroke-linejoin="round"/>
<circle cx="12" cy="7.8" r="2.5" fill="#fff"/><path d="M8.4 5.6a4 4 0 0 1 2.2-2" stroke="#fff" stroke-opacity=".7" stroke-width="1.1" fill="none" stroke-linecap="round"/>`,
}
// The Store's luck potions (Roblox only; Kegan, 2026-12-14: "detail pass icons"), in place of the
// flat 🧪 ⚗️ 🔮 🌟 emoji: drawn finer on a 96-unit grid with the game's dark outline, glass
// highlights, bubbles and sparkles. Named potion_<RollOdds.POTIONS id>.
const L = '#1b2233' // outline
const W = 3.2 // outline width
const sparkle = (x, y, r, c = '#fff') => `<path d="M${x} ${y - r}C${x + r * 0.18} ${y - r * 0.18} ${x + r * 0.18} ${y - r * 0.18} ${x + r} ${y}C${x + r * 0.18} ${y + r * 0.18} ${x + r * 0.18} ${y + r * 0.18} ${x} ${y + r}C${x - r * 0.18} ${y + r * 0.18} ${x - r * 0.18} ${y + r * 0.18} ${x - r} ${y}C${x - r * 0.18} ${y - r * 0.18} ${x - r * 0.18} ${y - r * 0.18} ${x} ${y - r}Z" fill="${c}"/>`
const cork = (x, y, w, h) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3" fill="#b5763a" stroke="${L}" stroke-width="${W}"/>
<rect x="${x + 3}" y="${y + 2.5}" width="${w * 0.28}" height="${h - 5}" rx="1.5" fill="#dca36a"/>
<path d="M${x + 2} ${y + h - 4}h${w - 4}" stroke="#8a5424" stroke-width="2"/>`
const grad = (id, a, b) => `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`

const POTIONS = {
  // Lucky: a round flask of bubbling green with a four-leaf clover on the glass.
  potion_lucky: `<defs>${grad('lg', '#8ff06a', '#1f9a3a')}<clipPath id="lc"><circle cx="48" cy="61" r="27"/></clipPath></defs>
<path d="M39 22h18v15.5a28 28 0 1 1-18 0Z" fill="#0f1a2a" transform="translate(0 3)" opacity=".35"/>
<path d="M39 22h18v15.5a28 28 0 1 1-18 0Z" fill="#e9f7ff" fill-opacity=".55"/>
<g clip-path="url(#lc)"><rect x="14" y="52" width="68" height="40" fill="url(#lg)"/><ellipse cx="48" cy="52.5" rx="27" ry="5" fill="#b9ff9a"/>
<circle cx="36" cy="70" r="3.4" fill="#d8ffc6" opacity=".85"/><circle cx="58" cy="64" r="2.4" fill="#d8ffc6" opacity=".85"/><circle cx="52" cy="78" r="2" fill="#d8ffc6" opacity=".8"/></g>
<g transform="translate(48 69)"><g fill="#147a2c" stroke="#0b4d1b" stroke-width="1.2">${[0, 90, 180, 270].map((a) => `<path transform="rotate(${a})" d="M0 0C-1-6-8-7-8-2.5C-8 1-4 2 0 0Z"/>`).join('')}</g><path d="M0 0q2 6 5 8" stroke="#0b4d1b" stroke-width="2" fill="none" stroke-linecap="round"/></g>
<path d="M39 22h18v15.5a28 28 0 1 1-18 0Z" fill="none" stroke="${L}" stroke-width="${W}" stroke-linejoin="round"/>
<path d="M28 52a22 22 0 0 0-3 17" stroke="#fff" stroke-width="4" stroke-linecap="round" fill="none" opacity=".9"/><path d="M42 27v9" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".8"/>
<rect x="36" y="19" width="24" height="7" rx="3" fill="#d7ecf7" stroke="${L}" stroke-width="${W}"/>
${cork(40, 7, 16, 13)}
<circle cx="44" cy="44" r="2.6" fill="#b9ff9a" stroke="${L}" stroke-width="1.4"/><circle cx="51" cy="38" r="1.8" fill="#b9ff9a" stroke="${L}" stroke-width="1.2"/>
${sparkle(77, 30, 7)}${sparkle(18, 38, 4.5)}`,

  // Super: a tall cone flask of glowing blue with a lightning bolt.
  potion_super: `<defs>${grad('sg', '#7fd4ff', '#1559d6')}<clipPath id="sc"><path d="M40 33V14h16v19l22 44a6 6 0 0 1-5.4 8.7H23.4A6 6 0 0 1 18 77Z"/></clipPath></defs>
<path d="M40 33V14h16v19l22 44a6 6 0 0 1-5.4 8.7H23.4A6 6 0 0 1 18 77Z" fill="#0f1a2a" transform="translate(0 3)" opacity=".35"/>
<path d="M40 33V14h16v19l22 44a6 6 0 0 1-5.4 8.7H23.4A6 6 0 0 1 18 77Z" fill="#e9f7ff" fill-opacity=".55"/>
<g clip-path="url(#sc)"><rect x="10" y="50" width="76" height="40" fill="url(#sg)"/><ellipse cx="48" cy="50.5" rx="22" ry="4" fill="#bdeaff"/>
<circle cx="34" cy="74" r="2.6" fill="#e0f6ff" opacity=".85"/><circle cx="62" cy="70" r="2" fill="#e0f6ff" opacity=".85"/></g>
<path d="M51 55 41 69h7l-3 11 11-15h-7Z" fill="#ffe14d" stroke="${L}" stroke-width="1.8" stroke-linejoin="round"/>
<path d="M40 33V14h16v19l22 44a6 6 0 0 1-5.4 8.7H23.4A6 6 0 0 1 18 77Z" fill="none" stroke="${L}" stroke-width="${W}" stroke-linejoin="round"/>
<path d="M36 42 26 62" stroke="#fff" stroke-width="4" stroke-linecap="round" opacity=".9"/><path d="M44 17v13" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".8"/>
<rect x="36" y="13" width="24" height="7" rx="3" fill="#d7ecf7" stroke="${L}" stroke-width="${W}"/>
${cork(40, 2, 16, 12)}
<circle cx="48" cy="40" r="2.2" fill="#bdeaff" stroke="${L}" stroke-width="1.3"/>
${sparkle(78, 36, 7)}${sparkle(17, 30, 4.5)}`,

  // Mega: a crystal ball of swirling purple on a gold stand.
  potion_mega: `<defs><radialGradient id="mg" cx=".38" cy=".35" r=".75"><stop offset="0" stop-color="#e7c4ff"/><stop offset=".45" stop-color="#a64dff"/><stop offset="1" stop-color="#4b148f"/></radialGradient>${grad('mgold', '#ffe27a', '#d48a00')}<clipPath id="mc"><circle cx="48" cy="42" r="29"/></clipPath></defs>
<ellipse cx="48" cy="86" rx="28" ry="6" fill="#0f1a2a" opacity=".3"/>
<path d="M27 70h42l6 12a3 3 0 0 1-2.7 4.3H23.7A3 3 0 0 1 21 82Z" fill="url(#mgold)" stroke="${L}" stroke-width="${W}" stroke-linejoin="round"/>
<path d="M27 76h42" stroke="#a86400" stroke-width="2"/><circle cx="48" cy="79" r="3" fill="#ff4f8b" stroke="${L}" stroke-width="1.4"/>
<circle cx="48" cy="42" r="29" fill="url(#mg)"/>
<g clip-path="url(#mc)" fill="none" stroke-linecap="round"><path d="M30 50c6 8 22 8 26-2s-6-16-14-12-4 12 4 10" stroke="#f3dcff" stroke-width="3.2" opacity=".75"/><path d="M24 34c10-8 30-10 44 4" stroke="#c98bff" stroke-width="2.4" opacity=".7"/></g>
<g fill="#fff">${sparkle(58, 52, 3.6)}${sparkle(36, 30, 2.6)}<circle cx="62" cy="34" r="1.4"/><circle cx="40" cy="58" r="1.2"/></g>
<circle cx="48" cy="42" r="29" fill="none" stroke="${L}" stroke-width="${W}"/>
<path d="M28 34a21 21 0 0 1 12-13" stroke="#fff" stroke-width="4.5" stroke-linecap="round" fill="none" opacity=".9"/><circle cx="27" cy="43" r="2.2" fill="#fff" opacity=".85"/>
${sparkle(82, 18, 7)}${sparkle(13, 22, 4.5)}`,

  // Miracle: a big golden star, bevelled into facets, glowing.
  potion_miracle: `<defs><radialGradient id="yg" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#fff3a0" stop-opacity=".9"/><stop offset="1" stop-color="#ffd23f" stop-opacity="0"/></radialGradient></defs>
<circle cx="48" cy="50" r="44" fill="url(#yg)"/>
${(() => {
  const pts = []
  for (let i = 0; i < 10; i++) {
    const a = -Math.PI / 2 + (i * Math.PI) / 5
    const r = i % 2 ? 17 : 38
    pts.push([48 + r * Math.cos(a), 52 + r * Math.sin(a)])
  }
  const d = 'M' + pts.map((p) => p.map((v) => v.toFixed(1)).join(' ')).join('L') + 'Z'
  const facets = pts.map((p, i) => {
    const q = pts[(i + 1) % 10]
    const light = [0, 9, 8, 1].includes(i)
    const dark = [3, 4, 5, 6].includes(i)
    return `<path d="M48 52L${p[0].toFixed(1)} ${p[1].toFixed(1)}L${q[0].toFixed(1)} ${q[1].toFixed(1)}Z" fill="${light ? '#ffe680' : dark ? '#f0a000' : '#ffc533'}"/>`
  }).join('')
  return `<path d="${d}" fill="#0f1a2a" opacity=".35" transform="translate(0 3)"/>${facets}<path d="${d}" fill="none" stroke="${L}" stroke-width="${W}" stroke-linejoin="round"/>`
})()}
<path d="M37 36 44 22" stroke="#fff" stroke-width="3.6" stroke-linecap="round" opacity=".9"/>
${sparkle(82, 22, 7)}${sparkle(14, 74, 5)}${sparkle(80, 78, 4)}`,
}
for (const [n, art] of Object.entries(POTIONS)) {
  SVG[n] = `<svg width="24" height="24" viewBox="0 0 96 96">${art}</svg>`
}
const names = Object.keys(SVG)

const layers = []
for (const [i, name] of names.entries()) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="${ICON}" height="${ICON}">${shadow(SVG[name])}</svg>`
  const png = await sharp(Buffer.from(svg), { density: 72 * (ICON / 24) }).resize(ICON, ICON).png().toBuffer()
  layers.push({ input: png, left: (i % COLS) * CELL + 2, top: Math.floor(i / COLS) * CELL + 2 })
}
const sheet = await sharp({ create: { width: CELL * Math.min(COLS, names.length), height: CELL * Math.ceil(names.length / COLS), channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
  .composite(layers)
  .png({ compressionLevel: 9 })
  .toBuffer()
const hash = createHash('sha1').update(sheet).digest('hex').slice(0, 8)
writeFileSync(join(OUT, 'icons.png'), sheet)
const entry = { key: 'icons', name: `icons-${hash}`, file: 'icons.png' }

// A white bar for the speedometer arcs (client/Arc): many of these, rotated and overlapping, make
// one smooth band. Roblox draws a picture's own outline with jagged edges once it is rotated, so
// the bar sits inside a clear border on every side and only its insides show: solid across the
// middle half of its length (neighbours overlap end to end), and fading out over about a screen
// pixel along its long edges, which become the band's smooth inner and outer edges.
const SOFT = 64
const PAD = 2
const FADE = 4
const CORE = 0.5
const px = Buffer.alloc(SOFT * SOFT * 4)
const clamp = (v) => Math.max(0, Math.min(1, v))
const across = (i) => clamp((Math.min(i, SOFT - 1 - i) + 0.5 - PAD) / FADE)
const along = (i) => clamp(Math.min(i, SOFT - 1 - i) + 0.5 - SOFT * (1 - CORE) / 2 + 0.5)
for (let y = 0; y < SOFT; y++) {
  for (let x = 0; x < SOFT; x++) {
    const o = (y * SOFT + x) * 4
    px[o] = px[o + 1] = px[o + 2] = 255
    px[o + 3] = Math.round(255 * across(y) * along(x))
  }
}
const soft = await sharp(px, { raw: { width: SOFT, height: SOFT, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
writeFileSync(join(OUT, 'soft.png'), soft)
const softEntry = { key: 'soft', name: `soft-${createHash('sha1').update(soft).digest('hex').slice(0, 8)}`, file: 'soft.png' }

// The HUD level dial's band, drawn whole (Kegan, 2026-12-14: it must be "one solid curved green
// line"; the soft bars above still left a bumpy edge at HUD size). One frame per DIAL_STEP
// degrees of fill, from 1 step to the full 240 degree sweep, each a smooth white arc with round
// ends; the HUD tints a full one grey for the track and the right one green on top
// (ImageRectOffset picks the frame). Same shape as before: radius 33, 8 thick, from -210 to 30
// degrees (0 points right, 90 down, as GuiObject.Rotation counts), in an 80 unit box centred on
// the dial's middle, drawn at DIAL px per box so it stays sharp on big screens.
const DIAL = 120
const DIAL_CELL = 128
const DIAL_COLS = 8
const DIAL_STEP = 4
const DIAL_FRAMES = 240 / DIAL_STEP
const arcPath = (deg) => {
  const k = DIAL / 80
  const pt = (a) => `${(40 + 33 * Math.cos((a * Math.PI) / 180)) * k} ${(40 + 33 * Math.sin((a * Math.PI) / 180)) * k}`
  const end = -210 + deg
  return `<path d="M${pt(-210)} A${33 * k} ${33 * k} 0 ${deg > 180 ? 1 : 0} 1 ${pt(end)}" fill="none" stroke="#fff" stroke-width="${8 * k}" stroke-linecap="round"/>`
}
const dialLayers = []
for (let f = 1; f <= DIAL_FRAMES; f++) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${DIAL}" height="${DIAL}">${arcPath(f * DIAL_STEP)}</svg>`
  const png = await sharp(Buffer.from(svg)).png().toBuffer()
  const i = f - 1
  dialLayers.push({ input: png, left: (i % DIAL_COLS) * DIAL_CELL + 4, top: Math.floor(i / DIAL_COLS) * DIAL_CELL + 4 })
}
const dialSheet = await sharp({ create: { width: DIAL_CELL * DIAL_COLS, height: DIAL_CELL * Math.ceil(DIAL_FRAMES / DIAL_COLS), channels: 4, background: { r: 255, g: 255, b: 255, alpha: 0 } } })
  .composite(dialLayers)
  .png({ compressionLevel: 9 })
  .toBuffer()
writeFileSync(join(OUT, 'dial.png'), dialSheet)
const dialEntry = { key: 'dial', name: `dial-${createHash('sha1').update(dialSheet).digest('hex').slice(0, 8)}`, file: 'dial.png' }

// The rank-up card's shields (client/Popups/RankUp; Kegan 2026-12-24: the shield drawn from frames
// had a jagged foot and its emblem read as a little box). One per theme, each with its own emblem in
// a medallion near the top: the taxi's roof light, a parcel, a police siren, a sheriff's star. The
// number and the ribbon go on top in the game. BADGE_W x BADGE_H each, 2 x 2 in one picture.
const BADGE_W = 264
const BADGE_H = 330
const BADGE_CELL_W = BADGE_W + 4
const BADGE_CELL_H = BADGE_H + 4
const BADGE_THEMES = {
  taxi: { inside: ['#4a4a52', '#2a2a30', '#111114'] },
  courier: { inside: ['#ff7a62', '#d8322a', '#8a1414'] },
  chase: { inside: ['#3a4078', '#1e2350', '#0a0d2a'] },
  cop: { inside: ['#3d78f0', '#2155c8', '#0c2670'] },
}
// The shield's outline, i units in from its outer edge (160 x 200 box): flat top with round
// shoulders, straight sides to y 96, then two curves meeting at the point.
const shieldPath = (i) => {
  const l = 6 + i, r = 154 - i, t = 6 + i, rr = Math.max(4, 24 - i * 0.7), side = 96, tip = 194 - i * 1.5
  return `M${l + rr} ${t}H${r - rr}Q${r} ${t} ${r} ${t + rr}V${side}C${r} ${side + 44 - i * 0.2} ${118 - i * 0.3} ${tip - 22} 80 ${tip}C${42 + i * 0.3} ${tip - 22} ${l} ${side + 44 - i * 0.2} ${l} ${side}V${t + rr}Q${l} ${t} ${l + rr} ${t}Z`
}
const EMBLEMS = {
  // The taxi's roof sign: a yellow light with a checker band, on its little stand.
  taxi: `<rect x="-17" y="7" width="34" height="5" rx="2" fill="#2a1600"/>
<path d="M-15 8 L-12 -9 Q-11.5 -12 -8.5 -12 H8.5 Q11.5 -12 12 -9 L15 8 Z" fill="#2a1600"/>
<path d="M-12.6 6 L-10 -8.2 Q-9.6 -10 -7.6 -10 H7.6 Q9.6 -10 10 -8.2 L12.6 6 Z" fill="url(#taxiG)"/>
<g>${[0, 1, 2, 3, 4, 5].map((k) => `<rect x="${-12 + k * 4}" y="-3" width="4" height="2.6" fill="${k % 2 ? '#fff' : '#2a1600'}"/><rect x="${-12 + k * 4}" y="-0.4" width="4" height="2.6" fill="${k % 2 ? '#2a1600' : '#fff'}"/>`).join('')}</g>
<path d="M-8 -8 H5 Q6.5 -8 6.2 -6.8 L6 -6 H-8.6 Z" fill="#fff" opacity=".7"/>`,
  // A parcel seen from above one corner: lid, front and side, taped across.
  courier: `<path d="M-15 -5 L0 -12 L15 -5 L15 10 L0 16 L-15 10 Z" fill="#2a1600" stroke="#2a1600" stroke-width="3" stroke-linejoin="round"/>
<path d="M-15 -5 L0 -12 L15 -5 L0 2 Z" fill="#f6d39a"/>
<path d="M-15 -5 L0 2 L0 16 L-15 10 Z" fill="#d9a35c"/>
<path d="M15 -5 L0 2 L0 16 L15 10 Z" fill="#b97a34"/>
<path d="M-8.2 -8.2 L6.8 -1.6 L6.8 12.6 L3.8 13.8 L3.8 -0.2 L-11.2 -6.8 Z" fill="#e53935"/>
<path d="M-8.2 -8.2 L6.8 -1.6 L3.8 -0.2 L-11.2 -6.8 Z" fill="#ff6b5e"/>
<path d="M-12 6 L-6 8.4 L-6 11.6 L-12 9.2 Z" fill="#fff" opacity=".85"/>`,
  // A police siren: a red and blue dome on a dark base, light rays either side.
  chase: `<rect x="-15" y="5" width="30" height="8" rx="3" fill="#2a1600"/>
<rect x="-13" y="6.5" width="26" height="4.5" rx="2" fill="#5b6270"/>
<path d="M-12 6 V-2 Q-12 -13 0 -13 Q12 -13 12 -2 V6 Z" fill="#2a1600"/>
<path d="M-9.6 5 V-2 Q-9.6 -10.6 0 -10.6 V5 Z" fill="url(#redG)"/>
<path d="M9.6 5 V-2 Q9.6 -10.6 0 -10.6 V5 Z" fill="url(#blueG)"/>
<path d="M-6.5 -2.5 Q-6.5 -7.5 -2 -8.4" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round" opacity=".8"/>`,
  // A sheriff's star, gold, with a ball on each point.
  cop: (() => {
    const pts = []
    for (let k = 0; k < 10; k++) {
      const a = -Math.PI / 2 + (k * Math.PI) / 5
      const rad = k % 2 ? 6.4 : 14.5
      pts.push(`${(Math.cos(a) * rad).toFixed(2)} ${(Math.sin(a) * rad + 1).toFixed(2)}`)
    }
    const balls = [0, 2, 4, 6, 8].map((k) => {
      const a = -Math.PI / 2 + (k * Math.PI) / 5
      return `<circle cx="${(Math.cos(a) * 14.5).toFixed(2)}" cy="${(Math.sin(a) * 14.5 + 1).toFixed(2)}" r="2.6" fill="url(#goldG)" stroke="#2a1600" stroke-width="1.6"/>`
    }).join('')
    return `<path d="M${pts.join('L')}Z" fill="url(#goldG)" stroke="#2a1600" stroke-width="2.6" stroke-linejoin="round"/>${balls}
<circle cx="0" cy="1" r="4.4" fill="#2155c8" stroke="#2a1600" stroke-width="1.6"/>
<path d="M-3 -6 L0 -11 L1.5 -6 Z" fill="#fff" opacity=".6"/>`
  })(),
}
const badgeSvg = (theme) => {
  const th = BADGE_THEMES[theme]
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 200" width="${BADGE_W}" height="${BADGE_H}">
<defs>
<linearGradient id="rimG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff4b0"/><stop offset=".45" stop-color="#ffc928"/><stop offset="1" stop-color="#c27400"/></linearGradient>
<linearGradient id="inG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${th.inside[0]}"/><stop offset=".55" stop-color="${th.inside[1]}"/><stop offset="1" stop-color="${th.inside[2]}"/></linearGradient>
<linearGradient id="glossG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".34"/><stop offset=".5" stop-color="#fff" stop-opacity=".1"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<radialGradient id="medG" cx=".5" cy=".35" r=".7"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#ffe9b0"/></radialGradient>
<linearGradient id="goldG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff1a0"/><stop offset="1" stop-color="#f0a000"/></linearGradient>
<linearGradient id="taxiG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff07a"/><stop offset="1" stop-color="#ffb300"/></linearGradient>
<linearGradient id="redG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff8a80"/><stop offset="1" stop-color="#d81b1b"/></linearGradient>
<linearGradient id="blueG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8ec5ff"/><stop offset="1" stop-color="#1e5fd8"/></linearGradient>
<clipPath id="inC"><path d="${shieldPath(15)}"/></clipPath>
</defs>
<path d="${shieldPath(0)}" fill="#5a3000" transform="translate(0 5)"/>
<path d="${shieldPath(0)}" fill="#2a1600"/>
<path d="${shieldPath(3.5)}" fill="url(#rimG)"/>
<path d="${shieldPath(5.5)}" fill="none" stroke="#fff8d0" stroke-width="1.4" opacity=".7"/>
<path d="${shieldPath(12.5)}" fill="#2a1600"/>
<path d="${shieldPath(15)}" fill="url(#inG)"/>
<g clip-path="url(#inC)"><rect x="0" y="0" width="160" height="96" fill="url(#glossG)"/></g>
<circle cx="80" cy="50" r="27" fill="#2a1600"/>
<circle cx="80" cy="50" r="24.5" fill="url(#rimG)"/>
<circle cx="80" cy="50" r="20.5" fill="#2a1600"/>
<circle cx="80" cy="50" r="18.8" fill="url(#medG)"/>
<g transform="translate(80 51) scale(${theme === 'taxi' ? 0.9 : 1})">${EMBLEMS[theme]}</g>
</svg>`
}
const badgeNames = Object.keys(BADGE_THEMES)
const badgeLayers = []
for (const [i, theme] of badgeNames.entries()) {
  const png = await sharp(Buffer.from(badgeSvg(theme)), { density: 72 * (BADGE_W / 160) }).resize(BADGE_W, BADGE_H).png().toBuffer()
  badgeLayers.push({ input: png, left: (i % 2) * BADGE_CELL_W + 2, top: Math.floor(i / 2) * BADGE_CELL_H + 2 })
}
const badgeSheet = await sharp({ create: { width: BADGE_CELL_W * 2, height: BADGE_CELL_H * 2, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
  .composite(badgeLayers)
  .png({ compressionLevel: 9 })
  .toBuffer()
writeFileSync(join(OUT, 'badges.png'), badgeSheet)
const badgeEntry = { key: 'badges', name: `badges-${createHash('sha1').update(badgeSheet).digest('hex').slice(0, 8)}`, file: 'badges.png' }
writeFileSync(join(OUT, 'list.json'), JSON.stringify([entry, softEntry, dialEntry, badgeEntry], null, 1))

const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const decal = assets[`icons:${entry.name}`]
const id = decal ? images[decal] ?? decal : 0
const softDecal = assets[`icons:${softEntry.name}`]
const softId = softDecal ? images[softDecal] ?? softDecal : 0
const dialDecal = assets[`icons:${dialEntry.name}`]
const dialId = dialDecal ? images[dialDecal] ?? dialDecal : 0
const badgeDecal = assets[`icons:${badgeEntry.name}`]
const badgeId = badgeDecal ? images[badgeDecal] ?? badgeDecal : 0
const lines = [
  '--!strict',
  '-- Generated by tools/icons/build.mjs from the web game\'s currency icons (ui/Icon.tsx); do not edit.',
  '-- sheet is 0 until tools/models/upload.mjs uploads it; the HUD then draws its own stand-ins.',
  '-- Each icon is size pixels square, at the given offset in the sheet.',
  '',
  'return {',
  `\tsheet = ${id},`,
  `\tsize = ${ICON},`,
  '\t-- The soft-edged white bar the speedometer arcs are drawn from (0 until uploaded).',
  `\tsoft = ${softId},`,
  '\t-- How much of its height is fade and border (the visible edge sits half way up the fade),',
  '\t-- and how much of its length is solid.',
  `\tsoftFade = ${(2 * PAD + FADE) / SOFT},`,
  `\tsoftCore = ${CORE},`,
  '\t-- The level dial\'s band, whole: frame f (1 to dialFrames) fills f * dialStep degrees, at',
  '\t-- dialOffset + ((f - 1) % dialCols, (f - 1) // dialCols) * dialCell, dialSize pixels square',
  '\t-- (0 until uploaded).',
  `\tdial = ${dialId},`,
  `\tdialSize = ${DIAL},`,
  `\tdialCell = ${DIAL_CELL},`,
  `\tdialCols = ${DIAL_COLS},`,
  `\tdialOffset = 4,`,
  `\tdialStep = ${DIAL_STEP},`,
  `\tdialFrames = ${DIAL_FRAMES},`,
  '\t-- The rank-up card\'s shields (client/Popups/RankUp), one per theme, badgeW x badgeH at',
  '\t-- badgeAt[theme] in the picture (0 until uploaded).',
  `\tbadges = ${badgeId},`,
  `\tbadgeW = ${BADGE_W},`,
  `\tbadgeH = ${BADGE_H},`,
  '\tbadgeAt = {',
  ...badgeNames.map((n, i) => `\t\t${n} = Vector2.new(${(i % 2) * BADGE_CELL_W + 2}, ${Math.floor(i / 2) * BADGE_CELL_H + 2}),`),
  '\t},',
  '\t-- Which of these are the image\'s own id already (tools/models/images.json), so the server',
  '\t-- needn\'t look them up (server/Splash).',
  `\tbaked = { ${[['sheet', decal], ['soft', softDecal], ['dial', dialDecal], ['badges', badgeDecal]].filter(([, d]) => d && images[d]).map(([k]) => `${k} = true`).join(', ')} },`,
  '\tat = {',
  ...names.map((n, i) => `\t\t${n} = Vector2.new(${(i % COLS) * CELL + 2}, ${Math.floor(i / COLS) * CELL + 2}),`),
  '\t},',
  '}',
  '',
]
writeFileSync(join(ROOT, 'src/shared/IconImages.luau'), lines.join('\n'))
console.log(`${names.length} icons, ${id ? 'uploaded' : 'not uploaded yet'}`)
