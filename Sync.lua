-- Pytte Raid Guide: the raid leader's plan (who stands on which diagram marker), shared with the group.
--
-- The leader or an assistant clicks a marker and picks a name; plans are saved per boss, so they can be
-- made before the raid forms. Everyone in the group with the addon gets the plan and sees the same
-- names on the same markers. The leader's plan beats an assistant's.
--
-- Messages (prefix PytteRG, fields split by ~):
--   R~<version>                        I just joined (or reloaded): planners, send me your plans
--   H~<version>                        hello back, so planners can count who has the addon
--   N I Q C A                          raid notes, see Notes.lua (and Mrt.lua for Method Raid Tools)
--   P~<boss>~<stamp>~<part>~<parts>~t1=Name;h2=Name;@2t1=120,45   one boss's plan (names and moved
--                                  spots), split into parts if long
-- Forever blocks addon messages during boss fights; anything queued then waits until it's over.
local ADDON, ns = ...

local PREFIX = "PytteRG"
local VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "1"
local HOME, INSTANCE = LE_PARTY_CATEGORY_HOME or 1, LE_PARTY_CATEGORY_INSTANCE or 2
local issecret = issecretvalue or function() return false end
local SendAddon = C_ChatInfo.SendAddonMessage
local Lockdown = C_ChatInfo.InChatMessagingLockdown or function() return false end
local RETRY = { [3] = true, [8] = true, [11] = true }   -- throttled, channel throttled, fight lockdown

ns.users = {}   -- names in the group that have the addon
ns.ROLE = { t = "Tank", h = "Healer", m = "Melee", r = "Ranged" }

local function Me() return UnitName("player") end

local function Channel()
	if IsInGroup(HOME) then return IsInRaid(HOME) and "RAID" or "PARTY" end
	if IsInGroup(INSTANCE) then return "INSTANCE_CHAT" end
end

local function Is(test, who)
	local ok = test(who)
	return not issecret(ok) and ok == true
end

-- Leader and assistants plan; on your own you can plan ahead for any raid.
function ns.CanPlan()
	if not IsInGroup() then return true end
	return Is(UnitIsGroupLeader, "player") or Is(UnitIsGroupAssistant, "player")
end

-- The plan to show for a boss (slot -> name) and whose it is, or nil.
function ns.PlanFor(bossId)
	if IsInGroup() then
		local r = ns.db.received[bossId]
		if r and next(r.slots) then return r.slots, r.from end
		if not ns.CanPlan() then return nil end
	end
	local own = ns.db.plans[bossId]
	if own and next(own) then return own, Me() end
end

