-- Pytte Raid Guide: one-minute boss guides for the WoW Forever raids.
-- Data.lua and Media/ are generated; don't edit them by hand.
local ADDON, ns = ...
ns.SITE = "raids.axlrod.dk"

local DEFAULTS = { raid = "hyjal", boss = "bandalar", tab = "fight", spec = false, names = true, minimap = { hide = false },
	gear = true, gearSwaps = {},   -- the biome and creature-type gear check (Gear.lua), and what it swapped out
	plans = {}, planVer = {}, received = {}, seen = {},
	-- raid notes: what you wrote, what the group sees, assistants' notes for the leader, unsaved text, your private notes
	notes = {}, notesIn = {}, offers = {}, draft = {}, mine = {},
	note = { locked = true, w = 260, size = 13, alpha = 0.6, only = false, role = "auto", where = "raid", boss = "bandalar" } }
local INSTANCE_RAID = { ["Hyjal Summit"] = "hyjal", ["The Barrow Deeps"] = "barrow", ["Barrow Deeps"] = "barrow", ["Onyxia's Lair"] = "onyxia" }
local issecret = issecretvalue or function() return false end

ns.byId, ns.byEncounter, ns.byName, ns.raidById = {}, {}, {}, {}
for i, b in ipairs(ns.BOSSES) do
	b.index = i
	ns.byId[b.id] = b
	if b.encounter then ns.byEncounter[b.encounter] = b end
	ns.byName[b.name:lower()] = b
end
for _, r in ipairs(ns.RAIDS) do ns.raidById[r.id] = r end
-- Names the game uses that differ from ours.
ns.byName["bandalar, summit guardian"] = ns.byId.bandalar
ns.byName["sonya darkhollow"] = ns.byId.sonya
ns.byName["valdrus blackthorne"] = ns.byId.wildking

