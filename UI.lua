-- Pytte Raid Guide: the window. Boss list on the left; Fight (diagram + guide), Loot and Tier set tabs (Notes: NoteUI.lua, Raid map: RaidMap.lua).
-- Looks like the other Pytte addons and follows NaowhForever's live theme when it's loaded.
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local W, H, PAD, HEADER, SIDE = 1060, 720, 14, 46, 214
local MAIN_X = PAD + SIDE + 16
local MAIN_W = W - MAIN_X - PAD
local DIAG_W, DIAG_H = 480, 360            -- the 400x300 drawings, scaled 1.2
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }
-- Locals, not math.x: the diagram is drawn from hundreds of these per redraw, and while something is dragged, every frame.
local abs, atan2, ceil, cos, floor, max, min, pi, rad, sin, sqrt = math.abs, math.atan2, math.ceil, math.cos, math.floor, math.max, math.min, math.pi, math.rad, math.sin, math.sqrt
local win

-------------------------------------------------------------------------------
--  Look (same kit as Pytte Tank Stats, with the game's own font)
-------------------------------------------------------------------------------
local FALLBACK = {
	bg     = { r = 0.04, g = 0.06, b = 0.13 },
	panel  = { r = 0.08, g = 0.11, b = 0.19 },
	line   = { r = 0.16, g = 0.21, b = 0.31 },
	fg     = { r = 0.93, g = 0.95, b = 1.00 },
	muted  = { r = 0.61, g = 0.65, b = 0.78 },
	accent = { r = 0.36, g = 0.55, b = 1.00 },
}
local function Color(key)
	local N = _G.NaowhForever
	local theme = type(N) == "table" and type(N.THEME) == "table" and N.THEME or FALLBACK
	local c = theme[key] or FALLBACK[key]
	return c.r, c.g, c.b
end
local function Hex(hex) return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 end

local function Fill(parent, key, alpha, layer)
	local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
	local r, g, b = Color(key)
	tex:SetColorTexture(r, g, b, alpha or 1)
	return tex
end

local function Border(parent, layer, edges)
	edges = edges or {}
	for i = 1, 4 do
		edges[i] = parent:CreateTexture(nil, layer or "BORDER")
		if i <= 2 then edges[i]:SetHeight(1) else edges[i]:SetWidth(1) end
	end
	edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT")
	edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT")
	edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT")
	edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT")
	return function(key, r, g, b)
		if key then r, g, b = Color(key) end
		for _, e in ipairs(edges) do e:SetColorTexture(r, g, b, 1) end
	end
end

local function Text(parent, size, key, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(STANDARD_TEXT_FONT, size, "")
	fs:SetTextColor(Color(key or "fg"))
	fs:SetJustifyH(justify or "LEFT")
	fs:SetJustifyV("TOP")
	return fs
end

local function Button(parent, label, w, onClick, h)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(w, h or 24)
	Fill(btn, "panel"):SetAllPoints()
	local edge = Border(btn)
	btn.text = Text(btn, 12, "fg", "CENTER")
	btn.text:SetPoint("CENTER")
	btn.text:SetJustifyV("MIDDLE")
	btn.text:SetText(label)
	function btn:Mark(on) self.on = on; edge(on and "accent" or "line") end
	btn:Mark(false)
	btn:SetScript("OnEnter", function() edge("accent") end)
	btn:SetScript("OnLeave", function(self) edge(self.on and "accent" or "line") end)
	btn:SetScript("OnClick", onClick)
	return btn
end

local function Toggle(parent, label, get, set)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(200, 20)
	local square = CreateFrame("Frame", nil, btn)
	square:SetSize(14, 14)
	square:SetPoint("LEFT")
	Fill(square, "panel"):SetAllPoints()
	local edge = Border(square)
	local check = Fill(square, "accent", 1, "ARTWORK")
	check:SetPoint("TOPLEFT", 3, -3)
	check:SetPoint("BOTTOMRIGHT", -3, 3)
	local text = Text(btn, 12, "fg")
	text:SetPoint("LEFT", square, "RIGHT", 7, 0)
	text:SetJustifyV("MIDDLE")
	text:SetText(label)
	btn:SetWidth(text:GetStringWidth() + 26)
	function btn:Refresh()
		local on = get() and true or false
		check:SetShown(on)
		edge(on and "accent" or "line")
	end
	btn:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
	btn:Refresh()
	return btn
end

-- A scrolling area: mouse wheel and a thin bar. Put things on .child.
local function Scroller(parent, w, h)
	local sf = CreateFrame("ScrollFrame", nil, parent)
	sf:SetSize(w, h)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(w - 10, 1)
	sf:SetScrollChild(child)
	sf.child = child
	local bar = Fill(sf, "accent", 0.6, "OVERLAY")
	bar:SetWidth(3)
	local function Bar()
		local range = sf:GetVerticalScrollRange()
		bar:SetShown(range > 1)
		if range <= 1 then return end
		local size = max(24, h * h / (h + range))
		bar:SetHeight(size)
		bar:ClearAllPoints()
		bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, -(h - size) * sf:GetVerticalScroll() / range)
	end
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, delta)
		local v = max(0, min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 48))
		self:SetVerticalScroll(v)
		Bar()
	end)
	function sf:Reset(height)
		child:SetHeight(max(1, height))
		self:SetVerticalScroll(0)
		C_Timer.After(0, Bar)
	end
	return sf
end

-------------------------------------------------------------------------------
--  Links in text: hover shows the game's tooltip, shift-click puts it in chat
-------------------------------------------------------------------------------
local function LinkOf(link)
	local kind, id = link:match("^(%a+):(%d+)")
	id = tonumber(id)
	if kind == "item" then
		local full = select(2, C_Item.GetItemInfo(id))
		if not full then C_Item.RequestLoadItemDataByID(id) end
		return full
	elseif kind == "spell" then
		return C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(id) or GetSpellLink and GetSpellLink(id)
	end
end

-- ChatEdit_InsertLink is only a fallback in Forever's UI; ChatFrameUtil.InsertLink is the real one.
local function InsertLink(link)
	local f = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
	if f then f(link) end
end

local function Linkable(frame)
	frame:SetHyperlinksEnabled(true)
	frame:SetScript("OnHyperlinkEnter", function(self, link)
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
		GameTooltip:SetHyperlink(link)
		GameTooltip:Show()
	end)
	frame:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
	frame:SetScript("OnHyperlinkClick", function(_, link)
		if IsModifiedClick("CHATLINK") then
			local full = LinkOf(link)
			if full then InsertLink(full) end
		end
	end)
end

-------------------------------------------------------------------------------
--  Item rows (Loot and Tier set)
-------------------------------------------------------------------------------
local rows = {}
local function ItemRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(370, 42)
	local hl = Fill(row, "panel", 0.8)
	hl:SetAllPoints()
	hl:Hide()
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(34, 34)
	row.icon:SetPoint("LEFT", 2, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local frame = CreateFrame("Frame", nil, row)
	frame:SetPoint("TOPLEFT", row.icon, -1, 1)
	frame:SetPoint("BOTTOMRIGHT", row.icon, 1, -1)
	row.edge = Border(frame, "OVERLAY")
	row.name = Text(row, 13, "fg")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 9, -1)
	row.name:SetPoint("RIGHT", -52, 0)
	row.name:SetWordWrap(false)
	row.meta = Text(row, 11, "muted")
	row.meta:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
	row.meta:SetPoint("RIGHT", -52, 0)
	row.meta:SetWordWrap(false)
	row.pct = Text(row, 12, "muted", "RIGHT")
	row.pct:SetPoint("RIGHT", -6, 0)
	row.pct:SetJustifyV("MIDDLE")
	row:SetScript("OnEnter", function(self)
		hl:Show()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.id)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() hl:Hide(); GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self)
		local link = LinkOf("item:" .. self.id)
		if IsModifiedClick("DRESSUP") then
			DressUpItemLink(link or ("item:" .. self.id))
		elseif IsModifiedClick("CHATLINK") then
			if link then InsertLink(link) else ns.Print("Item data is still loading; try again.") end
		end
	end)
	return row
end

local function FillRow(row, id, right)
	local it = ns.ITEMS[id]
	row.id = id
	row.icon:SetTexture("Interface\\Icons\\" .. it.icon)
	local hex = QUALITY[it.q] or "ffffff"
	row.edge(nil, Hex(hex))
	row.name:SetText("|cff" .. hex .. it.n .. "|r")
	local meta = (it.s ~= "" and it.k ~= "") and (it.s .. ", " .. it.k) or (it.s ~= "" and it.s) or (it.c ~= "" and ("For " .. it.c)) or it.kind
	if it.l >= 70 then meta = meta .. " - item level " .. it.l end
	local have = C_Item.GetItemCount(id, true)
	if have and not (issecretvalue and issecretvalue(have)) and have > 0 then meta = "|cff8cf0bdYou have it|r - " .. meta end
	row.meta:SetText(meta)
	row.pct:SetText(right or "")
	row:Show()
