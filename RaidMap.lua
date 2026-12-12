-- Pytte Raid Guide: the Raid map tab. The whole raid from above, with every boss where they stand; click one to open its guide.
-- The pictures and positions (ns.MAPS, in this tab's 802x526) come from tools/maps/raid_maps.py in the guide's source.
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local SIZE = 42
local tab, pins, doors = nil, {}, {}

-- A name on a dark plate beside a point: side r l t b, gap from its middle.
local function Name(parent, size, key)
	local K = ns.kit
	local f = CreateFrame("Frame", nil, parent)
	K.Fill(f, "bg", 0.82):SetAllPoints()
	f.edge = K.Border(f)
	f.text = K.Text(f, size, key, "CENTER")
	f.text:SetPoint("CENTER")
	f.text:SetJustifyV("MIDDLE")
	function f:Put(at, text, side, gap)
		self.text:SetText(text)
		self:SetSize(self.text:GetStringWidth() + 12, size + 8)
		self:ClearAllPoints()
		if side == "l" then self:SetPoint("RIGHT", at, "CENTER", -gap, 0)
		elseif side == "t" then self:SetPoint("BOTTOM", at, "CENTER", 0, gap)
		elseif side == "b" then self:SetPoint("TOP", at, "CENTER", 0, -gap)
		else self:SetPoint("LEFT", at, "CENTER", gap, 0) end
	end
	return f
end

local function Pin(i)
	if pins[i] then return pins[i] end
	local p = CreateFrame("Button", nil, tab)
	p:SetSize(SIZE, SIZE)
	p:SetFrameLevel(tab:GetFrameLevel() + 4)
	p.face = ns.kit.BossFrame(p, SIZE)
	p.face:SetPoint("CENTER")
	p.name = Name(p, 12, "fg")
	p:SetScript("OnClick", function(self) ns.Select(self.boss.id, "fight") end)
	p:SetScript("OnEnter", function(self)
		local b = self.boss
		self.name.edge("accent")
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(b.name)
		GameTooltip:AddLine(b.wing, 0.61, 0.65, 0.78)
		GameTooltip:AddLine(b.lead, 1, 1, 1, true)
		GameTooltip:AddLine("Click: open the guide", 0.45, 0.75, 1)
		GameTooltip:Show()
	end)
	p:SetScript("OnLeave", function(self) self.name.edge(self.on and "accent" or "line"); GameTooltip:Hide() end)
	pins[i] = p
	return p
end

local function Door(i)
	if doors[i] then return doors[i] end
	local d = CreateFrame("Frame", nil, tab)
	d:SetSize(10, 10)
	d:SetFrameLevel(tab:GetFrameLevel() + 3)
	local dot = d:CreateTexture(nil, "ARTWORK")
	dot:SetAllPoints()
	dot:SetColorTexture(0.45, 0.82, 1, 1)
	local round = d:CreateMaskTexture()
	round:SetTexture(ns.kit.CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(dot)
	dot:AddMaskTexture(round)
	d.name = Name(d, 11, "fg")
	d.name.text:SetTextColor(0.55, 0.85, 1)
	d.name.edge(nil, 0.3, 0.6, 0.8)
	doors[i] = d
	return d
end

function ns.BuildMap(page)
	tab = page
	tab.tex = tab:CreateTexture(nil, "BACKGROUND")
	tab.tex:SetPoint("TOPLEFT")
	tab.tex:SetSize(802, 526)
	tab.tex:SetTexCoord(0, 1, 0, 672 / 1024)
	ns.kit.Border(tab)("line")
end

function ns.RefreshMap()
	local now = ns.Boss()
	local map = ns.MAPS[now.raid]
	tab.tex:SetTexture(MEDIA .. "maps\\" .. now.raid .. ".png")
	local n = 0
	for _, b in ipairs(ns.BossesOf(now.raid)) do
		local at = map.at[b.id]
		if at then
			n = n + 1
			local p = Pin(n)
			p.boss, p.on = b, b.id == now.id
			p:ClearAllPoints()
			p:SetPoint("CENTER", tab, "TOPLEFT", at[1], -at[2])
			p.face:SetBoss(b)
			p.name:Put(p, b.short .. (b.locked and " |cff9d9d9d(sealed)|r" or ""), at[3], SIZE / 2 + 2)
			p.name.edge(p.on and "accent" or "line")
			p:Show()
		end
	end
	for i = n + 1, #pins do pins[i]:Hide() end
	for i, at in ipairs(map.doors) do
		local d = Door(i)
		d:ClearAllPoints()
		d:SetPoint("CENTER", tab, "TOPLEFT", at[1], -at[2])
		d.name:Put(d, at[3], at[4], 9)
		d:Show()
	end
	for i = #map.doors + 1, #doors do doors[i]:Hide() end
end
