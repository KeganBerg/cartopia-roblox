--!nocheck
-- Quest givers and the city quests' props, as JSON for tools/check/giverclear.mjs.
local Q = require("../../src/shared/SideQuests")
local QP = require("../../src/shared/QuestProps")
local out, props = {}, {}
for _, q in Q.LIST do
  local g = q.giver
  if g then table.insert(out, string.format('{"id":"%s","name":"%s","x":%.3f,"y":%.3f,"z":%.3f,"city":%s}', q.id, g.name, g.x, g.y, g.z, tostring(g.city == true))) end
end
-- (The story's people standing at a step, the hotel's guests in Chapter 4 and Steele on his roof:
-- clear too.)
for _, q in Q.LIST do
  if q.story then
    for k, st in q.steps do
      if (st.rescue or st.meet) and q.giver and q.giver.city then
        table.insert(out, string.format('{"id":"%s step %d","name":"%s","x":%.3f,"y":%.3f,"z":%.3f,"city":true}', q.id, k, st.rescue and "guest" or st.meet, st.x, st.y, st.z))
      end
    end
  end
end
for _, g in QP.build() do
  local q = Q.byId[g.quest]
  -- (And the Breakaway's posters: one's on Velora's pavement.)
  if not ((q and q.giver and q.giver.city) or string.sub(g.id, 1, 11) == "breakPoster") then continue end
  local c, s = math.cos(g.yaw), math.sin(g.yaw)
  for _, p in g.pieces do
    if p.s == "Model" or (p.t or 0) >= 0.98 then continue end
    local x = g.x + p.u*c + p.v*s
    local z = g.z - p.u*s + p.v*c
    table.insert(props, string.format('{"g":"%s","n":"%s","x":%.3f,"y":%.3f,"z":%.3f,"w":%.3f,"h":%.3f,"d":%.3f,"ry":%.4f,"rz":%.4f,"rx":%.4f}', g.id, p.n or "?", x, g.y + p.y, z, p.w, p.h, p.d, (p.ry or 0) + g.yaw, p.rz or 0, p.rx or 0))
  end
end
print('{"givers":[' .. table.concat(out, ",") .. '],"props":[' .. table.concat(props, ",") .. ']}')