end

-------------------------------------------------------------------------------
--  The window
-------------------------------------------------------------------------------
local sideButtons, raidButtons, tabButtons, stageButtons, markers = {}, {}, {}, {}, {}
local panes = {}
local unknownButton
local diagram, arenaTex, bossMark, caption, guide, guideText, lootScroll, tierScroll, specButton, chipRow, emblem, nameText, subText, bringText
local kind = "All"
local step, anim = 1, nil

local function Pane(name)
	local f = CreateFrame("Frame", nil, win)
	f:SetPoint("TOPLEFT", MAIN_X, -HEADER - 104)
	f:SetPoint("BOTTOMRIGHT", -PAD, PAD + 30)
	panes[name] = f
	return f
end

local function MarkerSize(raid) return raid == "onyxia" and 20 or raid == "hyjal" and 26 or 32 end

-- Role icons are our own: the game's are blurry at marker size. role_t.png for markers, role_t_s.png (half size) for lines of text.
local function RoleIcon(g, size) return "|T" .. MEDIA .. "role_" .. g .. "_s.png:" .. size .. ":" .. size .. "|t" end
ns.kit = { Color = Color, Fill = Fill, Border = Border, Text = Text, Button = Button, Toggle = Toggle, Scroller = Scroller, RoleIcon = RoleIcon }   -- for NoteUI.lua

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function Disc(parent, inset, r, g, b, layer, sub)
	local tex = parent:CreateTexture(nil, layer, nil, sub)
	tex:SetPoint("TOPLEFT", inset, -inset)
	tex:SetPoint("BOTTOMRIGHT", -inset, inset)
	tex:SetColorTexture(r, g, b, 1)
	local mask = parent:CreateMaskTexture()
	mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(tex)
	tex:AddMaskTexture(mask)
	return tex
end

-- A round boss portrait in a ring of the raid's colour. :SetBoss(boss) fills it.
-- The boss's live 3D head: the same model and camera as a unit portrait, but moving.
local function LiveHead(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	Fill(f, "panel"):SetAllPoints()
	local model = CreateFrame("PlayerModel", nil, f)
	model:SetPoint("TOPLEFT", 1, -1)
	model:SetPoint("BOTTOMRIGHT", -1, 1)
	local over = CreateFrame("Frame", nil, f)
	over:SetAllPoints()
	over:SetFrameLevel(model:GetFrameLevel() + 1)
	local edge = Border(over)
	local function Aim()   -- the game's portrait camera, moved back and centred per boss: it often sits too close
		local face = f.boss and f.boss.face or { 1.2, 0, 0 }
		model:SetPortraitZoom(1)
		model:SetCamDistanceScale(face[1])
		model:SetViewTranslation(face[2] * size, -face[3] * size)
	end
	if model:HasScript("OnModelLoaded") then model:SetScript("OnModelLoaded", Aim) end   -- the camera only sticks once the model is there
	model:SetScript("OnShow", function() if f.boss then model:SetDisplayInfo(f.boss.display); Aim() end end)
	f:EnableMouse(true)
	f:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.boss and self.boss.name); GameTooltip:Show() end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function f:SetBoss(b)   -- a boss, or one of a fight's team
		if self.boss == b then return end
		self.boss = b
		edge(nil, Hex(ns.raidById[b.raid].color))
		model:ClearModel()
		model:SetDisplayInfo(b.display)
		Aim()
	end
	return f
end

local function BossFrame(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	local w = size * 0.08   -- the face reaches just under the ring
	Disc(f, w, 0.04, 0.08, 0.1, "ARTWORK", 1)
	local ring = f:CreateTexture(nil, "ARTWORK", nil, 3)
	f.mark = f:CreateTexture(nil, "OVERLAY")   -- its raid mark, sitting on the top edge
	f.mark:SetSize(22, 22)
	f.mark:SetPoint("CENTER", f, "TOP", 0, 2)
	f.mark:Hide()
	ring:SetAllPoints()
	ring:SetTexture(MEDIA .. (size > 40 and "ring.png" or "ring_s.png"))
	local face = f:CreateTexture(nil, "ARTWORK", nil, 2)
	face:SetPoint("TOPLEFT", w, -w)
	face:SetPoint("BOTTOMRIGHT", -w, w)
	local round = f:CreateMaskTexture()
	round:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(face)
	face:AddMaskTexture(round)
	function f:SetFace(display, hex)   -- the game draws the portrait from the real model
		ring:SetVertexColor(Hex(hex))
		if self.display ~= display then self.display = display; SetPortraitTextureFromCreatureDisplayID(face, display) end
	end
	function f:SetBoss(b, display) self:SetFace(display or b.display, ns.raidById[b.raid].color) end
	function f:SetMark(n)
		self.mark:SetShown(n ~= nil)
		if n then self.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. n) end
	end
	return f
end

