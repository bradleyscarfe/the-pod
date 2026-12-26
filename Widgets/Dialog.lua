--[[
Dialog: one question over everything, the rest of the screen dimmed behind it. Escape, or a click beside it, is Cancel.

	Widget.Ask({ title = "Change to light?", text = "The interface reloads, which takes a moment.", action = "Reload",
		onAccept = function() ... end })
	Widget.Ask({ title = "Add group", input = { hint = "Group name", text = "" }, action = "Add", onAccept = function(text) ... end })
	Widget.Ask({ title = "Buy how many?", input = { kind = "number", text = "5", name = "Quantity", max = 20 }, action = "Buy",
		facts = function(value) return { { "Total", "20c", "ThePodFontMono" } } end, onAccept = function(number) ... end })

With an input it asks for a text: Enter accepts it, and nothing happens for an empty one. The input can also be
	kind = "number" or "money"    what it takes (TextBox.lua); onAccept gets the value, no lower than min and no higher than max
	name = "Quantity"             a word before it
	stepper = true                a small field between one less and one more
facts(value) are lines under it, { name, what it is, font (Body unless given) }: asked for again whenever the value changes.
danger = true: something is lost by it, and its button is red.

A dialog with things of its own in it:

	local dialog = Widget.Dialog:New(UIParent, { name = "ThePodBuyDialog", title = "Buy item", action = "Buy", width = Widget.LARGE_DIALOG,
		onAccept = function(dialog) ... dialog:Close() end })
	dialog.content                -- under its title, over its buttons
	dialog:Open(260)              -- how tall its content is
	dialog.accept   dialog.cancel
]]

local _, Pod = ...
local ipairs, max, min, tostring = ipairs, math.max, math.min, tostring
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Dialog = Widget.Register("Dialog")

Widget.LARGE_DIALOG = 560
local WIDTH, PAD, NAME = 360, Widget.SPACE.s24, "ThePodDialog"
local TITLE, BODY_GAP, BUTTONS_GAP, BUTTON_GAP = 32, Widget.SPACE.s16, Widget.SPACE.s24, Widget.SPACE.s12
local NAME_WIDTH, NAME_GAP, FACT, FACT_GAP = 88, Widget.SPACE.s8, 20, Widget.SPACE.s12
Widget.FORM_NAME, Widget.FORM_X = NAME_WIDTH, NAME_WIDTH + NAME_GAP -- the names before the fields of a form, and where the fields start
local STEPPER_FIELD, STEPPER_GAP = 72, Widget.SPACE.s8

