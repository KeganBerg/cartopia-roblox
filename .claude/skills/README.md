# Claude Code skills for this repo

Three free skills from RoClicks (github.com/zriptic/roclicks-skills, MIT, see `LICENSE-roclicks.txt` and each
skill's own `LICENSE`; `roblox-vfx` also credits Roqer's MIT skills in `LICENSE-ROQER-SKILLS.txt`). Copied
2026-12-08 and reviewed file by file before adding.

| Skill | Use it for |
|---|---|
| `roblox-ui-maker` | menus, HUD, shops, popups: design in HTML first, approve, then build the ScreenGui |
| `roblox-vfx` | particle effects: boosts, crashes, confetti, pickups, shockwaves |
| `roblox-trailer` | shot list + Studio camera rigs for a game trailer |
| `impeccable` | design direction, critique, polish, "bolder", motion (pbakaus/impeccable, Apache 2.0, text only) |
| `design-taste-frontend` | Taste Skill (tasteskill.dev, Leonxlnx/taste-skill, MIT, text only): anti-generic taste rules |

## Cartopia rules win over the skills
- Never copy another game's UI or look: invented names and original art only. The ui-maker's 1:1 "remake"
  tools (`scripts/remake/`) and its remake lessons were removed for this reason.
- Never change economy numbers (prices, rewards, odds, XP) while restyling a screen.
- Phone first. The live game publishes from `main`; follow the repo's own Rojo layout (`src/`), not the
  skills' `roblox/ui/` example paths.
- Uploads to Roblox are permanent and moderated: say how many before uploading.

## Changed or left out on review
- Removed `roblox-ui-maker/scripts/remake/` (8 scripts for copying another game's UI pixel by pixel).
- Removed a ui-maker lesson that turned on HttpEnabled in the place to pull code from a local server.
- Not added: the pipeline, Studify and game-score skills, and the meshlab toolkit.

- `impeccable` (added 2026-12-08, commit fc0f3c8): removed `scripts/` (a launcher that downloads a binary,
  live-browser injection, a design hook that edits `.claude/settings.json`) and the references that only drive
  them (hooks, live, doctor, foundations, generate). Nothing else changed.
- `design-taste-frontend` (added 2026-12-08, commit 952435f): removed the Stop hook (ran `node gate.mjs` after
  every turn), all scripts (web photo search, real brand icon downloads, headless Chrome), the 40 MB asset kit
  and the gate/photos/icons references. It targets marketing websites: use its taste rules, not its pipeline.
- Neither is crypto-linked (Taste's site says "no token or coin"); neither copies other games' assets.

## Things to know
- No script phones home, collects data or needs an account. Network use is only: Google Fonts in preview
  HTML pages, a local preview server on 127.0.0.1, and downloading textures from ui-resources.com by hand.
- `roblox-ui-maker` expects an icon pack you own; none is included.
- `roblox-trailer`'s recorder (`record.py`) uses macOS `screencapture`; it won't record on Windows. Its Luau
  camera rigs and the ffmpeg editor work anywhere.
- `roblox-vfx/scripts/vfxtex.py preview` copies textures into Roblox Studio's local content folder (your
  computer only) and `clean-preview` deletes them again.
