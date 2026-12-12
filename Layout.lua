-- Pytte Raid Guide: where everything on a diagram stands under a plan, and what a drag changes.
--
-- A stage's drawn things are separate pieces (scene.fx in Data.lua): danger zones, adds, arrows, words. Each of their points can
-- follow something ("tie"): b1 the boss, f3 the third piece, t1 a tank. Tanks and melee follow the boss or add they stand on.
-- The plan keeps a moved piece as offsets ("@2f3" = "10,-5": stage 2, piece 3, how far each point moved, then its sizes), so it
-- still follows its boss. "x" hides it. "*mave" = "8" is a raid mark on a target for the whole fight; "*2f3" = "8" is one on just that
-- piece, where a stage has several alike. Coordinates are the diagrams' 400x300, y down.
local _, ns = ...

local atan2, cos, sin, sqrt, floor, max, min, pi = math.atan2, math.cos, math.sin, math.sqrt, math.floor, math.max, math.min, math.pi

local function Round(v) return floor(v + 0.5) end
local function Clamp(v, hi) return max(0, min(hi, Round(v))) end
local function Gap(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
local function Nums(v)
	local out = {}
	for n in (v or ""):gmatch("%-?%d+") do out[#out + 1] = tonumber(n) end
	return out
end

-- A drawing of the plan ("cr,120,80,30") as a piece, and back. p = { x, y, x2, y2 ... }, z = sizes.
local KIND = { s = "mark", c = "ring", a = "arrow", w = "word" }
local function Unpack(key, v)
	local kc, x, y, rest = v:match("^(%a%w?),(%-?%d+),(%-?%d+),?(.*)$")
	local k = kc and KIND[kc:sub(1, 1)]
	if not k then return nil end
	local f, n = { key = key, k = k, kc = kc, p = { tonumber(x), tonumber(y) }, z = {} }, Nums(rest)
	if k == "ring" then
		if not n[1] then return nil end
		f.z[1] = min(300, n[1])
	elseif k == "arrow" then
		if not n[2] then return nil end
		f.p[3], f.p[4] = n[1], n[2]
	elseif k == "word" then
		f.s = rest
	end
	return f
end
local function Pack(f)
	local out = { f.kc }
	for _, v in ipairs(f.p) do out[#out + 1] = Round(v) end
	for _, v in ipairs(f.z) do out[#out + 1] = Round(v) end
	if f.k == "word" then out[#out + 1] = f.s end
	return table.concat(out, ",")
end

-- Everything on a stage: spot[key] = { x, y } for the boss and the raid, and the list of pieces, the guide's and the plan's own.
function ns.Layout(b, stage, plan)
	plan = plan or {}
	local sc, st = b.scenes[stage], "@" .. stage
	local guide, tie, moved = {}, {}, {}
	for _, t in ipairs(sc.tok) do guide[t[1] .. t[2]] = { t[3], t[4] }; tie[t[1] .. t[2]] = t[5] end
	if sc.b then guide.b1 = sc.b end
	local function Moved(key)   -- how far key is from where the guide has it
		if not key then return 0, 0 end
		local m = moved[key]
		if m then return m[1], m[2] end
		m = { 0, 0 }
		moved[key] = m
		local v = plan[st .. key]
		if key:sub(1, 1) == "f" then
			local f = sc.fx[tonumber(key:sub(2))]
			local x, y = Moved(f and f.tie[1] or nil)
			local o = Nums(v)
			m[1], m[2] = x + (o[1] or 0), y + (o[2] or 0)
		elseif guide[key] then
			local o = Nums(v)
			if o[2] then m[1], m[2] = o[1] - guide[key][1], o[2] - guide[key][2] else m[1], m[2] = Moved(tie[key]) end
		end
		return m[1], m[2]
	end
	local spot, list, hidden = {}, {}, 0
	for key, g in pairs(guide) do
		local x, y = Moved(key)
		spot[key] = { g[1] + x, g[2] + y }
	end
	for i, f in ipairs(sc.fx) do
		local v = plan[st .. "f" .. i]
		local o = Nums(v)
		local r = { key = "f" .. i, k = f.k, c = f.c, s = f.s, w = f.w, up = f.up, d = f.d, big = f.big, name = f.name, p = {}, z = {}, gone = v == "x" }
		if f.k == "add" then
			r.mkey = "*" .. (f.one or (stage .. "f" .. i))
			r.mark = tonumber(plan[r.mkey])
		end
		for j = 1, #f.p / 2 do
			local x, y = Moved(f.tie[j] or nil)
			r.p[2 * j - 1] = f.p[2 * j - 1] + x + (o[2 * j - 1] or 0)
			r.p[2 * j] = f.p[2 * j] + y + (o[2 * j] or 0)
		end
		for j, z in ipairs(f.z) do r.z[j] = o[#f.p + j] or z end
		if f.q then r.q = { f.q[1] + (r.p[1] - f.p[1] + r.p[3] - f.p[3]) / 2, f.q[2] + (r.p[2] - f.p[2] + r.p[4] - f.p[4]) / 2 } end
		if r.gone then hidden = hidden + 1 end
		list[#list + 1] = r
	end
	local own, head = {}, "#" .. stage .. "x"
	for k, v in pairs(plan) do
		if k:sub(1, #head) == head then
			local f = Unpack(k, v)
			if f then f.n = tonumber(k:sub(#head + 1)) or 0; own[#own + 1] = f end
		end
	end
	table.sort(own, function(x, y) return x.n < y.n end)
	for _, f in ipairs(own) do list[#list + 1] = f end
	local bossKey = sc.who and ("*" .. sc.who)
	return { spot = spot, list = list, hidden = hidden, tie = tie, bossKey = bossKey, bossMark = bossKey and tonumber(plan[bossKey]) or nil }
end

local AREA = { cone = true, circ = true, rect = true, ring = true }
function ns.IsArea(f) return AREA[f.k] end
function ns.AreaSize(f)
	if f.k == "rect" then return Gap(f.p[1], f.p[2], f.p[3], f.p[4]) * f.z[1] end
	return f.z[1] ^ 2 * (f.k == "cone" and f.w / 115 or pi)
end

-- The grips of a piece: { name, x, y }. A number is one of its points, "z" its size (and a cone's direction).
function ns.Grips(f)
	local p, out = f.p, {}
	if f.k == "circ" or f.k == "ring" then return { { "z", min(396, p[1] + f.z[1]), p[2] } } end
	if f.k == "cone" then return { { "z", p[1] + f.z[1] * cos(f.z[2] * pi / 180), p[2] + f.z[1] * sin(f.z[2] * pi / 180) } } end
	if #p > 2 then for j = 1, #p / 2 do out[j] = { j, p[2 * j - 1], p[2 * j] } end end
	if f.k == "rect" then
		local t = atan2(p[4] - p[2], p[3] - p[1])
		out[#out + 1] = { "z", (p[1] + p[3]) / 2 - sin(t) * f.z[1] / 2, (p[2] + p[4]) / 2 + cos(t) * f.z[1] / 2 }
	end
	return out
end

local function Curve(f, t)
	local u = 1 - t
	return u * u * f.p[1] + 2 * u * t * f.q[1] + t * t * f.p[3], u * u * f.p[2] + 2 * u * t * f.q[2] + t * t * f.p[4]
end
ns.CurveAt = Curve

-- How far x, y is from the line from ax, ay to bx, by; and how far along it (0 to 1).
local function ToLine(x, y, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local L = dx * dx + dy * dy
	local t = L > 0 and max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / L)) or 0
	return Gap(x, y, ax + t * dx, ay + t * dy), t
end

local function Inside(f, x, y)
	local p = f.p
	if f.k == "circ" or f.k == "ring" then return Gap(x, y, p[1], p[2]) <= f.z[1] + 3 end
	if f.k == "cone" then
		local d = Gap(x, y, p[1], p[2])
		local a = (atan2(y - p[2], x - p[1]) * 180 / pi - f.z[2] + 540) % 360 - 180
		return d <= f.z[1] + 3 and (d < 4 or math.abs(a) <= f.w / 2)
	end
	if f.k == "rect" then
		local d, t = ToLine(x, y, p[1], p[2], p[3], p[4])
		return t > 0 and t < 1 and d <= max(6, f.z[1] / 2)
	end
	if f.k == "curve" then
		local ax, ay = p[1], p[2]
		for i = 1, 8 do
			local bx, by = Curve(f, i / 8)
			if ToLine(x, y, ax, ay, bx, by) <= 7 then return true end
			ax, ay = bx, by
		end
		return false
	end
	if #p > 2 then
		for j = 1, #p / 2 - 1 do if ToLine(x, y, p[2 * j - 1], p[2 * j], p[2 * j + 1], p[2 * j + 2]) <= 7 then return true end end
		return false
	end
	local wide = (f.k == "tx" or f.k == "word") and max(14, #(f.s or "") * 3.4) or (f.big and 20 or 14)
	local up = (f.k == "tx" or f.k == "word") and 4 or 0   -- words stand on their point
	return math.abs(x - p[1]) <= wide and math.abs(y - p[2] + up) <= (f.big and 20 or f.d and 14 or 12)
end

-- What is under x, y: the piece and the grip, if it's on one. on = the key of the piece that shows its grips now.
function ns.PieceAt(layout, x, y, on)
	local best, small
	for i = #layout.list, 1, -1 do
		local f = layout.list[i]
		if not f.gone and not (f.s == "" and f.k == "tx") then
			if f.key == on then
				for _, g in ipairs(ns.Grips(f)) do if Gap(x, y, g[2], g[3]) <= 8 then return f, g[1] end end
			end
			if Inside(f, x, y) then
				if not AREA[f.k] then best, small = (small ~= 0) and f or best, 0   -- lines, adds and words lie on top of zones
				elseif not small or ns.AreaSize(f) < small then best, small = f, ns.AreaSize(f) end
			end
		end
	end
	return best
end

-- Plan with key (a marker, the boss or a piece; or just its grip) dragged by dx, dy to the pointer at px, py. Returns the changed
-- entries. What belongs to the boss or an add goes with it, also things placed by hand.
function ns.Dragged(b, stage, plan, key, grip, dx, dy, px, py)
	plan = plan or {}
	local L, st, out = ns.Layout(b, stage, plan), "@" .. stage, {}
	local function Carry(anchor, x, y, mx, my)
		for k, t in pairs(L.tie) do
			local s = L.spot[k]
			if t == anchor and plan[st .. k] and Gap(s[1], s[2], x, y) <= 80 then out[st .. k] = Clamp(s[1] + mx, 400) .. "," .. Clamp(s[2] + my, 300) end
		end
		for _, f in ipairs(L.list) do
			local r = f.k == "ring" and 14 or f.k == "arrow" and 30
			if r then
				local hit
				for j = 1, #f.p / 2 do
					if Gap(f.p[2 * j - 1], f.p[2 * j], x, y) <= r then
						hit = true
						f.p[2 * j - 1], f.p[2 * j] = Clamp(f.p[2 * j - 1] + mx, 400), Clamp(f.p[2 * j] + my, 300)
					end
				end
				if hit then out[f.key] = Pack(f) end
			end
		end
	end
	local spot = L.spot[key]
	if spot then
		local x, y = Clamp(spot[1] + dx, 400), Clamp(spot[2] + dy, 300)
		out[st .. key] = x .. "," .. y
		if key == "b1" then Carry(key, spot[1], spot[2], x - spot[1], y - spot[2]) end
		return out
	end
	local f
	for _, o in ipairs(L.list) do if o.key == key then f = o end end
	if not f then return out end
	local was, p = CopyTable(f.p), f.p
	if grip == "z" then
		if f.k == "rect" then
			local t = atan2(p[4] - p[2], p[3] - p[1])
			f.z[1] = max(6, min(200, 2 * math.abs((px - p[1]) * sin(t) - (py - p[2]) * cos(t))))
		else
			f.z[1] = max(6, min(300, Gap(px, py, p[1], p[2])))
			if f.k == "cone" then f.z[2] = atan2(py - p[2], px - p[1]) * 180 / pi end
		end
	elseif grip then
		p[2 * grip - 1], p[2 * grip] = Clamp(p[2 * grip - 1] + dx, 400), Clamp(p[2 * grip] + dy, 300)
	else
		local mx, my = max(-p[1], min(400 - p[1], dx)), max(-p[2], min(300 - p[2], dy))
		for j = 1, #p do p[j] = p[j] + (j % 2 == 1 and mx or my) end
	end
	if key:sub(1, 1) == "#" then out[key] = Pack(f) return out end
	local old, o = Nums(plan[st .. key]), {}
	for j = 1, #p do o[j] = Round((old[j] or 0) + p[j] - was[j]) end
	if grip == "z" or #old > #p then for _, z in ipairs(f.z) do o[#o + 1] = Round(z) end end
	out[st .. key] = table.concat(o, ",")
	if not grip and (f.k == "add" or f.k == "circ") then Carry(key, was[1], was[2], p[1] - was[1], p[2] - was[2]) end
	return out
end
