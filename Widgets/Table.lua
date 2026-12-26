--[[
Table: a List with columns: their names on top, which sort it when clicked, and lines of 36.

	local list = Widget.Table:New(parent, {
		width = 888, height = 494,
		columns = {
			{ key = "level", title = "Level", width = 56, sort = true },
			{ key = "name", title = "Quest", sort = true },              -- no width: takes what is left
			{ key = "tag", width = 176, right = true },                  -- lined up on the right
			{ key = "price", title = "Price", width = 88, right = true, font = "ThePodFontMono" },   -- of its totals (Body when nil)
		},
		onSort = function(key, down) ... end,      -- a column's name was clicked: sort the entries and set them again
		createRow = function(row) ... end,         -- row.cells[key] are its places, as wide as their columns
		onClick = function(row) ... end,
		...                                        -- and what a List takes: updateRow, headings, under
	})
	list:ShowSort("level", false)                -- which one it is sorted by, and whether from high to low
	list:ShowColumns({ tag = false })            -- without that one (nil: all of them)

A heading's totals = { price = "12s 4c" } stand in the columns: what the group under it comes to.
]]

local _, Pod = ...
local ipairs, pairs = ipairs, pairs
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Table = Widget.Register("Table", "List")

local HEADER, ROW, PAD, GAP = 32, 36, Widget.SPACE.s12, Widget.SPACE.s16

local function CreateCells(parent, columns, create)
	local cells = {}
	for _, column in ipairs(columns) do
		cells[column.key] = create(parent, column)
	end
	return cells
end

-- Puts every cell where its column is. The first and the last have the room at the side of the line in their width.
local function PlaceCells(list, cells)
	local shown, left = {}, list.opts.width
	for _, column in ipairs(list.opts.columns) do
		local on = not list.chosen or list.chosen[column.key] ~= false
		cells[column.key]:SetShown(on)
		if on then
			shown[#shown + 1] = column
			left = left - (column.width or 0)
		end
	end
	left = left - (#shown - 1) * GAP
	local x = 0
	for i, column in ipairs(shown) do
		local cell, wide = cells[column.key], column.width or left
		local before, after = i == 1 and PAD or 0, i == #shown and PAD or 0
		cell:SetPoint("TOPLEFT", x + before, 0)
		cell:SetPoint("BOTTOMLEFT", x + before, 0)
		cell:SetWidth(wide - before - after)
		x = x + wide + GAP
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The names of the columns, and the totals in a heading
---------------------------------------------------------------------------------------------------------------------

local function PaintName(name)
	Widget.SetTextColor(name.text, name.sorted and COLORS.primary or name.hovered and COLORS.onSurface or COLORS.onSurfaceVariant)
	name.icon:SetShown(name.sorted)
end

local function CreateName(list, names, column)
	local name = CreateFrame("Button", nil, names)
	name.text = Widget.CreateText(name, "ThePodFontSmall")
	name.text:SetText(column.title or "")
	name.icon = Widget.CreateIcon(name, "up", nil, COLORS.primary)
	if column.right then
		name.icon:SetPoint("RIGHT")
	else
		name.text:SetPoint("LEFT")
		name.icon:SetPoint("LEFT", name.text, "RIGHT")
	end
	name.right, name.Paint = column.right, PaintName
	name:EnableMouse(column.sort or false)
	if column.sort then
		Widget.PaintOnStateChange(name)
		name:SetScript("OnClick", function()
			list.opts.onSort(column.key, name.sorted and not name.down or false)
		end)
	end
	return name
end

local function CreateTotal(heading, column)
	return Widget.CreateText(heading, column.font, column.right and "RIGHT" or "LEFT")
end

local function ShowTotals(heading, entry)
	local list = heading.list
	if entry.totals and not heading.totals then
		heading.totals = CreateCells(heading, list.opts.columns, CreateTotal)
		PlaceCells(list, heading.totals)
	end
	for key, text in pairs(heading.totals or {}) do
		text:SetText(entry.totals and entry.totals[key] or "")
	end
end

---------------------------------------------------------------------------------------------------------------------

function Table:Init(opts)
	local createRow, onHeading = opts.createRow, opts.onHeading
	opts.top, opts.rowHeight = HEADER, ROW
	opts.createRow = function(row)
		row.cells = CreateCells(row, opts.columns, function(parent)
			return CreateFrame("Frame", nil, parent)
		end)
		PlaceCells(self, row.cells)
		createRow(row)
		Widget.MakeRow(row, opts.onClick)
	end
	opts.onHeading = function(heading, entry)
		ShowTotals(heading, entry)
		if onHeading then
			onHeading(heading, entry)
		end
	end
	Widget.List.Init(self, opts)
	local names = CreateFrame("Frame", nil, self)
	names:SetPoint("TOPLEFT")
	names:SetSize(opts.width, HEADER)
	self.names = CreateCells(names, opts.columns, function(parent, column)
		return CreateName(self, parent, column)
	end)
	PlaceCells(self, self.names)
	self:ShowSort()
end

function Table:ShowSort(key, down)
	for own, name in pairs(self.names) do
		name.sorted, name.down = own == key, down or false
		Widget.SetIcon(name.icon, down and "down" or "up")
		if name.right then
			name.text:ClearAllPoints()
			name.text:SetPoint("RIGHT", name.sorted and -Widget.ICON_SIZE or 0, 0)
		end
		name:Paint()
	end
end

-- shown[key] = false hides a column.
function Table:ShowColumns(shown)
	self.chosen = shown
	PlaceCells(self, self.names)
	for _, row in ipairs(self.rows) do
		PlaceCells(self, row.cells)
	end
	for _, heading in ipairs(self.headings) do
		if heading.totals then
			PlaceCells(self, heading.totals)
		end
	end
	self:Update()
end
