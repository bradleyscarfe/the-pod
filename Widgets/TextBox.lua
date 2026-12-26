--[[
TextBox: a field for one value, checked when the player leaves it (Enter, or a click elsewhere). Escape puts back what was there.

	local box = Widget.TextBox:New(parent, { width = 200, hint = "Character name", kind = "text", onCommit = function(value) ... end })
	box.holder:SetPoint("RIGHT", -16, 0)          -- placed by its field
	box:SetValue("Anna")                          -- shows it, unless the player is typing in the field
	box:AcceptItems()                             -- an item dropped on it puts its link in it

kind: "text" (nil is the same), "number" or "money" (copper; "5g 5s 5c", a plain number is gold).
onCommit(value): value is nil for an empty field. It returns what is wrong, if anything: the field gets a red ring, and
box.problem says it (whoever has the field shows it). box:Read() gives the value and what is wrong without leaving it.
]]

local _, Pod = ...
local floor, tonumber, tostring, strtrim = math.floor, tonumber, tostring, strtrim
local Util, Widget = Pod.Util, Pod.Widget
local COLORS = Widget.COLORS
local TextBox = Widget.Register("TextBox")

local PAD = Widget.SPACE.s12
local COPPER_PER_GOLD = 10000

local READ = {
	text = function(text) return text end,
	number = function(text)
		local number = tonumber(text)
		if not number then
			return nil, "Enter a number"
		end
		return floor(number)
	end,
	money = function(text)
		local gold = tonumber(text)
		local copper = gold and floor(gold * COPPER_PER_GOLD + 0.5) or Util.ParseMoney(text)
		if not copper then
			return nil, "Enter an amount like 5g 5s 5c"
		end
		return copper
	end,
}

function TextBox:MakeFrame(parent, opts)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(opts.width, Widget.CONTROL_HEIGHT)
	local box = CreateFrame("EditBox", nil, holder)
	box.holder = holder
	return box
end

-- The value as text: with coloured coins, or plain for typing in.
local function Write(box, value, plain)
	if value == nil then
		return ""
	end
	return box.kind == "money" and Util.FormatMoney(value, plain) or tostring(value)
end

function TextBox:Init(opts)
	local holder = self.holder
	self.kind, self.onCommit = opts.kind or "text", opts.onCommit
	Widget.AddField(holder)
	holder:PaintField()
	self:SetPoint("TOPLEFT", PAD, 0)
	self:SetPoint("BOTTOMRIGHT", -PAD, 0)
	self:SetFontObject("ThePodFontBody")
	self:SetAutoFocus(false)
	self:SetNumeric(self.kind == "number")
	self.hint = Widget.CreateText(holder, "ThePodFontBody", "LEFT", COLORS.onSurfaceVariant)
	self.hint:SetPoint("LEFT", self, "LEFT")
	self.hint:SetPoint("RIGHT", self, "RIGHT")
	self:SetHint(opts.hint)
	self:SetScript("OnTextChanged", function()
		self.hint:SetShown(self:GetText() == "")
	end)
	self:SetScript("OnEnterPressed", self.ClearFocus)
	self:SetScript("OnEscapePressed", function()
		self.cancelled = true
		self:ClearFocus()
	end)
	self:SetScript("OnEditFocusGained", function()
		if self.kind == "money" and not self.problem then
			self:SetText(Write(self, self.value, true))
		end
		self:HighlightText()
		holder.active = true
		holder:PaintField()
	end)
	self:SetScript("OnEditFocusLost", function()
		holder.active = false
		self:HighlightText(0, 0)
		self:Commit()
	end)
end

function TextBox:SetHint(text)
	self.hint:SetText(text or "")
end

function TextBox:Read()
	local text = strtrim(self:GetText())
	if text == "" then
		return nil
	end
	return READ[self.kind](text)
end

function TextBox:Commit()
	if self.cancelled then
		self.cancelled = nil
		self:SetProblem(nil)
		self:SetText(Write(self, self.value))
		return
	end
	local value, problem = self:Read()
	if not problem then
		local before = self.value
		self.problem = nil
		self:SetValue(value) -- before onCommit, which may show what it made of it
		problem = self.onCommit and self.onCommit(value)
		if problem then
			self.value = before -- what Escape puts back
		end
	end
	self:SetProblem(problem)
end

function TextBox:SetProblem(problem)
	self.problem = problem
	if self.toldProblem ~= problem then
		self.toldProblem = problem
		self.holder.wrong = problem ~= nil
		self.holder:PaintField()
		if self.onProblem then
			self.onProblem(problem)
		end
	end
end

-- Shows a value, unless the player is typing or has to put right what they typed.
function TextBox:SetValue(value)
	if self:HasFocus() or self.problem then
		return
	end
	self.value = value
	self:SetText(Write(self, value))
end

-- Dragging an item onto the field, or a click on it with an item on the cursor. Not a shift-click: in the bags that splits
-- a stack.
local function OnItemDrop(self)
	local kind, _, link = GetCursorInfo()
	if kind == "item" and link then
		self:SetText(link)
		ClearCursor()
		self:SetFocus()
	end
end

function TextBox:AcceptItems()
	self:SetScript("OnReceiveDrag", OnItemDrop)
	self:HookScript("OnMouseDown", function(box)
		if CursorHasItem() then
			OnItemDrop(box)
		end
	end)
end