-------------------------------------------------------------------------------
--  Sending, paced under the game's limit (about 10 at once, then 1 a second)
-------------------------------------------------------------------------------
-- One queue per prefix, as the game counts each on its own. Returns Queue(msg, at), Drop(head), Waiting(head) and the list itself.
local function NewQueue(prefix)
	local queue, bucket, last, wait = {}, 8, 0, 0
	local pump = CreateFrame("Frame")
	pump:Hide()
	pump:SetScript("OnUpdate", function(self, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		local now = GetTime()
		bucket = math.min(8, bucket + (now - last))
		last = now
		if #queue == 0 then self:Hide() return end
		local channel = Channel()
		if not channel then wipe(queue); self:Hide() return end
		if bucket < 1 or Lockdown() then wait = 1 return end
		local result = SendAddon(prefix, queue[1], channel)
		if RETRY[result] then wait = 2 return end
		table.remove(queue, 1)   -- sent, or failed for a reason retrying won't fix
		bucket = bucket - 1
		wait = 0.1
	end)
	return function(msg, at)
		table.insert(queue, at or #queue + 1, msg)
		pump:Show()
	end, function(head)
		for i = #queue, 1, -1 do if queue[i]:sub(1, #head) == head then table.remove(queue, i) end end
	end, function(head)
		for _, m in ipairs(queue) do if m:sub(1, #head) == head then return true end end
		return false
	end, queue
end
local Queue, Drop, Waiting, queue = NewQueue(PREFIX)

-- For Notes.lua, which sends through the same queue, and Mrt.lua, which has its own.
ns.onKind = {}
ns.net = {
	NewQueue = NewQueue,
	Queue = Queue,
	Drop = Drop,
	Waiting = Waiting,
	Is = Is,
	Here = function(name)   -- whether name is in the group, as far as the game tells
		local raid, party = UnitInRaid(name), UnitInParty(name)
		return issecret(raid) or issecret(party) or raid ~= nil or party == true
	end,
}

-- edited: the plan just changed, so it goes first and replaces what was waiting. Otherwise it waits its turn, and a plan
-- already waiting in full stays where it is: else every new joiner would put the last bosses back at the end of the line.
local function SendPlan(bossId, edited)
	local parts, chunks, cur = {}, {}, ""
	for slot, name in pairs(ns.db.plans[bossId] or {}) do parts[#parts + 1] = slot .. "=" .. name end
	table.sort(parts)
	for _, p in ipairs(parts) do
		if #cur + #p + 1 > 200 then chunks[#chunks + 1] = cur; cur = "" end
		cur = cur == "" and p or (cur .. ";" .. p)
	end
	chunks[#chunks + 1] = cur   -- an empty plan is sent too: it clears the markers
	local stamp = ns.db.planVer[bossId] or 0
	local head = "P~" .. bossId .. "~"
	local now, waiting, have = head .. stamp .. "~", {}, 0
	for i = #queue, 1, -1 do
		if queue[i]:sub(1, #head) == head then
			if edited or queue[i]:sub(1, #now) ~= now then table.remove(queue, i) else waiting[queue[i]] = true end
		end
	end
	for i, c in ipairs(chunks) do chunks[i] = now .. i .. "~" .. #chunks .. "~" .. c; if waiting[chunks[i]] then have = have + 1 end end
	if have == #chunks then return end
	for i, msg in ipairs(chunks) do Queue(msg, edited and i or nil) end
end

-- The leader sends every boss they have a plan for (when the group forms and when people join);
-- an assistant resends the plans the group got from them.
function ns.SendAllPlans()
	if not Channel() then return end
	local leader = Is(UnitIsGroupLeader, "player")
	local order = { ns.Boss().id }   -- the boss on screen first, then the raid in order
	for _, b in ipairs(ns.BOSSES) do if b.id ~= order[1] then order[#order + 1] = b.id end end
	for _, bossId in ipairs(order) do
		local plan, r = ns.db.plans[bossId], ns.db.received[bossId]
		if plan and next(plan) and (leader or (r and r.from == Me())) then
			ns.db.received[bossId] = { from = Me(), v = ns.db.planVer[bossId] or 0, slots = CopyTable(plan) }
			SendPlan(bossId)
		end
	end
	if ns.RefreshNames then ns.RefreshNames() end
end

local sendAllAt
local function ScheduleSendAll()
	if sendAllAt then return end
	sendAllAt = true
	C_Timer.After(2, function() sendAllAt = nil; ns.SendAllPlans(); ns.SendNoteIndex() end)
end

local dirty = {}
local function Flush()
	for bossId in pairs(dirty) do SendPlan(bossId, true) end
	wipe(dirty)
end

-------------------------------------------------------------------------------
--  Editing (leader, assistant, or anyone on their own)
-------------------------------------------------------------------------------
local function Changed(bossId)
	ns.db.planVer[bossId] = GetServerTime()
	local plan = ns.db.plans[bossId]
	if IsInGroup() then
		ns.db.received[bossId] = { from = Me(), v = ns.db.planVer[bossId], slots = CopyTable(plan) }
		if not next(dirty) then C_Timer.After(1.5, Flush) end
		dirty[bossId] = true
	end
	if ns.RefreshNames then ns.RefreshNames() end
end

-- Start from what the group sees now, so an assistant edits the leader's plan rather than an old one of their own.
local function Editable(bossId)
	local shown = ns.PlanFor(bossId)
	if shown and shown ~= ns.db.plans[bossId] then ns.db.plans[bossId] = CopyTable(shown) end
	ns.db.plans[bossId] = ns.db.plans[bossId] or {}
	return ns.db.plans[bossId]
end

-- A plan holds names ("t1" = "Bob") and moved spots ("@2t1" = "120,45": stage 2, tank 1, in the
-- diagrams' 400x300 coordinates). "@2f3" = "10,-5" is a moved piece of the guide's drawing, "x" a hidden one (see Layout.lua).
-- All travel in the same messages.
-- "#2x1" = a drawing on stage 2: "s8,200,40" raid marker, "cr,x,y,radius" circle, "ag,x,y,x2,y2" arrow, "w,x,y,words" text.
local function IsSpot(key) return key:find("^[@#*]") ~= nil end   -- anything that isn't a name
local function ValidKey(key) return key:match("^%a%d+$") or key:match("^@%d+%a%d+$") or key:match("^#%d+x%d+$") or key:match("^%*%w+$") end

-- Put name on slot ("t1", "h2" ...); nil clears it. A name stands on one marker per boss.
function ns.Assign(bossId, slot, name)
	local plan = Editable(bossId)
	if name then
		for k, v in pairs(plan) do if v == name and not IsSpot(k) then plan[k] = nil end end
	end
	plan[slot] = name
	Changed(bossId)
end

-- Change several entries at once: key -> value, or false to take it out (which puts a moved thing back where the guide has it).
function ns.Edit(bossId, changes)
	local plan = Editable(bossId)
	for k, v in pairs(changes) do plan[k] = v or nil end
	Changed(bossId)
end

-- Raid mark n (1 to 8) on target key ("*mave"), or nil to take it off. Each mark is on one target at a time, as in the game.
function ns.Mark(bossId, key, n)
	local changes = { [key] = n and tostring(n) or false }
	for k, v in pairs(ns.PlanFor(bossId) or {}) do
		if n and k:sub(1, 1) == "*" and k ~= key and v == tostring(n) then changes[k] = false end
	end
	ns.Edit(bossId, changes)
end

-- A free key for a new drawing on a stage.
function ns.NewDrawing(bossId, stage)
	local plan, n = ns.PlanFor(bossId) or {}, 1
	while plan["#" .. stage .. "x" .. n] do n = n + 1 end
	return "#" .. stage .. "x" .. n
end

-- Whether a plan names anyone (one with only moved spots leaves names to group roles).
function ns.HasNames(plan)
	for k in pairs(plan) do if not IsSpot(k) then return true end end
	return false
end

-- Put every moved marker of a boss back where the guide has it, and wipe the drawings.
function ns.ResetSpots(bossId)
	local plan = Editable(bossId)
	for k in pairs(plan) do if IsSpot(k) then plan[k] = nil end end
	Changed(bossId)
end

-- Fill every marker from the group's roles (tanks on tank markers and so on).
function ns.FillFromRoles(bossId)
	local plan = Editable(bossId)
	for k in pairs(plan) do if not IsSpot(k) then plan[k] = nil end end
	for _, s in ipairs(ns.Slots(ns.byId[bossId])) do plan[s.key] = ns.AutoName(s.g, s.n) end
	Changed(bossId)
end

-------------------------------------------------------------------------------
--  Plans as text, to share outside the game:  PRG1!bandalar!t1=Bob;@1t1=200,40!anara!...
-------------------------------------------------------------------------------
function ns.Export(raid)
	local out = "PRG1"
	for _, b in ipairs(ns.BossesOf(raid)) do
		local parts = {}
		for k, v in pairs(ns.PlanFor(b.id) or {}) do parts[#parts + 1] = k .. "=" .. v end
		local note = ns.NoteFor(b.id)
		if note then parts[#parts + 1] = "n=" .. ns.EncodeNote(note) end
		table.sort(parts)
		if #parts > 0 then out = out .. "!" .. b.id .. "!" .. table.concat(parts, ";") end
	end
	local general = ns.NoteFor(ns.RaidNoteId(raid))
	if general then out = out .. "!" .. ns.RaidNoteId(raid) .. "!n=" .. ns.EncodeNote(general) end
	return out ~= "PRG1" and out or ""
end

-- Returns how many bosses were loaded and the first one, or nil and what is wrong.
function ns.Import(text)
	if not ns.CanPlan() then return nil, "Only the raid leader and assistants can load a plan." end
	local fields = { strsplit("!", strtrim(text or "")) }
	if fields[1] ~= "PRG1" then return nil, "That isn't a plan. It should start with PRG1." end
	local n, first = 0, nil
	for i = 2, #fields - 1, 2 do
		local id = fields[i]
		local b, raid = ns.byId[id], id:match("^raid%-(%a+)$")   -- "raid-hyjal" holds only the raid's own note
		if b or (raid and ns.raidById[raid]) then
			local plan, note = {}, nil
			for entry in fields[i + 1]:gmatch("[^;]+") do
				local key, value = entry:match("^([^=]+)=(.+)$")
				value = value and value:gsub("[~|%c]", "")
				if key == "n" then note = ns.DecodeNote(value)
				elseif b and key and ValidKey(key) and value ~= "" and #value <= 90 and (key:sub(1, 1) ~= "*" or value:match("^[1-8]$")) then plan[key] = value end
			end
			if next(plan) then
				ns.db.plans[b.id] = plan
				Changed(b.id)
			end
			-- a text with only a note leaves the names alone, and one without a note leaves your note alone
			if note and note ~= "" then ns.SaveNote(id, note) end
			if next(plan) or (note and note ~= "") then n, first = n + 1, first or (b and id) or ns.BossesOf(raid)[1].id end
		end
	end
	if n == 0 then return nil, "There are no plans for these raids in that text." end
	return n, first
end

-- Clear the names; moved spots stay.
function ns.ClearNames(bossId)
	local plan = Editable(bossId)
	for k in pairs(plan) do if not IsSpot(k) then plan[k] = nil end end
	Changed(bossId)
end

-- People in the group with the addon, counting you.
function ns.AddonUsers()
	local n = 1
	for name in pairs(ns.users) do
		local raid = UnitInRaid(name)   -- raid index or nil
		if (raid and not issecret(raid)) or Is(UnitInParty, name) then n = n + 1 end
	end
	return n, math.max(1, GetNumGroupMembers())
end

-------------------------------------------------------------------------------
--  Receiving
-------------------------------------------------------------------------------
local partial = {}
local helloAt = -100

local function Hello()
	if GetTime() - helloAt < 10 then return end
	helloAt = GetTime()
	C_Timer.After(math.random() * 3, function() Queue("H~" .. VERSION) end)
end

local function Receive(text, sender)
	local who = Ambiguate(sender, "none")
	if who == Me() then return end
	local kind, a, b, c, d, e = strsplit("~", text, 6)
	ns.users[who] = (kind == "R" or kind == "H") and a or ns.users[who] or true
	if ns.onKind[kind] then
		ns.onKind[kind](who, Is(UnitIsGroupLeader, who) or Is(UnitIsGroupAssistant, who), a, b, c, d, e)
		return
	end
	if kind == "R" then
		if ns.CanPlan() then ScheduleSendAll() end
		Hello()
	elseif kind == "P" then
		local leader = Is(UnitIsGroupLeader, who)
		if not (leader or Is(UnitIsGroupAssistant, who)) then return end
		local bossId, stamp, part, parts = a, tonumber(b), tonumber(c), tonumber(d)
		if not (ns.byId[bossId] and stamp and part and parts) then return end
		local cur = ns.db.received[bossId]
		if cur and cur.from ~= who and not leader and Is(UnitIsGroupLeader, cur.from) then return end
		if cur and cur.from == who and stamp < (cur.v or 0) then return end
		local key = who .. "~" .. bossId
		local got = partial[key]
		if not got or got.v ~= stamp then got = { v = stamp, n = 0, parts = {} }; partial[key] = got end
		if not got.parts[part] then got.parts[part] = e or ""; got.n = got.n + 1 end
		if got.n < parts then return end
		partial[key] = nil
		local slots = {}
		for i = 1, parts do
			for entry in (got.parts[i] or ""):gmatch("[^;]+") do
				local key, value = entry:match("^([^=]+)=(.+)$")
				if key and ValidKey(key) then slots[key] = value end
			end
		end
		ns.db.received[bossId] = { from = who, v = stamp, slots = slots }
	end
	if ns.RefreshNames then ns.RefreshNames() end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
local inGroup, started = false, false

-- After a /reload the group is still the same: keep its plans, because during a boss fight they can't be asked for again.
-- Only plans from people who are no longer here go.
local function DropStrangers()
	for bossId, r in pairs(ns.db.received) do
		local raid, party = UnitInRaid(r.from), UnitInParty(r.from)
		local hidden = issecret(raid) or issecret(party)
		if r.from ~= Me() and not hidden and not raid and not party then ns.db.received[bossId] = nil end
	end
end

local events = CreateFrame("Frame")
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PARTY_LEADER_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, ...)
	if not ns.db then return end
	if event == "CHAT_MSG_ADDON" then
		local prefix, text, _, sender = ...
		if prefix == PREFIX and not issecret(text) and not issecret(sender) then Receive(text, sender) end
		return
	end
	if event == "PARTY_LEADER_CHANGED" then
		if Is(UnitIsGroupLeader, "player") then ScheduleSendAll() end
	elseif IsInGroup() and not inGroup then
		inGroup = true
		if started then wipe(ns.db.received) else DropStrangers() end   -- a new group starts clean; its planners send theirs
		ns.NotesGroup(started and "new" or "reload")
		Queue("R~" .. VERSION)
		if Is(UnitIsGroupLeader, "player") then ScheduleSendAll() end
	elseif not IsInGroup() and inGroup then
		inGroup = false
		wipe(ns.users)
		wipe(ns.db.received)   -- plans from the old group's leader
		ns.NotesGroup("left")
	end
	started = true
	if ns.RefreshNames then ns.RefreshNames() end
end)