function Dialog:MakeFrame(parent, opts)
	local scrim = CreateFrame("Button", opts.name, parent) -- over the screen: a click on it cancels
	scrim:SetFrameStrata("FULLSCREEN_DIALOG")
	scrim:SetAllPoints(parent)
	Widget.SetFlat(scrim, COLORS.scrim)
	scrim:SetScript("OnClick", scrim.Hide)
	scrim:Hide()
	UISpecialFrames[#UISpecialFrames + 1] = opts.name
	local dialog = CreateFrame("Frame", nil, scrim)
	scrim.dialog, dialog.scrim = dialog, scrim
	return dialog
end

function Dialog:Init(opts)
	self.width = opts.width or WIDTH
	self:SetWidth(self.width)
	self:EnableMouse(true)
	self:SetPoint("CENTER")
	Widget.AddPanel(self, Widget.RADIUS.window, COLORS.surfaceContainer)
	self.title = Widget.Wrap(Widget.CreateText(self, "ThePodFontHeadline"), "ThePodFontHeadline")
	self.title:SetPoint("TOPLEFT", PAD, -(PAD + 4))
	self.title:SetWidth(self.width - 2 * PAD)
	self.title:SetText(opts.title or "")
	self.content = CreateFrame("Frame", nil, self)
	self.content:SetWidth(self.width - 2 * PAD)
	self.accept = Widget.Button:New(self, { label = opts.action or "", kind = "filled", danger = opts.danger, onClick = function()
		opts.onAccept(self)
	end })
	self.accept:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	self.cancel = Widget.Button:New(self, { label = "Cancel", onClick = function() self:Close() end })
	self.cancel:SetPoint("RIGHT", self.accept, "LEFT", -BUTTON_GAP, 0)
end

function Dialog:Open(height)
	local top = PAD + TITLE * max(self.title:GetNumLines(), 1) + BODY_GAP
	self.content:SetPoint("TOPLEFT", PAD, -top)
	self.content:SetHeight(height)
	self:SetHeight(top + height + BUTTONS_GAP + Widget.CONTROL_HEIGHT + PAD)
	self.scrim:Show()
end

function Dialog:Close()
	self.scrim:Hide()
end

---------------------------------------------------------------------------------------------------------------------
-- The one that asks
---------------------------------------------------------------------------------------------------------------------

local dialog

-- What is typed, or nil when it is nothing it can take.
local function Value()
	local input = dialog.asked.input
	local value, problem = dialog.input:Read()
	if value == nil or problem then
		return nil
	end
	if dialog.input.kind ~= "text" then
		value = min(max(value, input.min or value), input.max or value)
	end
	return value
end

local function Accept()
	local asked, value = dialog.asked, nil
	if asked.input then
		value = Value()
		if value == nil then
			return
		end
	end
	dialog:Close()
	asked.onAccept(value)
end

-- Fills the lines under the input, and gives how tall they are.
local function ShowFacts()
	local facts = dialog.asked.facts and dialog.asked.facts(Value()) or {}
	local y = dialog.factsTop
	for i, fact in ipairs(facts) do
		local line = dialog.facts[i]
		if not line then
			line = { name = Widget.CreateText(dialog.content, nil, nil, COLORS.onSurfaceVariant), text = Widget.CreateText(dialog.content) }
			line.name:SetWidth(NAME_WIDTH)
			dialog.facts[i] = line
		end
		line.name:SetPoint("LEFT", dialog.content, "TOPLEFT", 0, -(y + FACT / 2))
		line.text:SetPoint("LEFT", dialog.content, "TOPLEFT", Widget.FORM_X, -(y + FACT / 2))
		line.name:SetText(fact[1])
		line.text:SetFontObject(fact[3] or "ThePodFontBody")
		line.text:SetText(fact[2])
		y = y + FACT + FACT_GAP
	end
	for i, line in ipairs(dialog.facts) do
		line.name:SetShown(i <= #facts)
		line.text:SetShown(i <= #facts)
	end
	return #facts > 0 and y - FACT_GAP or 0
end

local function Step(by)
	return function()
		local input = dialog.asked.input
		dialog.input:SetText(tostring(max((Value() or 0) + by, input.min or 0)))
		dialog.input:SetText(tostring(Value()))
		ShowFacts()
	end
end

local function Create()
	dialog = Widget.Dialog:New(UIParent, { name = NAME, onAccept = Accept })
	local width = WIDTH - 2 * PAD
	dialog.text = Widget.Wrap(Widget.CreateText(dialog.content, "ThePodFontBody", "LEFT", COLORS.onSurfaceVariant), "ThePodFontBody")
	dialog.text:SetPoint("TOPLEFT", 0, -3)
	dialog.text:SetWidth(width)
	dialog.name = Widget.CreateText(dialog.content, nil, nil, COLORS.onSurfaceVariant)
	dialog.name:SetPoint("LEFT", dialog.content, "TOPLEFT", 0, -Widget.CONTROL_HEIGHT / 2)
	dialog.input = Widget.TextBox:New(dialog.content, { width = width, onType = function() ShowFacts() end })
	dialog.input:SetScript("OnEnterPressed", Accept)
	dialog.input:SetScript("OnEscapePressed", function() dialog:Close() end)
	dialog.less = Widget.IconButton:New(dialog.content, "down", Step(-1))
	dialog.less:SetPoint("RIGHT", dialog.input.holder, "LEFT", -STEPPER_GAP, 0)
	dialog.more = Widget.IconButton:New(dialog.content, "up", Step(1))
	dialog.more:SetPoint("LEFT", dialog.input.holder, "RIGHT", STEPPER_GAP, 0)
	dialog.facts = {}
end

-- Puts the input in its place.
local function PlaceInput(input)
	local holder, width = dialog.input.holder, WIDTH - 2 * PAD
	dialog.name:SetText(input.name or "")
	dialog.less:SetShown(input.stepper or false)
	dialog.more:SetShown(input.stepper or false)
	holder:ClearAllPoints()
	if input.stepper then
		holder:SetPoint("TOP")
		holder:SetWidth(STEPPER_FIELD)
	else
		local x = input.name and Widget.FORM_X or 0
		holder:SetPoint("TOPLEFT", x, 0)
		holder:SetWidth(width - x)
	end
	dialog.input.kind = input.kind or "text"
	dialog.input:SetNumeric(input.kind == "number")
	dialog.input:SetHint(input.hint)
	dialog.input:SetText(input.text or "")
end

function Widget.Ask(opts)
	if not dialog then
		Create()
	end
	local input = opts.input
	dialog.asked = opts
	dialog.title:SetText(opts.title)
	dialog.text:SetText(opts.text or "")
	dialog.text:SetShown(not input)
	dialog.name:SetShown(input ~= nil)
	dialog.input.holder:SetShown(input ~= nil)
	dialog.less:SetShown(false)
	dialog.more:SetShown(false)
	dialog.accept:SetDanger(opts.danger)
	dialog.accept:SetLabel(opts.action)
	if input then
		PlaceInput(input)
	end
	dialog.factsTop = Widget.CONTROL_HEIGHT + FACT_GAP
	local facts = ShowFacts()
	dialog:Open(max(input and Widget.CONTROL_HEIGHT or Widget.TextHeight(dialog.text), facts))
	if input then
		dialog.input:SetFocus()
	end
	return dialog.scrim
end
