--[[
A small stand-in for the game, to run the addons in plain Lua 5.1 (the tests of every addon use this one). It knows where every frame is, refuses methods and
events the game doesn't document, refuses to move clickable frames in a fight, and gives hidden ("secret") values that
raise an error when they are calculated with or compared by size.

	local game = dofile("tools/test/game.lua")           -- from another addon's folder: ../the-pod/tools/test/game.lua
	game.load("ThePod", ".")                              -- an addon's folder name in the game, and where it is here
	game.login()          game.fire("UNIT_HEALTH", "target")          game.tick(0.5)
	game.units.target = { name = "Kobold", health = 40, max = 100, ... }
]]

local here = debug.getinfo(1, "S").source:match("^@(.*)game%.lua$")
local api = dofile(here .. "api.lua")
local game = { units = {}, now = 100, fighting = false, made = {}, errors = {}, width = 2134, height = 1200, cursor = { 0, 0 }, folders = {}, toc = {} }

-- Hidden values -----------------------------------------------------------------------------------------------------

local Secret = {}
local function refuse() error("a hidden value was calculated with", 2) end
for _, way in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__unm", "__lt", "__le", "__index", "__call" }) do
	Secret[way] = refuse
end
local held = setmetatable({}, { __mode = "k" })
local function hide(value)
	local secret = setmetatable({}, Secret)
	held[secret] = { value }
	return secret
end
local function open(value)
	return held[value] and held[value][1] or not held[value] and value or nil
end
Secret.__concat = function(a, b) return hide(open(a) .. open(b)) end
function issecretvalue(value) return held[value] ~= nil end
game.hide, game.open = hide, open

-- Frames ------------------------------------------------------------------------------------------------------------

local allowed, events = {}, {}
for kind, groups in pairs(api.kinds) do
	allowed[kind] = {}
	for _, group in ipairs(groups) do
		for name in api.groups[group]:gmatch("%S+") do
			allowed[kind][name] = true
		end
	end
end
for event in api.events:gmatch("%S+") do
	events[event] = true
end

local O = {} -- the methods that do something here; the others the game has do nothing
local function noop() end
local methodsOf = {}
for kind, methods in pairs(allowed) do
	methodsOf[kind] = setmetatable({}, { __index = function(_, key)
		if methods[key] then
			return O[key] or noop
		end
	end })
