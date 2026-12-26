--[[
Groups: the group editor, a setting that takes the whole page: named groups in a list at the left, with a button under it
that adds one; at the right the chosen group's name, its fields as settings, and its items.

	{ type = "groupEditor",
		groups = function() end,                     -- { { name = ... }, ... }, in order
		create = function(name) end,                 -- returns the group; or nil and what is wrong
		rename = function(group, name) end, delete = function(group) end,
		deleteText = "Its items stay in your bags.", -- said when it asks whether to delete one
		actions = { { label, run = function(group) end, shown = function(group) end }, ... },   -- more buttons beside Rename (optional)
		fields = { ... },                            -- settings as on a page (Pages.lua) with a key each, but no get or set:
		get = function(group, key) end,              --   what was typed for a text, number or formula (nil: the hint shows)
		value = function(group, key) end,            --   what is used, for the others
		set = function(group, key, value) end,       --   a field's shown and changed get the group too
		items = function(group) end, addItem = function(group, text) end, removeItem = function(group, itemKey) end,
		columns = 2, pictures = 40 }                 -- of its items, as an itemList has them (optional)
]]

local _, Pod = ...
local ipairs, max = ipairs, math.max
local Widget = Pod.Widget
local Options = Pod.Options

local LIST_WIDTH, LINE, COLUMN_GAP, GAP = 200, 40, Widget.SPACE.s24, Widget.SPACE.s8
local TYPED = { text = true, number = true }

-- The fields as settings of the group that is chosen.
local function MakeSettings(setting, editor)
	local settings = {}
	for i, field in ipairs(setting.fields) do
		local own = { type = field.type, label = field.label, note = field.note, hint = field.hint, values = field.values, chips = field.chips,
			check = field.check, low = field.low, high = field.high, step = field.step, unit = field.unit, fold = field.type == "heading" }
		own.get = function()
			return (TYPED[field.type] and setting.get or setting.value)(editor.chosen, field.key)
		end
		own.set = function(value) setting.set(editor.chosen, field.key, value) end
		own.shown = field.shown and function() return field.shown(editor.chosen) end
		settings[i] = own
	end
	settings[#settings + 1] = { type = "itemList", label = "Items", columns = setting.columns, pictures = setting.pictures, get = function() return setting.items(editor.chosen) end,
		add = function(text) return setting.addItem(editor.chosen, text) end,
		remove = function(itemKey) setting.removeItem(editor.chosen, itemKey) end }
	return settings
end

