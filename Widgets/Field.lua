--[[
Field: the look of what takes a choice or text: 32 tall, filled, and with a ring of 2 while it is in use. A Dropdown, an
SearchBox and a TextBox have it.

	Widget.AddField(frame)
	frame.active = true   frame:PaintField()
	frame.wrong = true    frame:PaintField()     -- a red ring: what was typed can't be used
	frame.off = true      frame:PaintField()     -- grey: it can't be used now (its words take Widget.OPACITY.off)
]]

local _, Pod = ...
local Widget = Pod.Widget
local COLORS = Widget.COLORS

local RING = 2

local function Apply(self, colors)
	Widget.PaintSlices(self.ring, colors.ring)
	Widget.PaintSlices(self.fieldFill, colors.fill)
end

local function PaintField(self)
	local fill = COLORS.surfaceContainerHighest
	if self.off then
		fill = Widget.WithAlpha(COLORS.onSurface, Widget.OPACITY.offFill)
		Widget.FadeColors(self, { fill = fill, ring = Widget.WithAlpha(fill, 0) }, Apply)
		return
	end
	if self.clickable then
		fill = Widget.Lit(fill, COLORS.onSurface, Widget.StateAmount(self))
	end
	Widget.FadeColors(self, { fill = fill, ring = self.wrong and COLORS.error or self.active and COLORS.primary or fill }, Apply)
end

function Widget.AddField(frame)
	-- the ring is the fill's own edge: a fill in its colour, and the field 2 in on top of it
	frame.ring = Widget.AddRound(frame, "BACKGROUND", 0, Widget.RADIUS.button)
	frame.fieldFill = Widget.AddRound(frame, "BACKGROUND", 1, Widget.RADIUS.menu, frame, RING)
	frame.PaintField = PaintField
end
