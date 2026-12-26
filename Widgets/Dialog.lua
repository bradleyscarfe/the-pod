--[[
Dialog: one question over everything, the rest of the screen dimmed behind it. Escape, or a click beside it, is Cancel.

	Widget.Ask({ title = "Change to light?", text = "The interface reloads, which takes a moment.", action = "Reload",
		onAccept = function() ... end })
	Widget.Ask({ title = "Add group", input = { hint = "Group name", text = "" }, action = "Add", onAccept = function(text) ... end })

With an input it asks for a text: Enter accepts it, and nothing happens for an empty one.
]]

local _, Pod = ...
local strtrim = strtrim
local Widget = Pod.Widget
local COLORS = Widget.COLORS

local WIDTH, PAD, NAME = 360, Widget.SPACE.s24, "ThePodDialog"
local TITLE, BODY_GAP, BUTTONS_GAP, BUTTON_GAP = 32, Widget.SPACE.s16, Widget.SPACE.s24, Widget.SPACE.s12
local scrim, dialog

local function Accept()
	local text = dialog.asksText and strtrim(dialog.input:GetText()) or nil
	if text == "" then
		return
	end
	scrim:Hide()
	dialog.onAccept(text)
end

local function Create()
	scrim = CreateFrame("Button", NAME, UIParent) -- over the screen: a click on it cancels
	scrim:SetFrameStrata("FULLSCREEN_DIALOG")
	scrim:SetAllPoints(UIParent)
	Widget.SetFlat(scrim, COLORS.scrim)
	scrim:SetScript("OnClick", scrim.Hide)
	scrim:Hide()
	UISpecialFrames[#UISpecialFrames + 1] = NAME
	dialog = CreateFrame("Frame", nil, scrim)
	dialog:EnableMouse(true)
	dialog:SetPoint("CENTER")
	Widget.AddPanel(dialog, Widget.RADIUS.window, COLORS.surfaceContainer)
	dialog.title = Widget.CreateText(dialog, "ThePodFontHeadline")
	dialog.title:SetPoint("TOPLEFT", PAD, -(PAD + 4))
	dialog.title:SetWidth(WIDTH - 2 * PAD)
	dialog.text = Widget.Wrap(Widget.CreateText(dialog, "ThePodFontBody", "LEFT", COLORS.onSurfaceVariant), "ThePodFontBody")
	dialog.text:SetPoint("TOPLEFT", PAD, -(PAD + TITLE + BODY_GAP + 3))
	dialog.text:SetWidth(WIDTH - 2 * PAD)
	dialog.accept = Widget.Button:New(dialog, { label = "", kind = "filled", onClick = function()
		Accept()
	end })
	dialog.accept:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	dialog.cancel = Widget.Button:New(dialog, { label = "Cancel", onClick = function() scrim:Hide() end })
	dialog.cancel:SetPoint("RIGHT", dialog.accept, "LEFT", -BUTTON_GAP, 0)
	dialog.input = Widget.TextBox:New(dialog, { width = WIDTH - 2 * PAD })
	dialog.input.holder:SetPoint("TOPLEFT", PAD, -(PAD + TITLE + BODY_GAP))
	dialog.input:SetScript("OnEnterPressed", Accept)
	dialog.input:SetScript("OnEscapePressed", function() scrim:Hide() end)
	scrim.dialog = dialog
end

function Widget.Ask(opts)
	if not scrim then
		Create()
	end
	dialog.title:SetText(opts.title)
	local input = opts.input
	dialog.asksText = input ~= nil
	dialog.text:SetText(opts.text or "")
	dialog.text:SetShown(not input)
	dialog.input.holder:SetShown(input ~= nil)
	dialog.accept:SetLabel(opts.action)
	dialog.onAccept = opts.onAccept
	dialog:SetSize(WIDTH, 2 * PAD + TITLE + BODY_GAP + (input and Widget.CONTROL_HEIGHT or Widget.TextHeight(dialog.text)) + BUTTONS_GAP
		+ Widget.CONTROL_HEIGHT)
	scrim:Show()
	if input then
		dialog.input:SetHint(input.hint)
		dialog.input:SetText(input.text or "")
		dialog.input:SetFocus()
	end
	return scrim
end
