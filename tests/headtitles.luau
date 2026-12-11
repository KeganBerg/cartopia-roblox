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
end
