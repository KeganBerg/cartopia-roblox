--!nocheck
-- Tests for the Spanish and Portuguese (shared/Translate with the converted shared/I18n
-- dictionaries), against what the web's src/i18n/translate.test.ts expects of the same lines.

local Translate = require("../src/shared/Translate")

local function load(lang)
	local d = "../src/shared/I18n/" .. lang .. "/"
	local parts = {}
	for i = 1, 9 do
		local ok, p = pcall(require, d .. "exact" .. i)
		if not ok then
			break
		end
		table.insert(parts, p)
	end
	return Translate.compile(parts, require(d .. "pats"))
end

return function(test)
	local es = load("es")
	local pt = load("pt")
	test("lang: both dictionaries load, thousands of lines each", function()
		local n = 0
		for _ in es.exact do
			n += 1
		end
		assert(n > 2000, `es has {n} lines`)
		assert(next(pt.exact) ~= nil, "pt is empty")
	end)
	test("lang: exact lines, patterns with gaps and unknown text", function()
		assert(Translate.lookup(es, "+ Add") == "+ Agregar", Translate.lookup(es, "+ Add"))
		assert(Translate.lookup(es, "+1 fuel in 42s") == "+1 gasolina en 42s", tostring(Translate.lookup(es, "+1 fuel in 42s")))
		assert(Translate.lookup(es, "Zorblax Quux") == nil)
		assert(Translate.lookup(es, "123") == nil)
	end)
	test("lang: a count in brackets, parts joined with ·, spaces kept", function()
		local add = Translate.lookup(es, "+ Add")
		assert(Translate.lookup(es, "+ Add (3)") == add .. " (3)")
		assert(Translate.lookup(es, "+ Add · Zorblax") == add .. " · Zorblax")
		assert(Translate.text(es, " + Add ") == " " .. add .. " ")
		assert(Translate.lookup(es, "🌐  Language") == "🌐  Idioma", tostring(Translate.lookup(es, "🌐  Language")))
	end)
	test("lang: the race menu's lane headings are in both", function()
		for _, en in { "Story", "Events", "Free play", "Quick race" } do
			assert(Translate.lookup(es, en) ~= nil, `es lacks {en}`)
			assert(Translate.lookup(pt, en) ~= nil, `pt lacks {en}`)
		end
	end)
	test("lang: no dots between parts of a line, in any language", function()
		assert(Translate.nodots("⚔️ Challenger · $500") == "⚔️ Challenger   $500")
		assert(Translate.nodots("Chapter 2/5 · ⭐ 3/9") == "Chapter 2/5   ⭐ 3/9")
		assert(Translate.nodots("· Boss race ·") == "Boss race")
		assert(Translate.nodots("No dots here") == "No dots here")
		local es_line = Translate.text(es, "Chapter 2 · Back Streets") or "Chapter 2 · Back Streets"
		assert(not string.find(Translate.nodots(es_line), "\xC2\xB7", 1, true), es_line)
	end)

	test("lang: the Roblox-only lines are in Spanish and Portuguese alike", function()
		local Extra = require("../src/shared/I18nExtra")
		for lang, other in { es = "pt", pt = "es" } do
			local n = 0
			for en, words in Extra[lang] do
				n += 1
				if words == "" or string.find(words, "·", 1, true) then
					error(`{lang} "{en}": "{words}"`)
				end
				if Extra[other][en] == nil then
					error(`"{en}" has {lang} but no {other}`)
				end
			end
			if n < 20 then
				error(`{lang}: only {n} lines`)
			end
		end
	end)
end
