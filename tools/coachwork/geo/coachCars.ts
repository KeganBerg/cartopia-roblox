// Which cars get their wheels put inside their bodies, and how (Roblox only, tools/coachwork).
import { coach, type Fit } from './coach'
import { finish } from './finish'
import { TOPS } from './workshopSeat'

// Wheels out in the open by design: open-wheelers, hot rods, monster trucks, period cars with
// fenders of their own, tanks and rockets. Drawn as they were.
const OPEN_WHEELS = new Set(['monoposto', 'svc:transporter', 'svc:boxrig', 'svc:tuktuk', 'lancer', 'comet', 'orbita', 'firebolt', 'dunerunner', 'tusker', 'crusher', 'tomahawk', 'sunskate', 'paddle', 'phantom', 'motherlode', 'tidebreaker', 'hayloft', 'phantasm', 'silvercomet', 'svc:pickup55', 'svc:truck55', 'svc:fire34', 'cw_hotrod_n', 'cw_hotrod_f', 'cw_hotrod_l'])
export const FITS: Record<string, Fit> = {}

export function coachCar(k: Parameters<typeof coach>[0], id: string, own: { wz: number; r: number; tyre: number }) {
  if (OPEN_WHEELS.has(id)) { if (!TOPS[id]) finish(k, id, null); return null }
  // (The workshop's bodies, TOPS, are drawn round wheels already the right size.)
  const c = coach(k, id, own, { ...(TOPS[id] && { r: own.r, keep: true }), ...FITS[id] })
  if (!TOPS[id]) finish(k, id, c)
  return c
}