-------------------------------------------------------------------------------
--  The leader's plan: click a marker to put someone on it
-------------------------------------------------------------------------------
local NAME_POPUP = "PYTTERAIDGUIDE_NAME"
StaticPopupDialogs[NAME_POPUP] = {
	text = "Who stands on %s?",
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 48,
	OnAccept = function(self, data)
		local box = self.GetEditBox and self:GetEditBox() or self.editBox
		local name = strtrim(box:GetText() or ""):gsub("[~;=]", "")
		if name ~= "" then ns.Assign(data.boss, data.slot, name) end
	end,
	EditBoxOnEnterPressed = function(box)
		local popup = box:GetParent()
		StaticPopupDialogs[NAME_POPUP].OnAccept(popup, popup.data)
		popup:Hide()
	end,
	EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

local GROUP_LABEL = { t = "Tanks", h = "Healers", m = "Melee", r = "Ranged" }

local function MarkerMenu(m)
	local b, slot = ns.Boss(), m.g .. m.n
	local label = ns.ROLE[m.g] .. " " .. m.n
	MenuUtil.CreateContextMenu(m, function(_, root)
		local plan = ns.PlanFor(b.id) or {}
		local function Pick(parent, name)
			parent:CreateRadio(name, function() return plan[slot] == name end, function() ns.Assign(b.id, slot, name) end)
		end
		root:CreateTitle(label)
		local inGroup = {}
		for _, grp in ipairs(ns.RosterGroups()) do
			if #grp[2] > 0 then
				root:CreateTitle(grp[1])
				for _, name in ipairs(grp[2]) do inGroup[name] = true; Pick(root, name) end
			end
		end
		-- people from earlier raids, for planning before they join
		local recent, cutoff = {}, time() - 30 * 86400
		for name, info in pairs(ns.db.seen) do
			if not inGroup[name] and info.t > cutoff then
				recent[info.g] = recent[info.g] or {}
				table.insert(recent[info.g], name)
			end
		end
		if next(recent) then
			local sub = root:CreateButton("People you've raided with")
			for _, g in ipairs({ "t", "h", "m", "r" }) do
				if recent[g] then
					table.sort(recent[g])
					sub:CreateTitle(GROUP_LABEL[g])
					for i = 1, min(20, #recent[g]) do Pick(sub, recent[g][i]) end
				end
			end
		end
		root:CreateDivider()
		root:CreateButton("Type a name...", function() StaticPopup_Show(NAME_POPUP, label, nil, { boss = b.id, slot = slot }) end)
		if plan[slot] then root:CreateButton("Clear " .. label, function() ns.Assign(b.id, slot, nil) end) end
		if plan["@" .. step .. slot] then root:CreateButton("Put it back where the guide has it", function() ns.Edit(b.id, { ["@" .. step .. slot] = false }) end) end
	end)
end

local function Place(m, x, y)
	m.x, m.y = x, y
	m:ClearAllPoints()
	m:SetPoint("CENTER", diagram, "TOPLEFT", x * DIAG_W / 400, -y * DIAG_H / 300)
end

-------------------------------------------------------------------------------
--  Dragging: markers, the boss and every drawn piece work the same way (ns.Dragged says what a drag changes)
-------------------------------------------------------------------------------
local shown             -- the stage as it stands now (ns.Layout)
local pull, hot         -- what is being dragged; the piece under the mouse, which shows its grips
local DrawPieces        -- defined below

-- What shown was laid out from, so a roster change or an addon message that leaves the plan as it was redraws nothing.
-- drawn.boss is nil while shown holds a drag in progress rather than the plan.
local drawn = { plan = {} }
local function Drawn(b, plan, can)
	drawn.boss, drawn.step, drawn.can = b.id, step, can
	wipe(drawn.plan)
	if plan then for k, v in pairs(plan) do drawn.plan[k] = v end end
end
local function StillDrawn(b, plan, can)
	if drawn.boss ~= b.id or drawn.step ~= step or drawn.can ~= can then return false end
	plan = plan or {}
	for k, v in pairs(plan) do if drawn.plan[k] ~= v then return false end end
	for k in pairs(drawn.plan) do if plan[k] == nil then return false end end
	return true
end

-- The mouse in the diagram's 400x300 coordinates.
local function Pointer()
	local x, y = GetCursorPosition()
	local scale = diagram:GetEffectiveScale()
	return (x / scale - diagram:GetLeft()) * 400 / DIAG_W, (diagram:GetTop() - y / scale) * 300 / DIAG_H
end

local function FinishSlide()
	if not anim then return end
	for _, mv in ipairs(anim.moves) do Place(mv[1], mv[4], mv[5]) end
	anim = nil
end

local function Grab(key, grip)
	if not ns.CanPlan() then return end
	FinishSlide()   -- so everything is where it says it is
	local x, y = Pointer()
	pull = { key = key, grip = grip, x = x, y = y, base = CopyTable(ns.PlanFor(ns.Boss().id) or {}) }
	GameTooltip:Hide()
end

local function Pulling()
	local x, y = Pointer()
	if x == pull.px and y == pull.py then return end   -- held still: the stage would come out the same as last frame
	pull.px, pull.py = x, y
	local dx, dy = x - pull.x, y - pull.y
	if not pull.out and dx * dx + dy * dy < 9 then return end   -- a few pixels is still a click
	local b = ns.Boss()
	pull.out = ns.Dragged(b, step, pull.base, pull.key, pull.grip, dx, dy, x, y)
	local plan = CopyTable(pull.base)
	for k, v in pairs(pull.out) do plan[k] = v end
	shown = ns.Layout(b, step, plan)
	drawn.boss = nil
	if shown.spot.b1 then Place(bossMark, shown.spot.b1[1], shown.spot.b1[2]) end
	for _, m in ipairs(markers) do
		local s = m:IsShown() and shown.spot[m.g .. m.n]
		if s then Place(m, s[1], s[2]) end
	end
	DrawPieces()
end

-- Lets go. Returns true when it was only a click.
local function Drop()
	local p = pull
	pull = nil
	if not p then return false end
	if p.out then ns.Edit(ns.Boss().id, p.out) return false end
	return true
end

-- Lets planners drag f (a marker or the boss); a click that isn't a drag calls onClick(f).
local function Movable(f, onClick)
	f:EnableMouse(true)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f:SetScript("OnMouseDown", function(self, button) if button == "LeftButton" then Grab(self.g .. self.n) end end)
	f:SetScript("OnMouseUp", function(self) if Drop() then onClick(self) end end)
end

-------------------------------------------------------------------------------
--  Menus on the map: a piece, and an empty spot
-------------------------------------------------------------------------------
local WORDS_POPUP = "PYTTERAIDGUIDE_WORDS"
StaticPopupDialogs[WORDS_POPUP] = {
	text = "Words on the map:",
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 40,
	OnShow = function(self, data)
		local box = self.GetEditBox and self:GetEditBox() or self.editBox
		box:SetText(data and data.old or "")
		box:HighlightText()
	end,
	OnAccept = function(self, data)
		local box = self.GetEditBox and self:GetEditBox() or self.editBox
		local words = strtrim((box:GetText() or ""):gsub("[~;=!|,#@%c]", " "))
		if words ~= "" then ns.Edit(data.boss, { [data.key or ns.NewDrawing(data.boss, data.stage)] = "w," .. data.x .. "," .. data.y .. "," .. words }) end
	end,
	EditBoxOnEnterPressed = function(box)
		local popup = box:GetParent()
		StaticPopupDialogs[WORDS_POPUP].OnAccept(popup, popup.data)
		popup:Hide()
	end,
	EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

local INKS = { { "r", "Red" }, { "g", "Green" }, { "b", "Blue" } }
local MARKS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
-- The "Raid marker" part of a target's menu.
local function MarkMenu(root, bossId, key)
	local now = (ns.PlanFor(bossId) or {})[key]
	local marks = root:CreateButton("Raid marker")
	for i = 8, 1, -1 do
		marks:CreateRadio("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i .. ":16:16|t " .. MARKS[i], function() return now == tostring(i) end, function() ns.Mark(bossId, key, i) end)
	end
	marks:CreateRadio("None", function() return now == nil end, function() ns.Mark(bossId, key, nil) end)
end

local PIECE = { cone = "Breath", circ = "Circle", rect = "Lane", ar = "Arrow", curve = "Arrow", bolt = "Lightning", add = "Add", tx = "Words", mark = "Raid marker", ring = "Circle", arrow = "Arrow", word = "Words" }

local function AddMenu(x, y)
	local b, stage = ns.Boss(), step
	x, y = floor(max(20, min(380, x)) + 0.5), floor(max(20, min(280, y)) + 0.5)
	local function Add(value) ns.Edit(b.id, { [ns.NewDrawing(b.id, stage)] = value }) end
	MenuUtil.CreateContextMenu(diagram, function(_, root)
		root:CreateTitle("Add to the map")
		local marks = root:CreateButton("Raid marker")
		for i = 8, 1, -1 do
			marks:CreateButton("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i .. ":16:16|t " .. MARKS[i], function() Add("s" .. i .. "," .. x .. "," .. y) end)
		end
		local circles, arrows = root:CreateButton("Circle"), root:CreateButton("Arrow")
		for _, c in ipairs(INKS) do
			circles:CreateButton(c[2], function() Add("c" .. c[1] .. "," .. x .. "," .. y .. ",30") end)
			arrows:CreateButton(c[2], function() Add("a" .. c[1] .. "," .. x .. "," .. y .. "," .. min(390, x + 60) .. "," .. y) end)
		end
		root:CreateButton("Words...", function() StaticPopup_Show(WORDS_POPUP, nil, nil, { boss = b.id, stage = stage, x = x, y = y }) end)
		if shown and shown.hidden > 0 then
			root:CreateDivider()
			root:CreateButton("Show what's hidden (" .. shown.hidden .. ")", function()
				local out = {}
				for _, f in ipairs(shown.list) do if f.gone then out["@" .. stage .. f.key] = false end end
				ns.Edit(b.id, out)
			end)
		end
	end)
end

local function PieceMenu(f)
	local b, stage = ns.Boss(), step
	local key = f.key:sub(1, 1) == "#" and f.key or ("@" .. stage .. f.key)
	MenuUtil.CreateContextMenu(diagram, function(_, root)
		root:CreateTitle(f.name or f.s and f.s ~= "" and f.s or PIECE[f.k])
		if f.mkey then MarkMenu(root, b.id, f.mkey) end
		if key == f.key then   -- a drawing of the plan
			if f.k == "ring" or f.k == "arrow" then
				for _, c in ipairs(INKS) do
					root:CreateRadio(c[2], function() return f.kc:sub(2, 2) == c[1] end, function()
						local v = (ns.PlanFor(b.id) or {})[key]
						if v then ns.Edit(b.id, { [key] = v:sub(1, 1) .. c[1] .. v:sub(3) }) end
					end)
				end
			elseif f.k == "word" then
				root:CreateButton("Change the words...", function() StaticPopup_Show(WORDS_POPUP, nil, nil, { boss = b.id, stage = stage, x = f.p[1], y = f.p[2], key = key, old = f.s }) end)
			end
			root:CreateButton("Delete", function() ns.Edit(b.id, { [key] = false }) end)
		else
			root:CreateButton("Hide it", function() ns.Edit(b.id, { [key] = "x" }) end)
			if (ns.PlanFor(b.id) or {})[key] then root:CreateButton("Put it back where the guide has it", function() ns.Edit(b.id, { [key] = false }) end) end
		end
	end)
end

-- The map itself: pieces are found by where the mouse is, as they have all kinds of shapes.
local function MapMouse()
	diagram:SetScript("OnEnter", function(self) self.over = true end)
	diagram:SetScript("OnLeave", function(self)
		self.over = nil
		if hot and not pull then hot = nil; DrawPieces() end
		GameTooltip:Hide()
	end)
	diagram:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" or not shown then return end
		local x, y = Pointer()
		local f, grip = ns.PieceAt(shown, x, y, hot)
		if f then hot = f.key; Grab(f.key, grip) end
	end)
	diagram:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" and not Drop() or not shown or not ns.CanPlan() then return end
		local x, y = Pointer()
		local f = ns.PieceAt(shown, x, y, hot)
		if f then PieceMenu(f) elseif button == "RightButton" then AddMenu(x, y) end
	end)
end

-- What Hover last looked at. ns.PieceAt depends on nothing else, so while the mouse rests it isn't asked again each frame.
local hoverX, hoverY, hoverShown, hoverHot
local function Hover()
	local x, y = Pointer()
	if x == hoverX and y == hoverY and shown == hoverShown and hot == hoverHot then return end
	local f = ns.PieceAt(shown, x, y, hot)
	local key = f and f.key
	hoverX, hoverY, hoverShown, hoverHot = x, y, shown, key
	if key == hot then return end
	hot = key
	DrawPieces()
	if not f then GameTooltip:Hide() return end
	GameTooltip:SetOwner(diagram, "ANCHOR_CURSOR_RIGHT")
	GameTooltip:AddLine(f.name or f.s and f.s ~= "" and f.s or PIECE[f.k])
	GameTooltip:AddLine(#ns.Grips(f) > 0 and "Drag to move it, pull a white dot to change its shape, click for more" or "Drag to move it, click for more", 0.55, 0.94, 0.74)
	GameTooltip:Show()
end

-- The boss on the diagram: drag it like a marker; a click offers to put it back once it has been moved.
local function MakeBossMark()
	bossMark = BossFrame(diagram, 62)
	bossMark:SetFrameLevel(diagram:GetFrameLevel() + 3)
	bossMark.g, bossMark.n = "b", 1
	Movable(bossMark, function(self)
		local b = ns.Boss()
		local key = "@" .. step .. "b1"
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:CreateTitle(self.who)
			if shown.bossKey then MarkMenu(root, b.id, shown.bossKey) end
			if (ns.PlanFor(b.id) or {})[key] then root:CreateButton("Put it back where the guide has it", function() ns.Edit(b.id, { [key] = false }) end) end
		end)
	end)
	bossMark:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.who)
		if ns.CanPlan() then GameTooltip:AddLine("Drag to move it, and what belongs to it comes along. Click to put a raid marker on it", 0.55, 0.94, 0.74) end
		GameTooltip:Show()
	end)
end

-- The name under a marker. Names are drawn again on every roster change; most of them stay the same.
local function NameOn(m, name)
	if m.said == name then return end
	m.said = name
	m.name:SetText(name)
end

local function Marker(i)
	local m = markers[i]
	if m then return m end
	m = CreateFrame("Frame", nil, diagram)
	m:SetFrameLevel(diagram:GetFrameLevel() + 5)   -- above the boss
	m.tex = m:CreateTexture(nil, "ARTWORK")
	m.tex:SetAllPoints()
	m.name = Text(m, 10, "fg", "CENTER")
	m.name:SetPoint("TOP", m, "BOTTOM", 0, -1)
	m.name:SetShadowOffset(1, -1)
	m:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(RoleIcon(self.g, 18) .. " " .. ns.ROLE[self.g] .. " " .. self.n)
		local name = ns.NameFor(self.g, self.n)
		if name then GameTooltip:AddLine(name, 1, 1, 1) end
		if ns.CanPlan() then GameTooltip:AddLine("Click to choose who stands here, drag to move it", 0.55, 0.94, 0.74) end
		GameTooltip:Show()
	end)
	Movable(m, MarkerMenu)
	markers[i] = m
	return m
