import { readFileSync } from 'node:fs'
const { API_KEY: key, UNIVERSE: u, PLACE: p } = process.env
const headers = { 'x-api-key': key, 'Content-Type': 'application/json' }
const base = 'https://apis.roblox.com/cloud/v2'
let r = await fetch(`${base}/universes/${u}/places/${p}/luau-execution-session-tasks`, { method: 'POST', headers, body: JSON.stringify({ script: readFileSync('tools/check/horizon-diag.luau', 'utf8'), timeout: '300s' }) })
let task = await r.json()
console.log(r.status, JSON.stringify(task).slice(0, 300))
while (task.state && !['COMPLETE', 'FAILED', 'CANCELLED'].includes(task.state)) {
  await new Promise((s) => setTimeout(s, 5000))
  task = await (await fetch(`${base}/${task.path}`, { headers })).json()
}
console.log(JSON.stringify(task, null, 1))
const logs = await (await fetch(`${base}/${task.path}/logs`, { headers })).json()
console.log(JSON.stringify(logs).slice(0, 20000))
