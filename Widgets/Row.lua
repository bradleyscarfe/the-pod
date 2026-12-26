--[[
Row: one line of a list or a table, a button on a flat fill. Its corners are round only where nothing touches it. Under the
mouse and pressed it takes a little of its content's colour; the chosen one (row.selected) has colours of its own.

	Widget.MakeRow(row, onClick)               -- onClick nil: it is only to look at
	row.PaintContent = function(row, content, quiet) ... end    -- colours what is on it: the text, and what is quieter
	row:SetEnds(first, last)                   -- whether its top and its bottom are round
	row.selected = true   row:Paint()
	row.OnHover = function(row) ... end        -- when the mouse comes onto it (a tooltip, which goes when it leaves)
	local button = Widget.AddRowButton(row, "close", onClick, "Leave out")   -- an IconButton that shows while the mouse is
	button:SetPoint("RIGHT", -16, 0)                                         -- on the row
	button.unused = true   button.always = true                              -- not for this one; also without the mouse
]]

local _, Pod = ...
local ipairs = ipairs
local Widget = Pod.Widget
local COLORS = Widget.COLORS

local NONE = {}
local BUTTON_LEVEL = 5 -- its buttons stand this many frame levels over a row

local function Apply(self, colors)
	Widget.PaintSlices(self.fill, colors.fill)
	if self.PaintContent then
		self:PaintContent(colors.content, colors.quiet)
	end
end

local function Paint(self)
	for _, button in ipairs(self.buttons or NONE) do
		button:SetShown(not button.unused and (button.always or self.hovered) and true or false)
	end
	local content = self.selected and COLORS.onSecondaryContainer or COLORS.onSurface
	local fill = self.selected and COLORS.secondaryContainer or COLORS.surface
	Widget.FadeColors(self, { fill = Widget.Lit(fill, content, self.clickable and Widget.StateAmount(self) or 0), content = content,
		quiet = self.selected and content or COLORS.onSurfaceVariant }, Apply)
end

local function SetEnds(self, first, last)
	Widget.SetRoundCorners(self.fill, first, last)
end

local function OnEnter(self)
	self.hovered = true
	self:Paint()
	if self.OnHover then
		self:OnHover()
	end
end

local function OnLeave(self)
	if self.buttons and self:IsMouseOver() then
		return -- the mouse went onto one of its buttons
	end
	self.hovered = false
	self:Paint()
	Widget.HideTip()
end

function Widget.MakeRow(row, onClick)
	row.fill = Widget.AddRound(row, "BACKGROUND", 0, Widget.RADIUS.list)
	row.Paint, row.SetEnds, row.clickable = Paint, SetEnds, onClick ~= nil
	Widget.PaintOnStateChange(row)
	row:SetScript("OnEnter", OnEnter)
	row:SetScript("OnLeave", OnLeave)
	row:SetScript("OnClick", onClick)
	row:Paint()
end

local function OnButtonLeave(button)
	local row = button:GetParent()
	if not row:IsMouseOver() then
		OnLeave(row)
	end
end

-- onClick(button): the row is its parent.
function Widget.AddRowButton(row, icon, onClick, tooltip)
	row.buttons = row.buttons or {}
	local button = Widget.IconButton:New(row, icon, onClick, tooltip)
	button:SetFrameLevel(row:GetFrameLevel() + BUTTON_LEVEL)
	button:HookScript("OnLeave", OnButtonLeave)
	button:Hide()
	row.buttons[#row.buttons + 1] = button
	return button
end

-- The colours of a row now, for what is made or changed on it afterwards.
function Widget.RowColors(row)
	local content = row.selected and COLORS.onSecondaryContainer or COLORS.onSurface
	return content, row.selected and content or COLORS.onSurfaceVariant
end
