// Works out, once, what the game would otherwise work out on every device as it joins (every
// quest's spots and the like: src/shared/Baked.luau), and writes it to src/shared/BakedData.luau.
// Run just before the place is built for publishing, so it always matches the code beside it; in
// the repo that file stays empty (--clear empties it again).
//
//   node tools/bake/bake.mjs [--clear]     (needs luau on the PATH)
import { execFileSync } from "node:child_process"
import { writeFileSync } from "node:fs"

const FILE = "src/shared/BakedData.luau"
const EMPTY = `--!nocheck
-- Empty in the repo: tools/bake/bake.mjs fills it in when the game is published (shared/Baked).
return {}
`
// (Emptied first: baking works everything out afresh.)
writeFileSync(FILE, EMPTY)
if (!process.argv.includes("--clear")) {
  const out = execFileSync("luau", ["-O2", "tools/bake/bake.luau"], { encoding: "utf8", maxBuffer: 1 << 28 })
  const keys = [...out.matchAll(/^D\["(\w+)"\] = /gm)].map((m) => m[1])
  if (!keys.length || !out.trimEnd().endsWith("return D")) throw new Error("bake.luau printed no data")
  writeFileSync(FILE, out)
  console.log(`baked ${keys.join(", ")}: ${Math.round(out.length / 1024)} KB`)
}
