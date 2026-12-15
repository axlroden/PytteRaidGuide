-- Pytte Raid Guide: the raid note on screen, and the Notes tab where it is written.
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local kit = ns.kit
local Color, Fill, Border, Text, Button, Scroller = kit.Color, kit.Fill, kit.Border, kit.Text, kit.Button, kit.Scroller
local MARKS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local GROUPS = { { "t", "Tanks" }, { "h", "Healers" }, { "m", "Melee" }, { "r", "Ranged" } }

local function Short(name) return Ambiguate(name or "", "short") end
local function Clock(t) return ("%d:%02d"):format(math.floor(t / 60), math.floor(t % 60)) end
local function Mark(n) return "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. n .. ":0|t" end

-------------------------------------------------------------------------------
--  Drawing a note: the same code for the one on screen and the preview
-------------------------------------------------------------------------------
local function Named(name)
	local info = ns.who[name] or ns.db.seen[name]
	local c = info and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
	return c and c.colorStr and ("|c" .. c.colorStr .. name .. "|r") or ("|cffffffff" .. name .. "|r")
end

local function LineText(line)
	local out = {}
	for _, p in ipairs(line.parts) do
		if p.rt then out[#out + 1] = Mark(p.rt)
		elseif p.spell then
			local icon = C_Spell.GetSpellTexture(p.spell)
			out[#out + 1] = (icon and ("|T" .. icon .. ":0:0:0:0:64:64:5:59:5:59|t ") or "") .. "|cff71d5ff" .. (C_Spell.GetSpellName(p.spell) or ("spell " .. p.spell)) .. "|r"
		elseif p.item then
			local known = ns.ITEMS[p.item]
			out[#out + 1] = "|cffffffff" .. (C_Item.GetItemInfo(p.item) or (known and known.n) or ("item " .. p.item)) .. "|r"
		elseif p.role then
			out[#out + 1] = p.role == "d" and (kit.RoleIcon("m", 0) .. kit.RoleIcon("r", 0)) or kit.RoleIcon(p.role, 0)
		elseif p.name then out[#out + 1] = Named(p.name)
		else out[#out + 1] = p.s end
	end
	return table.concat(out)
end

-- Every section of what a boss's note shows: { title, lines }. The shared note, the raid's own note, then your private one.
local function Sections(id, me)
	local list = {}
	local b = ns.byId[id]
	local text = ns.NoteFor(id)
	if text then list[#list + 1] = { lines = (ns.ReadNote(text, me)) } end
	local general = b and ns.NoteFor(ns.RaidNoteId(b.raid))
	if general then list[#list + 1] = { title = #list > 0 and ns.raidById[b.raid].name or nil, lines = (ns.ReadNote(general, me)) } end
	if ns.db.mine[id] then list[#list + 1] = { title = "Just for me", lines = (ns.ReadNote(ns.db.mine[id], me)), own = true } end
	return list
end

-- A column of note lines in frame f. :Begin(width, size), then :Line / :Title / :Gap, then :End() returns the height.
local function Canvas(f)
	local rows, canvas = {}, {}
	function canvas:Begin(width, size) self.n, self.y, self.width, self.size = 0, 0, width, size end
	function canvas:Row()
		self.n = self.n + 1
		local r = rows[self.n]
		if not r then
			r = CreateFrame("Frame", nil, f)
			r.back = Fill(r, "accent", 0.16)
			r.back:SetAllPoints()
			r.bar = Fill(r, "accent", 1, "ARTWORK")
			r.bar:SetPoint("TOPLEFT")
			r.bar:SetPoint("BOTTOMLEFT")
			r.bar:SetWidth(2)
			r.when = Text(r, 12, "muted")
			r.text = Text(r, 12, "fg")
			for _, t in ipairs({ r.when, r.text }) do t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1) end
			r.text:SetWordWrap(true)
			rows[self.n] = r
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -self.y)
		r:SetWidth(self.width)
		if r.size ~= self.size then   -- a new font makes the game lay the text out again: only when the size changed
			r.size = self.size
			r.when:SetFont(STANDARD_TEXT_FONT, self.size, "")
			r.text:SetFont(STANDARD_TEXT_FONT, self.size, "")
		end
		r:Show()
		return r
	end
	local function Finish(self, r, indent)
		r.text:ClearAllPoints()
		r.text:SetPoint("TOPLEFT", indent, -1)
		r.text:SetWidth(self.width - indent - 4)
		local h = math.max(self.size, r.text:GetStringHeight()) + 3
		r:SetHeight(h)
		self.y = self.y + h
	end
	-- line: from ns.ReadNote. left: nil, or the seconds left, which then stand in front instead of the time.
	function canvas:Line(line, left)
		local r = self:Row()
		local mine = line.kind == "mine"
		r.back:SetShown(mine)
		r.bar:SetShown(mine)
		local text = LineText(line)
		if line.head then r.text:SetTextColor(1, 0.82, 0)
		elseif line.kind == "other" then r.text:SetTextColor(0.66, 0.7, 0.77)
		else r.text:SetTextColor(Color("fg")) end
		r.when:ClearAllPoints()
		r.when:SetPoint("TOPLEFT", 7, -1)
		r.when:SetShown(line.at ~= nil)
		if line.at and not left then
			r.when:SetText(Clock(line.at))
			r.when:SetTextColor(0.56, 0.63, 0.77)
		end
		r.text:SetText(text)
		Finish(self, r, line.at and (self.size * 2.9 + 4) or 7)
		return r
	end
	function canvas:Title(text)
		local r = self:Row()
		r.back:Hide(); r.bar:Hide(); r.when:Hide()
		r.text:SetTextColor(Color("muted"))
		r.text:SetText(text)
		self.y = self.y + 3
		r:SetPoint("TOPLEFT", 0, -self.y)
		Finish(self, r, 7)
	end
	function canvas:End()
		for i = self.n + 1, #rows do rows[i]:Hide() end
		return self.y
	end
	return canvas
end

local function Wanted(line) return not (ns.db.note.only and line.kind == "other") end

-------------------------------------------------------------------------------
--  The note on screen
-------------------------------------------------------------------------------
local note   -- the frame, made on login
local live   -- in a fight: the rows counting down, { row, entry, text, soon }
local shape  -- which lines those are, so the note is only laid out again when they change

local function SettingsMenu(owner)
	local s = ns.db.note
	local function Radios(root, label, values, key, after)
		local sub = root:CreateButton(label)
		for _, v in ipairs(values) do
			sub:CreateRadio(v[2], function() return s[key] == v[1] end, function() s[key] = v[1]; ns.NotesChanged(); if after then after() end end)
		end
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("Raid note")
		root:CreateButton(s.locked and "Unlock, to move it" or "Lock, so clicks go through it", function() s.locked = not s.locked; ns.NotesChanged() end)
		Radios(root, "Text size", { { 10, "10" }, { 11, "11" }, { 12, "12" }, { 13, "13" }, { 14, "14" }, { 16, "16" }, { 18, "18" }, { 20, "20" } }, "size")
		Radios(root, "Background", { { 0, "None" }, { 0.3, "30%" }, { 0.6, "60%" }, { 0.8, "80%" }, { 1, "Solid" } }, "alpha")
		Radios(root, "Lines", { { false, "All lines" }, { true, "Only mine, and everyone's" } }, "only")
		Radios(root, "My role", { { "auto", "From the group" }, { "t", "Tank" }, { "h", "Healer" }, { "m", "Melee" }, { "r", "Ranged" } }, "role")
		Radios(root, "Show it", { { "raid", "In raids" }, { "group", "In any group" }, { "always", "Always" } }, "where")
		root:CreateDivider()
		root:CreateButton("Close the note", function() s.on = false; ns.NotesChanged() end)
	end)
end

local function SavePlace()
	ns.db.note.x, ns.db.note.y = note:GetLeft(), note:GetTop()
end
local function SetPlace()
	note:ClearAllPoints()
	if ns.db.note.x then note:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ns.db.note.x, ns.db.note.y)
	else note:SetPoint("LEFT", UIParent, "LEFT", 40, 120) end
end

-- The three timed lines to show at t: the soonest, but your own next one is always among them.
local function NextThree(lines, t)
	local all, out = ns.ComingUp(lines, t), {}
	local mine
	for _, e in ipairs(all) do if not mine and e.line.kind == "mine" then mine = e end end
	for _, e in ipairs(all) do
		if #out < 3 and (#out < 2 or not mine or mine == e or out[1] == mine or out[2] == mine) then out[#out + 1] = e end
	end
	if mine and #out == 3 and out[1] ~= mine and out[2] ~= mine and out[3] ~= mine then out[3] = mine
	elseif mine and #out == 2 and out[1] ~= mine and out[2] ~= mine then out[3] = mine end
	return out
end

-- Runs ten times a second in a fight: the game is only told when a number or its colour really changes.
local function Countdown()
	for _, l in ipairs(live) do
		local left = l.entry.left
		local text, soon = left > 0.5 and tostring(math.ceil(left)) or "now", left <= 5
		if l.text ~= text then l.text = text; l.row.when:SetText(text) end
		if l.soon ~= soon then
			l.soon = soon
			if soon then l.row.when:SetTextColor(1, 0.45, 0.4) else l.row.when:SetTextColor(1, 0.82, 0) end
		end
	end
end

local function TimedLines(sections)
	local timed = {}
	for _, s in ipairs(sections) do for _, l in ipairs(s.lines) do if l.at and Wanted(l) then timed[#timed + 1] = l end end end
	return timed
end

local Tick

-- keep: the notes as read last time still hold, as only the countdown moved on to other lines or the width changed. Whatever
-- changes what they say comes through ns.NotesChanged, which reads them again.
local function Layout(keep)
	if not note then return end
	local s = ns.db.note
	local id = s.boss
	local inRaid = IsInRaid() and true or false
	local place = not s.locked or s.where == "always" or (s.where == "group" and IsInGroup()) or inRaid
	if s.on ~= true or not place then live = nil; note.sections = nil; note:Hide() return end
	local sections = keep and note.sections or Sections(id, ns.NoteMe(id))
	if #sections == 0 and s.locked then live = nil; note.sections = nil; note:Hide() return end
	if sections ~= note.sections then note.sections, note.timed = sections, TimedLines(sections) end
	note:EnableMouse(not s.locked)
	note.grip:SetShown(not s.locked)
	note.edge(nil, 0, 0, 0)
	for _, e in ipairs(note.edges) do e:SetShown(not s.locked) end
	if not s.locked then note.edge("accent") end
	local r, g, b = Color("bg")
	note.back:SetColorTexture(r, g, b, s.alpha)
	note:SetWidth(s.w)
	note.title:SetFont(STANDARD_TEXT_FONT, s.size, "")
	note.side:SetFont(STANDARD_TEXT_FONT, math.max(10, s.size - 1), "")
	note.title:SetText(ns.NoteName(id))
	local t = ns.PullClock()
	local _, from = ns.NoteFor(id)
	note.side:SetText(t and Clock(t) or from and Short(from) ~= Short(UnitName("player")) and (Short(from) .. "'s note") or "")
	note.second = t and math.floor(t)   -- what the clock shows, which Tick moves on
	note:SetScript("OnUpdate", t and Tick or nil)   -- outside a fight nothing on the note moves by itself
	local c = note.canvas
	c:Begin(s.w - 12, s.size)
	live, shape = nil, nil
	if t then
		live, shape = {}, {}
		for _, e in ipairs(NextThree(note.timed, t)) do
			live[#live + 1] = { row = c:Line(e.line, e.left), entry = e }
			shape[#shape + 1] = e.line
		end
		Countdown()
	end
	note.rule:SetShown(live ~= nil and #live > 0)
	if live and #live > 0 then
		c.y = c.y + 3
		note.rule:ClearAllPoints()
		note.rule:SetPoint("TOPLEFT", note.body, "TOPLEFT", 4, -c.y)
		note.rule:SetPoint("TOPRIGHT", note.body, "TOPRIGHT", -4, -c.y)
		c.y = c.y + 4
	end
	for _, sec in ipairs(sections) do   -- titles and headings wait for a line under them; in a fight the timed ones are on top
		local title, head = sec.title, nil
		for _, l in ipairs(sec.lines) do
			if l.head then head = l
			elseif Wanted(l) and not (t and l.at) then
				if title then c:Title(title); title = nil end
				if head then c:Line(head); head = nil end
				c:Line(l)
			end
		end
		if head and not t then
			if title then c:Title(title) end
			c:Line(head)
		end
	end
	if #sections == 0 then c:Title("No note for " .. ns.NoteName(id) .. ". Drag this where you want it, then right-click it to lock it.") end
	note.body:SetHeight(math.max(1, c:End()))
	note:SetHeight(s.size + 12 + c.y + 6)
	note:Show()
end

function Tick(self, elapsed)
	self.wait = (self.wait or 0) - elapsed
	if self.wait > 0 then return end
	self.wait = 0.1
	local t = ns.PullClock()
	if not (t and self.sections) then return end
	local second = math.floor(t)   -- the clock shows whole seconds
	if second ~= self.second then self.second = second; self.side:SetText(Clock(t)) end
	local next = NextThree(self.timed, t)
	local same = live ~= nil and #next == #shape
	for i, e in ipairs(next) do if same and shape[i] ~= e.line then same = false end end
	if not same then Layout(true) return end
	for i, e in ipairs(next) do live[i].entry = e end
	Countdown()
end

local function MakeNote()
	note = CreateFrame("Frame", "PytteRaidGuideNote", UIParent)
	note:Hide()
	note:SetFrameStrata("MEDIUM")
	note:SetClampedToScreen(true)
	note:SetMovable(true)
	note.back = Fill(note, "bg", 0.6)
	note.back:SetAllPoints()
	note.edges = {}
	note.edge = Border(note, nil, note.edges)
	note.title = Text(note, 13, "fg")
	note.title:SetPoint("TOPLEFT", 10, -6)
	note.title:SetTextColor(1, 0.82, 0)
	note.side = Text(note, 12, "muted", "RIGHT")
	note.side:SetPoint("TOPRIGHT", -8, -6)
	for _, t in ipairs({ note.title, note.side }) do t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1) end
	note.body = CreateFrame("Frame", nil, note)
	note.body:SetPoint("TOPLEFT", note.title, "BOTTOMLEFT", -4, -4)
	note.body:SetPoint("RIGHT", -6, 0)
	note.rule = Fill(note.body, "line", 1, "ARTWORK")
	note.rule:SetHeight(1)
	note.canvas = Canvas(note.body)
	note:SetScript("OnMouseDown", function(self, button) if button == "LeftButton" and not ns.db.note.locked then self:StartMoving() end end)
	note:SetScript("OnMouseUp", function(self, button)
		self:StopMovingOrSizing()
		if button == "RightButton" then SettingsMenu(self) else SavePlace(); SetPlace() end
	end)
	note.grip = CreateFrame("Frame", nil, note)   -- drag the corner for the width; the height follows the text
	note.grip:SetSize(14, 14)
	note.grip:SetPoint("BOTTOMRIGHT")
	note.grip:EnableMouse(true)
	local corner = Fill(note.grip, "accent", 1, "ARTWORK")
	corner:SetSize(7, 7)
	corner:SetPoint("BOTTOMRIGHT")
	note.grip:SetScript("OnMouseDown", function(self)
		SavePlace(); SetPlace()
		self:SetScript("OnUpdate", function()
			local w = GetCursorPosition() / note:GetEffectiveScale() - note:GetLeft()
			w = math.floor(math.max(160, math.min(520, w)) + 0.5)
			if w ~= ns.db.note.w then ns.db.note.w = w; Layout(true) end   -- the width changes how lines wrap, not what they say
		end)
	end)
	note.grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	SetPlace()
end

-------------------------------------------------------------------------------
--  The Notes tab
-------------------------------------------------------------------------------
local tab
local scope = "boss"   -- boss, raid or mine

local function ScopeId() return scope == "raid" and ns.RaidNoteId(ns.Boss().raid) or ns.Boss().id end
local function DraftKey() return (scope == "mine" and "mine:" or "") .. ScopeId() end
local function MayWrite() return scope == "mine" or ns.CanPlan() end

-- What is saved for the open note: your private one; as a planner your own, or what the group sees when you have none.
local function Saved()
	local id = ScopeId()
	if scope == "mine" then return ns.db.mine[id] or "" end
	local own = ns.db.notes[id]
	local text, from = ns.NoteFor(id)
	if own and ns.CanPlan() and (not text or from == UnitName("player") or own.t ~= "") then return own.t end
	return text or ""
end

local function Dirty() return ns.db.draft[DraftKey()] ~= nil and ns.db.draft[DraftKey()] ~= Saved() end

local CONFIRM = "PYTTERAIDGUIDE_NOTE_REPLACE"
StaticPopupDialogs[CONFIRM] = {
	text = "Replace the text in the box?",
	button1 = ACCEPT,
	button2 = CANCEL,
	OnAccept = function(_, data) data.go() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

local function SetText(text, draft)
	tab.filling = true
	tab.box:SetText(text)
	tab.filling = nil
	ns.db.draft[DraftKey()] = draft and text or nil
	ns.RefreshNotes()
end
-- Put text in the box as something not saved yet; asks first when that would lose what is there.
local function Replace(text)
	local now = strtrim(tab.box:GetText() or "")
	if now == "" or now == strtrim(text) then SetText(text, true) return end
	StaticPopup_Show(CONFIRM, nil, nil, { go = function() SetText(text, true) end })
end

local function Insert(text)
	if not MayWrite() then return end
	tab.box:SetFocus()
	tab.box:Insert(text)
end

local function WhoMenu(owner)
	local b = ns.Boss()
	local me = ns.NoteMe(b.id)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("Who is the line for?")
		for _, g in ipairs(GROUPS) do root:CreateButton(g[2], function() Insert(g[2] .. ": ") end) end
		root:CreateDivider()
		local slots = root:CreateButton("A marker on the map")
		for _, s in ipairs(ns.Slots(b)) do
			slots:CreateButton(ns.ROLE[s.g] .. " " .. s.n .. (me.slots[s.key] and (", now " .. me.slots[s.key]) or ""), function() Insert("{" .. s.key .. "}") end)
		end
		for _, grp in ipairs(ns.RosterGroups()) do
			if #grp[2] > 0 then
				local sub = root:CreateButton(grp[1] .. " in the group")
				for _, name in ipairs(grp[2]) do sub:CreateButton(name, function() Insert(name) end) end
			end
		end
	end)
end

local function SpellMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("Spells and items in this guide")
		for _, s in ipairs(ns.Boss().refs or {}) do root:CreateButton(s[2], function() Insert(s[1]) end) end
		root:CreateTitle("Or Shift-click any spell or item")
	end)
end

local function TimeMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("Known casts, from the pull")
		local any
		for line in (ns.Boss().note .. "\n"):gmatch("([^\n]*)\n") do
			local when, what = line:match("^(%d+:%d%d every %d+) (.*)$")
			if not when then when, what = line:match("^(%d+:%d%d) (.*)$") end
			if when then any = true; root:CreateButton(when .. "  " .. what, function() Insert(when .. " ") end) end
		end
		if not any then root:CreateTitle("None known for this boss yet") end
		root:CreateTitle("Or type one: 0:45, or 0:45 every 60")
	end)
end

local function PostToChat()
	local id = ScopeId()
	local lines = ns.NoteChat(id)
	if #lines == 0 then ns.Print("There is no note to post.") return end
	local channel = IsInRaid(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or IsInRaid() and "RAID" or IsInGroup() and "PARTY"
	if not channel or ns.InFight() then
		for _, l in ipairs(lines) do ns.Print(l) end
		return
	end
	local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
	for i, l in ipairs(lines) do C_Timer.After((i - 1) * 0.35, function() send(l, channel) end) end
end

local function Save()
	local text = tab.box:GetText() or ""
	if scope == "mine" then ns.SaveMine(ScopeId(), text) else ns.SaveNote(ScopeId(), text) end
	SetText(Saved(), false)
	tab.box:ClearFocus()
end

-- The line under the box: what happened to this note. Second value: a button { label, what it does }.
local function Status()
	local id, me = ScopeId(), UnitName("player")
	if scope == "mine" then return Dirty() and "Not saved yet. Only you see this one." or "Only you see this one. It shows under the raid's note." end
	local text, from = ns.NoteFor(id)
	if not ns.CanPlan() then return text and (Short(from) .. " wrote this.") or "The raid leader and assistants write the notes. Nothing for " .. ns.NoteName(id) .. " yet." end
	local offer = ns.db.offers[id]
	if offer then return Short(offer.from) .. " wrote a note for " .. ns.NoteName(id) .. ".", { "Use it", function() ns.UseOffer(id); SetText(Saved(), false) end }, { "Not now", function() ns.db.offers[id] = nil; ns.RefreshNotes() end } end
	local own = ns.db.notes[id]
	local theirs = text and from ~= me
	if theirs and own and own.t ~= "" and own.t ~= text then return "The raid sees " .. Short(from) .. "'s note, not yours.", { "Load it", function() Replace(text) end } end
	if Dirty() then return IsInGroup() and "Not sent yet." or "Not saved yet." end
	if not IsInGroup() then return own and own.t ~= "" and "Saved. It goes to the group when you lead one." or "Write something, or start from the guide." end
	if theirs then return "The raid sees " .. Short(from) .. "'s note." end
	if not (own and own.t ~= "") then return "Nothing for " .. ns.NoteName(id) .. " yet. With no note, nothing shows on anyone's screen." end
	if ns.NoteWaiting(id) then return ns.InFight() and "It goes out after the fight." or "Sending..." end
	local have, total, missing, through = ns.WhoHas(id)
	if not have then return "Saved. Press Show to the raid to see who has it." end
	local more = through > 0 and (" Sent to " .. through .. " more with Method Raid Tools.") or ""
	if #missing == 0 then return through > 0 and ("|cff8cf0bdSent.|r " .. have .. " of " .. total .. " have it." .. more) or "|cff8cf0bdEveryone has it.|r" end
	local names = table.concat(missing, ", ", 1, math.min(5, #missing)) .. (#missing > 5 and (" and " .. #missing - 5 .. " more") or "")
	return "|cff8cf0bdSent.|r " .. have .. " of " .. total .. " have it." .. more .. " Missing: " .. names .. "."
end

-- Called by the window to fill its Notes page, w by h.
function ns.BuildNotes(page, w, h)
	tab = page
	local L = 486
	local R = w - L - 18
	tab.scopes = {}
	local x = 0
	for _, s in ipairs({ { "boss", "This boss" }, { "raid", "Whole raid" }, { "mine", "Just for me" } }) do
		local btn = Button(tab, s[2], 100, function() scope = s[1]; tab.shown = nil; ns.RefreshNotes() end)
		btn:SetPoint("TOPLEFT", x, 0)
		x = x + 106
		tab.scopes[s[1]] = btn
	end
	-- the Add row
	tab.add = CreateFrame("Frame", nil, tab)
	tab.add:SetPoint("TOPLEFT", 0, -32)
	tab.add:SetSize(L, 24)
	x = 0
	for i = 8, 1, -1 do
		local btn = Button(tab.add, Mark(i), 26, function() Insert("{rt" .. i .. "}") end)
		btn:SetPoint("TOPLEFT", x, 0)
		btn:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(MARKS[i]); GameTooltip:Show() end)
		btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
		x = x + 30
	end
	for _, b in ipairs({ { "Who", WhoMenu }, { "Spell", SpellMenu }, { "Time", TimeMenu } }) do
		local btn = Button(tab.add, b[1], 62, function(self) b[2](self) end)
		btn:SetPoint("TOPLEFT", x + 8, 0)
		x = x + 68
	end
	-- the text
	local boxH = h - 64 - 112
	local well = CreateFrame("Frame", nil, tab)
	well:SetPoint("TOPLEFT", 0, -64)
	well:SetSize(L, boxH)
	Fill(well, "panel"):SetAllPoints()
	Border(well)("line")
	local scroll = CreateFrame("ScrollFrame", nil, well)
	scroll:SetPoint("TOPLEFT", 8, -8)
	scroll:SetPoint("BOTTOMRIGHT", -8, 8)
	local box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetMaxLetters(0)
	box:SetMaxBytes(ns.NOTE_MAX + 1)
	box:SetFont(STANDARD_TEXT_FONT, 13, "")
	box:SetTextColor(Color("fg"))
	box:SetSpacing(3)
	box:SetWidth(L - 18)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnTextChanged", function(self)
		if tab.filling then return end
		ns.db.draft[DraftKey()] = self:GetText()
		ns.RefreshNotes()
	end)
	box:SetScript("OnCursorChanged", function(_, _, y, _, line)   -- keeps the line you type on in view
		local top, seen = -y, boxH - 16
		local at = scroll:GetVerticalScroll()
		if top < at then scroll:SetVerticalScroll(top) elseif top + line > at + seen then scroll:SetVerticalScroll(top + line - seen) end
	end)
	scroll:SetScrollChild(box)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, d) self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 34))) end)
	well:EnableMouse(true)
	well:SetScript("OnMouseDown", function() if MayWrite() then box:SetFocus() end end)
	tab.box = box
	tab.hint = Text(well, 12, "muted")
	tab.hint:SetPoint("TOPLEFT", 10, -10)
	tab.hint:SetWidth(L - 30)
	tab.hint:SetSpacing(4)
	tab.hint:SetText("One line per thing to do. A time first makes it count down in the fight, and a name or role makes it light up for them:\n\n0:45 every 60 Healers: dispel the roots\n{t2}: pick up the adds\n{rt8} first, then {rt7}")
	-- what the raid sees
	local label = Text(tab, 12, "muted")
	label:SetPoint("TOPLEFT", L + 18, -38)
	label:SetText("How it looks for you")
	tab.view = Scroller(tab, R, boxH)
	tab.view:SetPoint("TOPLEFT", L + 18, -64)
	local under = Fill(tab, "panel", 0.5)
	under:SetPoint("TOPLEFT", tab.view, -4, 4)
	under:SetPoint("BOTTOMRIGHT", tab.view, 4, -4)
	tab.canvas = Canvas(tab.view.child)
	tab.viewW = R - 14
	-- status and buttons
	tab.status = Text(tab, 12, "fg")
	tab.status:SetPoint("TOPLEFT", 0, -64 - boxH - 8)
	tab.status:SetWidth(w - 190)
	tab.act = {}
	for i = 1, 2 do
		tab.act[i] = Button(tab, "", 80, function(self) self.go() end, 22)
		tab.act[i]:SetPoint("TOPRIGHT", (i - 2) * 86, -64 - boxH - 6)
	end
	x = 0
	tab.buttons = {}
	for _, b in ipairs({
		{ "save", "Save and send", Save },
		{ "show", "Show to the raid", function() ns.ShowToRaid(ScopeId()); ns.RefreshNotes() end },
		{ "guide", "Start from the guide", function() Replace(ns.Boss().note) end },
		{ "back", "Bring back the last one", function() Replace((ns.db.notes[ScopeId()] or {}).old or "") end },
		{ "post", "Post to chat", PostToChat },
	}) do
		local btn = Button(tab, b[2], 10, b[3])
		btn:SetWidth(btn.text:GetStringWidth() + 24)
		tab.buttons[b[1]] = btn
	end
	tab.order = { "save", "show", "guide", "back", "post" }
	tab.buttonsY = -64 - boxH - 46
	tab.lock = kit.Toggle(tab, "Unlock the note on screen, to move it or right-click it for settings", function() return not ns.db.note.locked end, function(on)
		ns.db.note.locked = not on
		if on then ns.db.note.on = true end
		ns.NotesChanged()
	end)
	tab.lock:SetPoint("TOPLEFT", 0, tab.buttonsY - 34)
end

function ns.RefreshNotes()
	if not (tab and tab:IsVisible()) then return end
	local key = DraftKey()
	if tab.shown ~= key .. (ns.db.draft[key] and "" or Saved()) then   -- another note, or it changed and nothing is being typed
		tab.shown = key .. (ns.db.draft[key] and "" or Saved())
		local text = ns.db.draft[key] or Saved()
		if tab.box:GetText() ~= text then
			tab.filling = true
			tab.box:SetText(text)
			tab.filling = nil
		end
	end
	local write, dirty = MayWrite(), Dirty()
	local text = tab.box:GetText() or ""
	for k, btn in pairs(tab.scopes) do btn:Mark(k == scope) end
	tab.add:SetShown(write)
	tab.box:SetEnabled(write)
	tab.hint:SetShown(write and text == "")
	local own = ns.db.notes[ScopeId()]
	local grouped = IsInGroup()
	local on = {
		save = write, guide = write and scope ~= "raid",
		show = scope ~= "mine" and scope ~= "raid" and grouped and ns.CanPlan() and not dirty and own ~= nil and own.t ~= "",
		back = write and scope ~= "mine" and own ~= nil and own.old ~= nil,
		post = scope ~= "mine" and grouped and ns.NoteFor(ScopeId()) ~= nil,
	}
	tab.buttons.save.text:SetText(scope ~= "mine" and grouped and "Save and send" or "Save")
	tab.buttons.save:Mark(dirty)
	local x = 0
	for _, k in ipairs(tab.order) do
		local btn = tab.buttons[k]
		btn:SetShown(on[k])
		if on[k] then
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", x, tab.buttonsY)
			x = x + btn:GetWidth() + 6
		end
	end
	local status, a, b = Status()
	if write and #text > ns.NOTE_MAX * 0.8 then status = status .. "  " .. #text .. " of " .. ns.NOTE_MAX .. " characters." end
	for i, act in ipairs({ a or false, b or false }) do
		local btn = tab.act[b and i or 2]   -- one button sits on the right
		if act then btn.text:SetText(act[1]); btn.go = act[2] end
	end
	tab.act[1]:SetShown(b ~= nil)
	tab.act[2]:SetShown(a ~= nil)
	-- the preview, of what is in the box
	local id = ns.Boss().id
	local lines, dropped = ns.ReadNote(text, ns.NoteMe(id))
	tab.canvas:Begin(tab.viewW, 13)
	for _, l in ipairs(lines) do if Wanted(l) then tab.canvas:Line(l) end end
	tab.view.child:SetHeight(math.max(1, tab.canvas:End()))
	if write and #dropped > 0 then
		status = status .. " |cffffd27a" .. #dropped .. (#dropped == 1 and " code" or " codes") .. " can't work here (" .. table.concat(dropped, ", ", 1, math.min(3, #dropped)) .. "); the words are kept.|r"
	end
	tab.status:SetText(status)
	tab.lock:Refresh()
end

-------------------------------------------------------------------------------
--  Keeping it all up to date
-------------------------------------------------------------------------------
local pending
function ns.NotesChanged()   -- many changes in one moment are one redraw
	if pending or not note then return end
	pending = true
	C_Timer.After(0, function()
		pending = nil
		Layout()
		ns.RefreshNotes()
		if ns.RefreshFooter then ns.RefreshFooter() end
	end)
end

function ns.SetupNote()
	if not note then MakeNote() end
	ns.NotesChanged()
	-- Shift-clicking a spell or item while the note box has the cursor puts it in the note.
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
			if not (tab and tab.box:HasFocus()) or type(link) ~= "string" then return end
			local kind, id = link:match("|H(%a+):(%d+)")
			if kind == "spell" or kind == "item" then Insert("{" .. kind .. ":" .. id .. "}") end
		end)
	end
end

-- /prg note shows or hides it, /prg note lock locks or unlocks it.
function ns.NoteCommand(lock)
	local s = ns.db.note
	if lock then
		s.locked = not s.locked
		if not s.locked then s.on = true end
		ns.Print(s.locked and "The raid note is locked; clicks go through it." or "The raid note is unlocked: drag it, drag its corner, or right-click it for settings.")
	else
		s.on = s.on ~= true
		if s.on and not (ns.NoteFor(s.boss) and IsInRaid()) then
			s.locked = false   -- nothing to show yet: at least let it be placed
			ns.Print("The raid note is on. It's unlocked so you can place it; right-click it to lock it.")
		else
			ns.Print(s.on and "The raid note is on." or "The raid note is off.")
		end
	end
	ns.NotesChanged()
end
