--!nocheck
-- Tests for shared/HeadTitles: one tidy stack just over the head, aura name lowest.

local HeadTitles = require("../src/shared/HeadTitles")

return function(test)
	test("headtitles: close over the head, stacked in order", function()
		assert(HeadTitles.FIRST <= 2.2, "first line must stay close over the head")
		assert(HeadTitles.layout({ "AuraName" }).AuraName == HeadTitles.FIRST, "aura alone on the first line")
		local all = HeadTitles.layout({ "BossTitle", "AdventTitle", "AuraName", "KeyMasterTitle", "Other" })
		assert(all.AuraName == HeadTitles.FIRST, "aura lowest")
		assert(all.KeyMasterTitle == HeadTitles.FIRST + HeadTitles.GAP, "key master next")
		assert(all.AdventTitle == HeadTitles.FIRST + 2 * HeadTitles.GAP, "no gap for a missing title")
		assert(all.BossTitle == HeadTitles.FIRST + 3 * HeadTitles.GAP, "boss on top")
		assert(all.Other == nil, "unknown guis untouched")
	end)
	test("headtitles: hide all, show all, or equip one", function()
		local have = { "AuraName", "SideQuestTitle", "BossTitle" }
		local all = HeadTitles.shown(have, nil)
		assert(all.AuraName and all.SideQuestTitle and all.BossTitle, "unset shows every title")
		assert(next(HeadTitles.shown(have, "none")) == nil, "none hides every title")
		local one = HeadTitles.shown(have, "BossTitle")
		assert(one.BossTitle and not one.SideQuestTitle and not one.AuraName, "a pick shows only that title")
		local crew = HeadTitles.shown({ "CrewTag", "AuraName", "BossTitle" }, "BossTitle")
		assert(crew.CrewTag and crew.BossTitle and not crew.AuraName, "the crew's tag stays beside a pick")
		assert(HeadTitles.layout({ "AuraName", "CrewTag" }).CrewTag == HeadTitles.FIRST, "the crew's tag lowest")
		assert(next(HeadTitles.shown({ "CrewTag" }, "none")) == nil, "none hides it too")
		local gone = HeadTitles.shown(have, "AdventTitle")
		assert(gone.AuraName and gone.SideQuestTitle and gone.BossTitle, "a pick they no longer have shows all")
		assert(HeadTitles.clean("Whatever") == "all" and HeadTitles.clean(5) == "all", "junk is all")
		assert(HeadTitles.layout({ "BossTitle" }).BossTitle == HeadTitles.FIRST, "the one shown sits right over the head")
	end)
end
