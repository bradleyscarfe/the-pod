--[[
Tabs: the pages of a window or of a column side by side, a gold line under the one that is open.

	local tabs = Widget.Tabs:New(parent, { { value = "buy", text = "Buy" }, { value = "sell", text = "Sell" } }, function(value) ... end)
	tabs:SetPoint("TOPLEFT")                -- 48 tall over a thin line, and as wide as its tabs: SetWidth makes the line longer
	tabs:SetValue("buy")   tabs.value
	tabs:SetOptions(options)                -- others in their place
	window:AddTabs(options, onPick)         -- in a window's header (Window.lua), as tall as that and without the line

A click only asks (onPick): the caller sets the value when it is so. tabs.items has the buttons, in order; with other
options than it began with, the ones too many are hidden.
]]

local _, Pod = ...
local ipairs, ceil, max = ipairs, math.ceil, math.max
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Tabs = Widget.Register("Tabs")

Widget.TABS_HEIGHT = 48
local PAD, MARK = Widget.SPACE.s12, 3 -- MARK: the line under the open one

local function Apply(tab, colors)
	Widget.SetColor(tab.fill, colors.fill)
	Widget.SetTextColor(tab.label, colors.label)
end

local function Paint(tab)
	local color = tab.selected and COLORS.primary or COLORS.onSurfaceVariant
	tab.mark:SetShown(tab.selected or false)
	Widget.FadeColors(tab, { label = color, fill = Widget.WithAlpha(color, Widget.StateAmount(tab)) }, Apply)
end

local function OnClick(tab)
	if not tab.selected then
		tab:GetParent().onPick(tab.value, tab)
	end
end

local function CreateTab(tabs)
	local tab = CreateFrame("Button", nil, tabs)
	tab.fill = Widget.CreateTexture(tab, "BACKGROUND")
	tab.fill:SetAllPoints()
	tab.label = Widget.CreateText(tab, "ThePodFontLabel", "CENTER")
	tab.label:SetPoint("CENTER")
	tab.mark = Widget.CreateTexture(tab, "ARTWORK")
	tab.mark:SetHeight(MARK)
	tab.mark:SetPoint("BOTTOMLEFT", PAD, 0)
	tab.mark:SetPoint("BOTTOMRIGHT", -PAD, 0)
	Widget.SetColor(tab.mark, COLORS.primary)
	tab.Paint = Paint
	Widget.PaintOnStateChange(tab)
	tab:SetScript("OnClick", OnClick)
	return tab
end

-- height: of the header it is in; nil in a column.
function Tabs:Init(options, onPick, height)
	self.items, self.onPick = {}, onPick
	self:SetHeight(height or Widget.TABS_HEIGHT)
	if not height then
		Widget.Line(self, "BACKGROUND", -1, "BOTTOM")
	end
	self:SetOptions(options)
end

function Tabs:SetOptions(options)
	local x = 0
	for i, option in ipairs(options) do
		local tab = self.items[i] or CreateTab(self)
		self.items[i] = tab
		tab.value, tab.option = option.value, option
		tab.label:SetText(option.text)
		tab:SetSize(ceil(tab.label:GetStringWidth()) + 2 * PAD, self:GetHeight())
		tab:SetPoint("LEFT", x, 0)
		tab:Show()
		x = x + tab:GetWidth()
	end
	for i = #options + 1, #self.items do
		self.items[i]:Hide()
	end
	self:SetWidth(max(x, 1))
	self:SetValue(self.value)
end

function Tabs:SetValue(value)
	self.value = value
	for _, tab in ipairs(self.items) do
		tab.selected = tab.value == value
		tab:Paint()
	end
end