end
local function new(kind, parent, name)
	-- What this file keeps about an object is in o._, apart from the fields the addon gives it.
	local o = setmetatable({ _ = { kind = kind, parent = parent, name = name, points = {}, shown = true, scripts = {}, events = {} } },
		{ __index = methodsOf[kind] or methodsOf.Frame })
	game.made[#game.made + 1] = o
	if name then
		_G[name] = o
	end
	return o
end
game.new = new

-- A clickable frame, everything it is in and everything it hangs on are locked in a fight.
local function lock(o)
	while o and not o._.secure do
		o._.secure = true
		for _, p in pairs(o._.points) do
			lock(p[1])
		end
		o = o._.parent
	end
end
local function free(o)
	if o._.secure and game.fighting then
		error("a clickable frame was changed in a fight: " .. tostring(o._.name or o._.kind), 3)
	end
end

local function scaleOf(o)
	local scale = 1
	while o do
		scale = scale * (o._.scale or 1)
		if o._.ownScale then
			break
		end
		o = o._.parent
	end
	return scale
end

local function part(point)
	return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("BOTTOM") and 0 or point:find("TOP") and 1 or 0.5
end

-- left, bottom, width, height on the screen
local function rect(o, depth)
	depth = (depth or 0) + 1
	assert(depth < 60, "frames hang on each other in a circle")
	if o == UIParent then
		return 0, 0, game.width, game.height
	end
	if o._.fillOf then
		local x, y, w, h = rect(o._.fillOf, depth)
		return x, y, w * o._.fillOf:Share(), h
	end
	local scale = scaleOf(o)
	local w, h = (o._.w or 0) * scale, (o._.h or 0) * scale
	if o._.kind == "FontString" then
		w = o._.w and o._.w > 0 and w or o:Measure() * scale
		h = o._.h and o._.h > 0 and h or o:GetStringHeight() * scale
	end
	local xs, ys = {}, {}
	for point, p in pairs(o._.points) do
		local x, y, pw, ph = rect(p[1], depth)
		local ax, ay = part(p[2])
		local mx, my = part(point)
		xs[mx], ys[my] = x + pw * ax + p[3] * scale, y + ph * ay + p[4] * scale
	end
	if xs[0] and xs[1] then w = xs[1] - xs[0] end
	if ys[0] and ys[1] then h = ys[1] - ys[0] end
	return xs[0] or xs[1] and xs[1] - w or xs[0.5] and xs[0.5] - w / 2 or 0, ys[0] or ys[1] and ys[1] - h or ys[0.5] and ys[0.5] - h / 2 or 0, w, h
end
game.rect, game.scaleOf = rect, scaleOf

function O:SetPoint(point, a, b, c, d)
	free(self)
	local to, toPoint, x, y = self._.parent, point, 0, 0
	if type(a) == "table" or type(a) == "string" and _G[a] then
		to = type(a) == "table" and a or _G[a]
		if type(b) == "string" then
			toPoint, x, y = b, c or 0, d or 0
		else
			x, y = b or 0, c or 0
		end
	elseif type(a) == "string" then
		toPoint, x, y = a, b or 0, c or 0
	else
		x, y = a or 0, b or 0
	end
	assert(to, "anchored to nothing")
	assert(to ~= self, "anchored to itself")
	assert(type(x) == "number" and type(y) == "number", "an anchor needs numbers")
	self._.points[point] = { to, toPoint, x, y }
	if self._.secure then
		lock(to)
	end
end
function O:ClearAllPoints() free(self); self._.points = {} end
function O:SetAllPoints(to)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", to or self._.parent, "TOPLEFT")
	self:SetPoint("BOTTOMRIGHT", to or self._.parent, "BOTTOMRIGHT")
end
local function size(n) assert(type(n) == "number" and n == n and n >= 0, "not a size: " .. tostring(n)) return n end
function O:SetSize(w, h) free(self); self._.w, self._.h = size(w), size(h) end
function O:SetWidth(w) free(self); self._.w = size(w) end
function O:SetHeight(h) free(self); self._.h = size(h) end
function O:GetWidth() return (select(3, rect(self))) / scaleOf(self) end
function O:GetHeight() return (select(4, rect(self))) / scaleOf(self) end
function O:GetSize() return self:GetWidth(), self:GetHeight() end
function O:GetLeft() return (rect(self)) / scaleOf(self) end
function O:GetBottom() return (select(2, rect(self))) / scaleOf(self) end
function O:SetScale(scale) free(self); assert(scale > 0); self._.scale = scale end
function O:GetScale() return self._.scale or 1 end
function O:GetEffectiveScale() return scaleOf(self) end
function O:SetIgnoreParentScale(on) self._.ownScale = on end
function O:SetParent(parent)
	free(self)
	self._.parent = parent
	if self._.secure and parent then
		lock(parent)
	end
end
function O:GetParent() return self._.parent end
function O:GetName() return self._.name end
function O:Show()
	free(self)
	local was = self:IsVisible()
	self._.shown = true
	if not was and self:IsVisible() and self._.scripts.OnShow then
		self._.scripts.OnShow(self)
	end
end
function O:Hide()
	free(self)
	local was = self:IsVisible()
	self._.shown = false
	if was and self._.scripts.OnHide then
		self._.scripts.OnHide(self)
	end
end
function O:SetShown(on) assert(not issecretvalue(on), "shown by a hidden value"); if on then self:Show() else self:Hide() end end
function O:IsShown() return self._.shown end
function O:IsVisible()
	local o = self
	while o do
		if not o._.shown then
			return false
		end
		o = o._.parent
	end
	return true
end
function O:SetAlpha(alpha) assert(type(alpha) == "number" and alpha >= 0 and alpha <= 1.0001, "not an alpha: " .. tostring(alpha)); self._.alpha = alpha end
function O:GetAlpha() return self._.alpha or 1 end
function O:SetAlphaFromBoolean(on, yes, no) self._.alpha = open(on) and yes or no end
function O:SetFrameLevel(level) assert(level >= 0, "a frame level below 0"); self._.level = level end
function O:GetFrameLevel() return self._.level or self._.parent and self._.parent ~= UIParent and self._.parent:GetFrameLevel() + 1 or 1 end
function O:SetFrameStrata(strata) self._.strata = strata end
function O:SetClipsChildren(on) self._.clips = on end
function O:SetScript(name, fn) self._.scripts[name] = fn end
function O:GetScript(name) return self._.scripts[name] end
function O:HookScript(name, fn)
	local before = self._.scripts[name]
	self._.scripts[name] = before and function(...) before(...); fn(...) end or fn
end
function O:RegisterEvent(event) assert(events[event], "no such event: " .. event); self._.events[event] = true end
function O:RegisterUnitEvent(event, unit) assert(events[event], "no such event: " .. event); self._.events[event] = unit end
function O:UnregisterEvent(event) self._.events[event] = nil end
function O:UnregisterAllEvents() self._.events = {} end
function O:SetAttribute() free(self) end
function O:IsMouseOver() return game.over ~= nil and (game.over == self) end
function O:CreateTexture(_, layer, _, sub) local t = new("Texture", self); t._.layer, t._.sub = layer or "ARTWORK", sub or 0; return t end
function O:CreateFontString(_, layer, font)
	local t = new("FontString", self)
	t._.layer, t._.sub = layer or "ARTWORK", 0
	if font then
		t:SetFontObject(font)
	end
	return t
end
function O:CreateMaskTexture() return new("MaskTexture", self) end
function O:CreateAnimationGroup() return new("AnimationGroup", self) end
function O:CreateAnimation(kind) return new(kind, self) end
function O:AddMaskTexture(mask) self._.masked = mask end

-- Where a file of an addon's is here.
function game.file(path)
	local folder, file = path:gsub("\\", "/"):match("AddOns/([^/]+)/(.*)")
	return assert(game.folders[folder], "a file of an addon that isn't there: " .. path) .. "/" .. file
end

local function colour(o, r, g, b, a)
	for _, n in ipairs({ r, g, b, a }) do
		assert(type(open(n)) == "number", "not a colour")
	end
	o._.tint = { open(r), open(g), open(b), a and open(a) or 1 }
end
function O:SetTexture(picture, wrap)
	if type(picture) == "string" and picture:find("AddOns") then
		local file = game.file(picture)
		assert(io.open(file .. ".tga"), "no such picture: " .. file):close()
	end
	self._.picture, self._.wrap = picture, wrap
end
function O:SetVertexColor(...) colour(self, ...) end
function O:SetVertexColorFromBoolean(on, yes, no) self._.tint = { (open(on) and yes or no):GetRGB() } end
function O:SetTextColor(...) colour(self, ...) end
function O:SetTexCoord(...) self._.coord = { ... } end
function O:SetTextureSliceMargins(margin) self._.slice = margin end
function O:ClearTextureSlice() self._.slice = nil end
function O:SetSpriteSheetCell(cell) self._.cell = open(cell) end
function O:SetFont(file, high, flags)
	assert(io.open(game.file(file)), "no such font: " .. file):close()
	self._.file, self._.size, self._.flags = file:match("[^\\]+$"), high, flags
end
function O:SetFontObject(font)
	font = type(font) == "string" and assert(_G[font], "no such font: " .. font) or font
	self._.file, self._.size, self._.flags, self._.tint = font._.file, font._.size, font._.flags, font._.tint
end
function O:SetWordWrap(on) self._.wraps = on end
function O:SetSpacing(spacing) self._.spacing = spacing end
function O:SetJustifyH(way) self._.justify = way end
function O:SetJustifyV(way) self._.upright = way end
function O:SetText(text)
	self._.secret = issecretvalue(text)
	self._.words = open(text) == nil and "" or tostring(open(text))
	if self._.kind == "EditBox" and self._.scripts.OnTextChanged then
		self._.scripts.OnTextChanged(self, false)
	end
end
function O:SetFormattedText(form, ...)
	local values, secret = { ... }, false
	for i = 1, select("#", ...) do
		secret = secret or issecretvalue(values[i])
		values[i] = open(values[i])
	end
	self._.secret, self._.words = secret, form:format(unpack(values, 1, select("#", ...)))
end
function O:GetText() return self._.words or "" end
local function plain(words) return (words:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function O:Measure(words)
	local wide = 0
	for letter in plain(words or self._.words or ""):gmatch("[^\128-\191][\128-\191]*") do
		wide = wide + (game.letters and game.letters[self._.file] and game.letters[self._.file][letter] or 0.55) * (self._.size or 12)
	end
	return wide
end
-- The lines a text runs on for.
function O:Lines()
	local words, wide = self._.words or "", self._.w
	if not self._.wraps or not wide or wide == 0 then
		return { words }
	end
	local lines = {}
	for part in (words .. "\n"):gmatch("(.-)\n") do
		local line = ""
		for word in part:gmatch("%S+") do
			local longer = line == "" and word or line .. " " .. word
			if line ~= "" and self:Measure(longer) > wide then
				lines[#lines + 1], line = line, word
			else
				line = longer
			end
		end
		lines[#lines + 1] = line
	end
	return lines
end
for _, name in ipairs({ "Measure", "Lines" }) do
	allowed.FontString[name] = true
end
allowed.StatusBar.Share = true
function O:GetNumLines() return #self:Lines() end
function O:GetStringHeight() local count = #self:Lines(); return count * (self._.size or 12) + (count - 1) * (self._.spacing or 0) end
O.GetUnboundedStringWidth = function(self) return self:Measure() end

-- Typing: one text box has the keyboard.
function O:SetFocus()
	if game.focus ~= self then
		if game.focus then
			game.focus:ClearFocus()
		end
		game.focus = self
		if self._.scripts.OnEditFocusGained then
			self._.scripts.OnEditFocusGained(self)
		end
	end
end
function O:ClearFocus()
	if game.focus == self then
		game.focus = nil
		if self._.scripts.OnEditFocusLost then
			self._.scripts.OnEditFocusLost(self)
		end
	end
end
function O:HasFocus() return game.focus == self end
function GetCurrentKeyBoardFocus() return game.focus end
function game.type(box, text, key)
	assert(box:IsVisible(), "typed in something hidden")
	box:SetFocus()
	box:SetText(text)
	box._.scripts[key or "OnEnterPressed"](box)
end
function O:IsEnabled() return not self._.off end
function O:SetEnabled(on) if on then self:Enable() else self:Disable() end end
function O:Enable() self._.off = nil; if self._.scripts.OnEnable then self._.scripts.OnEnable(self) end end
function O:Disable() self._.off = true; if self._.scripts.OnDisable then self._.scripts.OnDisable(self) end end
function O:GetStringWidth() return self._.secret and hide(self:Measure()) or self:Measure() end
function O:GetFontString() return self._.label end
function O:SetNormalFontObject(font) if self._.label then self._.label._.file, self._.label._.size = font._.file, font._.size end end

function O:SetStatusBarTexture(picture)
	self._.fill = self._.fill or self:CreateTexture(nil, "ARTWORK")
	self._.fill._.fillOf = self
	self._.fill:SetTexture(picture)
end
function O:GetStatusBarTexture() return self._.fill end
function O:SetStatusBarColor(...) colour(self._.fill, ...) end
function O:SetMinMaxValues(low, high) self._.low, self._.high = open(low), open(high) end
function O:SetValue(value) assert(open(value), "a bar without a value"); self._.value = open(value) end
function O:Share() local range = (self._.high or 1) - (self._.low or 0); return range > 0 and math.max(0, math.min(1, ((self._.value or 0) - (self._.low or 0)) / range)) or 0 end
function O:SetTimerDuration(duration) self._.low, self._.high, self._.value = 0, duration.whole, duration.whole - duration.left end

function O:GetCountdownFontString() self._.label = self._.label or self:CreateFontString(); return self._.label end
function O:SetZoom(zoom) assert(zoom >= 0 and zoom <= 5); self._.zoom = zoom end
function O:GetZoom() return self._.zoom or 0 end
function O:GetZoomLevels() return 6 end
function O:SetMaskTexture(picture) self._.mask = picture end

function CreateFrame(kind, name, parent, template)
	local frame = new(kind == "AuraContainer" and "Frame" or kind, parent, name)
	assert(allowed[kind] or kind == "AuraContainer", "no such kind of frame: " .. kind)
	if kind == "AuraContainer" then
		game.aura(frame)
	end
	if template and template:find("Secure") then
		lock(frame)
	end
	return frame
end

-- The game's container of buffs, with the options it takes. It fills itself with the unit's auras.
function game.aura(frame)
	frame.groups, frame.order2 = {}, {}
	frame.perLine = 300
	local function build(button)
		for _, method in ipairs({ "SetIcon", "SetDurationCooldown", "SetApplicationCount", "SetDurationText" }) do
			button[method] = function(self, piece) assert(piece); self[method .. "Piece"] = piece end
		end
		button.AddDispelTypeTexture = function(self, texture, how) assert(how.style and how.customDispelColorMap); self.edge, self.map = texture, how.customDispelColorMap end
		button.SetCancelAuraButtons, button.AddAuraShownAnimation = noop, function(_, group) assert(group) end
	end
	local function lay()
		local across, down = 0, 0
		local x, y, high = 0, 0, 0
		for _, key in ipairs(frame.order2) do
			local group = frame.groups[key]
			for _, button in ipairs(group.buttons) do
				button:Hide()
			end
			local unit = game.units[frame.unit]
			local list = group.on and unit and unit[group.filter:find("HARMFUL") and "debuffs" or "buffs"] or {}
			local layout = group.options.layout
			if layout.forceNewLine and x > 0 then
				x, y = 0, y + high + layout.lineSpacing
			end
			for i = 1, math.min(#list, group.options.maxFrameCount) do
				local button = group.buttons[i]
				if not button then
					button = CreateFrame("Button", nil, frame)
					build(button)
					group.options.initializeFrame(button)
					group.buttons[i] = button
				end
				if x > 0 and x + layout.elementWidth > frame.perLine then
					x, y = 0, y + layout.elementHeight + layout.lineSpacing
				end
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", x, -y)
				button.SetIconPiece:SetTexture("Interface\\Icons\\Any")
				button.SetApplicationCountPiece:SetText(list[i].count)
				if button.SetDurationTextPiece then
					button.SetDurationTextPiece:SetText(list[i].time)
				end
				if button.edge then
					button.edge._.tint = { button.map[list[i].kind or "None"]:GetRGB() }
				end
				button:Show()
				across, down = math.max(across, x + layout.elementWidth), y + layout.elementHeight
				x, high = x + layout.elementWidth + layout.elementSpacing, layout.elementHeight
			end
		end
		frame:SetSize(across, down)
	end
	frame.UpdateAllAuras = lay
	frame:HookScript("OnShow", lay)
	function frame:AddAuraGroup(key, filter, options)
		for word in filter:gmatch("[^|]+") do
			assert(("HELPFUL HARMFUL PLAYER RAID"):find(word), "no such filter: " .. word)
		end
		assert(options.maxFrameCount and options.initializeFrame and options.layout.elementWidth)
		self.groups[key] = { filter = filter, options = options, buttons = {}, on = true }
		table.insert(self.order2, key)
	end
	function frame:AddItemEnchantment(slot, options) assert(slot and options.initializeFrame) end
	function frame:SetUnit(unit) assert(type(unit) == "string"); if unit ~= self.unit then self.unit = unit; lay() end end
	function frame:SetAuraGroupEnabled(key, on) assert(self.groups[key], key); self.groups[key].on = on; lay() end
	function frame:SetAuraGroupMaxFrameCount(key, count) self.groups[key].options.maxFrameCount = count; lay() end
	function frame:SetFlowLayoutMaximumLineSize(length) self.perLine = length; lay() end
end

-- The game's functions --------------------------------------------------------------------------------------------------

function Mixin(object, ...)
	for i = 1, select("#", ...) do
		for key, value in pairs((select(i, ...))) do
			object[key] = value
		end
	end
	return object
end
function hooksecurefunc(owner, name, hook)
	if type(owner) == "string" then
		owner, name, hook = _G, owner, name
	end
	local before = owner[name]
	assert(before, "nothing to hook: " .. name)
	owner[name] = function(...)
		local out = { before(...) }
		hook(...)
		return unpack(out)
	end
end
function CopyTable(t)
	local copy = {}
	for key, value in pairs(t) do
		copy[key] = type(value) == "table" and CopyTable(value) or value
	end
	return copy
end
function wipe(t) for key in pairs(t) do t[key] = nil end return t end
-- So that an error the addon catches says where it came from.
function pcall(fn, ...)
	local given, count = { ... }, select("#", ...)
	return xpcall(function() return fn(unpack(given, 1, count)) end, debug.traceback)
end
function geterrorhandler() return function(text) error(text, 0) end end
function InCombatLockdown() return game.fighting end
function GetTime() return game.now end
function GetCursorPosition() return game.cursor[1], game.cursor[2] end
function IsMouseButtonDown() return game.pressed or false end
local Colour = { GetRGB = function(self) return self.r, self.g, self.b end }
Colour.__index = Colour
function CreateColor(r, g, b, a) return setmetatable({ r = r, g = g, b = b, a = a }, Colour) end
function CreateFont(name) return new("Font", nil, name) end
function RegisterStateDriver(frame, _, rule)
	free(frame)
	assert(frame._.secure and type(rule) == "string")
	frame._.rule = rule
	game.drive()
end
-- Shows and hides the frames whose rule the game itself follows, also in a fight.
function game.drive()
	for _, frame in ipairs(game.made) do
		if frame._.rule then
			local unit = frame._.rule:match("@(%w+),exists")
			local on = frame._.rule == "show" or unit and game.units[unit] ~= nil
			local fighting = game.fighting
			game.fighting = false
			if on ~= frame._.shown then
				frame:SetShown(on)
			end
			game.fighting = fighting
		end
	end
end

local later = {}
C_Timer = {
	After = function(wait, fn) later[#later + 1] = { at = game.now + wait, fn = fn } end,
	NewTicker = function(every, fn) later[#later + 1] = { at = game.now + every, fn = fn, every = every } end,
}
function game.tick(seconds)
	local stop = game.now + seconds
	while game.now < stop do
		game.now = game.now + 0.05
		for i = #later, 1, -1 do
			local job = later[i]
			if job.at <= game.now then
				if job.every then
					job.at = game.now + job.every
				else
					table.remove(later, i)
				end
				job.fn()
			end
		end
		for i = 1, #game.made do
			local frame = game.made[i]
			if frame._.scripts.OnUpdate and frame:IsVisible() then
				frame._.scripts.OnUpdate(frame, 0.05)
			end
		end
	end
end
function game.fire(event, ...)
	assert(events[event], "no such event: " .. event)
	game.drive()
	for i = 1, #game.made do
		local frame = game.made[i]
		local how = frame._.events[event]
		if how and (how == true or how == ...) and frame._.scripts.OnEvent then
			frame._.scripts.OnEvent(frame, event, ...)
		end
	end
end
function game.click(frame, button)
	assert(frame:IsVisible(), "clicked on something hidden")
	assert(frame:IsEnabled(), "clicked on something that is off")
	local click = assert(frame._.scripts.OnClick, "nothing happens on a click")
	click(frame, button or "LeftButton")
end

-- Units: health is hidden always, what others have only while game.secret is on.
local function unit(id) return game.units[id] end
local function maybe(id, value) if game.secret and id ~= "player" and value ~= nil then return hide(value) end return value end
function UnitExists(id) return unit(id) ~= nil end
function UnitHealth(id) return hide(unit(id) and unit(id).health or 0) end
function UnitHealthMax(id) return maybe(id, unit(id) and unit(id).max or 0) end
function UnitHealthPercent(id, _, curve)
	local share = unit(id).health / unit(id).max
	return curve == CurveConstants.ScaleTo100 and hide(share * 100) or curve:Evaluate(share)
end
function UnitGetTotalAbsorbs(id) return hide(unit(id).shield or 0) end
function UnitGetIncomingHeals(id) return hide(unit(id).heal or 0) end
function UnitPower(id) return maybe(id, unit(id).power or 0) end
function UnitPowerMax(id) return maybe(id, unit(id).powerMax or 0) end
function UnitPowerPercent(id) return maybe(id, (unit(id).powerMax or 0) > 0 and unit(id).power / unit(id).powerMax * 100 or 0) end
local POWERS = { MANA = 0, RAGE = 1, FOCUS = 2, ENERGY = 3 }
function UnitPowerType(id) local token = unit(id) and unit(id).powerType or "MANA"; return POWERS[token], token end
function UnitName(id) if unit(id) then return maybe(id, unit(id).name) end end
function UnitClass(id) local class = unit(id) and unit(id).class or "WARRIOR"; return maybe(id, class), maybe(id, class) end
function UnitLevel(id) return unit(id).level or 60 end
UnitEffectiveLevel = UnitLevel
function UnitIsPlayer(id) return unit(id) and unit(id).player or false end
function UnitIsConnected(id) return not unit(id).offline end
function UnitIsDeadOrGhost(id) return unit(id).health == 0 end
function UnitIsGhost() return false end
function UnitCanAttack(_, id) return unit(id) and unit(id).enemy or false end
function UnitIsFriend(_, id) return not unit(id).enemy end
function UnitReaction(id) return unit(id).enemy and 2 or 5 end
function UnitIsTapDenied(id) return unit(id).tapped or false end
function UnitClassification(id) return unit(id).rank or "normal" end
function UnitAffectingCombat() return game.fighting end
function UnitIsUnit(a, b) return hide(unit(a) ~= nil and unit(a) == unit(b)) end
function UnitInRange(id) return hide(not unit(id).far), hide(true) end
function UnitIsGroupLeader(id) return maybe(id, unit(id) and unit(id).leader or false) end
function UnitThreatSituation(_, id) return maybe(id, unit(id).threat) end
function UnitSex() return 2 end
function GetRaidTargetIndex(id) if unit(id) and unit(id).mark then return hide(unit(id).mark) end end
function GetComboPoints() return hide(game.combo or 0) end
function GetGuildInfo(id) return unit(id).guild end
function UnitCastingInfo(id) local c = unit(id) and unit(id).cast; if c then return maybe(id, c.name), "", 136, 0, 0, false, "", maybe(id, c.locked or false) end end
function UnitChannelInfo() end
local function duration(c) return { whole = c.whole, left = c.left, GetRemainingDuration = function(self) return hide(self.left) end } end
function UnitCastingDuration(id) return duration(unit(id).cast) end
function UnitChannelDuration(id) return duration(unit(id).cast) end
function BreakUpLargeNumbers(value)
	local text = tostring(math.floor(open(value))):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return issecretvalue(value) and hide(text) or text
end
function SetPortraitTexture(texture, id) assert(texture._.kind == "Texture" and unit(id)); texture:SetTexture("Interface\\Icons\\Face") end
function UnitXP() return game.xp or 380 end
function UnitXPMax() return 1000 end
function GetXPExhaustion() return game.rested end
function IsResting() return game.resting or false end
function HasNewMail() return game.mail or false end
function GetMinimapZoneText() return "Valley of Strength" end
function GameTime_GetTime() return "20:14" end
function GetText(key) return key end
function ToggleTimeManager() end
function GameTooltip_SetDefaultAnchor() end
GameRulesUtil = { IsPlayerAtEffectiveMaxLevel = function() return game.maxLevel or false end }
C_Reputation = { GetWatchedFactionData = function() return game.faction end }
C_AddOns = { GetAddOnMetadata = function(name, field) return game.toc[name] and game.toc[name][field] end }
C_ClassColor = { GetClassColor = function() return CreateColor(0.6, 0.5, 0.3) end }
C_Map = { GetBestMapForUnit = function() return 85 end, GetPlayerMapPosition = function() return { GetXY = function() return 0.51, 0.7 end } end }
C_TooltipInfo = { GetUnit = function(id) return { lines = { { leftText = "" }, { leftText = unit(id).role or "Level 60" } } } end }
C_CurveUtil = { CreateColorCurve = function()
	return { points = {}, SetType = noop, AddPoint = function(self, x, c) table.insert(self.points, { x, c }) end, Evaluate = function(self, x)
		for i = #self.points, 1, -1 do
			if x >= self.points[i][1] then
				local c = self.points[i][2]
				return CreateColor(hide(c.r), hide(c.g), hide(c.b))
			end
		end
	end }
end }
CurveConstants = { ScaleTo100 = {} }
AuraContainerItemEnchantmentSlot = { MainHand = 1, OffHand = 2 }
Enum = {
	BagIndex = { Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7, CharacterBankTab_3 = 8,
		CharacterBankTab_4 = 9, CharacterBankTab_5 = 10, CharacterBankTab_6 = 11, CharacterBankTab_7 = 12, CharacterBankTab_8 = 13, CharacterBankTab_9 = 14 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 }, StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	LuaCurveType = { Linear = 0 }, PowerType = { Energy = 3 }, CustomAuraButtonDispelTypeTextureStyle = { PreserveAsset = 3 },
}
Constants = { ChatFrameConstants = { MaxChatWindows = 10 } }
LEVEL, HAVE_MAIL = "Level", "You have new mail"
SlashCmdList, UISpecialFrames, ClickCastFrames = {}, {}, nil

C_NamePlate = {
	GetNamePlateForUnit = function(id)
		for _, base in ipairs(game.plates) do
			if base.unitToken and unit(base.unitToken) == unit(id) then return base end
		end
	end,
	GetNamePlates = function() return game.plates end,
}
game.plates = {}
function game.plate(id, x, y)
	local base = CreateFrame("Frame", nil, WorldFrame)
	base:SetSize(110, 45)
	base:SetPoint("CENTER", UIParent, "CENTER", x, y)
	base.unitToken = id
	base.UnitFrame = CreateFrame("Button", nil, base)
	base.UnitFrame.selectionHighlight = base.UnitFrame:CreateTexture()
	table.insert(game.plates, base)
	game.fire("NAME_PLATE_UNIT_ADDED", id)
	return base
end

-- The game's own frames ---------------------------------------------------------------------------------------------

UIParent = new("Frame", nil, "UIParent")
WorldFrame = new("Frame", nil, "WorldFrame")
GameTooltip = new("GameTooltip", UIParent, "GameTooltip")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) game.said = text end }
local function texture(parent, name) local t = parent:CreateTexture(); if name then _G[name] = t end return t end

game.actions = {}
C_ActionBar = {
	HasAction = function(action) return game.actions[action] ~= nil end,
	IsUsableAction = function(action) local a = game.actions[action]; return a and a.usable ~= false or false, a and a.noPower or false end,
	GetActionCooldown = function(action) return game.actions[action] and { isActive = game.actions[action].cooling or false, isOnGCD = false } or nil end,
}
local function actionBar(name, count, first, shown)
	local bar = new("Frame", UIParent, name)
	bar._.shown, bar.actionButtons, bar.shownButtonContainers = shown, {}, {}
	for i = 1, count do
		local container = CreateFrame("Frame", nil, bar)
		container:SetSize(45, 45)
		local button = CreateFrame("Button", name .. "Button" .. i, container, "SecureActionButtonTemplate")
		button:SetAllPoints()
		button.container, button.action = container, first and first + i - 1
		for _, piece in ipairs({ "icon", "NormalTexture", "PushedTexture", "HighlightTexture", "CheckedTexture", "Border", "NewActionTexture", "SpellHighlightTexture", "Flash", "SlotArt", "SlotBackground" }) do
			button[piece] = texture(button)
			button[piece]._.shown = piece == "icon" and first and game.actions[first + i - 1] ~= nil or false
		end
		button.icon:SetTexture("Interface\\Icons\\Any")
		button.HighlightTexture._.layer = "HIGHLIGHT"
		button.IconMask = button:CreateMaskTexture()
		button.HotKey, button.Name, button.Count = button:CreateFontString(), button:CreateFontString(), button:CreateFontString()
		button.HotKey:SetText(({ "1", "2", "3", "4", "S1", "S2", "S3", "S4", "N1", "N2", "N3", "=" })[i])
		for _, piece in ipairs({ "cooldown", "lossOfControlCooldown", "chargeCooldown" }) do
			button[piece] = CreateFrame("Cooldown", nil, button)
		end
		button.UpdateButtonArt, button.UpdateHotkeys = noop, noop
		button.UpdateUsable = first and noop or nil
		bar.actionButtons[i], bar.shownButtonContainers[i] = button, container
	end
	bar.UpdateGridLayout, bar.UpdateShownButtons, bar.UpdateSystemSettingIconSize = noop, noop, noop
	return bar
end
function ActionButton_UpdateRangeIndicator() end

function game.build()
	for i, bar in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }) do
		actionBar(bar, 12, i * 12 - 11, i <= 4)
	end
	actionBar("PetActionBar", 10, nil, false)
	actionBar("StanceBar", 3, nil, true)
	local main = MainActionBar
	main.UpdateDividers, main.BorderArt, main.EndCaps = noop, texture(main), CreateFrame("Frame", nil, main)
	main.ActionBarPageNumber = CreateFrame("Frame", nil, main)
	main.ActionBarPageNumber.UpButton, main.ActionBarPageNumber.DownButton = CreateFrame("Button"), CreateFrame("Button")
	local pool = { EnumerateActive = function() return pairs({}) end }
	main.HorizontalDividersPool, main.VerticalDividersPool = pool, pool

	for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame", "CompactPartyFrame", "ComboFrame", "BuffFrame", "DebuffFrame",
		"PlayerCastingBarFrame", "PetCastingBarFrame", "QuickJoinToastButton", "StatusTrackingBarManager", "MinimapCluster", "MicroMenuContainer", "BagsBar" }) do
		new("Frame", UIParent, name)
	end
	MicroMenuContainer:SetSize(290, 34)
	MicroMenuContainer:SetPoint("BOTTOMRIGHT", -30, 30)
	BagsBar:SetSize(200, 40)
	BagsBar:SetPoint("BOTTOMRIGHT", -30, 80)
	local map = new("Minimap", MinimapCluster, "Minimap")
	for _, name in ipairs({ "ZoomIn", "ZoomOut", "ZoomHitArea" }) do
		map[name] = CreateFrame("Button", nil, map)
	end
	new("Frame", map, "MinimapBackdrop")
	new("Button", MinimapCluster, "GameTimeFrame"):SetSize(20, 20)
	new("Button", map, "AddonCompartmentFrame"):SetSize(20, 20)
	MinimapCluster.Tracking = { Button = CreateFrame("Button", nil, MinimapCluster) }
	MinimapCluster.UpdateMinimapConfig = noop

	CHAT_FRAME_TEXTURES = { "Background", "TopTexture" }
	for i = 1, Constants.ChatFrameConstants.MaxChatWindows do
		local name = "ChatFrame" .. i
		local chat, tab, box = new("Frame", UIParent, name), new("Button", UIParent, name .. "Tab"), new("EditBox", nil, name .. "EditBox")
		box._.parent, chat._.shown, box._.shown, tab._.shown = chat, i == 1, false, i <= 2
		chat.editBox, chat.buttonFrame, chat.AddMessage = box, CreateFrame("Frame", nil, chat), noop
		chat.GetID, tab.GetID = function() return i end, function() return i end
		texture(chat, name .. "Background")
		texture(chat, name .. "TopTexture")
		for _, piece in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
			texture(box, name .. "EditBox" .. piece)
		end
		tab._.label = tab:CreateFontString()
		tab._.label:SetPoint("CENTER")
		tab._.label:SetText(({ "General", "Trade" })[i] or "")
		for _, piece in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight", "glow" }) do
			tab[piece] = texture(tab)
		end
		tab.glow._.shown = i == 2
		tab:SetSize(70, 28)
		tab:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", (i - 1) * 70, 0)
		if i == 1 then
			for _, method in ipairs({ "ApplySystemAnchor", "UpdateSystemSettingWidth", "UpdateSystemSettingHeight" }) do
				chat[method] = noop
			end
		end
	end
	SELECTED_CHAT_FRAME = ChatFrame1
	function FCFTab_UpdateColors() end
end

-- Items: { [id] = { name, quality, texture } }. Those that aren't there are not known to the game yet.
game.items = {}
C_Item = {
	GetItemInfo = function(item)
		local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
		for each, info in pairs(game.items) do
			if each == id or info[1] == item then
				return info[1], "|cffffffff|Hitem:" .. each .. "|h[" .. info[1] .. "]|h|r", info[2], 1, 1, "", "", 20, "", info[3] or "Interface\\Icons\\Any", 1, 4, 0
			end
		end
	end,
	RequestLoadItemDataByID = noop,
}
function GetRealmName() return "Forever" end
function GetCursorInfo() if game.held then return "item", game.held, "item:" .. game.held end end
function CursorHasItem() return game.held ~= nil end
function ClearCursor() game.held = nil end
function ReloadUI() game.reloads = (game.reloads or 0) + 1 end

-- Loading an addon ----------------------------------------------------------------------------------------------------

function strtrim(text) return (text:match("^%s*(.-)%s*$")) end
strlower, strupper, strsub, strmatch, gsub, gmatch, format, sort, tinsert, floor = string.lower, string.upper, string.sub, string.match, string.gsub, string.gmatch, string.format,
	table.sort, table.insert, math.floor

-- Runs an addon's files in the order of its .toc, and tells it that it has loaded. Gives back its own table.
function game.load(folder, path)
	if not game.built then
		game.built = true
		game.build()
	end
	local toc, files = {}, {}
	game.folders[folder], game.toc[folder] = path, toc
	for line in assert(io.open(path .. "/" .. folder .. ".toc")):lines() do
		local field, value = line:match("^## ([%w-]+): (.*)")
		if field then
			toc[field] = value
		elseif line:match("%S") then
			table.insert(files, (line:gsub("\\", "/")))
		end
	end
	for needed in (toc.Dependencies or ""):gmatch("[^%s,]+") do
		assert(game.folders[needed], folder .. " needs " .. needed .. ", which isn't there")
	end
	local own = {}
	for _, file in ipairs(files) do
		assert(loadfile(path .. "/" .. file))(folder, own)
	end
	game.UI = own
	game.fire("ADDON_LOADED", folder)
	return own
end
function game.login()
	game.fire("PLAYER_LOGIN")
	game.fire("PLAYER_ENTERING_WORLD")
	game.tick(1)
end
function game.fight(on)
	if on then
		game.fire("PLAYER_REGEN_DISABLED")
		game.fighting = true
	else
		game.fighting = false
		game.fire("PLAYER_REGEN_ENABLED")
	end
	game.tick(0.5)
end

return game
