--[[
Fold: a heading of 40 that folds what is under it: a chevron, its name and a small note. The headings of a List are these.

	local fold = Widget.CreateFold(parent, function(fold) ... end)     -- a click on it: the caller folds, and says so:
	fold:SetText("Rares", "3")
	fold:SetOpen(false)
]]

local _, Pod = ...
local Widget = Pod.Widget
local COLORS = Widget.COLORS

Widget.FOLD_HEIGHT = 40
local PAD, GAP = Widget.SPACE.s12, Widget.SPACE.s8

local function Apply(fold, colors)
	Widget.PaintSlices(fold.fill, colors.fill)
end

local function Paint(fold)
	Widget.FadeColors(fold, { fill = Widget.Lit(COLORS.surfaceContainerHighest, COLORS.onSurface, Widget.StateAmount(fold)) }, Apply)
end

local function SetText(fold, title, note)
	fold.title:SetText(title)
	fold.note:SetText(note or "")
end

local function SetOpen(fold, open)
	Widget.SetIcon(fold.icon, open and "down" or "right")
end

function Widget.CreateFold(parent, onClick)
	local fold = CreateFrame("Button", nil, parent)
	fold:SetHeight(Widget.FOLD_HEIGHT)
	fold.fill = Widget.AddRound(fold, "BACKGROUND", 0, Widget.RADIUS.list)
	fold.icon = Widget.CreateIcon(fold, "down")
	fold.icon:SetPoint("LEFT", PAD, 0)
	fold.title = Widget.CreateText(fold, "ThePodFontTitle")
	fold.title:SetPoint("LEFT", fold.icon, "RIGHT", GAP, 0)
	fold.note = Widget.CreateText(fold, "ThePodFontSmall")
	fold.note:SetPoint("LEFT", fold.title, "RIGHT", GAP, 0)
	fold.Paint, fold.SetText, fold.SetOpen = Paint, SetText, SetOpen
	Widget.PaintOnStateChange(fold)
	fold:SetScript("OnClick", onClick)
	fold:Paint()
	return fold
end
