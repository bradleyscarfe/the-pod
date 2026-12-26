--[[
Lists: the lists a page of settings can have (Pages.lua says what each setting has): items, items with a value in groups, and
named texts. Each is under a heading that folds it. Their lines are made once and filled again.
]]

local _, Pod = ...
local ipairs, tostring = ipairs, tostring
local Util, Widget = Pod.Util, Pod.Widget
local Options = Pod.Options
local Blocks = Options.Blocks

local GAP = Widget.SPACE.s8
local NUMBER_WIDTH, MONEY_WIDTH, CHOICE_WIDTH, NAME_WIDTH, TEXT_WIDTH = 88, 160, 200, 160, 400

-- A block with a height of its own, on which things are placed from the top down.
local function CreateBlock(column)
	local block = CreateFrame("Frame", nil, column)
	block:SetSize(column.width, 1)
	block.height = 1
	block.Height = function(self) return self.height end
	block.ownHeading = true
	return block
end

local function Place(frame, block, y)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", block, "TOPLEFT", 0, -y)
	frame:SetWidth(block:GetWidth())
	frame:Show()
end

-- The heading of a block that folds as a whole.
local function AddFold(block, column, label)
	block.fold = Widget.CreateFold(block, function()
		block.folded = not block.folded
		column.page.Refresh()
	end)
	block.fold.label = label
end

---------------------------------------------------------------------------------------------------------------------
-- Items on lines
---------------------------------------------------------------------------------------------------------------------

local function ShowItemTip(line)
	local itemId = line.entry and Util.GetItemId(line.entry.itemKey or line.entry.itemId)
	if itemId then
		GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("item:"..itemId)
		GameTooltip:Show()
	end
end

-- Shows an item on a line of a card: its picture, and its name in the colour of its quality.
local function SetItem(line, entry)
	line.entry = entry
	local item = entry.itemKey or entry.itemId
	local name, _, quality, _, _, _, _, _, _, texture = Util.GetItemInfo(item)
	if item and not name then
		Util.RequestItem(item)
	end
	line.tint = item and Widget.QUALITY_COLORS[entry.quality or quality or 1] or nil
	line:SetPicture(entry.texture or texture, line.tint, entry.icon)
	line:SetWords(entry.name or name or tostring(item or ""))
end

-- The X at the end of a line, and room before it for another control.
local function CreateRemove(card, more, onClick)
	local holder = CreateFrame("Frame", nil, card)
	holder:SetSize(Widget.CONTROL_HEIGHT + (more > 0 and more + GAP or 0), Widget.CONTROL_HEIGHT)
	holder.remove = Widget.IconButton:New(holder, "close", onClick, "Remove")
	holder.remove:SetPoint("RIGHT")
	return holder
end

local function WatchHover(line)
	line.OnHover = ShowItemTip
	line:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Shows the card's first `count` lines, making those that are missing.
local function ShowLines(card, count, make)
	for i = #card.items + 1, count do
		make(i)
	end
	for i, line in ipairs(card.items) do
		line:SetShown(i <= count)
	end
end

