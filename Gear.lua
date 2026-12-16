-- Pytte Raid Guide: biome and creature-type gear.
-- Forever items get bigger bonuses in some areas ("doubled in Snowy areas") or against one kind of enemy
-- ("+42 Attack Power against Undead"). This watches where you are and which boss you target or stand near,
-- and pops up in the middle of the screen when gear in your bags would do more, or when a piece you swapped in
-- for one place no longer helps. Items are read from their own tooltips (English client), so every such item
-- counts, not only the ones the guide names.
local ADDON, ns = ...
local issecret = issecretvalue or function() return false end

-- Which areas count as which biome: the client's AreaGroupMember table (build 1.60.1.71346), groups 9161 to 9324.
-- Names come from the game at login (C_Map.GetAreaInfo), so they match the client's language.
local AREAS = {
	forest = { 12, 40, 44, 10, 8, 1, 38, 11, 85, 130, 267, 45, 47, 28, 139, 33, 141, 148, 331, 361, 493, 618, 406, 15, 357, 215, 490, 16, 616,
		16591, 16651, 1519, 1657, 2597, 489, 3358, 16606, 16593, 16597, 17183, 17188, 17185, 16638, 209, 2557, 17065, 16732, 16756, 16870,
		16842, 16667, 16554, 16603, 3277, 35, 1977 },
	marsh = { 15, 8, 11, 148, 357, 490, 16805, 17185, 17183, 17188, 17187, 16591, 718, 2100, 1477, 16732, 16667, 16550 },
	wasteland = { 40, 46, 41, 4, 3, 51, 85, 130, 28, 139, 361, 14, 17, 405, 1377, 16651, 1637, 1497, 17182, 17181, 440, 491, 722, 2017, 16611, 1176 },
	snowy = { 1, 36, 618, 2597, 16587, 17179, 17186, 17184 },
	mountain = { 44, 46, 41, 1, 38, 3, 51, 267, 36, 45, 47, 33, 618, 17, 406, 215, 400, 16, 616, 1638, 3358, 16593, 16597, 2597, 25, 16870,
		16842, 16554 },
	haunted = { 10, 41, 8, 85, 130, 139, 28, 16651, 1497, 16590, 16805, 17180, 361, 1977, 3456, 16394, 209, 796, 722, 2100, 1477, 2557, 2057,
		2017, 17191, 17065, 16919, 16756, 16611, 1176, 16550 },
	cavern = { 1581, 1537, 1497, 16805, 2159, 16871, 17184, 17186, 17179, 17180, 17182, 17181, 2717, 2677, 2437, 718, 717, 721, 1337, 2100,
		1584, 1583, 16919, 16620, 16554 },
}
local BIOME_NAME = { forest = "Forest", marsh = "Marsh", wasteland = "Wasteland", snowy = "Snowy", mountain = "Mountainous", haunted = "Haunted", cavern = "Cavernous" }
-- words in "... in Forest and Grassland areas" -> biome
local BIOME_WORD = { forest = "forest", grassland = "forest", marsh = "marsh", swamp = "marsh", wasteland = "wasteland", snowy = "snowy",
	mountainous = "mountain", haunted = "haunted", cavernous = "cavern", underground = "cavern" }
-- creature types as UnitCreatureType gives them, and the stem their items use ("against Beasts", "fighting Demons")
local TYPES = { Beast = "beast", Demon = "demon", Dragonkin = "dragonkin", Elemental = "elemental", Giant = "giant", Humanoid = "humanoid",
	Undead = "undead", Mechanical = "mechanical" }
ns.GEAR_AREAS = AREAS

-- Equipment slots each kind of item can go into.
local SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
	INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
	INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
	INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
ns.GEAR_SLOTS = SLOTS