end

-------------------------------------------------------------------------------
--  Drawing the pieces: zones under the boss, adds and arrows under the raid, words and the plan's own drawings on top
-------------------------------------------------------------------------------
local INK = { r = { 1, 0.45, 0.4 }, g = { 0.55, 0.94, 0.74 }, b = { 0.62, 0.82, 1 } }
local TONE = { bad = { 1, 0.45, 0.4, 0.22 }, good = { 0.55, 0.94, 0.74, 0.14 }, info = { 0.81, 0.89, 1, 0.11 } }
local SAID = { bad = { 1, 0.82, 0.8 }, good = { 0.79, 1, 0.89 }, info = { 0.9, 0.94, 1 } }
local BOLT = { 1, 0.96, 0.66 }
local levels, pools = nil, {}   -- pools[level][kind]: the textures, lines and frames each redraw takes again

local function Take(level, kind, make)
	local kinds = pools[level]
	if not kinds then kinds = {}; pools[level] = kinds end
	local p = kinds[kind]
	if not p then p = { n = 0 }; kinds[kind] = p end
	p.n = p.n + 1
	local o = p[p.n]
	if not o then o = make(levels[level]); p[p.n] = o end
	o:ClearAllPoints()
	o:Show()
	return o
end

local function MakeLine(parent) return parent:CreateLine(nil, "ARTWORK") end
local function MakeTexture(parent) return parent:CreateTexture(nil, "ARTWORK") end
local function MakeDisc(parent) local f = CreateFrame("Frame", nil, parent); f.fill = Disc(f, 0, 1, 1, 1, "ARTWORK"); return f end
local function MakeWords(parent) local t = Text(parent, 13, "fg", "CENTER"); t:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE"); return t end

local SX, SY = DIAG_W / 400, DIAG_H / 300
local function Stroke(level, x, y, u, v, c, w, alpha)
	local l = Take(level, "line", MakeLine)
	l:SetThickness(w)
	l:SetColorTexture(c[1], c[2], c[3], alpha or 1)
	l:SetStartPoint("TOPLEFT", diagram, x * SX, -y * SY)
	l:SetEndPoint("TOPLEFT", diagram, u * SX, -v * SY)
end
local function Dashes(level, x, y, u, v, c, w)
	local len = sqrt((u - x) ^ 2 + (v - y) ^ 2)
	for d = 0, len, 12 do
		local p, q = d / len, min(1, (d + 7) / len)
		Stroke(level, x + (u - x) * p, y + (v - y) * p, x + (u - x) * q, y + (v - y) * q, c, w)
	end
end
local function Tip(level, u, v, a, c, w, size)
	Stroke(level, u + size * cos(a + 2.6), v + size * sin(a + 2.6), u, v, c, w)
	Stroke(level, u + size * cos(a - 2.6), v + size * sin(a - 2.6), u, v, c, w)
end
local function Arc(x, y, r, from, to, c, dashed)
	local n = max(12, min(72, ceil(r * (to - from) / 7)))
	for i = 1, n, dashed and 2 or 1 do
		local p, q = from + (to - from) * (i - 1) / n, from + (to - from) * i / n
		Stroke("low", x + r * cos(p), y + r * sin(p), x + r * cos(q), y + r * sin(q), c, 2)
	end
end
local function Words(x, y, text, c, point)   -- y is the line the words stand on
	if not text or text == "" then return end
	local t = Take("high", "words", MakeWords)
	t:SetPoint(point or "CENTER", diagram, "TOPLEFT", x * SX, -(max(13, min(294, y)) - 4) * SY)
	t:SetText(text)
	if c then t:SetTextColor(c[1], c[2], c[3]) else t:SetTextColor(Color("fg")) end
end
local function Circle(x, y, r, c, alpha)
	local f = Take("low", "disc", MakeDisc)
	f:SetSize(2 * r * SX, 2 * r * SY)
	f:SetPoint("CENTER", diagram, "TOPLEFT", x * SX, -y * SY)
	f.fill:SetColorTexture(c[1], c[2], c[3], alpha)
end
local function Icon(level, x, y, size, file)
	local t = Take(level, "icon", MakeTexture)
	t:SetSize(size, size)
	t:SetTexture(file)
	t:SetPoint("CENTER", diagram, "TOPLEFT", x * SX, -y * SY)
end
local function Between(lo, v, hi) return max(lo, min(hi, v)) end

