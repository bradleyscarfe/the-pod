--[[
Fold: a heading of 40 that folds what is under it: a chevron, its name and a small note. The headings of a List are these.

	local fold = Widget.CreateFold(parent, function(fold) ... end)     -- a click on it: the caller folds, and says so:
	fold:SetText("Rares", "3")
	fold:SetText("Rares", "3", "12s 4c")       -- and what they come to, at its right
	fold:SetOpen(false)
	Widget.CreateFold(parent, onClick, true)   -- over items of 16 in, whose pictures and words its own line up with
]]

local _, Pod = ...
local Widget = Pod.Widget
local COLORS = Widget.COLORS

Widget.FOLD_HEIGHT = 40
local PAD, GAP = Widget.SPACE.s12, Widget.SPACE.s8
local ITEMS_PAD, ITEMS_GAP, ITEMS_NOTE_GAP = Widget.PAD, Widget.SPACE.s12, 6

local function Apply(fold, colors)
	Widget.PaintSlices(fold.fill, colors.fill)
end

local function Paint(fold)
	Widget.FadeColors(fold, { fill = Widget.Lit(COLORS.surfaceContainerHighest, COLORS.onSurface, Widget.StateAmount(fold)) }, Apply)
end

local function SetText(fold, title, note, value)
	fold.title:SetText(title)
	fold.note:SetText(note or "")
	if value or fold.value then
		if not fold.value then
			fold.value = Widget.CreateText(fold, "ThePodFontMono", "RIGHT")
			fold.value:SetPoint("RIGHT", -fold.pad, 0)
		end
		fold.value:SetText(value or "")
	end
end

local function SetOpen(fold, open)
	Widget.SetIcon(fold.icon, open and "down" or "right")
end

function Widget.CreateFold(parent, onClick, overItems)
	local gap = overItems and ITEMS_GAP or GAP
	local fold = CreateFrame("Button", nil, parent)
	fold:SetHeight(Widget.FOLD_HEIGHT)
	fold.fill = Widget.AddRound(fold, "BACKGROUND", 0, Widget.RADIUS.list)
	fold.icon = Widget.CreateIcon(fold, "down")
	fold.pad = overItems and ITEMS_PAD or PAD
	fold.icon:SetPoint("LEFT", fold.pad, 0)
	fold.title = Widget.CreateText(fold, "ThePodFontTitle")
	fold.title:SetPoint("LEFT", fold.icon, "RIGHT", gap, 0)
	fold.note = Widget.CreateText(fold, "ThePodFontSmall")
	fold.note:SetPoint("LEFT", fold.title, "RIGHT", overItems and ITEMS_NOTE_GAP or GAP, 0)
	fold.Paint, fold.SetText, fold.SetOpen = Paint, SetText, SetOpen
	Widget.PaintOnStateChange(fold)
	fold:SetScript("OnClick", onClick)
	fold:Paint()
	return fold
end
