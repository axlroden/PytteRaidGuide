-- Pytte Raid Guide: raid notes. Reading the text, what you wrote, and sharing it with the group.
--
-- One note per boss ("anara"), one for a whole raid ("raid-hyjal"), and a private one per boss that is never sent.
-- A line is  [m:ss [every N]] [who:] what , or  # heading . Codes: {t1} a marker in the plan, {rt8} {skull}, {spell:ID} {s:ID},
-- {item:ID} {i:ID}, {tank} {healer} {dps}, {time:m:ss}, and Method Raid Tools' blocks {p:A,B}..{/p} {c:Mage}..{/c} {g2}..{/g}
-- {h}..{/h} {t}..{/t} {d}..{/d} {e:ID}..{/e}. The same rules exist in JavaScript; one list of examples is run through both.
--
-- Messages (prefix PytteRG, fields split by ~; versions are the server time of the edit, in hex):
--   N~<id>~<v>~<part>~<parts>~<text>   a note; empty text clears it
--   I~<raid>~<v of the raid's own note, or 0>~anara:<v>,kathris:<v>   "these are my notes for this raid", always the full list
--   Q~<planner>~anara,kathris          "I'm missing these"
--   C~<id>~<v>                         "this is the next boss, do you have this note?"
--   A~<id>~<v or 0>                    the answer
local _, ns = ...

local MAX = 3000
ns.NOTE_MAX = MAX
local issecret = issecretvalue or function() return false end
local net = ns.net

-------------------------------------------------------------------------------
--  Reading
-------------------------------------------------------------------------------
local CLASS = { warrior = true, paladin = true, hunter = true, rogue = true, priest = true, shaman = true, mage = true, warlock = true, druid = true }
local WORD = { tank = "t", tanks = "t", healer = "h", healers = "h", heal = "h", heals = "h", dps = "d", melee = "m", ranged = "r", range = "r",
	everyone = "*", everybody = "*", all = "*", raid = "*" }
local MARK = { star = 1, circle = 2, diamond = 3, triangle = 4, moon = 5, square = 6, cross = 7, x = 7, skull = 8 }
local ROLE = { tank = "t", healer = "h", dps = "d" }
local LABEL = { t = "Tank", h = "Healer", m = "Melee", r = "Ranged" }