local DRAW = {
	circ = function(f, p, c, said)
		local x, y, r = p[1], p[2], f.z[1]
		Circle(x, y, r, c, c[4])
		Arc(x, y, r, 0, 2 * pi, c, f.c ~= "bad")
		local b1 = shown.spot.b1
		if b1 and r < 50 and abs(b1[1] - x) < 1 and abs(b1[2] - y) < 1 then Words(x - r - 5, y + 4, f.s, said, "RIGHT")   -- beside the boss, clear of the tank
		else Words(Between(48, x, 350), (y - r - 5 < 12) and (y + r + 13) or (y - r - 5), f.s, said) end
	end,
	cone = function(f, p, c, said)
		local x, y, r, a, half = p[1], p[2], f.z[1], rad(f.z[2]), rad(f.w / 2)
		local t = Take("low", "cone" .. f.w, MakeTexture)
		t:SetTexture(MEDIA .. "cones\\" .. f.w .. ".png")
		t:SetVertexColor(c[1], c[2], c[3], c[4])
		t:SetSize(2 * r * SX * 128 / 126, 2 * r * SY * 128 / 126)
		t:SetPoint("CENTER", diagram, "TOPLEFT", x * SX, -y * SY)
		t:SetRotation(-a)
		Arc(x, y, r, a - half, a + half, c, f.c ~= "bad")
		Stroke("low", x, y, x + r * cos(a - half), y + r * sin(a - half), c, 2)
		Stroke("low", x, y, x + r * cos(a + half), y + r * sin(a + half), c, 2)
		Words(Between(55, x + r * 0.78 * cos(a), 345), max(14, y + r * 0.78 * sin(a)), f.s, said)
	end,
	rect = function(f, p, c, said)
		local x, y, u, v, w = p[1], p[2], p[3], p[4], f.z[1]
		Stroke("low", x, y, u, v, c, w * SX, c[4])
		local a = atan2(v - y, u - x)
		local nx, ny = -sin(a) * w / 2, cos(a) * w / 2
		Stroke("low", x + nx, y + ny, u + nx, v + ny, c, 2)
		Stroke("low", x - nx, y - ny, u - nx, v - ny, c, 2)
		Stroke("low", x + nx, y + ny, x - nx, y - ny, c, 2)
		Stroke("low", u + nx, v + ny, u - nx, v - ny, c, 2)
		local at = f.up and sqrt((u - x) ^ 2 + (v - y) ^ 2) > 100 and 0.82 or 0.5
		Words(x + (u - x) * at, y + (v - y) * at + 4, f.s, said)
	end,
	ar = function(_, p, c)
		Dashes("mid", p[1], p[2], p[3], p[4], c, 3)
		Tip("mid", p[3], p[4], atan2(p[4] - p[2], p[3] - p[1]), c, 3.5, 9)
	end,
	curve = function(f, p, c)
		local x, y = p[1], p[2]
		for i = 1, 24 do
			local u, v = ns.CurveAt(f, i / 24)
			if i % 3 ~= 0 then Stroke("mid", x, y, u, v, c, 3) end
			x, y = u, v
		end
		Tip("mid", p[3], p[4], atan2(p[4] - f.q[2], p[3] - f.q[1]), c, 3.5, 9)
	end,
	bolt = function(_, p) for j = 1, #p - 2, 2 do Dashes("mid", p[j], p[j + 1], p[j + 2], p[j + 3], BOLT, 3) end end,
	add = function(f, p)
		if f.d then
			local size = f.big and 48 or 34
			local t = Take("mid", f.big and "bigface" or "face", function(parent) return BossFrame(parent, size) end)
			t:SetFace(f.d, f.big and ns.raidById[ns.Boss().raid].color or "d3a0ff")
			t:SetMark(f.mark)
			t:SetPoint("CENTER", diagram, "TOPLEFT", p[1] * SX, -p[2] * SY)
		else
			Icon("mid", p[1], p[2], 29, MEDIA .. "add.png")
			if f.mark then Icon("high", p[1], p[2] - 15, 20, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. f.mark) end
		end
		Words(Between(35, p[1], 365), p[2] + (f.d and (f.big and 32 or 26) or 24), f.s)
	end,
	tx = function(f, p, _, said) Words(p[1], p[2], f.s, said) end,
	mark = function(f, p) Icon("high", p[1], p[2], 30, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. (tonumber(f.kc:sub(2, 2)) or 8)) end,
	ring = function(f, p, c)
		Circle(p[1], p[2], f.z[1], c, 0.22)
		Arc(p[1], p[2], f.z[1], 0, 2 * pi, c)
		local ypu = ns.Boss().ypu
		if ypu then Words(p[1], p[2] + 4, floor(f.z[1] * ypu + 0.5) .. " yd") end
	end,
	arrow = function(_, p, c)
		Stroke("high", p[1], p[2], p[3], p[4], c, 4)
		Tip("high", p[3], p[4], atan2(p[4] - p[2], p[3] - p[1]), c, 4, 10)
	end,
	word = function(f, p) Words(p[1], p[2], f.s) end,
}

local GRIP = { { "grip13", 13, 0.02, 0.09, 0.1, 1 }, { "grip9", 9, 1, 1, 1, 2 } }   -- kind, size, colour, level: a dark ring, a white dot on it

function DrawPieces()
	if not levels then
		local clip = CreateFrame("Frame", nil, diagram)   -- keeps what is moved to the edge inside the picture
		clip:SetAllPoints()
		clip:SetClipsChildren(true)
		levels = {}
		for name, up in pairs({ low = 2, mid = 4, high = 8 }) do
			local f = CreateFrame("Frame", nil, clip)
			f:SetAllPoints()
			f:SetFrameLevel(diagram:GetFrameLevel() + up)
			levels[name] = f
		end
	end
	for _, kinds in pairs(pools) do for _, p in pairs(kinds) do p.n = 0 end end
	bossMark:SetMark(shown.bossMark)
	local can = ns.CanPlan()
	for _, f in ipairs(shown.list) do
		if not f.gone then
			DRAW[f.k](f, f.p, f.kc and (INK[f.kc:sub(2, 2)] or INK.r) or TONE[f.c] or TONE.info, SAID[f.c])
			if can and f.key == hot then
				for _, g in ipairs(ns.Grips(f)) do
					for _, dot in ipairs(GRIP) do
						local d = Take("high", dot[1], MakeDisc)
						d:SetFrameLevel(levels.high:GetFrameLevel() + dot[6])
						d:SetSize(dot[2], dot[2])
						d:SetPoint("CENTER", diagram, "TOPLEFT", g[2] * SX, -g[3] * SY)
						d.fill:SetColorTexture(dot[3], dot[4], dot[5], 1)
					end
				end
			end
		end
	end
	for _, kinds in pairs(pools) do for _, p in pairs(kinds) do for i = p.n + 1, #p do p[i]:Hide() end end end
end

