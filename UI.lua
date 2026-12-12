-- Pytte Raid Guide: the window. Boss list on the left; Fight (diagram + guide), Loot and Tier set tabs.
-- Looks like the other Pytte addons and follows NaowhForever's live theme when it's loaded.
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local W, H, PAD, HEADER, SIDE = 1060, 720, 14, 46, 214
local MAIN_X = PAD + SIDE + 16
local MAIN_W = W - MAIN_X - PAD
local DIAG_W, DIAG_H = 480, 360            -- the 400x300 drawings, scaled 1.2
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }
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

local function Border(parent, layer)
	local edges = {}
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
		local size = math.max(24, h * h / (h + range))
		bar:SetHeight(size)
		bar:ClearAllPoints()
		bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, -(h - size) * sf:GetVerticalScroll() / range)
	end
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, delta)
		local v = math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 48))
		self:SetVerticalScroll(v)
		Bar()
	end)
	function sf:Reset(height)
		child:SetHeight(math.max(1, height))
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
local diagram, arenaTex, scene, bossMark, bossFx, caption, guide, guideText, lootScroll, tierScroll, specButton, chipRow, emblem, nameText, subText, bringText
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

-- The game's own art: the Group Finder's role icons, and boss portraits drawn from the creature's model.
local ROLE_ATLAS = { t = "UI-LFG-RoleIcon-Tank", h = "UI-LFG-RoleIcon-Healer", m = "UI-LFG-RoleIcon-DPS", r = "UI-LFG-RoleIcon-RangedDPS" }
local function RoleIcon(g, size) return "|A:" .. ROLE_ATLAS[g] .. ":" .. size .. ":" .. size .. "|a" end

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
	function f:SetBoss(b)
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
	local w = math.max(1.5, size / 22)
	local ring = Disc(f, 0, 1, 1, 1, "ARTWORK", 0)
	Disc(f, w, 0.04, 0.08, 0.1, "ARTWORK", 1)
	local face = f:CreateTexture(nil, "ARTWORK", nil, 2)
	face:SetPoint("TOPLEFT", w, -w)
	face:SetPoint("BOTTOMRIGHT", -w, w)
	local round = f:CreateMaskTexture()
	round:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(face)
	face:AddMaskTexture(round)
	function f:SetBoss(b)
		ring:SetColorTexture(Hex(ns.raidById[b.raid].color))
		SetPortraitTextureFromCreatureDisplayID(face, b.display)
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
					for i = 1, math.min(20, #recent[g]) do Pick(sub, recent[g][i]) end
				end
			end
		end
		root:CreateDivider()
		root:CreateButton("Type a name...", function() StaticPopup_Show(NAME_POPUP, label, nil, { boss = b.id, slot = slot }) end)
		if plan[slot] then root:CreateButton("Clear " .. label, function() ns.Assign(b.id, slot, nil) end) end
		if plan["@" .. step .. slot] then root:CreateButton("Put it back where the guide has it", function() ns.Move(b.id, step, slot, nil) end) end
	end)
end

local function Place(m, x, y)
	m.x, m.y = x, y
	m:ClearAllPoints()
	m:SetPoint("CENTER", diagram, "TOPLEFT", x * DIAG_W / 400, -y * DIAG_H / 300)
	if m == bossMark then   -- its breath, circles and charges go where it goes
		bossFx:ClearAllPoints()
		bossFx:SetPoint("TOPLEFT", diagram, "TOPLEFT", (x - m.gx) * DIAG_W / 400, -(y - m.gy) * DIAG_H / 300)
	end
end

-- Where marker slot g..n stands on the current stage: the plan's spot if it was moved, else the guide's.
local function Target(b, g, n, gx, gy)
	local x, y = ns.Spot(b.id, step, g .. n)
	if x then return x, y, true end
	return gx, gy, false
end

-- Planners drag markers to move them; a click without a drag opens the pick list.
local function Cursor()
	local x, y = GetCursorPosition()
	local scale = diagram:GetEffectiveScale()
	return x / scale, y / scale
end

