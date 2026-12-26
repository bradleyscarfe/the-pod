--[[
NavItem: a line of the menu at the left of a window (Window's `rail`): 40 tall, an icon and a word.

	local item = Widget.NavItem:New(window.rail, "Automation", "automation", function() ... end)
	-- the icon: its name, a function(texture) that sets it (and returns true when it has
	-- colours of its own), or nil for only the word
	item:SetSelected(true)
]]

local _, Pod = ...
local type = type
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local NavItem = Widget.Register("NavItem")
NavItem.frameType = "Button"

local HEIGHT, PAD, GAP = 40, Widget.SPACE.s12, Widget.SPACE.s8

local function Apply(self, colors)
	Widget.PaintSlices(self.fill, colors.fill)
	Widget.SetTextColor(self.label, colors.content)
	if self.icon and not self.ownColors then
		Widget.SetColor(self.icon, colors.content)
	end
end

function NavItem:Paint()
	local content = self.selected and COLORS.onSecondaryContainer or COLORS.onSurfaceVariant
	local fill = self.selected and COLORS.secondaryContainer or COLORS.surface
	Widget.FadeColors(self, { content = content, fill = Widget.Lit(fill, content, Widget.StateAmount(self)) }, Apply)
end

function NavItem:Init(label, icon, onClick)
	self:SetHeight(HEIGHT)
	self.fill = Widget.AddRound(self, "BACKGROUND", 0, Widget.RADIUS.button)
	if icon then
		self.icon = Widget.CreateIcon(self, type(icon) == "string" and icon or nil)
		self.icon:SetPoint("LEFT", PAD, 0)
		if type(icon) == "function" then
			self.ownColors = icon(self.icon)
			if self.ownColors then
				Widget.SetColor(self.icon, COLORS.white)
			end
		end
	end
	self.label = Widget.CreateText(self, "ThePodFontLabel")
	self.label:SetPoint("LEFT", PAD + (icon and Widget.ICON_SIZE + GAP or 0), 0)
	self.label:SetPoint("RIGHT", -Widget.SPACE.s4, 0)
	self.label:SetText(label)
	self:SetScript("OnClick", onClick)
	Widget.PaintOnStateChange(self)
	self:Paint()
end

function NavItem:SetSelected(selected)
	self.selected = selected and true or false
	self:Paint()
end
