-- Pytte Raid Guide: raid notes to and from Method Raid Tools (MRT), for people who have that and not this addon.
--
-- MRT has one note on screen at a time, so it gets the boss the note is on, with the whole raid's note under it. Our codes
-- become MRT's: names instead of {t1}, {time:0:45} for times. What an MRT user with lead or assist sends shows up here.
--
-- Messages (prefix EXRTADD, fields split by tabs; MRT's own format):
--   multiline  <number of this sending>  <up to 220 bytes of the note>
--   multiline_add  <same number>  <encounter id or ->  <name of the note>      after the last part
--   needversion                        who has MRT?
--   version2  <version>                the answer
-- Our numbers start with PRG: people with this addon skip those, they already got the note our own way.
local _, ns = ...

local PREFIX, OURS = "EXRTADD", "PRG"
local issecret = issecretvalue or function() return false end
local net = ns.net
local Queue, Drop = net.NewQueue(PREFIX)

local mrt = {}      -- short name -> true: has MRT
local last          -- what MRT users see now: { id, text }, or { theirs = true } after someone else sent one

local function Short(name) return Ambiguate(name or "", "short") end
local function Me() return UnitName("player") end
function ns.HasMrt() return SlashCmdList.mrtSlash ~= nil end   -- here, on this computer

-- People in the group who have MRT and not this addon.
local function Others()
	local users, list = {}, {}
	for name in pairs(ns.users) do users[Short(name)] = true end
	for name in pairs(ns.who) do
		if mrt[name] and not users[name] and name ~= Short(Me()) then list[#list + 1] = name end
	end
	return list
end

-------------------------------------------------------------------------------
--  Our note in MRT's words
-------------------------------------------------------------------------------
local LABEL = { t = "Tank", h = "Healer", m = "Melee", r = "Ranged" }

local function Convert(text, me)
	local out = {}
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		line = line:gsub("^%s*#+%s*", "")
		local m, s, rest = line:match("^%s*(%d+):(%d%d)(.*)$")
		if m and not rest:find("^%d") then
			local n, after = rest:match("^%s*every +(%d+)(.*)$")
			rest = (after or rest):gsub("^[%s%-:]+", "")
			line = ("{time:%d:%s}%s"):format(tonumber(m), s, rest) .. (n and (" (every " .. n .. " sec)") or "")   -- MRT counts down once
		end
		out[#out + 1] = line:gsub("{([^{}]*)}", function(code)
			local c = code:lower()
			local g, n = c:match("^([thmr])(%d+)$")
			if g then return me.slots[c] or (LABEL[g] .. " " .. n) end
			local spell = c:match("^s:(%d+)")
			if spell then return "{spell:" .. spell .. "}" end
			local item = c:match("^i:(%d+)") or c:match("^item:(%d+)")
			if item then return (C_Item.GetItemInfo(tonumber(item))) or ("item " .. item) end
		end)
	end
	return table.concat(out, "\n")
end

-- What MRT users get for a boss: its note, then the whole raid's.
function ns.MrtText(id)
	local b = ns.byId[id]
	local me, parts = ns.NoteMe(id), {}
	for _, note in ipairs({ id, ns.RaidNoteId(b.raid) }) do
		local text, from = ns.NoteFor(note)
		if text and from == Me() then parts[#parts + 1] = Convert(text, me) end
	end
	return table.concat(parts, "\n\n")
end

-------------------------------------------------------------------------------
--  Sending
-------------------------------------------------------------------------------
-- auto: nobody pressed anything (a ready check, someone joined). Then only in a raid, only when it's new to them, and never over a
-- note someone sent from MRT itself.
function ns.MrtSend(id, auto)
	if not ns.byId[id] then id = ns.db.note.boss end
	if not (IsInGroup() and ns.CanPlan()) or #Others() == 0 then return end
	if auto and (not IsInRaid() or last and last.theirs) then return end
	local text = ns.MrtText(id)
	if text == "" and not (last and last.id == id and last.text ~= "") then return end   -- nothing to send, nothing to clear
	if auto and last and last.id == id and last.text == text then return end
	last = { id = id, text = text }
	Drop("multiline")
	local index = OURS .. math.floor(GetTime()) .. math.random(1000, 9999)
	if text == "" then text = " " end   -- how MRT clears a note
	local i = 1
	repeat
		local j = i + 219 >= #text and #text or ns.WholeLetters(text, i + 219)
		Queue("multiline\t" .. index .. "\t" .. text:sub(i, j))
		i = j + 1
	until i > #text
	Queue("multiline_add\t" .. index .. "\t" .. (ns.byId[id].encounter or "-") .. "\t" .. ns.byId[id].name)
end

-- How many people without this addon were sent the note for id through MRT, and who they are.
function ns.MrtHas(id)
	local list, names = Others(), {}
	if not (last and last.id and not last.theirs and (last.id == id or id == ns.RaidNoteId(ns.byId[last.id].raid))) then return 0, names end
	for _, name in ipairs(list) do names[name] = true end
	return #list, names
end
function ns.MrtUser(name) return mrt[name] == true end

-------------------------------------------------------------------------------
--  Who has MRT
-------------------------------------------------------------------------------
local askedAt, asking = -100, false
local function Ask()
	if asking or not IsInGroup() then return end
	asking = true
	C_Timer.After(math.max(4, askedAt + 30 - GetTime()), function()
		asking = false
		if not (IsInGroup() and ns.CanPlan()) then return end
		askedAt = GetTime()
		Drop("needversion")
		Queue("needversion\t")
	end)
end

local resend
local function Found(name)
	if mrt[name] then return end
	mrt[name] = true
	if ns.users[name] or resend then return end
	resend = true
	C_Timer.After(4, function()   -- they answer one after another: one sending for all of them
		resend = nil
		if last and not last.theirs then last.text = nil end   -- the new ones haven't seen it
		ns.MrtSend(ns.db.note.boss, true)
		if ns.NotesChanged then ns.NotesChanged() end
	end)
end

-------------------------------------------------------------------------------
--  Receiving
-------------------------------------------------------------------------------
local partial = {}   -- sender -> { index, text }

local function Take(who, encounter)
	local got = partial[who]
	if not got or got.done then return end
	got.done = true
	local b = ns.byEncounter[tonumber(encounter or "") or 0]
	last = { theirs = true }
	ns.TakeNote(who, b and b.id or ns.db.note.boss, got.text)
	if b and not ns.InFight() then ns.SetNoteBoss(b.id) end
end

local function Receive(text, channel, sender)
	if channel ~= "RAID" and channel ~= "PARTY" and channel ~= "INSTANCE_CHAT" then return end
	local who = Ambiguate(sender, "none")
	if who == Me() then return end
	local kind, index, rest = strsplit("\t", text, 3)
	if kind == "version" or kind == "version2" then Found(Short(who)) return end
	if (kind ~= "multiline" and kind ~= "multiline_add") or not index or index:sub(1, #OURS) == OURS then return end
	Found(Short(who))
	if not (net.Is(UnitIsGroupLeader, who) or net.Is(UnitIsGroupAssistant, who)) then return end
	local got = partial[who]
	if kind == "multiline" then
		if not got or got.index ~= index then got = { index = index, text = "" }; partial[who] = got end
		if #got.text < 2 * ns.NOTE_MAX then got.text = got.text .. (rest or "") end
		got.n = (got.n or 0) + 1
		local n = got.n
		C_Timer.After(6, function() if partial[who] == got and got.n == n then Take(who) end end)   -- older versions send no last line
	elseif got and got.index == index then
		Take(who, strsplit("\t", rest or ""))
	end
end

-------------------------------------------------------------------------------
--  MRT's commands, when MRT isn't here
-------------------------------------------------------------------------------
local function Find(name)   -- a boss by its place in the list, id or part of its name
	local n = tonumber(name)
	if n then return ns.BossesOf(ns.Boss().raid)[n] end
	for _, b in ipairs(ns.BOSSES) do if b.id == name or b.name:lower():find(name, 1, true) then return b end end
end

local function Command(msg)
	local arg = strtrim(msg or ""):lower()
	local verb, name = arg:match("^note (%a+) (.+)$")
	if arg == "note" or arg == "n" then ns.NoteCommand()
	elseif arg == "" or arg == "set" or arg == "editnote" or arg == "edit note" then ns.Select(ns.Boss().id, "notes"); ns.Show()
	elseif arg == "note timer" then
		if ns.InFight() then return end
		if ns.pullAt then ns.NoteEnd(); ns.Print("The note's clock stopped.") else ns.NotePull(ns.db.note.boss); ns.Print("The note's clock runs as if you pulled. Type it again to stop.") end
	elseif verb == "set" or verb == "show" then
		local b = Find(name)
		if not b then ns.Print("No boss called " .. name .. ".") return end
		ns.Select(b.id)
		if verb == "show" then return end
		local _, from = ns.NoteFor(b.id)
		if not IsInGroup() then ns.Print("The note is on " .. b.name .. ". In a group this also sends it.")
		elseif not ns.CanPlan() then ns.Print("Only the raid leader and assistants can send a note.")
		elseif from ~= Me() then ns.Print("You have no note for " .. b.name .. " to send.")
		else ns.ShowToRaid(b.id); ns.Print("Sent the note for " .. b.name .. ".") end
	else
		ns.Print("Method Raid Tools isn't installed, so only its note commands work: /rt note shows or hides the note, /rt editnote opens it, /rt note set <boss> sends that boss's note, /rt note timer tries out the times.")
	end
end

local function Taken()   -- every command another addon already has
	local list = {}
	for name in pairs(SlashCmdList) do
		local i = 1
		while _G["SLASH_" .. name .. i] do list[_G["SLASH_" .. name .. i]:lower()] = true; i = i + 1 end
	end
	return list
end

function ns.SetupMrt()
	if ns.HasMrt() then return end
	local taken, n = Taken(), 0
	for _, cmd in ipairs({ "/rt", "/mrt", "/ert", "/exrt", "/raidtools", "/methodraidtools" }) do
		if not taken[cmd] then n = n + 1; _G["SLASH_PYTTERAIDGUIDEMRT" .. n] = cmd end
	end
	if n > 0 then SlashCmdList.PYTTERAIDGUIDEMRT = Command end
end

local events = CreateFrame("Frame")
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PARTY_LEADER_CHANGED")
local size = 0
events:SetScript("OnEvent", function(_, event, ...)
	if not ns.db then return end
	if event == "CHAT_MSG_ADDON" then
		local prefix, text, channel, sender = ...
		if issecret(prefix) or issecret(text) or issecret(sender) or issecret(channel) then return end
		-- MRT spreads its messages over several prefixes to send faster
		if prefix == PREFIX or prefix:find("^MRTADD%u$") then Receive(text, channel, sender) end
		return
	end
	local now = IsInGroup() and GetNumGroupMembers() or 0
	if now == 0 then wipe(mrt); wipe(partial); last = nil; Drop("")
	elseif now > size or event == "PARTY_LEADER_CHANGED" then Ask() end
	size = now
end)
for c in ("ABCDEFGHI"):gmatch(".") do C_ChatInfo.RegisterAddonMessagePrefix("MRTADD" .. c) end