-- Shows stage i of the boss; markers slide to their new spots.
local function ShowStage(i, instant)
	local b = ns.Boss()
	step = ((i - 1) % #b.scenes) + 1
	pull, hot = nil, nil
	local sc = b.scenes[step]
	arenaTex:SetTexture(MEDIA .. "arenas\\" .. b.id .. ".png")
	caption:SetText(sc.c)
	for j, btn in ipairs(stageButtons) do btn:Mark(j == step) end
	local plan = ns.PlanFor(b.id)
	shown = ns.Layout(b, step, plan)
	Drawn(b, plan, ns.CanPlan())
	local size = MarkerSize(b.raid)
	local moves = {}
	bossMark:SetShown(sc.b ~= nil)
	if sc.b then
		bossMark:SetBoss(b, sc.d)
		bossMark.who = sc.whoName or b.name
		local s = shown.spot.b1
		if instant or not bossMark.x then Place(bossMark, s[1], s[2]) else moves[1] = { bossMark, bossMark.x, bossMark.y, s[1], s[2] } end
	end
	for j, t in ipairs(sc.tok) do
		local m = Marker(j)
		m:SetSize(size, size)
		m.tex:SetTexture(MEDIA .. "role_" .. t[1] .. ".png")
		m.g, m.n = t[1], t[2]
		NameOn(m, ns.NameFor(t[1], t[2]) or "")
		local s = shown.spot[t[1] .. t[2]]
		if instant or not m:IsShown() or not m.x then Place(m, s[1], s[2]) else moves[#moves + 1] = { m, m.x, m.y, s[1], s[2] } end
		m:Show()
	end
	for j = #sc.tok + 1, #markers do markers[j]:Hide() end
	DrawPieces()
	anim = #moves > 0 and { moves = moves, t = 0 } or nil
end

-- Slide markers to where the plan has them now (after the leader moves one, or a plan arrives).
-- instant: the plan changed while the window was closed; when it opens, everything just stands where it should.
local function ApplySpots(instant)
	if pull then return end   -- not under your hands; it catches up when you let go
	local b, moves = ns.Boss(), {}
	if win.boss ~= b.id then FinishSlide() return end   -- the stage is about to change anyway
	local plan, can = ns.PlanFor(b.id), ns.CanPlan()
	if not instant and StillDrawn(b, plan, can) then return end   -- nothing moved: a slide under way goes on
	FinishSlide()             -- or the boss would stop halfway
	shown = ns.Layout(b, step, plan)
	Drawn(b, plan, can)
	local function Check(m)
		local s = m:IsShown() and shown.spot[m.g .. m.n]
		if s and (s[1] ~= m.x or s[2] ~= m.y) then
			if instant then Place(m, s[1], s[2]) else moves[#moves + 1] = { m, m.x, m.y, s[1], s[2] } end
		end
	end
	Check(bossMark)
	for _, m in ipairs(markers) do Check(m) end
	DrawPieces()
	if #moves > 0 then anim = { moves = moves, t = 0 } end
end

local planText, planButtons = nil, {}
local namesDue, namesStale

-- Marker names, and the line under the diagram that says whose plan it is.
local function DrawNames()
	if not (win and win:IsShown()) then namesStale = true return end   -- ns.Refresh draws them when the window opens
	for _, m in ipairs(markers) do
		if m:IsShown() and m.g then NameOn(m, ns.NameFor(m.g, m.n) or "") end
	end
	if diagram then ApplySpots(namesStale); diagram:EnableMouse(ns.CanPlan()) end
	namesStale = nil
	if not planText then return end
	local b = ns.Boss()
	local plan, from = ns.PlanFor(b.id)
	local can, grouped = ns.CanPlan(), IsInGroup()
	local t
	if not ns.db.names then
		t = "Names on the markers are off."
	elseif plan then
		t = (from == UnitName("player")) and (grouped and "Your plan; the group sees it." or "Your plan; it goes to the group when you lead one.")
			or ("|cff8cf0bd" .. Ambiguate(from, "short") .. "'s plan.|r")
	else
		t = grouped and "No plan yet: names come from group roles." or "No plan yet."
	end
	if can then
		t = t .. " Drag anything on the map to move it, click it for more, right-click an empty spot to add."
		if grouped then
			local n, total = ns.AddonUsers()
			t = t .. "  " .. n .. " of " .. total .. " have the addon."
		end
	end
	planText:SetText(t)
	for _, btn in ipairs(planButtons) do btn:SetShown(can and (not btn.grouped or grouped)) end
end

-- Roster events, addon messages and plan edits come in bursts, dozens a second while a raid forms: one redraw, on the next frame.
function ns.RefreshNames()
	if ns.NotesChanged then ns.NotesChanged() end   -- a note shows the plan's names
	if namesDue then return end
	namesDue = true
	C_Timer.After(0, function() namesDue = nil; DrawNames() end)
end

local function Line(head, body, hex)
	return "|cff" .. (hex or "ffd100") .. head .. "|r\n" .. body .. "\n\n"
end

local function FillGuide(b)
	local rc = ns.raidById[b.raid].color
	local t = Line("The plan", b.lead, rc)
	for _, s in ipairs(b.steps) do t = t .. Line(s[1], s[2], rc) end
	t = t .. RoleIcon("t", 16) .. " |cff69b1ffTanks:|r " .. b.tank .. "\n" .. RoleIcon("h", 16) .. " |cff74e39cHealers:|r " .. b.heal .. "\n" .. RoleIcon("m", 16) .. " |cffffb25cDPS:|r " .. b.dps .. "\n\n"
	t = t .. Line(b.locked and "Caution" or "What wipes you", b.die, "ff7466")
	if #b.timeline > 0 then t = t .. Line("When things happen", table.concat(b.timeline, "\n"), rc) end
	if #b.prep > 0 then t = t .. Line("Bring", "- " .. table.concat(b.prep, "\n- "), rc) end
	if #b.gear > 0 then t = t .. Line("Bonus gear here", table.concat(b.gear, "\n"), rc) end
	guideText:SetText(t)
	guide:Reset(guideText:GetStringHeight() + 20)
end

local unknown = false   -- the Loot tab shows raid gear with no boss known yet instead of this boss's
local function FillLoot(b)
	local child, spec = lootScroll.child, ns.Spec()
	if unknownButton then unknownButton:Mark(unknown) end
	local source = unknown and {} or b.loot
	if unknown then for _, id in ipairs(ns.UNKNOWN) do source[#source + 1] = { id, 0 } end end
	for _, r in ipairs(rows) do if r:GetParent() == child then r:Hide() end end
	specButton.text:SetText(spec and spec.label or "All classes")
	local want = spec and ns.WANT[spec.key]
	local list, present = {}, {}
	for _, d in ipairs(source) do
		local id = d[1]
		if not want or want[id] then
			present[ns.ITEMS[id].kind] = true
			if kind == "All" or ns.ITEMS[id].kind == kind then list[#list + 1] = d end
		end
	end
	-- kind chips: only kinds this boss has for you
	local x = 0
	for i, k in ipairs({ "All", unpack(ns.KINDS) }) do
		local chip = chipRow[i]
		chip:SetShown(k == "All" or present[k])
		if chip:IsShown() then chip:ClearAllPoints(); chip:SetPoint("TOPLEFT", x, 0); x = x + chip:GetWidth() + 6; chip:Mark(kind == k) end
	end
	local n = 0
	for _, d in ipairs(list) do
		n = n + 1
		local row = rows["loot" .. n]
		if not row then row = ItemRow(child); rows["loot" .. n] = row; rows[#rows + 1] = row end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", ((n - 1) % 2) * 384, -floor((n - 1) / 2) * 46)
		FillRow(row, d[1], unknown and "" or d[2] > 0 and (d[2] .. "%") or "-")
	end
	lootScroll.empty:SetShown(n == 0)
	lootScroll.empty:SetText(#source == 0 and (unknown and "Every item has a known boss now." or ("No loot seen yet: nobody has killed " .. b.name .. "."))
		or "Nothing here for your class and spec. Pick All classes to see everything.")
	lootScroll:Reset(ceil(n / 2) * 46 + 10)
end

local function FillTier()
	local child, spec = tierScroll.child, ns.Spec()
	for _, r in ipairs(rows) do if r:GetParent() == child then r:Hide() end end
	if not spec then
		tierScroll.head:SetText("Pick your class and spec on the Loot tab to see your Tier 1 set.")
		tierScroll.body:SetText("")
		tierScroll:Reset(60)
		return
	end
	local set = ns.SETS[spec.set]
	tierScroll.head:SetText("|cffa335ee" .. set.name .. "|r  " .. spec.label)
	for i, id in ipairs(set.pieces) do
		local row = rows["tier" .. i]
		if not row then row = ItemRow(child); rows["tier" .. i] = row; rows[#rows + 1] = row end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", ((i - 1) % 2) * 384, -34 - floor((i - 1) / 2) * 46)
		FillRow(row, id)
	end
	local group
	for name, classes in pairs(ns.TOKEN_GROUP) do
		for _, c in ipairs(classes) do if c == spec.class then group = name end end
	end
	local t = "|cffffd100Set bonuses|r\n" .. table.concat(set.bonus, "\n") .. "\n\n|cffffd100Tokens|r (yours say \"of the " .. (group or "?") .. "\")\n"
	for _, k in ipairs(ns.TOKENS) do
		t = t .. k.slot .. ": " .. ns.byId[k.boss].name .. ", then " .. k.quest .. " to Loren Ravenlock with " .. k.need .. "\n"
	end
	t = t .. "Gloves and legs: no token seen yet."
	tierScroll.body:SetText(t)
	tierScroll:Reset(34 + 3 * 46 + 16 + tierScroll.body:GetStringHeight() + 20)
end

local function ShowTab(name)
	ns.db.tab = name
	for k, f in pairs(panes) do f:SetShown(k == name) end
	for k, btn in pairs(tabButtons) do btn:Mark(k == name) end
	if name == "notes" then ns.RefreshNotes() elseif name == "map" then ns.RefreshMap() end
end

function ns.Refresh()
	if not win or not win:IsShown() then return end
	local b = ns.Boss()
	local raid = ns.raidById[b.raid]
	for _, btn in ipairs(raidButtons) do btn:Mark(btn.raid == b.raid) end
	local list = ns.BossesOf(b.raid)
	for i, btn in ipairs(sideButtons) do
		local x = list[i]
		btn:SetShown(x ~= nil)
		if x then
			btn.boss = x.id
			btn.icon:SetBoss(x)
			btn.text:SetText(x.name .. (x.locked and " |cff9d9d9d(sealed)|r" or ""))
			btn:Mark(x.id == b.id)
		end
	end
	local team = b.team or { b }   -- everyone in the fight, side by side
	for i, head in ipairs(emblem) do
		head:SetShown(team[i] ~= nil)
		if team[i] then head:SetBoss(team[i]) end
	end
	nameText:ClearAllPoints()
	nameText:SetPoint("TOPLEFT", emblem[#team], "TOPRIGHT", 12, -6)
	nameText:SetText(b.name)
	-- the line of raid, types and biomes: with three or four portraits it can run past the window, so names go first, then icons stay
	local room = W - PAD - (MAIN_X + #team * 76 + 8)
	local function Short(list) return (list:gsub("(|t) [^|]+", "%1 ")) end
	local head = "|cff" .. raid.color .. raid.name .. ", " .. b.wing .. "|r   "
	subText:SetWidth(0)
	for _, t in ipairs({ { b.types, b.biomes }, { b.types, Short(b.biomes) }, { Short(b.types), Short(b.biomes) } }) do
		subText:SetText(head .. t[1] .. "   " .. t[2])
		if subText:GetStringWidth() <= room then break end
	end
	subText:SetWidth(room)   -- and never past the edge, whatever the font
	bringText:SetText(b.locked and ("|cffc7b2ffStill sealed: this guide comes from game files, not real pulls.|r")
		or (raid.size .. " players: " .. b.bring .. ". Kills take " .. b.time:lower() .. "."))
	for i, btn in ipairs(stageButtons) do
		local sc = b.scenes[i]
		btn:SetShown(sc ~= nil)
		if sc then btn.text:SetText(sc.n); btn:SetWidth(max(60, btn.text:GetStringWidth() + 20)) end
	end
	local x = 0
	for i, btn in ipairs(stageButtons) do
		if btn:IsShown() then btn:ClearAllPoints(); btn:SetPoint("TOPLEFT", panes.fight, "TOPLEFT", x, 0); x = x + btn:GetWidth() + 6 end
	end
	if win.boss ~= b.id then win.boss = b.id; kind = "All"; unknown = false; ShowStage(1, true) end
	FillGuide(b)
	if ns.NotesChanged then ns.NotesChanged() end
	DrawNames()
	FillLoot(b)
	FillTier()
	ShowTab(ns.db.tab or "fight")
end

local function Build()
	win = CreateFrame("Frame", "PytteRaidGuideFrame", UIParent)
	win:Hide()
	win:SetSize(W, H)
	win:SetPoint("CENTER")
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function(self) self:StartMoving() end)
	win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	win:SetScript("OnShow", function() ns.Refresh() end)
	win:SetScript("OnHide", function() pull, hot = nil, nil end)
	tinsert(UISpecialFrames, "PytteRaidGuideFrame")   -- Esc closes it

	Fill(win, "bg", 0.97):SetAllPoints()
	Border(win)("line")
	local title = Text(win, 20, "fg")
	title:SetPoint("LEFT", win, "TOPLEFT", PAD, -HEADER / 2 + 8)
	title:SetText("Pytte Raid Guide")
	local checked = Text(win, 11, "muted")
	checked:SetPoint("LEFT", title, "RIGHT", 12, -2)
	checked:SetText("Guides checked " .. ns.CHECKED)
	-- The website: addons can't open a browser, so clicking selects the address, ready for Ctrl+C.
	local site = CreateFrame("EditBox", nil, win)
	site:SetSize(150, 18)
	site:SetPoint("LEFT", checked, "RIGHT", 14, 0)
	site:SetFont(STANDARD_TEXT_FONT, 11, "")
	site:SetTextColor(0.45, 0.75, 1)
	site:SetAutoFocus(false)
	site:SetText(ns.SITE)
	site:SetScript("OnTextChanged", function(self, user) if user then self:SetText(ns.SITE); self:HighlightText() end end)
	site:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	site:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
	site:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	site:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("The guides in your browser")
		GameTooltip:AddLine("Click, then press Ctrl+C to copy the address.", 1, 1, 1)
		GameTooltip:Show()
	end)
	site:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local close = Button(win, "x", 24, function() win:Hide() end)
	close:SetPoint("RIGHT", win, "TOPRIGHT", -PAD, -HEADER / 2)

	-- left: raids, then that raid's bosses
	for i, r in ipairs(ns.RAIDS) do
		local short = r.id == "hyjal" and "Hyjal" or r.id == "barrow" and "Barrow" or "Onyxia"
		local btn = Button(win, short, (SIDE - 12) / 3, function() ns.Select(ns.BossesOf(r.id)[1].id) end)
		btn.raid = r.id
		btn:SetPoint("TOPLEFT", PAD + (i - 1) * ((SIDE - 12) / 3 + 6), -HEADER)
		raidButtons[i] = btn
	end
	for i = 1, 13 do
		local btn = Button(win, "", SIDE, function(self) ns.Select(self.boss) end, 36)
		btn:SetPoint("TOPLEFT", PAD, -HEADER - 32 - (i - 1) * 40)
		btn.icon = BossFrame(btn, 30)
		btn.icon:SetPoint("LEFT", 4, 0)
		btn.text:ClearAllPoints()
		btn.text:SetPoint("LEFT", btn.icon, "RIGHT", 8, 0)
		btn.text:SetPoint("RIGHT", -6, 0)
		btn.text:SetJustifyH("LEFT")
		btn.text:SetWordWrap(false)
		sideButtons[i] = btn
	end

	-- boss header
	emblem = {}
	for i = 1, 4 do
		emblem[i] = LiveHead(win, 72)
		emblem[i]:SetPoint("TOPLEFT", MAIN_X + (i - 1) * 76, -HEADER + 6)
	end
	nameText = Text(win, 24, "fg")
	subText = Text(win, 12, "fg")
	subText:SetWordWrap(false)
	subText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -6)
	bringText = Text(win, 12, "muted")
	bringText:SetPoint("TOPLEFT", subText, "BOTTOMLEFT", 0, -5)
	local post = Button(win, "Post plan to raid", 140, function() ns.Post(ns.Boss()) end)
	post:SetPoint("TOPRIGHT", -PAD, -HEADER)
	for i, t in ipairs({ { "fight", "Fight" }, { "loot", "Loot" }, { "tier", "Tier set" }, { "notes", "Notes" }, { "map", "Raid map" } }) do
		local btn = Button(win, t[2], 86, function() ShowTab(t[1]) end, 28)
		btn:SetPoint("TOPLEFT", MAIN_X + (i - 1) * 92, -HEADER - 70)
		tabButtons[t[1]] = btn
	end

	-- Fight: stages and diagram on the left, the guide on the right
	local fight = Pane("fight")
	for i = 1, 4 do
		local btn = Button(fight, "", 80, function() ShowStage(i) end)
		stageButtons[i] = btn
	end
	diagram = CreateFrame("Frame", nil, fight)
	diagram:SetSize(DIAG_W, DIAG_H)
	diagram:SetPoint("TOPLEFT", 0, -32)
	arenaTex = diagram:CreateTexture(nil, "BACKGROUND", nil, -1)   -- the real room, top-down
	arenaTex:SetAllPoints()
	arenaTex:SetTexCoord(0, 1, 0, 0.75)
	Border(diagram)("line")
	diagram:SetScript("OnUpdate", function(self, elapsed)
		if pull then Pulling() elseif self.over and shown and ns.CanPlan() then Hover() end
		if anim then
			anim.t = anim.t + elapsed / 0.7
			local p = min(1, anim.t)
			local e = p < 0.5 and 2 * p * p or 1 - (-2 * p + 2) ^ 2 / 2
			for _, mv in ipairs(anim.moves) do
				Place(mv[1], mv[2] + (mv[4] - mv[2]) * e, mv[3] + (mv[5] - mv[3]) * e)
			end
			if p >= 1 then anim = nil end
		end
	end)
	local capFrame = CreateFrame("Frame", nil, fight)
	capFrame:SetPoint("TOPLEFT", diagram, "BOTTOMLEFT", 0, -8)
	MakeBossMark()
	MapMouse()
	local add = Button(diagram, "+ Add", 56, function() AddMenu(200, 150) end, 22)
	add:SetPoint("TOPRIGHT", -6, -6)
	add:SetFrameLevel(diagram:GetFrameLevel() + 12)
	planButtons[1] = add
	capFrame:SetSize(DIAG_W, 44)
	caption = Text(capFrame, 13, "fg")
	caption:SetAllPoints()
	Linkable(capFrame)
	local legend = Text(fight, 11, "muted")
	legend:SetPoint("TOPLEFT", capFrame, "BOTTOMLEFT", 0, -4)
	legend:SetText(RoleIcon("t", 15) .. " tank   " .. RoleIcon("h", 15) .. " healer   " .. RoleIcon("m", 15) .. " melee   " .. RoleIcon("r", 15)
		.. " ranged   |T" .. MEDIA .. "add.png:15:15|t add   |cffff7466Red|r danger")
	planText = Text(fight, 12, "fg")
	planText:SetPoint("TOPLEFT", legend, "BOTTOMLEFT", 0, -8)
	planText:SetWidth(DIAG_W)
	local px = 0
	for _, def in ipairs({
		{ "Fill from roles", function() ns.FillFromRoles(ns.Boss().id) end },
		{ "Clear names", function() ns.ClearNames(ns.Boss().id) end },
		{ "Reset spots", function() ns.ResetSpots(ns.Boss().id) end },
		{ "Import / export", function() ns.ShowText() end },
		{ "Send now", function() ns.SendAllPlans() end, true },
	}) do
		local btn = Button(fight, def[1], 10, def[2], 22)
		btn:SetWidth(btn.text:GetStringWidth() + 20)
		btn:SetPoint("TOPLEFT", legend, "BOTTOMLEFT", px, -40)
		btn.grouped = def[3]
		px = px + btn:GetWidth() + 6
		planButtons[#planButtons + 1] = btn
	end
	guide = Scroller(fight, MAIN_W - DIAG_W - 20, H - HEADER - 104 - PAD - 30)
	guide:SetPoint("TOPLEFT", DIAG_W + 20, 0)
	guideText = Text(guide.child, 13, "fg")
	guideText:SetPoint("TOPLEFT")
	guideText:SetWidth(MAIN_W - DIAG_W - 34)
	guideText:SetSpacing(2)
	Linkable(guide.child)

	-- Loot: class and spec, kinds, then the drops
	local loot = Pane("loot")
	specButton = Button(loot, "", 200, function(self)
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:CreateRadio("All classes", function() return ns.db.spec == "" end, function() ns.db.spec = ""; ns.Refresh() end)
			local byClass, order = {}, {}
			for _, s in ipairs(ns.SPECS) do
				if not byClass[s.class] then byClass[s.class] = {}; order[#order + 1] = s.class end
				table.insert(byClass[s.class], s)
			end
			for _, c in ipairs(order) do
				local sub = root:CreateButton(c)
				for _, s in ipairs(byClass[c]) do
					sub:CreateRadio(s.spec, function() local cur = ns.Spec(); return cur and cur.key == s.key end, function() ns.db.spec = s.key; ns.Refresh() end)
				end
			end
		end)
	end)
	specButton:SetPoint("TOPLEFT")
	unknownButton = Button(loot, "Boss not known yet", 150, function() unknown = not unknown; kind = "All"; FillLoot(ns.Boss()) end)
	unknownButton:SetPoint("LEFT", specButton, "RIGHT", 8, 0)
	unknownButton:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Boss not known yet")
		GameTooltip:AddLine("Raid gear from the game's item lists that nobody has seen drop yet. Maybe from the sealed Barrow Deeps bosses, maybe rare drops.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	unknownButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
	local hint = Text(loot, 11, "muted")
	hint:SetPoint("LEFT", unknownButton, "RIGHT", 12, 0)
	hint:SetText("Hover for the tooltip. Shift-click links it in chat, Ctrl-click tries it on.")
	chipRow = {}
	local chips = CreateFrame("Frame", nil, loot)
	chips:SetPoint("TOPLEFT", 0, -32)
	chips:SetSize(MAIN_W, 24)
	for i, k in ipairs({ "All", unpack(ns.KINDS) }) do
		local chip = Button(chips, k, 60, function() kind = k; FillLoot(ns.Boss()) end, 22)
		chip:SetWidth(chip.text:GetStringWidth() + 18)
		chipRow[i] = chip
	end
	lootScroll = Scroller(loot, MAIN_W, H - HEADER - 104 - PAD - 30 - 62)
	lootScroll:SetPoint("TOPLEFT", 0, -62)
	lootScroll.empty = Text(lootScroll.child, 13, "muted")
	lootScroll.empty:SetPoint("TOPLEFT", 4, -6)

	-- Tier set for your spec
	local tier = Pane("tier")
	tierScroll = Scroller(tier, MAIN_W, H - HEADER - 104 - PAD - 30)
	tierScroll:SetPoint("TOPLEFT")
	tierScroll.head = Text(tierScroll.child, 16, "fg")
	tierScroll.head:SetPoint("TOPLEFT", 0, -4)
	tierScroll.body = Text(tierScroll.child, 13, "fg")
	tierScroll.body:SetPoint("TOPLEFT", 0, -34 - 3 * 46 - 10)
	tierScroll.body:SetWidth(MAIN_W - 20)
	tierScroll.body:SetSpacing(2)
	Linkable(tierScroll.child)

	ns.BuildNotes(Pane("notes"), MAIN_W, H - HEADER - 104 - PAD - 30)
	ns.kit.BossFrame, ns.kit.CIRCLE = BossFrame, CIRCLE
	ns.BuildMap(Pane("map"))

	-- footer settings
	local toggles = {}
	function ns.RefreshFooter() for _, tg in ipairs(toggles) do tg:Refresh() end end
	local x = PAD
	for _, t in ipairs({
		{ "Raid names on the markers", function() return ns.db.names end, function(on) ns.db.names = on; ns.RefreshNames() end },
		{ "Minimap button", function() return not ns.db.minimap.hide end, function(on) if ns.ShowMinimap then ns.ShowMinimap(on) end end },
		{ "Raid note on screen", function() return ns.db.note.on == true end, function(on) ns.db.note.on = on; ns.NotesChanged() end },
	}) do
		local tg = Toggle(win, t[1], t[2], t[3])
		toggles[#toggles + 1] = tg
		tg:SetPoint("BOTTOMLEFT", x, PAD - 2)
		x = x + tg:GetWidth() + 22
	end
end

-- One box for both: it opens with this raid's plans as text, ready to copy; paste over it to load others.
local textBox
function ns.ShowText()
	if not textBox then
		local f = CreateFrame("Frame", "PytteRaidGuideTextFrame", win)
		f:SetSize(520, 300)
		f:SetPoint("CENTER")
		f:SetFrameStrata("DIALOG")
		f:EnableMouse(true)
		Fill(f, "bg", 1):SetAllPoints()
		Border(f)("accent")
		tinsert(UISpecialFrames, "PytteRaidGuideTextFrame")
		local title = Text(f, 16, "fg")
		title:SetPoint("TOPLEFT", 14, -12)
		title:SetText("Import or export raid plans and notes")
		local help = Text(f, 12, "muted")
		help:SetPoint("TOPLEFT", 14, -36)
		help:SetWidth(490)
		f.help = help
		local well = CreateFrame("Frame", nil, f)
		well:SetPoint("TOPLEFT", 14, -74)
		well:SetPoint("BOTTOMRIGHT", -14, 48)
		Fill(well, "panel"):SetAllPoints()
		Border(well)("line")
		local scroll = CreateFrame("ScrollFrame", nil, well)
		scroll:SetPoint("TOPLEFT", 6, -6)
		scroll:SetPoint("BOTTOMRIGHT", -6, 6)
		local box = CreateFrame("EditBox", nil, scroll)
		box:SetMultiLine(true)
		box:SetAutoFocus(false)
		box:SetMaxLetters(0)
		box:SetFont(STANDARD_TEXT_FONT, 12, "")
		box:SetWidth(476)
		box:SetScript("OnEscapePressed", function() f:Hide() end)
		scroll:SetScrollChild(box)
		scroll:EnableMouseWheel(true)
		scroll:SetScript("OnMouseWheel", function(self, d) self:SetVerticalScroll(max(0, min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 30))) end)
		well:EnableMouse(true)
		well:SetScript("OnMouseDown", function() box:SetFocus() end)
		f.box = box
		local load = Button(f, "Load this plan", 120, function()
			local n, first = ns.Import(box:GetText())
			if not n then help:SetText("|cffff7466" .. first .. "|r") return end
			f:Hide()
			ns.Select(first, "fight")
			ns.Print(n == 1 and ("Loaded the plan for " .. ns.byId[first].name .. ".") or ("Loaded plans for " .. n .. " bosses."))
		end)
		load:SetPoint("BOTTOMRIGHT", -14, 12)
		local close = Button(f, "Close", 80, function() f:Hide() end)
		close:SetPoint("RIGHT", load, "LEFT", -8, 0)
		textBox = f
	end
	local raid = ns.Boss().raid
	local text = ns.Export(raid)
	textBox.help:SetText((text ~= "" and "These are your " .. ns.raidById[raid].name .. " plans and notes: press Ctrl+C to copy them. " or "") .. "To load a plan, paste its text here with Ctrl+V and press Load this plan.")
	textBox.box:SetText(text)
	textBox:Show()
	textBox.box:SetFocus()
	textBox.box:HighlightText()
end

function ns.Show()
	if not win then Build() end
	if win:IsShown() then ns.Refresh() else win:Show() end   -- showing it refreshes it (OnShow): once is enough
end

function ns.Toggle()
	if win and win:IsShown() then win:Hide() else ns.Show() end
end

function ns.Shown() return win ~= nil and win:IsShown() end