function Blocks.itemList(column, setting)
	local block = CreateBlock(column)
	AddFold(block, column, setting.label)
	local bar, box
	if setting.add then
		bar = CreateFrame("Frame", nil, block)
		bar:SetHeight(Widget.CONTROL_HEIGHT)
		local add = Widget.Button:New(bar, { label = "Add", kind = "filled" })
		add:SetPoint("RIGHT")
		box = Widget.TextBox:New(bar, { width = column.width - add:GetWidth() - GAP, hint = setting.hint or "Drag an item here, or type its name or id" })
		box.holder:SetPoint("LEFT")
		box:AcceptItems()
		block.box, block.add = box, add
		add:SetScript("OnClick", function()
			local problem = setting.add(box:GetText())
			box:SetProblem(problem)
			if not problem then
				box:SetText("")
			end
			column.page.Refresh()
		end)
		block.problem = Widget.CreateText(block, "ThePodFontSmall", "LEFT", Widget.COLORS.error)
	end
	local card = Widget.Items:New(block, column.width, setting.columns)
	block.card = card
	local function Make()
		local holder
		holder = CreateRemove(card, 0, function()
			local entry = holder.line.entry
			setting.remove(entry.itemId or entry.itemKey)
			column.page.Refresh()
		end)
		holder.line = card:Add({ title = "", picture = setting.pictures or true, control = holder })
		WatchHover(holder.line)
	end
	block.Refresh = function()
		local entries = setting.get()
		block.fold:SetText(setting.label, tostring(#entries))
		block.fold:SetOpen(not block.folded)
		Place(block.fold, block, 0)
		local y = Widget.FOLD_HEIGHT
		if bar then
			bar:SetShown(not block.folded)
			block.problem:SetShown(not block.folded and box.problem ~= nil)
			if not block.folded then
				Place(bar, block, y + GAP)
				y = y + GAP + Widget.CONTROL_HEIGHT + GAP - Options.FOLD_GAP
				if box.problem then
					block.problem:SetText(box.problem)
					block.problem:ClearAllPoints()
					block.problem:SetPoint("TOPLEFT", Widget.SPACE.s12, -y)
					y = y + 20
				end
			end
		end
		card:SetShown(not block.folded and #entries > 0)
		if not block.folded and #entries > 0 then
			ShowLines(card, #entries, Make)
			for i, entry in ipairs(entries) do
				SetItem(card.items[i], entry)
			end
			card:Layout()
			Place(card, block, y + Options.FOLD_GAP)
			y = y + Options.FOLD_GAP + card:GetHeight()
		end
		block.height = y
	end
	return block
end

---------------------------------------------------------------------------------------------------------------------
-- Items with a value, in groups
---------------------------------------------------------------------------------------------------------------------

function Blocks.itemRows(column, setting)
	local block = CreateBlock(column)
	block.foldedGroups, block.groups = {}, {}

	-- the bar that adds one
	local bar = CreateFrame("Frame", nil, block)
	bar:SetHeight(Widget.CONTROL_HEIGHT)
	local add = Widget.Button:New(bar, { label = "Add", kind = "filled" })
	add:SetPoint("RIGHT")
	local new, choice = setting.newChoice, nil
	choice = Widget.Dropdown:New(bar, { width = CHOICE_WIDTH, maxRows = 8, menuParent = UIParent, options = setting.choices, hint = "Choose", onPick = function() end,
		action = new and { text = new.label, onClick = function()
			Widget.Ask({ title = new.title, input = { hint = new.placeholder }, action = "Add", onAccept = function(text)
				local value = new.add(text)
				column.page.Refresh()
				if value then
					choice:SetValue(value)
				end
			end })
		end } })
	choice:SetPoint("RIGHT", add, "LEFT", -GAP, 0)
	local number = Widget.TextBox:New(bar, { width = NUMBER_WIDTH, hint = "Qty", kind = "number" })
	number.holder:SetPoint("RIGHT", choice, "LEFT", -GAP, 0)
	local box = Widget.TextBox:New(bar, { width = column.width - add:GetWidth() - CHOICE_WIDTH - NUMBER_WIDTH - 3 * GAP, hint = setting.placeholder })
	box.holder:SetPoint("LEFT")
	box:AcceptItems()
	block.problem = Widget.CreateText(block, "ThePodFontSmall", "LEFT", Widget.COLORS.error)
	block.problem:SetPoint("TOPLEFT", Widget.SPACE.s12, -(Widget.CONTROL_HEIGHT + Widget.SPACE.s4))
	block.box, block.number, block.choice, block.add = box, number, choice, add
	add:SetScript("OnClick", function()
		local count = number:Read()
		local problem = count == 0 and "The quantity is at least 1" or setting.add(box:GetText(), choice.value, count or 1)
		box:SetProblem(problem)
		if not problem then
			box:SetText("")
			number:SetText("")
		end
		column.page.Refresh()
	end)

	local function AskRemove(group)
		local remove = group.remove
		Widget.Ask({ title = remove.title, text = remove.text, action = remove.label, danger = true, onAccept = function()
			remove.run()
			column.page.Refresh()
		end })
	end

	-- One group: its heading, with an X if it can go, over the card of its rows.
	local function MakeGroup()
		local part = {}
		part.fold = Widget.CreateFold(block, function()
			block.foldedGroups[part.group.key] = not block.foldedGroups[part.group.key] or nil
			column.page.Refresh()
		end)
		part.remove = Widget.IconButton:New(part.fold, "close", function() AskRemove(part.group) end, "Remove")
		part.remove:SetPoint("RIGHT", -Widget.PAD, 0)
		local card = Widget.Items:New(block, column.width)
		part.card = card
		function part.Make()
			local holder, line
			holder = CreateRemove(card, MONEY_WIDTH, function()
				line.entry.remove()
				column.page.Refresh()
			end)
			local function Commit(value)
				line.entry.set(value or (not line.entry.money and 0 or nil))
				column.page.Refresh()
			end
			holder.number = Widget.TextBox:New(holder, { width = NUMBER_WIDTH, hint = "0", kind = "number", onCommit = Commit })
			holder.money = Widget.TextBox:New(holder, { width = MONEY_WIDTH, hint = "0g 0s 0c", kind = "money", onCommit = Commit })
			line = card:Add({ title = "", picture = setting.pictures or true, control = holder })
			for _, field in ipairs({ holder.number, holder.money }) do
				field.holder:SetPoint("RIGHT", holder.remove, "LEFT", -GAP, 0)
				field.onProblem = function(problem)
					line:SetWrong(problem)
					column.page.Refresh()
				end
			end
			WatchHover(line)
		end
		return part
	end

	block.Refresh = function()
		local options, known = choice:Options(), false
		for _, option in ipairs(options) do
			known = known or option[1] == choice.value
		end
		if not known then
			choice.value = options[1] and options[1][1]
		end
		choice:SetValue(choice.value)
		Place(bar, block, 0)
		local y = Widget.CONTROL_HEIGHT
		block.problem:SetText(box.problem or "")
		if box.problem then
			y = y + 20
		end
		local groups = setting.get()
		for g, group in ipairs(groups) do
			local part = block.groups[g]
			if not part then
				part = MakeGroup()
				block.groups[g] = part
			end
			local open = not block.foldedGroups[group.key]
			part.group = group
			part.fold:SetText(group.title, group.note)
			part.fold:SetOpen(open)
			part.remove:SetShown(group.remove ~= nil)
			y = y + (g == 1 and Widget.BLOCK_GAP or GAP)
			Place(part.fold, block, y)
			y = y + Widget.FOLD_HEIGHT
			part.card:SetShown(open and #group.rows > 0)
			if open and #group.rows > 0 then
				ShowLines(part.card, #group.rows, part.Make)
				for i, entry in ipairs(group.rows) do
					local line = part.card.items[i]
					local holder = line.control
					if line.entry and (line.entry.itemKey ~= entry.itemKey) then -- it shows another item now
						holder.number:SetProblem(nil)
						holder.money:SetProblem(nil)
					end
					SetItem(line, entry)
					holder.number.holder:SetShown(not entry.money)
					holder.money.holder:SetShown(entry.money == true)
					holder[entry.money and "money" or "number"]:SetValue(entry.value or 0)
				end
				part.card:Layout()
				Place(part.card, block, y + Options.FOLD_GAP)
				y = y + Options.FOLD_GAP + part.card:GetHeight()
			end
		end
		for g = #groups + 1, #block.groups do
			block.groups[g].fold:Hide()
			block.groups[g].card:Hide()
		end
		block.height = y
	end
	return block
end

---------------------------------------------------------------------------------------------------------------------
-- Named texts
---------------------------------------------------------------------------------------------------------------------

function Blocks.namedTexts(column, setting)
	local block = CreateBlock(column)
	AddFold(block, column, setting.label)
	local bar = CreateFrame("Frame", nil, block)
	bar:SetHeight(Widget.CONTROL_HEIGHT)
	local add = Widget.Button:New(bar, { label = "Add", kind = "filled" })
	add:SetPoint("RIGHT")
	local name = Widget.TextBox:New(bar, { width = NAME_WIDTH, hint = "Name" })
	name.holder:SetPoint("LEFT")
	local box = Widget.TextBox:New(bar, { width = column.width - NAME_WIDTH - add:GetWidth() - 2 * GAP, hint = setting.hint })
	box.holder:SetPoint("LEFT", name.holder, "RIGHT", GAP, 0)
	block.problem = Widget.CreateText(block, "ThePodFontSmall", "LEFT", Widget.COLORS.error)
	block.problem:SetPoint("TOPLEFT", Widget.SPACE.s12, -(Widget.FOLD_HEIGHT + GAP + Widget.CONTROL_HEIGHT + Widget.SPACE.s4))
	block.name, block.box, block.add = name, box, add
	add:SetScript("OnClick", function()
		local problem = setting.add(name:GetText(), box:GetText())
		box:SetProblem(problem)
		if not problem then
			name:SetText("")
			box:SetText("")
		end
		column.page.Refresh()
	end)
	local card = Widget.Items:New(block, column.width)
	block.card = card
	local function Make()
		local holder, line
		holder = CreateRemove(card, TEXT_WIDTH, function()
			setting.remove(line.entry.name)
			column.page.Refresh()
		end)
		holder.box = Widget.TextBox:New(holder, { width = TEXT_WIDTH, onCommit = function(value)
			local problem = setting.set(line.entry.name, value or "")
			if not problem then
				column.page.Refresh()
			end
			return problem
		end })
		holder.box.holder:SetPoint("RIGHT", holder.remove, "LEFT", -GAP, 0)
		line = card:Add({ title = "", control = holder })
		holder.box.onProblem = function(problem)
			line:SetWrong(problem)
			card:Layout()
			column.page.Refresh()
		end
	end
	block.Refresh = function()
		local entries = setting.get()
		local open = not block.folded
		block.fold:SetText(setting.label, setting.note or tostring(#entries))
		block.fold:SetOpen(open)
		Place(block.fold, block, 0)
		local y = Widget.FOLD_HEIGHT
		bar:SetShown(open)
		block.problem:SetText(open and box.problem or "")
		card:SetShown(open and #entries > 0)
		if open then
			Place(bar, block, y + GAP)
			y = y + GAP + Widget.CONTROL_HEIGHT + (box.problem and 20 or 0)
			if #entries > 0 then
				ShowLines(card, #entries, Make)
				for i, entry in ipairs(entries) do
					local line = card.items[i]
					local own = line.control.box
					if line.entry and line.entry.name ~= entry.name then
						line.entry = entry
						own:SetProblem(nil) -- it shows another one now
					end
					line.entry = entry
					line:SetWords(entry.name)
					own:SetValue(entry.formula or entry.text)
				end
				card:Layout()
				Place(card, block, y + GAP)
				y = y + GAP + card:GetHeight()
			end
		end
		block.height = y
	end
	return block
end
