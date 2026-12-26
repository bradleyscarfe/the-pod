--[[
Slider: a number between two others: what it is now, and a line with a handle on it to drag.

	local slider = Widget.Slider:New(parent, { low = 50, high = 200, step = 5, unit = "%", wheel = true, onChange = function(value) ... end })
	slider:SetValue(100)   slider.value

wheel: the mouse wheel over it changes it too; not on a page that scrolls.
]]

local _, Pod = ...
local floor, max, min = math.floor, math.max, math.min
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Slider = Widget.Register("Slider")

local TRACK, HEIGHT, LINE, HANDLE, GAP = 200, 44, 16, 4, 4
local NUMBER = 56 -- the room for the value

function Slider:Init(opts)
	self.opts = opts
	self:SetSize(NUMBER + TRACK, HEIGHT)
	self.number = Widget.CreateText(self, "ThePodFontMono", "RIGHT")
	self.number:SetPoint("RIGHT", self, "LEFT", NUMBER - Widget.SPACE.s12, 0)
	local track = CreateFrame("Frame", nil, self)
	track:SetPoint("RIGHT")
	track:SetSize(TRACK, HEIGHT)
	track:EnableMouse(true)
	self.track = track
	self.before, self.after = CreateFrame("Frame", nil, track), CreateFrame("Frame", nil, track)
	for _, side in ipairs({ "LEFT", "RIGHT" }) do
		local part = side == "LEFT" and self.before or self.after
		part:SetHeight(LINE)
		part:SetPoint(side)
		local fill = Widget.AddRound(part, "BACKGROUND", 0, LINE / 2)
		Widget.SetRoundCorners(fill, true, true, side == "LEFT", side == "RIGHT") -- its end is round, square at the handle
		Widget.PaintSlices(fill, side == "LEFT" and COLORS.primary or COLORS.secondaryContainer)
	end
	self.handle = Widget.CreateTexture(track, "ARTWORK")
	self.handle:SetSize(HANDLE, HEIGHT)
	Widget.SetColor(self.handle, COLORS.primary)

	local function Point(frame)
		local x = GetCursorPosition() / frame:GetEffectiveScale() - frame:GetLeft() - HANDLE / 2
		self:Take(opts.low + max(0, min(1, x / (TRACK - HANDLE))) * (opts.high - opts.low))
	end
	local function Follow(frame)
		if IsMouseButtonDown("LeftButton") then
			Point(frame)
		else
			frame:SetScript("OnUpdate", nil)
		end
	end
	track:SetScript("OnMouseDown", function(frame)
		Point(frame) -- a quick click is over before the next frame
		frame:SetScript("OnUpdate", Follow)
	end)
	track:SetScript("OnHide", function(frame) frame:SetScript("OnUpdate", nil) end)
	if opts.wheel then
		track:EnableMouseWheel(true)
		track:SetScript("OnMouseWheel", function(_, way)
			self:Take(self.value + way * opts.step)
		end)
	end
	self:SetValue(opts.low)
end

-- The nearest value it can have to the one the player points at.
function Slider:Take(value)
	local opts = self.opts
	value = max(opts.low, min(opts.high, opts.low + floor((value - opts.low) / opts.step + 0.5) * opts.step))
	if value ~= self.value then
		self:SetValue(value)
		opts.onChange(value)
	end
end

function Slider:SetValue(value)
	local opts = self.opts
	self.value = value
	local x = max(0, min(1, (value - opts.low) / (opts.high - opts.low))) * (TRACK - HANDLE)
	local rest = TRACK - HANDLE - x
	self.handle:ClearAllPoints()
	self.handle:SetPoint("LEFT", x, 0)
	-- too short for its round end: gone
	self.before:SetShown(x - GAP >= LINE / 2)
	self.before:SetWidth(max(1, x - GAP))
	self.after:SetShown(rest - GAP >= LINE / 2)
	self.after:SetWidth(max(1, rest - GAP))
	self.number:SetText(value..(opts.unit or ""))
end
