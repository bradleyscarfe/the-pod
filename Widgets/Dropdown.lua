--[[
Dropdown: a field that shows what is chosen, and opens a menu to choose from.

	local dropdown = Widget.Dropdown:New(parent, { width = 160, maxRows = 13, onPick = function(value) ... end,
		getItems = function() return { ... } end })      -- what the menu has when it opens (Menu.lua)
	-- side = "BOTTOMRIGHT": the menu's right edge under the field's, for a field at the right of a window
	dropdown:SetText("Stranglethorn Vale", "Here")     -- and a small quiet word after it
	dropdown.menu

With options it does the rest itself, and shows the one that is chosen:

	local dropdown = Widget.Dropdown:New(parent, { width = 200, options = { { "always", "Always" }, ... }, onPick = function(value) ... end })
	-- options: a list, or a function that gives one
	dropdown:SetValue("always")   dropdown.value
	-- menuParent: for a dropdown in something that cuts off what sticks out: the frame its menu is in instead
	-- action = { text = "Add character…", onClick = fn }: a last line, for something else
	dropdown:SetEnabled(false)                          -- there is nothing to choose now: grey
]]

local _, Pod = ...
local ceil, min, ipairs, type = math.ceil, math.min, ipairs, type
local Widget = Pod.Widget
local Dropdown = Widget.Register("Dropdown")
Dropdown.frameType = "Button"

local PAD, GAP = Widget.SPACE.s12, Widget.SPACE.s8

-- The options as lines of the menu.
local function OptionItems(self)
	local opts, items = self.opts, {}
	for _, option in ipairs(self:Options()) do
		items[#items + 1] = { text = option[2], selected = option[1] == self.value, onClick = function()
			self:SetValue(option[1])
			opts.onPick(option[1])
		end }
	end
	if opts.action then
		items[#items + 1] = { separator = true }
		items[#items + 1] = opts.action
	end
	return items
end

local function Paint(self)
	self.off = not self:IsEnabled()
	for _, part in ipairs({ self.label, self.note, self.chevron }) do
		part:SetAlpha(self.off and Widget.OPACITY.off or 1)
	end
	self:PaintField()
end

function Dropdown:Init(opts)
	self.opts = opts
	self:SetSize(opts.width, Widget.CONTROL_HEIGHT)
	Widget.AddField(self)
	self.clickable, self.Paint = true, Paint
	self.chevron = Widget.CreateIcon(self, "down")
	self.chevron:SetPoint("RIGHT", -PAD, 0)
	self.label = Widget.CreateText(self)
	self.label:SetPoint("LEFT", PAD, 0)
	self.label:SetPoint("RIGHT", self.chevron, "LEFT", -GAP, 0)
	self.note = Widget.CreateText(self, "ThePodFontSmall", "LEFT", Widget.COLORS.onSurfaceVariant)
	self.room = opts.width - 2 * PAD - Widget.ICON_SIZE - GAP
	self.menu = Widget.Menu:New(opts.menuParent or self, opts.menuWidth or opts.width, { keep = { self }, maxRows = opts.maxRows })
	self.menu:SetScript("OnShow", function() self:SetActive(true) end)
	self.menu:SetScript("OnHide", function() self:SetActive(false) end)
	Widget.PaintOnStateChange(self)
	self:SetScript("OnClick", function()
		self.menu:Toggle(self, opts.side or "BOTTOMLEFT", opts.getItems and opts.getItems() or OptionItems(self))
	end)
	self:HookScript("OnHide", function() self.menu:Hide() end)
	self:Paint()
end

function Dropdown:SetActive(active)
	self.active = active
	Widget.SetIcon(self.chevron, active and "up" or "down")
	self:Paint()
end

function Dropdown:Options()
	local options = self.opts.options
	return type(options) == "function" and options() or options
end

function Dropdown:SetValue(value)
	self.value = value
	local text
	for _, option in ipairs(self:Options()) do
		if option[1] == value then
			text = option[2]
		end
	end
	self:SetText(text or self.opts.hint or "")
end

function Dropdown:SetText(text, note)
	self.label:SetText(text)
	self.note:SetText(note or "")
	self.note:SetPoint("LEFT", PAD + min(ceil(self.label:GetStringWidth()), self.room) + GAP, 0)
end