-------------------------------------------------------------------------------
--  What an item's tooltip promises: { biome = { snowy = 21 }, type = { undead = 42 } }, or false
-------------------------------------------------------------------------------
-- Reads one tooltip line (lower case). Returns the biome and type bonuses it names, each with its biggest number.
function ns.GearLine(line)
	local biome, kind
	local num = 0
	for n in line:gmatch("(%d+)") do num = math.max(num, tonumber(n)) end
	local where = line:match(" in ([%a ]-) areas")
	if where then
		for word in where:gmatch("%a+") do
			local b = BIOME_WORD[word]
			if b then biome = biome or {}; biome[b] = math.max(biome[b] or 0, num) end
		end
	end
	for _, stem in pairs(TYPES) do
		if line:find("against " .. stem, 1, true) or line:find("fighting " .. stem, 1, true) or line:find(" to " .. stem, 1, true) then
			kind = kind or {}; kind[stem] = math.max(kind[stem] or 0, num)
		end
	end
	return biome, kind
end

local EQUIP = (ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:"):lower()
local cache = {}
-- lines: the tooltip's text lines. Only "Equip:" lines count, so a "Use:" weapon oil isn't gear.
function ns.GearRead(lines)
	local out = false
	for _, text in ipairs(lines) do
		local l = type(text) == "string" and not issecret(text) and text:lower()
		if l and l:find(EQUIP, 1, true) then
			local biome, kind = ns.GearLine(l)
			for key, t in pairs({ biome = biome, type = kind }) do
				for k, v in pairs(t) do
					out = out or { biome = {}, type = {} }
					out[key][k] = math.max(out[key][k] or 0, v)
				end
			end
		end
	end
	return out
end

local scan
local function TooltipLines(id)
	local lines = {}
	if C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local data = C_TooltipInfo.GetItemByID(id)
		for _, l in ipairs(data and data.lines or {}) do lines[#lines + 1] = l.leftText end
	else
		scan = scan or CreateFrame("GameTooltip", "PytteRaidGuideGearScan", nil, "GameTooltipTemplate")
		scan:SetOwner(UIParent, "ANCHOR_NONE")
		scan:SetItemByID(id)
		for i = 1, scan:NumLines() do
			local fs = _G["PytteRaidGuideGearScanTextLeft" .. i]
			lines[#lines + 1] = fs and fs:GetText()
		end
		scan:Hide()
	end
	return lines
end

function ns.GearInfo(id)
	if cache[id] == nil then
		local lines = TooltipLines(id)
		if #lines < 2 then   -- not loaded yet: ask the server, read it again later
			if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
			return false
		end
		cache[id] = ns.GearRead(lines)
	end
	return cache[id]
end

-------------------------------------------------------------------------------
--  Where you are
-------------------------------------------------------------------------------
local areaBiomes   -- area name (lower case) -> { biome = true }
local function AreaNames()
	if areaBiomes then return areaBiomes end
	areaBiomes = {}
	local get = C_Map and C_Map.GetAreaInfo
	if not get then return areaBiomes end
	for biome, ids in pairs(AREAS) do
		for _, id in ipairs(ids) do
			local name = get(id)
			if type(name) == "string" and name ~= "" then
				name = name:lower()
				areaBiomes[name] = areaBiomes[name] or {}
				areaBiomes[name][biome] = true
			end
		end
	end
	return areaBiomes
end

-- The biomes of the place you stand in: zone, subzone and instance names checked against the game's lists.
function ns.GearBiomes()
	local names, here = AreaNames(), {}
	for _, f in ipairs({ GetRealZoneText, GetZoneText, GetSubZoneText, GetMinimapZoneText }) do
		local n = f and f()
		if type(n) == "string" and not issecret(n) and names[n:lower()] then
			for b in pairs(names[n:lower()]) do here[b] = true end
		end
	end
	local inst = GetInstanceInfo and GetInstanceInfo()
	if type(inst) == "string" and not issecret(inst) and names[inst:lower()] then
		for b in pairs(names[inst:lower()]) do here[b] = true end
	end
	return here
end

-------------------------------------------------------------------------------
--  Which boss you face: your target, or a boss nameplate near you
-------------------------------------------------------------------------------
local function BossUnit(unit)
	if not UnitExists(unit) or UnitIsDead(unit) or not UnitCanAttack("player", unit) then return end
	local name, class, level = UnitName(unit), UnitClassification(unit), UnitLevel(unit)
	if issecret(name) or issecret(class) or issecret(level) then return end
	if class == "worldboss" or level == -1 or (type(name) == "string" and ns.byName[name:lower()]) then return name end
end

-- { undead = "Gharalis the Abyssal" }: the creature types of the bosses you target or stand near.
function ns.GearFoes()
	local foes = {}
	local function Add(unit)
		local name = BossUnit(unit)
		local t = name and UnitCreatureType(unit)
		if type(t) == "string" and not issecret(t) and TYPES[t] then foes[TYPES[t]] = foes[TYPES[t]] or name end
	end
	Add("target")
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			if plate.namePlateUnitToken then Add(plate.namePlateUnitToken) end
		end
	end
	return foes
end

-------------------------------------------------------------------------------
--  The plan: what to put on, and what to put back
-------------------------------------------------------------------------------
-- How much an item is worth here: its biggest bonus that applies.
local function Worth(info, here, foes)
	if not info then return 0, nil end
	local best, why = 0, nil
	for b, n in pairs(info.biome) do if here[b] and n >= best then best, why = math.max(n, 1), "biome:" .. b end end
	for t, n in pairs(info.type) do if foes[t] and n >= best then best, why = math.max(n, 1), "type:" .. t end end
	return best, why
end

-- Does a swapped-in item's reason still hold?
local function Holds(why, here, foes)
	local kind, key = (why or ""):match("^(%a+):(%a+)$")
	if kind == "biome" then return here[key] end
	if kind == "type" then return foes[key] end
	return false
end

-- worn: slot -> { id, link }; bags: list of { id, link, loc }; info(id) -> GearInfo; swaps: slot -> { link, why } you replaced;
-- level(link) -> item level, so a bag item far below what you wear (15 levels or more) isn't suggested for a small bonus.
-- Returns a list of { slot, id, link, why, back } changes and a list of { slot, id, link, why } worn pieces doing nothing here.
function ns.GearPlan(worn, bags, here, foes, info, swaps, level)
	local put, used, idle = {}, {}, {}
	-- 1. bag items that would do more here, best first
	local cands = {}
	for _, it in ipairs(bags) do
		local w, why = Worth(info(it.id), here, foes)
		if w > 0 and SLOTS[it.loc] then cands[#cands + 1] = { it = it, w = w, why = why } end
	end
	table.sort(cands, function(a, b) return a.w > b.w end)
	for _, c in ipairs(cands) do
		local pick, low
		for _, slot in ipairs(SLOTS[c.it.loc]) do
			if not used[slot] then
				local cur = worn[slot]
				local cw = cur and Worth(info(cur.id), here, foes) or 0
				local fair = not cur or not level or (level(c.it.link) or 0) + 15 > (level(cur.link) or 0)
				if fair and cw < c.w and (not low or cw < low) then pick, low = slot, cw end
			end
		end
		if pick then
			used[pick] = true
			put[#put + 1] = { slot = pick, id = c.it.id, link = c.it.link, why = c.why }
		end
	end
	-- 2. pieces you swapped in that no longer help: put back what was there
	local inBags = {}
	for _, it in ipairs(bags) do inBags[it.link] = it end
	for slot, s in pairs(swaps) do
		if not used[slot] and not Holds(s.why, here, foes) and inBags[s.link] then
			used[slot] = true
			put[#put + 1] = { slot = slot, id = inBags[s.link].id, link = s.link, why = s.why, back = true }
		end
	end
	-- 3. worn pieces whose only point is a bonus that doesn't apply here (only told, never forced)
	for slot, cur in pairs(worn) do
		local i = info(cur.id)
		if i and not used[slot] and swaps[slot] then
			if Worth(i, here, foes) == 0 then idle[#idle + 1] = { slot = slot, id = cur.id, link = cur.link } end
		end
	end
	table.sort(put, function(a, b) return a.slot < b.slot end)
	return put, idle
end

-------------------------------------------------------------------------------
--  Reading your bags and character
-------------------------------------------------------------------------------
local function Worn()
	local worn = {}
	for slot = 1, 18 do
		if slot ~= 4 then
			local id = GetInventoryItemID("player", slot)
			if id then worn[slot] = { id = id, link = GetInventoryItemLink("player", slot) } end
		end
	end
	return worn
end

local function CanWear(id)
	if C_PlayerInfo and C_PlayerInfo.CanUseItem then return C_PlayerInfo.CanUseItem(id) end
	return true
end

local function Level(link)
	if C_Item and C_Item.GetDetailedItemLevelInfo then return C_Item.GetDetailedItemLevelInfo(link) end
	return select(4, C_Item.GetItemInfo(link))
end

local function Bags()
	local list = {}
	local C = C_Container
	if not C then return list end
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		for slot = 1, C.GetContainerNumSlots(bag) or 0 do
			local id = C.GetContainerItemID(bag, slot)
			if id then
				local loc = select(9, C_Item.GetItemInfo(id))
				if loc and SLOTS[loc] and CanWear(id) then
					list[#list + 1] = { id = id, link = C.GetContainerItemLink(bag, slot), loc = loc, bag = bag, slot = slot }
				end
			end
		end
	end
	return list
end

-------------------------------------------------------------------------------
--  The popup in the middle of the screen
-------------------------------------------------------------------------------
local pop, rows, shownKey, closedKey
local ROWS = 6

local function Reason(why)
	local kind, key = (why or ""):match("^(%a+):(%a+)$")
	if kind == "biome" then return BIOME_NAME[key] .. " area" end
	if kind == "type" then for name, stem in pairs(TYPES) do if stem == key then return name end end end
	return ""
end

local function Equip(p)
	if InCombatLockdown() then ns.Print("Gear can't be changed in a fight.") return end
	local cur = GetInventoryItemLink("player", p.slot)
	ns.db.gearSwaps = ns.db.gearSwaps or {}
	if p.back then
		ns.db.gearSwaps[p.slot] = nil
	elseif cur and not ns.db.gearSwaps[p.slot] then
		ns.db.gearSwaps[p.slot] = { link = cur, why = p.why }   -- what to put back once this stops helping
	elseif ns.db.gearSwaps[p.slot] then
		ns.db.gearSwaps[p.slot].why = p.why
	end
	local equip = C_Item and C_Item.EquipItemByName or EquipItemByName
	equip(p.link, p.slot)
end

local function Build()
	pop = CreateFrame("Frame", "PytteRaidGuideGear", UIParent, "BackdropTemplate")
	pop:SetSize(360, 80)
	pop:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
	pop:SetFrameStrata("DIALOG")
	pop:SetMovable(true)
	pop:EnableMouse(true)
	pop:RegisterForDrag("LeftButton")
	pop:SetScript("OnDragStart", pop.StartMoving)
	pop:SetScript("OnDragStop", pop.StopMovingOrSizing)
	if pop.SetBackdrop then
		pop:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		pop:SetBackdropColor(0.04, 0.1, 0.11, 0.95)
		pop:SetBackdropBorderColor(0.55, 0.94, 0.74)
	end
	pop.title = pop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	pop.title:SetPoint("TOPLEFT", 14, -12)
	pop.title:SetPoint("RIGHT", -34, 0)
	pop.title:SetJustifyH("LEFT")
	local close = CreateFrame("Button", nil, pop, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() closedKey = shownKey; pop:Hide() end)
	pop.close = close
	rows = {}
	for i = 1, ROWS do
		local r = CreateFrame("Button", nil, pop)
		r:SetSize(332, 30)
		r:SetPoint("TOPLEFT", 14, -40 - (i - 1) * 32)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(28, 28)
		r.icon:SetPoint("LEFT")
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
		r.text:SetPoint("RIGHT")
		r.text:SetJustifyH("LEFT")
		r:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		r:SetScript("OnEnter", function(self)
			if not self.p then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink(self.p.link)
			GameTooltip:AddLine(self.p.idle and "Does nothing here." or "Click to put it on.", 0.55, 0.94, 0.74)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self) if self.p and not self.p.idle then Equip(self.p) end end)
		rows[i] = r
	end
	pop.all = CreateFrame("Button", nil, pop, "UIPanelButtonTemplate")
	pop.all:SetSize(120, 24)
	pop.all:SetScript("OnClick", function()
		for _, r in ipairs(rows) do if r:IsShown() and r.p and not r.p.idle then Equip(r.p) end end
	end)
	pop.all:SetText("Swap all")
	pop.off = CreateFrame("Button", nil, pop, "UIPanelButtonTemplate")
	pop.off:SetSize(120, 24)
	pop.off:SetText("Turn off")
	pop.off:SetScript("OnClick", function() ns.SetGearCheck(false) end)
	pop:Hide()
end

local function Show(put, idle, here, foes)
	local list = {}
	for _, p in ipairs(put) do list[#list + 1] = p end
	for _, p in ipairs(idle) do list[#list + 1] = { slot = p.slot, id = p.id, link = p.link, idle = true } end
	local key = {}
	for _, p in ipairs(list) do key[#key + 1] = (p.back and "b" or p.idle and "i" or "p") .. p.slot .. ":" .. tostring(p.link) end
	key = table.concat(key, ",")
	if #list == 0 then if pop then pop:Hide() end; shownKey, closedKey = nil, nil return end
	if key == closedKey then return end   -- you closed this one; wait until something changes
	if not pop then Build() end
	shownKey = key
	local why = {}
	for b in pairs(here) do why[#why + 1] = BIOME_NAME[b] end
	table.sort(why)
	local foe = {}
	for t, name in pairs(foes) do foe[#foe + 1] = name .. " (" .. Reason("type:" .. t) .. ")" end
	local head = #why > 0 and (table.concat(why, ", ") .. " area") or ""
	if #foe > 0 then head = head .. (head ~= "" and " - " or "") .. table.concat(foe, ", ") end
	pop.title:SetText(head ~= "" and head or "Gear check")
	for i, r in ipairs(rows) do
		local p = list[i]
		r.p = p
		r:SetShown(p ~= nil)
		if p then
			r.icon:SetTexture((C_Item.GetItemIconByID and C_Item.GetItemIconByID(p.id)) or 134400)
			local verb = p.idle and "|cff999999Does nothing here:|r " or p.back and "|cffffd07aPut back:|r " or "|cff8cf0bdPut on:|r "
			local note = (not p.idle and not p.back) and ("  |cff999999" .. Reason(p.why) .. "|r") or ""
			r.text:SetText(verb .. (p.link or "?") .. note)
		end
	end
	local n = math.min(#list, ROWS)
	pop.all:ClearAllPoints()
	pop.all:SetPoint("TOPLEFT", 14, -46 - n * 32)
	pop.off:ClearAllPoints()
	pop.off:SetPoint("LEFT", pop.all, "RIGHT", 8, 0)
	pop.all:SetShown(#put > 0)
	pop:SetHeight(84 + n * 32)
	pop:Show()
end

-------------------------------------------------------------------------------
--  Checking: after zone, gear, bag, target and nameplate changes, never in a fight
-------------------------------------------------------------------------------
local pending
function ns.GearCheck()
	pending = false
	if not ns.db or not ns.db.gear then if pop then pop:Hide() end return end
	if InCombatLockdown() then if pop then pop:Hide() end return end
	local here, foes = ns.GearBiomes(), ns.GearFoes()
	local swaps = ns.db.gearSwaps or {}
	-- forget swaps whose old item is gone (sold, banked, or put back by hand)
	local worn, bags = Worn(), Bags()
	local have = {}
	for _, it in ipairs(bags) do have[it.link] = true end
	for _, it in pairs(worn) do have[it.link] = true end
	for slot, s in pairs(swaps) do
		if not have[s.link] or (worn[slot] and worn[slot].link == s.link) then swaps[slot] = nil end
	end
	local put, idle = ns.GearPlan(worn, bags, here, foes, ns.GearInfo, swaps, Level)
	Show(put, idle, here, foes)
end

function ns.GearPopup() return pop, rows end   -- for the tests

local function Soon()
	if pending then return end
	pending = true
	C_Timer.After(0.5, ns.GearCheck)
end

function ns.SetGearCheck(on)
	ns.db.gear = on and true or false
	ns.Print(on and "Gear check is on: it pops up when gear in your bags suits the area or the boss." or "Gear check is off. /prg gear turns it back on.")
	if on then ns.GearCheck() elseif pop then pop:Hide() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_EQUIPMENT_CHANGED",
	"BAG_UPDATE_DELAYED", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED", "GET_ITEM_INFO_RECEIVED" }) do
	ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then if pop then pop:Hide() end return end
	Soon()
end)