local function Low(s) return (s:gsub("[A-Z]", string.lower)) end   -- plain letters only
local function Trim(s) return (s:gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", "")) end

-- The last byte at or before cut that doesn't split a letter.
local function Whole(s, cut)
	while cut > 0 and (s:byte(cut + 1) or 0) >= 128 and s:byte(cut + 1) < 192 do cut = cut - 1 end
	return cut
end
ns.WholeLetters = Whole

-- No colour codes, links or odd characters, and at most MAX bytes.
function ns.CleanNote(s)
	s = tostring(s or ""):gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", ""):gsub("\t", " "):gsub("[%z\1-\9\11-\31\127]", "")
	return #s > MAX and s:sub(1, Whole(s, MAX)) or s
end
function ns.EncodeNote(s)
	return (ns.CleanNote(s):gsub("[%%!;=~|%z\1-\31]", function(c) return ("%%%02X"):format(c:byte()) end))
end
function ns.DecodeNote(s)
	return ns.CleanNote((s or ""):gsub("%%(%x%x)", function(h)
		local n = tonumber(h, 16)
		return n < 128 and string.char(n) or ""
	end))
end

local function IsRole(g, me)
	if g == "d" then return me.role == "m" or me.role == "r" end
	return g == me.role
end

-- What a piece before the colon means: covers me, means everyone; or nil when it is not a "who".
local function WhoIs(piece, me)
	local p = Trim(Low(piece)):gsub("^all ", ""):gsub("^the ", "")
	if p == "" then return nil end
	local slot = p:match("^{([thmr]%d+)}$")
	if slot then return { me = me.slot == slot or (me.slots[slot] ~= nil and Low(me.slots[slot]) == Low(me.name)) } end
	local code = p:match("^{(%w+)}$")
	if code and ROLE[code] then return { me = IsRole(ROLE[code], me) } end
	if WORD[p] then return { me = IsRole(WORD[p], me), all = WORD[p] == "*" } end
	local group = p:match("^group ?(%d)$") or p:match("^grp ?(%d)$") or p:match("^g ?(%d)$")
	if group then return { me = me.group == tonumber(group) } end
	local class = p:gsub("s$", "")
	if CLASS[class] then return { me = me.cls == class } end
	if me.names[p] then return { me = p == Low(me.name) } end
end

-- Method's blocks: keeps what is for me. \1 marks where something was left out, so its empty line can go too.
local function Blocks(text, me)
	local out, stack, i = {}, {}, 1
	local lower = Low(text)
	local function Any(arg, test)
		for a in (arg .. ","):gmatch("([^,]*),") do if test(Trim(Low(a))) then return true end end
		return false
	end
	local function Sees(kind, arg)
		if kind == "p" then return Any(arg, function(a) return a == Low(me.name) end) end
		if kind == "c" then return Any(arg, function(a) return (a:gsub("s$", "")) == me.cls end) end
		if kind == "g" then return arg:find(tostring(me.group), 1, true) ~= nil end
		if kind == "e" then return Any(arg, function(a) return tonumber(a) == me.enc end) end
		return IsRole(kind, me)
	end
	local function Shown()
		for _, s in ipairs(stack) do if not s.on then return false end end
		return true
	end
	while i <= #text do
		local a = text:find("{", i, true)
		if not a then if Shown() then out[#out + 1] = text:sub(i) end break end
		if Shown() then out[#out + 1] = text:sub(i, a - 1) end
		local b, nl = text:find("}", a, true), text:find("\n", a, true)
		if not b or (nl and nl < b) then
			if Shown() then out[#out + 1] = "{" end
			i = a + 1
		else
			local code = text:sub(a + 1, b - 1)
			local c = Low(code)
			i = b + 1
			local closes = c:match("^/([pcgethd])$")
			local no, kind, arg = c:match("^(!?)([pce]):(.*)$")
			if not kind then no, kind, arg = c:match("^(!?)(g)([%d,]+)$") end
			if not kind then no, kind = c:match("^(!?)([thd])$"); arg = "" end
			if closes then
				for s = #stack, 1, -1 do
					if stack[s].kind == closes then for k = #stack, s, -1 do stack[k] = nil end break end
				end
			elseif kind then
				if lower:find("{/" .. kind .. "}", i, true) then
					local on = me.all or Sees(kind, arg) ~= (no == "!")
					if not on and Shown() then out[#out + 1] = "\1" end
					stack[#stack + 1] = { kind = kind, on = on }
				end
			elseif Shown() then
				out[#out + 1] = "{" .. code .. "}"
			end
		end
	end
	return table.concat(out)
end

-- What is written in a line, as parts: { s = text } { name } { slot, name } { rt } { spell } { item } { role }
local function Parts(s, me)
	local out, i = {}, 1
	local function Words(t)
		local last, at = 1, 1
		while true do
			local a, b = t:find("[%a\128-\255]+", at)
			if not a then break end
			local w = t:sub(a, b)
			if me.names[Low(w)] == w then
				if a > last then out[#out + 1] = { s = t:sub(last, a - 1) } end
				out[#out + 1] = { name = w }
				last = b + 1
			end
			at = b + 1
		end
		if last <= #t then out[#out + 1] = { s = t:sub(last) } end
	end
	while i <= #s do
		local a = s:find("{", i, true)
		local b = a and s:find("}", a, true)
		if not b then Words(s:sub(i)) break end
		if a > i then Words(s:sub(i, a - 1)) end
		local c = Low(s:sub(a + 1, b - 1))
		i = b + 1
		local g, n = c:match("^([thmr])(%d+)$")
		local rt = c:match("^rt([1-8])$")
		local spell = c:match("^spell:(%d+)") or c:match("^s:(%d+)")
		local item = c:match("^item:(%d+)") or c:match("^i:(%d+)")
		if g then out[#out + 1] = { slot = c, name = me.slots[c], s = not me.slots[c] and (LABEL[g] .. " " .. n) or nil }
		elseif rt or MARK[c] then out[#out + 1] = { rt = tonumber(rt) or MARK[c] }
		elseif spell then out[#out + 1] = { spell = tonumber(spell) }
		elseif item then out[#out + 1] = { item = tonumber(item) }
		elseif ROLE[c] then out[#out + 1] = { role = ROLE[c] } end
	end
	return out
end

local function Known(c)
	local kind = c:match("^(%a+):%d+$") or c:match("^(%a+):%d+:%d+$")
	return c:match("^[thmr]%d+$") or c:match("^rt[1-8]$") or MARK[c] or ROLE[c] or kind == "spell" or kind == "s" or kind == "item" or kind == "i"
end

-- The note as me = { name, role = t h m r, cls = "mage", group, slot, slots = { t1 = "Bob" }, names = { bob = "Bob" }, enc, all } sees it:
-- a list of { head, at, every, kind = mine | other | all, parts }, and the codes that can't work here.
function ns.ReadNote(text, me)
	local lines, dropped = {}, {}
	for raw in (Blocks(ns.CleanNote(text), me) .. "\n"):gmatch("([^\n]*)\n") do
		raw = Trim((raw:gsub("\1", "")))
		if raw:sub(1, 1) == "#" then
			local h = Trim((raw:gsub("^#+", "")))
			if h ~= "" then lines[#lines + 1] = { head = true, kind = "all", parts = Parts(h, me) } end
		elseif raw ~= "" then
			local at, every
			local m, s, rest = raw:match("^(%d+):(%d%d)(.*)$")
			if m and not rest:find("^%d") then
				at = tonumber(m) * 60 + tonumber(s)
				raw = Trim(rest)
				local n, after = raw:match("^every +(%d+)(.*)$")
				if n then
					if tonumber(n) >= 5 then every = tonumber(n) end
					raw = Trim(after)
				end
				raw = Trim((raw:gsub("^[-:]+", "")))
			end
			raw = raw:gsub("{([^{}]*)}", function(code)
				local c = Low(code)
				local tm, ts = c:match("^time:(%d+):(%d%d)$")
				local sec = c:match("^time:(%d+)$")
				if tm or sec then
					if not at then at = sec and tonumber(sec) or tonumber(tm) * 60 + tonumber(ts) end
					return ""
				end
				if Known(c) then return nil end
				dropped[#dropped + 1] = c:match("^[^:,]*")
				return ""
			end)
			raw = Trim((raw:gsub("  +", " ")))
			if raw ~= "" then
				-- who is it for: the words before the first colon that is not inside a code
				local inside, colon = false, nil
				for i = 1, #raw do
					local c = raw:sub(i, i)
					if c == "{" then inside = true elseif c == "}" then inside = false
					elseif c == ":" and not inside then colon = i break end
				end
				local who, mine, everyone = false, false, false
				if colon and colon > 1 then
					for piece in (raw:sub(1, colon - 1):gsub(" and ", ","):gsub("[+&]", ",") .. ","):gmatch("([^,]*),") do
						local w = WhoIs(piece, me)
						if w then who = true; mine = mine or w.me; everyone = everyone or w.all end
					end
				end
				local parts = Parts(raw, me)
				local mentioned = false
				for _, p in ipairs(who and Parts(raw:sub(colon + 1), me) or parts) do
					if p.slot or p.name then
						mentioned = true
						if (p.slot and p.slot == me.slot) or (p.name and Low(p.name) == Low(me.name)) then mine = true end
					end
				end
				lines[#lines + 1] = { at = at, every = every, parts = parts,
					kind = mine and "mine" or who and (everyone and "all" or "other") or mentioned and "other" or "all" }
			end
		end
	end
	return lines, dropped
end

-------------------------------------------------------------------------------
--  Who you are, for a boss's note
-------------------------------------------------------------------------------
-- Everyone you have raided with and everyone here, by lower-case name. ns.db.seen only grows (thousands of names after a
-- while), so this is made again only when the roster is read again (ns.rosterRev), not each time a note is drawn or typed.
local people, peopleRev
local function People()
	if not people or peopleRev ~= ns.rosterRev then
		local names = {}
		for name in pairs(ns.db.seen) do names[Low(name)] = name end
		for name in pairs(ns.who) do names[Low(name)] = name end
		people, peopleRev = { __index = names }, ns.rosterRev
	end
	return people
end

function ns.NoteMe(bossId)
	local b = ns.byId[bossId]
	-- me.names is only ever looked up, never walked: what is set on it below wins over People()
	local me = { name = Ambiguate(UnitName("player") or "", "short"), slots = {}, names = setmetatable({}, People()), enc = b and b.encounter }
	local plan = b and ns.PlanFor(bossId)
	local named = plan and ns.HasNames(plan)
	for _, s in ipairs(b and ns.Slots(b) or {}) do
		local name
		if named then name = plan[s.key] else name = ns.AutoName(s.g, s.n) end
		if name then
			name = Ambiguate(name, "short")
			me.slots[s.key] = name
			me.names[Low(name)] = name
			if name == me.name then me.slot = me.slot or s.key end
		end
	end
	me.names[Low(me.name)] = me.name
	local info = ns.who[me.name] or {}
	me.cls = Low(info.class or select(2, UnitClass("player")) or "")
	me.group = info.group
	local pick = ns.db.note.role
	me.role = pick ~= "auto" and pick or (named and me.slot and me.slot:sub(1, 1)) or info.g or "r"
	return me
end

-------------------------------------------------------------------------------
--  Which note shows, and saving
-------------------------------------------------------------------------------
function ns.RaidNoteId(raid) return "raid-" .. raid end
local function ValidId(id) return ns.byId[id] ~= nil or ns.raidById[id:match("^raid%-(%a+)$") or ""] ~= nil end
function ns.NoteName(id)
	local r = ns.raidById[id:match("^raid%-(%a+)$") or ""]
	return r and r.name or ns.byId[id].name
end

local function Short(name) return Ambiguate(name or "", "short") end
local function Me() return UnitName("player") end
local function Leader(name) return net.Is(UnitIsGroupLeader, name) end

-- The shared note for id, whose it is and its version, or nil. In a group it's what the group got; alone, or with nothing there yet, your own.
function ns.NoteFor(id)
	if IsInGroup() then
		local n = ns.db.notesIn[id]
		if n and n.t ~= "" then return n.t, n.from, n.v end
		if not ns.CanPlan() then return nil end
	end
	local own = ns.db.notes[id]
	if own and own.t ~= "" then return own.t, Me(), own.v end
end

local function Changed(id) if ns.NotesChanged then ns.NotesChanged(id) end end

-- The note shows itself once, when the first one arrives. Closing it is final until you turn it on again.
local later
local function FirstNote()
	if ns.db.note.on ~= nil then return end
	if ns.pullAt then later = true else ns.db.note.on = true end   -- never in the middle of a fight
end

-- Note ids in the order to send them: the boss on screen, then each raid's own note and its bosses.
local function Order(raid)
	local list, sel = {}, ns.Boss()
	if not raid or sel.raid == raid then list[1] = sel.id end
	for _, r in ipairs(ns.RAIDS) do
		if not raid or r.id == raid then
			list[#list + 1] = ns.RaidNoteId(r.id)
			for _, b in ipairs(ns.BossesOf(r.id)) do if b.id ~= sel.id then list[#list + 1] = b.id end end
		end
	end
	return list
end

local answers = {}   -- answers[id] = { [short name] = the version they have }

local function SendNote(id, first)
	local n = ns.db.notes[id]
	if not n then return end
	local text, parts, i = ns.EncodeNote(n.t), {}, 1
	repeat
		local j = i + 219 >= #text and #text or Whole(text, i + 219)
		parts[#parts + 1] = text:sub(i, j)
		i = j + 1
	until i > #text
	local head = "N~" .. id .. "~"
	net.Drop(head)
	for p, t in ipairs(parts) do net.Queue(("%s%x~%d~%d~%s"):format(head, n.v, p, #parts, t), first and p or nil) end
	answers[id] = {}
end

-- Save your note for id; a planner in a group sends it too. Returns the text as saved.
function ns.SaveNote(id, text)
	text = ns.CleanNote(text)
	if Trim(text) == "" then text = "" end
	local own = ns.db.notes[id]
	local before = own and own.t ~= "" and own.t ~= text and own.t or own and own.old or nil
	ns.db.notes[id] = { t = text, v = math.max(GetServerTime(), own and own.v + 1 or 0), old = before }
	if text ~= "" then FirstNote() end
	if IsInGroup() and ns.CanPlan() then
		local cur = ns.db.notesIn[id]
		if Leader("player") or not (cur and cur.from ~= Me() and Leader(cur.from)) then
			ns.db.notesIn[id] = { from = Me(), v = ns.db.notes[id].v, t = text }
		end
		SendNote(id, true)
		local now = ns.db.note.boss
		if id == now or id == ns.RaidNoteId(ns.byId[now].raid) then ns.MrtSend(now) end
	end
	Changed(id)
	return text
end

-- The private note: yours alone.
function ns.SaveMine(id, text)
	text = ns.CleanNote(text)
	ns.db.mine[id] = Trim(text) ~= "" and text or nil
	if ns.db.mine[id] then FirstNote() end
	Changed(id)
	return text
end

-- Take over an assistant's note as your own.
function ns.UseOffer(id)
	local o = ns.db.offers[id]
	ns.db.offers[id] = nil
	if o then ns.SaveNote(id, o.t) end
end

-- "These are my notes", sent when someone joins. Everyone asks for what they miss, so nothing is sent for nothing.
function ns.SendNoteIndex()
	if not IsInGroup() or not ns.CanPlan() then return end
	local lead = Leader("player")
	for _, r in ipairs(ns.RAIDS) do
		local list, general, any = {}, 0, false
		for _, id in ipairs(Order(r.id)) do
			local n, cur = ns.db.notes[id], ns.db.notesIn[id]
			if n and n.t ~= "" and (lead or (cur and cur.from == Me())) then
				ns.db.notesIn[id] = { from = Me(), v = n.v, t = n.t }
				any = true
				if ns.byId[id] then list[#list + 1] = ("%s:%x"):format(id, n.v) else general = n.v end
			end
		end
		if any then
			net.Drop("I~" .. r.id .. "~")
			net.Queue(("I~%s~%x~%s"):format(r.id, general, table.concat(list, ",")))
		end
	end
	Changed()
end

-- Everyone's note turns to this boss, and the planner learns who has it. A ready check does it too (auto).
function ns.ShowToRaid(id, auto)
	local _, from, v = ns.NoteFor(id)
	if not IsInGroup() or from ~= Me() then return end
	answers[id] = {}
	ns.SetNoteBoss(id)
	net.Drop("C~")
	net.Queue(("C~%s~%x"):format(id, v), 1)
	ns.MrtSend(id, auto)
	Changed(id)
end

-- Who has your note for id: how many, out of how many, the names of the rest with why, and how many more were sent it through
-- Method Raid Tools, which doesn't confirm. Nil when it wasn't sent yet.
function ns.WhoHas(id)
	local own = ns.db.notes[id]
	if not (IsInGroup() and own and answers[id]) then return nil end
	local have, total, missing, users = 0, 0, {}, {}
	local through, names = ns.MrtHas(id)
	for name in pairs(ns.users) do users[Short(name)] = true end
	for name in pairs(ns.who) do
		total = total + 1
		if name == Short(Me()) or answers[id][name] == own.v then have = have + 1
		elseif not names[name] then missing[#missing + 1] = name .. (users[name] and " (no answer yet)" or ns.MrtUser(name) and " (only MRT)" or " (no addon)") end
	end
	table.sort(missing)
	return have, total, missing, through
end

function ns.NoteWaiting(id) return net.Waiting("N~" .. id .. "~") end

-------------------------------------------------------------------------------
--  Receiving
-------------------------------------------------------------------------------
local partial, asked, wanted = {}, {}, {}

local function Answer(id, v, most)
	C_Timer.After(0.5 + math.random() * most, function() net.Queue(("A~%s~%x"):format(id, v)) end)
end

local sending
local function SendWanted()
	sending = nil
	for _, id in ipairs(Order()) do if wanted[id] then SendNote(id) end end
	wipe(wanted)
end

-- Ask planner for notes, after a moment: someone else may have asked by then, and everyone gets the answer.
local function Ask(planner, ids)
	C_Timer.After(0.2 + math.random() * 1.8, function()
		local list = {}
		for _, id in ipairs(ids) do
			if GetTime() - (asked[id] or -100) > 8 then list[#list + 1] = id; asked[id] = GetTime() end
		end
		if #list > 0 then net.Queue("Q~" .. Short(planner) .. "~" .. table.concat(list, ",")) end
	end)
end

-- Whether a note from who may replace the one we have: the leader beats an assistant.
local function Beats(who, id)
	local cur = ns.db.notesIn[id]
	if not cur or cur.from == who or cur.t == "" or Leader(who) then return true end
	return not Leader(cur.from == Me() and "player" or cur.from)
end

ns.onKind.N = function(who, planner, id, v, part, parts, text)
	v, part, parts = tonumber(v or "", 16), tonumber(part), tonumber(parts)
	if not (planner and id and ValidId(id) and v and part and parts) or parts > 45 or part < 1 or part > parts then return end
	local key = who .. "~" .. id
	local got = partial[key]
	if not got or got.v ~= v then got = { v = v, n = 0, parts = {} }; partial[key] = got end
	if got.parts[part] then return end
	got.parts[part] = text or ""
	got.n = got.n + 1
	if got.n < parts then return end
	partial[key] = nil
	local t, cur = ns.DecodeNote(table.concat(got.parts)), ns.db.notesIn[id]
	if not Beats(who, id) then
		if Leader("player") and t ~= "" and t ~= cur.t then ns.db.offers[id] = { from = who, v = v, t = t }; Changed(id) end
		return
	end
	if cur and cur.from == who and v < cur.v then return end
	ns.db.notesIn[id] = { from = who, v = v, t = t }
	if t ~= "" then FirstNote() end
	Answer(id, v, 4)
	Changed(id)
end

-- A note a planner sent from Method Raid Tools (Mrt.lua).
function ns.TakeNote(who, id, text)
	local t, cur = ns.CleanNote(text), ns.db.notesIn[id]
	if Trim(t) == "" then t = "" end
	if not Beats(who, id) then
		if Leader("player") and t ~= "" and t ~= cur.t then ns.db.offers[id] = { from = who, v = GetServerTime(), t = t }; Changed(id) end
		return
	end
	ns.db.notesIn[id] = { from = who, v = GetServerTime(), t = t, mrt = true }
	if t ~= "" and not ns.HasMrt() then FirstNote() end   -- with MRT here, it already shows it
	Changed(id)
end

ns.onKind.I = function(who, planner, raid, general, list)
	if not (planner and raid and ns.raidById[raid]) then return end
	local theirs, want = { [ns.RaidNoteId(raid)] = tonumber(general or "", 16) }, {}
	for id, v in (list or ""):gmatch("(%a+):(%x+)") do theirs[id] = tonumber(v, 16) end
	for _, id in ipairs(Order(raid)) do
		local cur, v = ns.db.notesIn[id], theirs[id]
		if v and v > 0 then
			if Beats(who, id) and not (cur and cur.from == who and (cur.v == v or cur.mrt and cur.v > v)) then want[#want + 1] = id end
		elseif cur and cur.from == who and not cur.mrt then
			ns.db.notesIn[id] = nil   -- they no longer have one
			Changed(id)
		end
	end
	if #want > 0 then Ask(who, want) end
end

ns.onKind.Q = function(_, _, planner, list)
	for id in (list or ""):gmatch("[%a%-]+") do
		asked[id] = GetTime()
		if planner == Short(Me()) and ns.CanPlan() and ValidId(id) and ns.db.notes[id] then wanted[id] = true end
	end
	if next(wanted) and not sending then
		sending = true
		C_Timer.After(2, SendWanted)
	end
end

ns.onKind.C = function(who, planner, id, v)
	v = tonumber(v or "", 16)
	if not (planner and id and ValidId(id) and v) then return end
	ns.SetNoteBoss(id)
	local cur = ns.db.notesIn[id]
	if cur and cur.from == who and cur.v == v then Answer(id, v, 3)
	elseif Beats(who, id) then Ask(who, { id })   -- having it, we answer
	else Answer(id, 0, 3) end
end

ns.onKind.A = function(who, _, id, v)
	if not (id and answers[id]) then return end
	answers[id][Short(who)] = tonumber(v or "", 16) or 0
	Changed(id)
end

-- The group changed: a "new" one, a "reload" in the same one, or you "left". Notes survive a reload: in a fight they can't be asked for again.
function ns.NotesGroup(what)
	if what == "reload" then
		for id, n in pairs(ns.db.notesIn) do
			if n.from ~= Me() and not net.Here(n.from) then ns.db.notesIn[id] = nil end
		end
	else
		wipe(ns.db.notesIn)
		wipe(ns.db.offers)
		wipe(answers)
	end
	Changed()
end

-------------------------------------------------------------------------------
--  The boss the note is on, and the fight's clock
-------------------------------------------------------------------------------
function ns.SetNoteBoss(id)
	if not ns.byId[id] or ns.db.note.boss == id then return end
	ns.db.note.boss = id
	Changed(id)
end

function ns.InFight()
	local f = C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress or IsEncounterInProgress
	local on = f and f()
	return not issecret(on) and on == true
end

-- Seconds since the pull, or nil outside a fight.
function ns.PullClock() return ns.pullAt and GetTime() - ns.pullAt or nil end

function ns.NotePull(id)
	ns.pullAt = GetTime()
	ns.db.pull = { boss = id, t = GetServerTime() }
	ns.SetNoteBoss(id)
	Changed()
end
function ns.NoteEnd()
	ns.pullAt, ns.db.pull = nil, nil
	if later then later = nil; FirstNote() end
	Changed()
end
function ns.NoteLogin()   -- a reload in the middle of a fight keeps the clock
	if not ns.db.pull then return end
	if ns.InFight() then ns.pullAt = GetTime() - (GetServerTime() - ns.db.pull.t) else ns.db.pull = nil end
end

-- The timed lines still to come at t seconds, soonest first: { line, left }. A line stays 3 seconds as "now", then goes or moves to its next repeat.
-- Asked ten times a second in a fight.
local function Sooner(a, b) if a.left ~= b.left then return a.left < b.left end return a.i < b.i end
function ns.ComingUp(lines, t)
	local list = {}
	for i, l in ipairs(lines) do
		if l.at then
			local at = l.at
			if l.every and t > at + 3 then at = at + math.ceil((t - 3 - at) / l.every) * l.every end
			if t <= at + 3 then list[#list + 1] = { line = l, left = at - t, i = i } end
		end
	end
	table.sort(list, Sooner)
	return list
end

-------------------------------------------------------------------------------
--  Raid chat, for people without the addon
-------------------------------------------------------------------------------
-- The note as chat lines: names, real spell links and chat's own {rt8}. The name and up to 8 lines, each under 255 bytes.
function ns.NoteChat(id)
	local text = ns.NoteFor(id)
	if not text then return {} end
	local me = ns.NoteMe(id)
	me.all = true
	local out = { ns.NoteName(id) .. ":" }
	for _, l in ipairs((ns.ReadNote(text, me))) do
		if #out == 9 then break end
		local s = l.at and ("%d:%02d%s "):format(math.floor(l.at / 60), l.at % 60, l.every and (" every " .. l.every) or "") or ""
		local plain = s
		for _, p in ipairs(l.parts) do
			local a, b
			if p.rt then a = "{rt" .. p.rt .. "}"
			elseif p.spell then b = C_Spell.GetSpellName(p.spell) or ("spell " .. p.spell); a = C_Spell.GetSpellLink(p.spell) or b
			elseif p.item then b, a = C_Item.GetItemInfo(p.item); b = b or ("item " .. p.item); a = a or b
			elseif p.role then a = p.role == "t" and "Tank" or p.role == "h" and "Healer" or "DPS"
			else a = p.name or p.s end
			s, plain = s .. a, plain .. (b or a)
		end
		if #s > 250 then s = #plain > 250 and plain:sub(1, Whole(plain, 246)) .. "..." or plain end   -- a link can't be cut
		out[#out + 1] = s
	end
	return out
end

local events = CreateFrame("Frame")
events:RegisterEvent("READY_CHECK")
events:SetScript("OnEvent", function()
	if not ns.db or ns.InFight() then return end
	local id = ns.Boss().id
	if ns.CanPlan() and select(2, ns.NoteFor(id)) == Me() then ns.ShowToRaid(id, true) end
end)
