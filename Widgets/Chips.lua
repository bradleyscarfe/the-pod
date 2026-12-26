--[[
Chips: a few options side by side, one of them chosen.

	local chips = Widget.Chips:New(row, { { value = "dark", text = "Dark" }, { value = "light", text = "Light" } }, function(value) ... end)
	chips:SetValue("dark")   chips.value
	chips:SetOptions(options)              -- others in their place

A click only asks (onPick): the caller sets the value when it is so. chips.items has the buttons, in order; with other
options than it began with, the ones too many are hidden. chips.onRightClick(value, chip), if there is one, runs on a right-click.
]]

local _, Pod = ...
local ipairs, ceil, max = ipairs, math.ceil, math.max
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Chips = Widget.Register("Chips")

local PAD, GAP = Widget.SPACE.s16, Widget.SPACE.s8

local function Apply(chip, colors)
	Widget.PaintSlices(chip.fill, colors.fill)
	Widget.PaintSlices(chip.edge, colors.edge)
	Widget.SetTextColor(chip.label, colors.label)
end

local function Paint(chip)
	local label = chip.selected and COLORS.onSecondaryContainer or COLORS.onSurfaceVariant
	local fill = chip.selected and COLORS.secondaryContainer or Widget.WithAlpha(label, 0)
	Widget.FadeColors(chip, { label = label, fill = Widget.Lit(fill, label, Widget.StateAmount(chip)),
		edge = chip.selected and Widget.WithAlpha(COLORS.outlineVariant, 0) or COLORS.outlineVariant }, Apply)
end

local function OnClick(chip, button)
	local chips = chip.chips
	if button == "RightButton" then
		if chips.onRightClick then
			chips.onRightClick(chip.value, chip)
		end
	elseif not chip.selected then
		chips.onPick(chip.value)
	end
end

local function CreateChip(chips)
	local chip = CreateFrame("Button", nil, chips)
	chip.chips = chips
	chip.fill = Widget.AddRound(chip, "BACKGROUND", 0, Widget.RADIUS.pill)
	chip.edge = Widget.CreateOutline(chip, "BORDER", 0, chip, Widget.RADIUS.pill)
	chip.label = Widget.CreateText(chip, "ThePodFontLabel", "CENTER")
	chip.label:SetPoint("CENTER")
	chip:SetHeight(Widget.CONTROL_HEIGHT)
	chip.Paint = Paint
	Widget.PaintOnStateChange(chip)
	chip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	chip:SetScript("OnClick", OnClick)
	return chip
end

function Chips:Init(options, onPick)
	self.items, self.onPick = {}, onPick
	self:SetHeight(Widget.CONTROL_HEIGHT)
	self:SetOptions(options)
end

function Chips:SetOptions(options)
	local x = 0
	for i, option in ipairs(options) do
		local chip = self.items[i] or CreateChip(self)
		self.items[i] = chip
		chip.value = option.value
		chip.label:SetText(option.text)
		chip:SetWidth(ceil(chip.label:GetStringWidth()) + 2 * PAD)
		chip:SetPoint("LEFT", x, 0)
		chip:Show()
		x = x + chip:GetWidth() + GAP
	end
	for i = #options + 1, #self.items do
		self.items[i]:Hide()
	end
	self:SetWidth(max(x - GAP, 1))
	self:SetValue(self.value)
end

function Chips:SetValue(value)
	self.value = value
	for _, chip in ipairs(self.items) do
		chip.selected = chip.value == value
		chip:Paint()
	end
end
