--[[
Column: settings one under another, as a page of the options menu has them (and the right side of the group editor):
headings, cards of lines with a control each, and the bigger lists (Lists.lua, Groups.lua).

	local column = Options.CreateColumn(parent, width, settings, page)     -- page: see Window.lua
	column:Refresh()                -- shows every saved value, and lays it out
	column:GetHeight()

A block of a column is a frame with Refresh() (shows the values) and Height() (how tall it is now).
Options.Blocks[type](column, setting) makes the block of a type that is not a line in a card.
]]

local _, Pod = ...
local ipairs = ipairs
local Widget = Pod.Widget
local Options = Pod.Options

local Blocks = {}
Options.Blocks = Blocks
Options.FOLD_GAP = Widget.SPACE.s2 -- under a heading that folds; a plain one stands further off

---------------------------------------------------------------------------------------------------------------------
-- The blocks every page has
---------------------------------------------------------------------------------------------------------------------

function Blocks.heading(column, setting)
	local heading
	if setting.fold then
		heading = Widget.CreateFold(column, function(self)
			self.folded = not self.folded
			column.page.Refresh()
		end)
		heading.folded = setting.folded
		heading.gap = Options.FOLD_GAP
		heading.Refresh = function(self) self:SetOpen(not self.folded) end
		heading.Height = function() return Widget.FOLD_HEIGHT end
	else
		heading = Widget.CreateTitle(column)
		heading.gap = Widget.TITLE_GAP
		heading.Refresh = function() end
		heading.Height = function() return Widget.TITLE_HEIGHT end
	end
	heading:SetText(setting.label, setting.note)
	heading.isHeading = true
	return heading
end

-- Lines that together are one round card.
local function CreateCard(column)
	local card = Widget.Items:New(column, column.width)
	card.lines = {}
	card.Refresh = function(self)
		local any = false
		for _, line in ipairs(self.lines) do
			local shown = Options.IsShown(line.setting)
			line:SetShown(shown)
			any = any or shown
			if shown then
				line.Update()
			end
		end
		self.none = not any
		self:Layout()
	end
	card.Height = card.GetHeight
	return card
end

local function AddLine(column, card, setting)
	local function Change(value)
		setting.set(value)
		if setting.changed then
			setting.changed(value)
		end
		if column.page.changed then
			column.page.changed()
		end
		column.page.Refresh()
	end
	local control, update, click = Options.Controls[setting.type](card, setting, Change)
	local line = card:Add({ title = setting.label, note = setting.note, control = control, onClick = click })
	line.setting, line.Update = setting, update
	if control.box then
		control.box.onProblem = function(problem)
			line:SetWrong(problem)
			card:Layout()
			column.page.Layout()
		end
	end
	card.lines[#card.lines + 1] = line
end

---------------------------------------------------------------------------------------------------------------------
-- The column
---------------------------------------------------------------------------------------------------------------------

local function Refresh(column)
	for _, block in ipairs(column.blocks) do
		block.shown = not (block.heading and block.heading.folded) and (block.lines ~= nil or Options.IsShown(block.setting))
		if block.shown then
			block:Refresh()
			block.shown = not block.none
		end
		block:SetShown(block.shown)
	end
	column:Layout()
end

local function Layout(column)
	local y, gap = 0, 0
	for _, block in ipairs(column.blocks) do
		if block.shown then
			y = y + gap
			block:ClearAllPoints()
			block:SetPoint("TOPLEFT", 0, -y)
			block:SetWidth(column.width)
			y = y + block:Height()
			gap = block.gap and not block.folded and block.gap or Widget.BLOCK_GAP
			if block.folded then
				gap = Widget.SPACE.s8 -- folded headings stand together
			end
		end
	end
	column:SetHeight(y > 0 and y or 1)
end

-- What was typed wrong goes: the fields are about to show another thing's values.
local function ForgetProblems(column)
	for _, block in ipairs(column.blocks) do
		for _, line in ipairs(block.lines or {}) do
			if line.control.box then
				line.control.box:SetProblem(nil)
			end
		end
		if block.box then
			block.box:SetProblem(nil)
		end
	end
end

function Options.CreateColumn(parent, width, settings, page)
	local column = CreateFrame("Frame", nil, parent)
	column:SetSize(width, 1)
	column.width, column.page, column.blocks = width, page, {}
	column.Refresh, column.Layout, column.ForgetProblems = Refresh, Layout, ForgetProblems
	local card, heading
	for _, setting in ipairs(settings) do
		if Options.Controls[setting.type] then
			if not card then
				card = CreateCard(column)
				card.heading = heading
				column.blocks[#column.blocks + 1] = card
			end
			AddLine(column, card, setting)
		else
			local block = Blocks[setting.type](column, setting)
			block.setting, card = setting, nil
			if block.isHeading then
				heading = block
			else
				block.heading = not block.ownHeading and heading or nil
			end
			column.blocks[#column.blocks + 1] = block
		end
	end
	return column
end