function ns.BossesOf(raid)
	local list = {}
	for _, b in ipairs(ns.BOSSES) do if b.raid == raid then list[#list + 1] = b end end
	return list
end

function ns.Boss() return ns.byId[ns.db.boss] or ns.BOSSES[1] end

function ns.Select(id, tab)
	local b = ns.byId[id]
	if not b then return end
	ns.db.boss, ns.db.raid = b.id, b.raid
	if tab then ns.db.tab = tab end
	ns.SetNoteBoss(b.id)
	if ns.Refresh then ns.Refresh() end
end

function ns.Print(msg) print("|cff8cf0bdPytte Raid Guide:|r " .. msg) end

-------------------------------------------------------------------------------
--  Your class and spec, for the loot filter (picked once, then remembered)
-------------------------------------------------------------------------------
function ns.Spec()
	if ns.db.spec == "" then return nil end   -- "All classes"
	if ns.db.spec then
		for _, s in ipairs(ns.SPECS) do if s.key == ns.db.spec then return s end end
	end
	local file = select(2, UnitClass("player"))   -- "WARLOCK"; the data uses "Warlock"
	local name = file and (file:sub(1, 1) .. file:sub(2):lower())
	for _, s in ipairs(ns.SPECS) do if s.class == name then return s end end
end

-------------------------------------------------------------------------------
--  Raid names on the diagram markers: tanks, healers, then melee and ranged
-------------------------------------------------------------------------------
local MELEE = { WARRIOR = true, ROGUE = true, PALADIN = true }
local roster = { t = {}, h = {}, m = {}, r = {} }
ns.who = {}   -- everyone in the group: short name -> { class, group, g }
ns.rosterRev = 0   -- goes up each time ns.who and ns.db.seen are read again, for what is worked out from them
local spare = {}   -- ns.who's entries from the last read, used again: the roster is read often in a raid

local function Add(unit, group)
	if not UnitExists(unit) then return end
	local name, role, class = UnitName(unit), UnitGroupRolesAssigned(unit), select(2, UnitClass(unit))
	if issecret(name) or issecret(role) or issecret(class) or not name then return end
	local g = role == "TANK" and "t" or role == "HEALER" and "h" or (MELEE[class] and "m" or "r")
	local list = roster[g]
	name = Ambiguate(name, "short")
	list[#list + 1] = name
	local w = tremove(spare) or {}
	w.class, w.group, w.g = class, group or 1, g
	ns.who[name] = w
	if IsInGroup() then   -- for planning before people join
		local s = ns.db.seen[name]
		if s then s.g, s.t, s.class = g, time(), class else ns.db.seen[name] = { g = g, t = time(), class = class } end
	end
end

function ns.UpdateRoster()
	for _, list in pairs(roster) do wipe(list) end
	for _, w in pairs(ns.who) do spare[#spare + 1] = w end
	wipe(ns.who)
	ns.rosterRev = ns.rosterRev + 1
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local group = select(3, GetRaidRosterInfo(i))
			Add("raid" .. i, not issecret(group) and group or 1)
		end
	else
		Add("player")
		for i = 1, 4 do Add("party" .. i) end
	end
	if ns.RefreshNames then ns.RefreshNames() end
	if ns.NotesChanged then ns.NotesChanged() end
end

-- The group by role, for the leader's pick list.
function ns.RosterGroups()
	return { { "Tanks", roster.t }, { "Healers", roster.h }, { "Melee", roster.m }, { "Ranged", roster.r } }
end

-- Every marker a boss's diagrams use, as slot keys like "t1", in role order.
local ORDER = { t = 1, h = 2, m = 3, r = 4 }
function ns.Slots(boss)
	local seen, list = {}, {}
	for _, sc in ipairs(boss.scenes) do
		for _, t in ipairs(sc.tok) do
			local key = t[1] .. t[2]
			if ORDER[t[1]] and not seen[key] then seen[key] = true; list[#list + 1] = { g = t[1], n = t[2], key = key } end
		end
	end
	table.sort(list, function(a, b) return ORDER[a.g] * 100 + a.n < ORDER[b.g] * 100 + b.n end)
	return list
end

-- The name the group's roles would put on marker g number i.
function ns.AutoName(g, i) return roster[g] and roster[g][i] end

-- The name on marker g (t, h, m or r) number i, or nil. A leader's plan wins; without one, group roles fill in.
function ns.NameFor(g, i)
	if not ns.db.names then return nil end
	local plan = ns.PlanFor and ns.PlanFor(ns.Boss().id)
	if plan and ns.HasNames(plan) then
		local name = plan[g .. i]
		return name and Ambiguate(name, "short")
	end
	return ns.AutoName(g, i)
end

-------------------------------------------------------------------------------
--  Raid chat
-------------------------------------------------------------------------------
function ns.Post(boss)
	local text = boss.name .. ": " .. boss.chat
	local channel = IsInRaid(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or IsInRaid() and "RAID" or IsInGroup() and "PARTY"
	if channel then
		local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage   -- the global is only a fallback now
		send(text, channel)
	else
		ns.Print(text)
	end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
-- GROUP_ROSTER_UPDATE comes in bursts while a raid forms, several in one frame: the roster is read once, on the next frame.
local rosterDue
local function RosterSoon()
	if rosterDue then return end
	rosterDue = true
	C_Timer.After(0, function() rosterDue = nil; ns.UpdateRoster() end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, ...)
	if event == "ADDON_LOADED" then
		if ... ~= ADDON then return end
		PytteRaidGuideDB = PytteRaidGuideDB or {}
		ns.db = PytteRaidGuideDB
		for k, v in pairs(DEFAULTS) do
			if ns.db[k] == nil then ns.db[k] = type(v) == "table" and CopyTable(v) or v end
		end
		ns.db.autoOpen = nil   -- setting removed in 1.0.0
		if not ns.byId[ns.db.boss] then ns.db.boss = DEFAULTS.boss end
		self:UnregisterEvent("ADDON_LOADED")
		self:RegisterEvent("PLAYER_LOGIN")
		self:RegisterEvent("ENCOUNTER_START")
		self:RegisterEvent("ENCOUNTER_END")
		self:RegisterEvent("GROUP_ROSTER_UPDATE")
		self:RegisterEvent("PLAYER_ROLES_ASSIGNED")
		self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	elseif event == "PLAYER_LOGIN" then
		if ns.SetupMinimap then ns.SetupMinimap() end
		ns.NoteLogin()
		if ns.SetupNote then ns.SetupNote() end
		ns.SetupMrt()   -- every other addon is loaded by now
		ns.UpdateRoster()
	elseif event == "ENCOUNTER_START" then
		local id, name = ...
		local b = (not issecret(id) and ns.byEncounter[id]) or (type(name) == "string" and not issecret(name) and ns.byName[name:lower()])
		if b then
			ns.Select(b.id, "fight")   -- only picks the boss; never pops the window open mid-pull
			ns.NotePull(b.id)
		end
	elseif event == "ENCOUNTER_END" then
		ns.NoteEnd()
	elseif event == "ZONE_CHANGED_NEW_AREA" then
		local zone = GetInstanceInfo()
		local raid = not issecret(zone) and INSTANCE_RAID[zone]
		if raid and ns.Boss().raid ~= raid then ns.Select(ns.BossesOf(raid)[1].id) end
	else
		RosterSoon()
	end
end)

-------------------------------------------------------------------------------
--  /raidguide and /prg
-------------------------------------------------------------------------------
SLASH_PYTTERAIDGUIDE1, SLASH_PYTTERAIDGUIDE2 = "/raidguide", "/prg"
SlashCmdList.PYTTERAIDGUIDE = function(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "" then ns.Toggle() return end
	if msg == "map" then ns.Select(ns.Boss().id, "map"); ns.Show() return end
	if msg == "import" or msg == "export" then ns.Show(); ns.ShowText() return end
	if msg == "note" or msg == "note lock" then ns.NoteCommand(msg == "note lock") return end
	if msg == "post" then ns.Post(ns.Boss()) return end
	if msg == "gear" then ns.SetGearCheck(not ns.db.gear) return end
	for _, b in ipairs(ns.BOSSES) do
		if b.id == msg or b.name:lower():find(msg, 1, true) then
			ns.Select(b.id)
			ns.Show()
			return
		end
	end
	ns.Print("/prg opens the guide, /prg <boss> opens a boss, /prg map shows the raid from above, /prg post sends its plan to the group, /prg import loads or copies raid plans, /prg note shows or hides the raid note, /prg gear turns the biome and boss gear check on or off.")
end