local function Drag(self)
	local d = self.drag
	local cx, cy = Cursor()
	local dx, dy = cx - d.cx, cy - d.cy
	if not d.moved and dx * dx + dy * dy < 16 then return end   -- under 4 px is still a click
	d.moved = true
	Place(self, math.max(0, math.min(400, d.x + dx * 400 / DIAG_W)), math.max(0, math.min(300, d.y - dy * 300 / DIAG_H)))
end

-- Lets planners drag f; a click that isn't a drag calls onClick(f).
local function Movable(f, onClick)
	f:EnableMouse(true)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" or not ns.CanPlan() then return end
		if anim then   -- finish any slide first, so every marker is where it says it is
			for _, mv in ipairs(anim.moves) do Place(mv[1], mv[4], mv[5]) end
			anim = nil
		end
		local cx, cy = Cursor()
		self.drag = { cx = cx, cy = cy, x = self.x, y = self.y }
		self:SetScript("OnUpdate", Drag)
		GameTooltip:Hide()
	end)
	f:SetScript("OnMouseUp", function(self)
		local d = self.drag
		if not d then return end
		self.drag = nil
		self:SetScript("OnUpdate", nil)
		if d.moved then ns.Move(ns.Boss().id, step, self.g .. self.n, self.x, self.y) else onClick(self) end
	end)
end

-- The boss on the diagram: drag it like a marker; a click offers to put it back once it has been moved.
local function MakeBossMark()
	local clip = CreateFrame("Frame", nil, diagram)   -- keeps a moved breath inside the picture
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	bossFx = CreateFrame("Frame", nil, clip)
	bossFx:SetSize(DIAG_W, DIAG_H)
	bossFx.tex = bossFx:CreateTexture(nil, "ARTWORK")
	bossFx.tex:SetAllPoints()
	bossFx.tex:SetTexCoord(0, 1, 0, 0.75)
	bossMark = BossFrame(diagram, 62)
	bossMark:SetFrameLevel(diagram:GetFrameLevel() + 3)
	bossMark.g, bossMark.n = "b", 1
	Movable(bossMark, function(self)
		local b = ns.Boss()
		if not ns.Spot(b.id, step, "b1") then return end
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:CreateTitle(b.name)
			root:CreateButton("Put it back where the guide has it", function() ns.Move(b.id, step, "b1", nil) end)
		end)
	end)
	bossMark:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(ns.Boss().name)
		if ns.CanPlan() then GameTooltip:AddLine("Drag to move the boss", 0.55, 0.94, 0.74) end
		GameTooltip:Show()
	end)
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

local DrawExtras   -- the plan's drawings; defined below