function Options.Blocks.groupEditor(column, setting)
	local page = column.page
	local editor = CreateFrame("Frame", nil, column)
	local rightX = LIST_WIDTH + COLUMN_GAP
	local rightWidth = column.width - rightX

	local function Choose(group)
		Options.LeaveField() -- what is being typed belongs to the group before
		if editor.fields then
			editor.fields:ForgetProblems()
		end
		editor.chosen = group
	end

	-- The groups: beside the page, so they stay put while it scrolls.
	local menu = CreateFrame("Frame", nil, page.view)
	menu:SetPoint("TOPLEFT")
	menu:SetSize(LIST_WIDTH, page.height)
	menu:SetFrameLevel(column:GetFrameLevel() + 5)
	editor:HookScript("OnShow", function() menu:Show() end)
	editor:HookScript("OnHide", function() menu:Hide() end)
	local list = Widget.List:New(menu, { width = LIST_WIDTH, height = page.height - Widget.CONTROL_HEIGHT - GAP, rowHeight = LINE,
		createRow = function(row)
			row.name = Widget.CreateText(row)
			row.name:SetPoint("LEFT", Widget.SPACE.s12, 0)
			row.name:SetPoint("RIGHT", -Widget.SPACE.s12, 0)
			row.PaintContent = function(own, content) Widget.SetTextColor(own.name, content) end
			Widget.MakeRow(row, function(own)
				Choose(own.entry)
				page.Refresh()
			end)
		end,
		updateRow = function(row, group)
			row.name:SetText(group.name)
			row.selected = group == editor.chosen
		end })
	list:SetPoint("TOPLEFT")
	local function AskName(title, action, text, onAccept)
		Widget.Ask({ title = title, input = { hint = "Group name", text = text }, action = action, onAccept = onAccept })
	end
	local addGroup = Widget.Button:New(menu, { label = "Add group", icon = "plus", onClick = function()
		AskName("Add group", "Add", nil, function(name)
			local group = setting.create(name)
			if group then
				Choose(group)
			end
			page.Refresh()
		end)
	end })
	addGroup:SetPoint("BOTTOMLEFT")

	-- The chosen one: its name and what can be done with it, over its fields.
	local name = Widget.CreateText(editor, "ThePodFontTitle")
	name:SetPoint("LEFT", editor, "TOPLEFT", rightX, -Widget.CONTROL_HEIGHT / 2)
	local delete = Widget.Button:New(editor, { label = "Delete", onClick = function()
		Widget.Ask({ title = "Delete the group?", text = editor.chosen.name.." and its settings are deleted. "..(setting.deleteText or ""), action = "Delete", danger = true,
			onAccept = function()
				setting.delete(editor.chosen)
				page.Refresh()
			end })
	end })
	delete:SetPoint("TOPRIGHT")
	local rename = Widget.Button:New(editor, { label = "Rename", onClick = function()
		AskName("Rename the group", "Rename", editor.chosen.name, function(text)
			setting.rename(editor.chosen, text)
			page.Refresh()
		end)
	end })
	rename:SetPoint("RIGHT", delete, "LEFT", -Widget.SPACE.s4, 0)
	local buttons = {} -- the addon's own
	-- From the right, as many as show; the name has what is left.
	local function PlaceActions()
		local last = rename
		for i, action in ipairs(setting.actions or {}) do
			local button = buttons[i]
			if not button then
				button = Widget.Button:New(editor, { label = action.label, onClick = function()
					action.run(editor.chosen)
					page.Refresh()
				end })
				buttons[i] = button
			end
			local shown = editor.chosen ~= nil and (not action.shown or action.shown(editor.chosen))
			button:SetShown(shown)
			if shown then
				button:SetPoint("RIGHT", last, "LEFT", -Widget.SPACE.s4, 0)
				last = button
			end
		end
		name:SetPoint("RIGHT", last, "LEFT", -GAP, 0)
	end
	local empty = Widget.CreateEmpty(editor, rightWidth)
	empty:SetPoint("TOPLEFT", rightX, 0)
	empty:SetText("No groups yet", "A group holds items that share their settings.")

	editor.list, editor.addGroup, editor.rename, editor.delete = list, addGroup, rename, delete

	function editor:Refresh()
		local groups, found = setting.groups(), false
		for _, group in ipairs(groups) do
			found = found or group == self.chosen
		end
		if not found then
			Choose(groups[1])
		end
		list:SetEntries(groups)
		list.empty:Hide()
		local any = self.chosen ~= nil
		for _, part in ipairs({ name, rename, delete }) do
			part:SetShown(any)
		end
		empty:SetShown(not any)
		PlaceActions()
		if any then
			name:SetText(self.chosen.name)
			if not self.fields then
				self.fields = Options.CreateColumn(self, rightWidth, MakeSettings(setting, self), page)
				self.fields:SetPoint("TOPLEFT", rightX, -(Widget.CONTROL_HEIGHT + GAP))
			end
		end
		if self.fields then
			self.fields:SetShown(any)
			if any then
				self.fields:Refresh()
			end
		end
	end

	function editor:Height()
		if self.chosen then
			self.fields:Layout()
		end
		return max(page.height, self.chosen and Widget.CONTROL_HEIGHT + GAP + self.fields:GetHeight() or 0)
	end
	return editor
end