-- Shows stage i of the boss; markers slide to their new spots.
local function ShowStage(i, instant)
	local b = ns.Boss()
	step = ((i - 1) % #b.scenes) + 1
	local sc = b.scenes[step]
	arenaTex:SetTexture(MEDIA .. "arenas\\" .. b.id .. ".png")
	scene:SetTexture(MEDIA .. "scenes\\" .. sc.img:gsub("^scene_", "") .. ".png")
	caption:SetText(sc.c)
	for j, btn in ipairs(stageButtons) do btn:Mark(j == step) end
	local size = MarkerSize(b.raid)
	local moves = {}
	bossMark:SetShown(sc.b ~= nil)
	if sc.b then
		bossMark:SetBoss(b)
		bossMark.gx, bossMark.gy = sc.b[1], sc.b[2]
		local x, y = Target(b, "b", 1, sc.b[1], sc.b[2])
		if instant or not bossMark.x then Place(bossMark, x, y) else moves[1] = { bossMark, bossMark.x, bossMark.y, x, y } end
	end
	bossFx:SetShown(sc.b ~= nil and sc.bfx == true)
	if sc.bfx then bossFx.tex:SetTexture(MEDIA .. "scenes\\" .. sc.img:gsub("^scene_", "") .. "b.png") end
	for j, t in ipairs(sc.tok) do
		local m = Marker(j)
		m:SetSize(size, size)
		m.tex:SetAtlas(ROLE_ATLAS[t[1]])
		m.g, m.n, m.gx, m.gy = t[1], t[2], t[3], t[4]
		m.name:SetText(ns.NameFor(t[1], t[2]) or "")
		local x, y = Target(b, t[1], t[2], t[3], t[4])
		if instant or not m:IsShown() or not m.x then Place(m, x, y) else moves[#moves + 1] = { m, m.x, m.y, x, y } end
		m:Show()
	end
	for j = #sc.tok + 1, #markers do markers[j]:Hide() end
	DrawExtras()
	anim = #moves > 0 and { moves = moves, t = 0 } or nil
end

-- The plan's drawings on this stage: raid markers, circles, arrows and words.
local INK = { r = { 1, 0.45, 0.4 }, g = { 0.55, 0.94, 0.74 }, b = { 0.62, 0.82, 1 } }
local low, high, lines, discs, marks, words = nil, nil, {}, {}, {}, {}
function DrawExtras()
	if not low then
		low, high = CreateFrame("Frame", nil, diagram), CreateFrame("Frame", nil, diagram)
		low:SetAllPoints(); high:SetAllPoints()
		low:SetFrameLevel(diagram:GetFrameLevel() + 2)     -- circles lie under the boss and the raid
		high:SetFrameLevel(diagram:GetFrameLevel() + 8)    -- the rest goes on top
	end
	for _, pool in ipairs({ lines, discs, marks, words }) do for _, o in ipairs(pool) do o:Hide() end end
	local nl, nd, nm, nw = 0, 0, 0, 0
	local sx, sy = DIAG_W / 400, DIAG_H / 300
	local function Line(x, y, u, v, c, w)
		nl = nl + 1
		local l = lines[nl] or high:CreateLine(nil, "ARTWORK")
		lines[nl] = l
		l:SetThickness(w)
		l:SetColorTexture(c[1], c[2], c[3], 1)
		l:SetStartPoint("TOPLEFT", diagram, x * sx, -y * sy)
		l:SetEndPoint("TOPLEFT", diagram, u * sx, -v * sy)
		l:Show()
	end
	local function Word(x, y, text)
		nw = nw + 1
		local t = words[nw]
		if not t then t = Text(high, 14, "fg", "CENTER"); t:SetFont(STANDARD_TEXT_FONT, 14, "OUTLINE"); words[nw] = t end
		t:ClearAllPoints()
		t:SetPoint("CENTER", diagram, "TOPLEFT", x * sx, -y * sy)
		t:SetText(text)
		t:Show()
	end
	local b = ns.Boss()
	for _, d in ipairs(ns.Drawings(b.id, step)) do
		local kind, x, y, rest = d[2]:match("^(%a%w?),(%-?%d+),(%-?%d+),?(.*)$")
		x, y = tonumber(x), tonumber(y)
		local what = kind and kind:sub(1, 1)
		local c = INK[kind and kind:sub(2, 2) or ""] or INK.r
		if what == "s" then
			nm = nm + 1
			local m = marks[nm] or high:CreateTexture(nil, "ARTWORK")
			marks[nm] = m
			m:SetSize(30, 30)
			m:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. (tonumber(kind:sub(2, 2)) or 8))
			m:ClearAllPoints()
			m:SetPoint("CENTER", diagram, "TOPLEFT", x * sx, -y * sy)
			m:Show()
		elseif what == "c" and tonumber(rest) then
			local r = math.min(300, tonumber(rest))
			nd = nd + 1
			local f = discs[nd]
			if not f then f = CreateFrame("Frame", nil, low); f.fill = Disc(f, 0, 1, 1, 1, "ARTWORK"); discs[nd] = f end
			f:SetSize(2 * r * sx, 2 * r * sy)
			f:ClearAllPoints()
			f:SetPoint("CENTER", diagram, "TOPLEFT", x * sx, -y * sy)
			f.fill:SetColorTexture(c[1], c[2], c[3], 0.22)
			f:Show()
			for i = 1, 36 do   -- the outline
				local p, q = (i - 1) * math.pi / 18, i * math.pi / 18
				Line(x + r * math.cos(p), y + r * math.sin(p), x + r * math.cos(q), y + r * math.sin(q), c, 2)
			end
			if b.ypu then Word(x, y, math.floor(r * b.ypu + 0.5) .. " yd") end
		elseif what == "a" then
			local u, v = rest:match("^(%-?%d+),(%-?%d+)$")
			u, v = tonumber(u), tonumber(v)
			if u and v then
				local a = math.atan2(v - y, u - x)
				Line(x, y, u, v, c, 4)
				Line(u + 10 * math.cos(a + 2.6), v + 10 * math.sin(a + 2.6), u, v, c, 4)
				Line(u + 10 * math.cos(a - 2.6), v + 10 * math.sin(a - 2.6), u, v, c, 4)
			end
		elseif what == "w" then
			Word(x, y, rest)
		end
	end
end

-- Slide markers to where the plan has them now (after the leader moves one, or a plan arrives).
local function ApplySpots()
	if anim then   -- finish a running slide first, or the boss would stop halfway
		for _, mv in ipairs(anim.moves) do Place(mv[1], mv[4], mv[5]) end
		anim = nil
	end
	local b, moves = ns.Boss(), {}
	local function Check(m)
		if m:IsShown() and m.gx and not m.drag then
			local x, y = Target(b, m.g, m.n, m.gx, m.gy)
			if x ~= m.x or y ~= m.y then moves[#moves + 1] = { m, m.x, m.y, x, y } end
		end
	end
	Check(bossMark)
	for _, m in ipairs(markers) do Check(m) end
	if #moves > 0 then anim = { moves = moves, t = 0 } end
end

local planText, planButtons = nil, {}

-- Marker names, and the line under the diagram that says whose plan it is.
function ns.RefreshNames()
	for _, m in ipairs(markers) do
		if m:IsShown() and m.g then m.name:SetText(ns.NameFor(m.g, m.n) or "") end
	end
	if diagram then ApplySpots(); DrawExtras() end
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
		t = t .. " Click a marker to put someone on it, drag it (or the boss) to move it."
		if grouped then
			local n, total = ns.AddonUsers()
			t = t .. "  " .. n .. " of " .. total .. " have the addon."
		end
	end
	planText:SetText(t)
	for _, btn in ipairs(planButtons) do btn:SetShown(can and (not btn.grouped or grouped)) end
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

local function FillLoot(b)
	local child, spec = lootScroll.child, ns.Spec()
	for _, r in ipairs(rows) do if r:GetParent() == child then r:Hide() end end
	specButton.text:SetText(spec and spec.label or "All classes")
	local want = spec and ns.WANT[spec.key]
	local list, present = {}, {}
	for _, d in ipairs(b.loot) do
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
		row:SetPoint("TOPLEFT", ((n - 1) % 2) * 384, -math.floor((n - 1) / 2) * 46)
		FillRow(row, d[1], d[2] > 0 and (d[2] .. "%") or "-")
	end
	lootScroll.empty:SetShown(n == 0)
	lootScroll.empty:SetText(#b.loot == 0 and ("No loot seen yet: nobody has killed " .. b.name .. ".")
		or "Nothing here for your class and spec. Pick All classes to see everything.")
	lootScroll:Reset(math.ceil(n / 2) * 46 + 10)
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
		row:SetPoint("TOPLEFT", ((i - 1) % 2) * 384, -34 - math.floor((i - 1) / 2) * 46)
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
	emblem:SetBoss(b)
	nameText:SetText(b.name)
	subText:SetText("|cff" .. raid.color .. raid.name .. ", " .. b.wing .. "|r   " .. b.types .. "   " .. b.biomes)
	bringText:SetText(b.locked and ("|cffc7b2ffStill sealed: this guide comes from game files, not real pulls.|r")
		or (raid.size .. " players: " .. b.bring .. ". Kills take " .. b.time:lower() .. "."))
	for i, btn in ipairs(stageButtons) do
		local sc = b.scenes[i]
		btn:SetShown(sc ~= nil)
		if sc then btn.text:SetText(sc.n); btn:SetWidth(math.max(60, btn.text:GetStringWidth() + 20)) end
	end
	local x = 0
	for i, btn in ipairs(stageButtons) do
		if btn:IsShown() then btn:ClearAllPoints(); btn:SetPoint("TOPLEFT", panes.fight, "TOPLEFT", x, 0); x = x + btn:GetWidth() + 6 end
	end
	if win.boss ~= b.id then win.boss = b.id; kind = "All"; ShowStage(1, true) end
	FillGuide(b)
	ns.RefreshNames()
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
	tinsert(UISpecialFrames, "PytteRaidGuideFrame")   -- Esc closes it

	Fill(win, "bg", 0.97):SetAllPoints()
	Border(win)("line")
	local title = Text(win, 20, "fg")
	title:SetPoint("LEFT", win, "TOPLEFT", PAD, -HEADER / 2 + 8)
	title:SetText("Pytte Raid Guide")
	local checked = Text(win, 11, "muted")
	checked:SetPoint("LEFT", title, "RIGHT", 12, -2)
	checked:SetText("Guides checked " .. ns.CHECKED)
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
	emblem = LiveHead(win, 78)
	emblem:SetPoint("TOPLEFT", MAIN_X, -HEADER + 4)
	nameText = Text(win, 24, "fg")
	nameText:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 12, -6)
	subText = Text(win, 12, "fg")
	subText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -6)
	bringText = Text(win, 12, "muted")
	bringText:SetPoint("TOPLEFT", subText, "BOTTOMLEFT", 0, -5)
	local post = Button(win, "Post plan to raid", 140, function() ns.Post(ns.Boss()) end)
	post:SetPoint("TOPRIGHT", -PAD, -HEADER)
	for i, t in ipairs({ { "fight", "Fight" }, { "loot", "Loot" }, { "tier", "Tier set" } }) do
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
	scene = diagram:CreateTexture(nil, "BACKGROUND", nil, 0)      -- this stage's danger zones and boss, see-through
	scene:SetAllPoints()
	scene:SetTexCoord(0, 1, 0, 0.75)
	Border(diagram)("line")
	diagram:SetScript("OnUpdate", function(_, elapsed)
		if anim then
			anim.t = anim.t + elapsed / 0.7
			local p = math.min(1, anim.t)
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
	capFrame:SetSize(DIAG_W, 44)
	caption = Text(capFrame, 13, "fg")
	caption:SetAllPoints()
	Linkable(capFrame)
	local legend = Text(fight, 11, "muted")
	legend:SetPoint("TOPLEFT", capFrame, "BOTTOMLEFT", 0, -4)
	legend:SetText(RoleIcon("t", 15) .. " tank   " .. RoleIcon("h", 15) .. " healer   " .. RoleIcon("m", 15) .. " melee   " .. RoleIcon("r", 15)
		.. " ranged   |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_3:15:15|t add   |cffff7466Red|r danger")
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
	local hint = Text(loot, 11, "muted")
	hint:SetPoint("LEFT", specButton, "RIGHT", 12, 0)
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

	-- footer settings
	local x = PAD
	for _, t in ipairs({
		{ "Raid names on the markers", function() return ns.db.names end, function(on) ns.db.names = on; ns.RefreshNames() end },
		{ "Minimap button", function() return not ns.db.minimap.hide end, function(on) if ns.ShowMinimap then ns.ShowMinimap(on) end end },
	}) do
		local tg = Toggle(win, t[1], t[2], t[3])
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
		title:SetText("Import or export raid plans")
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
		scroll:SetScript("OnMouseWheel", function(self, d) self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 30))) end)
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
	textBox.help:SetText((text ~= "" and "These are your " .. ns.raidById[raid].name .. " plans: press Ctrl+C to copy them. " or "") .. "To load a plan, paste its text here with Ctrl+V and press Load this plan.")
	textBox.box:SetText(text)
	textBox:Show()
	textBox.box:SetFocus()
	textBox.box:HighlightText()
end

function ns.Show()
	if not win then Build() end
	win:Show()
	ns.Refresh()
end

function ns.Toggle()
	if win and win:IsShown() then win:Hide() else ns.Show() end
end

function ns.Shown() return win ~= nil and win:IsShown() end
