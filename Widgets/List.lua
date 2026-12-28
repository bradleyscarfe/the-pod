--[[
List: a long list that scrolls. Its lines are made once and filled again as it scrolls, so it can have thousands. Table.lua
builds on it.

	local list = Widget.List:New(parent, {
		width = 400, height = 300, rowHeight = 36,
		createRow = function(row) ... end,         -- once per line (a Button): add its parts
		updateRow = function(row, entry) ... end,  -- each time it shows another entry (row.entry)
		-- optional:
		rowGap = 2,         -- between lines
		top = 32,           -- room kept over them
		under = 16,         -- room under the last one, once scrolled to the end
		headings = true,    -- some entries are headings (below)
		overItems = true,   -- the headings line up with items of 16 in (Fold.lua)
		groupGap = 16,      -- between one group and the next one's heading; 8 when nil
		onHeading = function(heading, entry) ... end,   -- each time a heading shows another entry (heading.entry)
		step = 3,           -- entries one turn of the mouse wheel scrolls
		leastRow = 44,      -- when some entries are lower than rowHeight: the lowest, with the gap over it
	})
	list:SetEntries(entries, "Nothing here", "A hint")   list.offset = 0   list:Update()
	list:SetEntries(entries, "Nothing here", "A hint", "mail")   -- and an icon over it, with the hint in the small font
	list:SetRoom(300)                                            -- another height for the whole list

With no entries it says so (the title and the hint given to SetEntries).

An entry can have a height of its own (entry.height) and its own gap over it (entry.gap).

Entries are plain tables, in order. A heading is { header = true, key = "log", title = "In your quest log", note = "3" }: a
click folds the entries under it (list.collapsed[key], or the title when it has no key). They fade, and what is under them
slides up. Each group is a card: round at its top and its bottom, 8 from the next. value = "12s 4c": what the group comes
to, at the right of its heading.
]]

local _, Pod = ...
local ipairs, ceil, min, max, wipe = ipairs, math.ceil, math.min, math.max, wipe
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Anim = Pod.Anim
local List = Widget.Register("List")

local HEADING, HEADING_GAP, GROUP_GAP = Widget.FOLD_HEIGHT, Widget.SPACE.s2, Widget.SPACE.s8

local function FoldKey(entry)
	return entry.key or entry.title
end

---------------------------------------------------------------------------------------------------------------------
-- Headings
---------------------------------------------------------------------------------------------------------------------

local function OnHeadingClick(heading)
	local list, entry = heading.list, heading.entry
	local key = FoldKey(entry)
	local closing = not list.collapsed[key]
	list.collapsed[key] = closing or nil
	-- it folds (or opens) over Anim.MOVE: its lines fade and what is under them slides up (or down)
	Anim.Stop(list, "fold")
	list.fold = { key = key, p = closing and 0 or 1 }
	list:SetEntries(list.entries)
	Anim.Tween(list, "fold", Anim.MOVE, function(_, t)
		list.fold.p = closing and t or 1 - t
		list:Update()
	end, nil, function()
		list.fold = nil
		list:SetEntries(list.entries)
	end)
end

local function CreateHeading(list)
	local heading = Widget.CreateFold(list.body, OnHeadingClick, list.opts.overItems)
	heading.list = list
	return heading
end

-- As many of a kind as can show at once in the list's room, each `least` tall at least.
local function Fill(list, frames, least, create)
	for i = #frames + 1, ceil(list.room / least) + 1 do
		local frame = create(list, i)
		frame:SetWidth(list.opts.width)
		frame:Hide()
		frames[i] = frame
	end
end

local function CreateRow(list, i)
	local row = CreateFrame("Button", nil, list.body)
	row:SetHeight(list.opts.rowHeight)
	row:SetWidth(list.opts.width)
	list.opts.createRow(row, i)
	return row
end

---------------------------------------------------------------------------------------------------------------------

function List:Init(opts)
	self.opts = opts
	self.rowGap = opts.rowGap or HEADING_GAP
	self.room = opts.height - (opts.top or 0)
	self:SetSize(opts.width, opts.height)
	self.offset, self.entries, self.visible, self.collapsed = 0, {}, {}, {}
	-- the lines are cut off where the list ends
	self.body = CreateFrame("Frame", nil, self)
	self.body:SetPoint("TOPLEFT", 0, -(opts.top or 0))
	self.body:SetSize(opts.width, self.room)
	self.body:SetClipsChildren(true)
	self.rows, self.headings = {}, {}
	self:FillRoom()
	self.empty = Widget.CreateEmpty(self, opts.width)
	self.empty:SetPoint("TOP", self.body, "TOP")
	self.bar = Widget.CreateScrollBar(self.body, nil, self)
	self:EnableMouseWheel(true)
	self:SetScript("OnMouseWheel", function(_, delta)
		self.offset = min(max(self.offset - delta * (opts.step or 3), 0), self:MaxOffset())
		self:Update()
	end)
end

function List:FillRoom()
	Fill(self, self.rows, self.opts.leastRow or self.opts.rowHeight + self.rowGap, CreateRow)
	if self.opts.headings then
		Fill(self, self.headings, HEADING, CreateHeading)
	end
end

function List:SetRoom(height)
	if height == self:GetHeight() then
		return
	end
	self.room = height - (self.opts.top or 0)
	self:SetHeight(height)
	self.body:SetHeight(self.room)
	self:FillRoom()
	self.offset = min(self.offset, self:MaxOffset())
	self:Update()
end

-- The space above an entry (prev: the entry above it, nil for the top one).
local function Gap(list, entry, prev)
	return not prev and 0 or entry.gap or entry.header and (list.opts.groupGap or GROUP_GAP) or prev.header and HEADING_GAP or list.rowGap
end

local function Height(list, entry)
	return entry.header and HEADING or entry.height or list.opts.rowHeight
end

-- The entries not hidden under a folded heading, in order.
local function Unfolded(list)
	local shown, folded = wipe(list.visible), false
	for _, entry in ipairs(list.entries) do
		if entry.header then
			local key = FoldKey(entry)
			-- a group folding or opening keeps its lines until the animation ends
			folded = list.collapsed[key] and not (list.fold and list.fold.key == key)
			shown[#shown + 1] = entry
		elseif not folded then
			shown[#shown + 1] = entry
		end
	end
end

-- The first entry that still lets the last one show.
function List:MaxOffset()
	local shown, used, room = self.visible, 0, self.room
	for i = #shown, 1, -1 do
		used = used + Height(self, shown[i])
		if used > room then
			return i
		end
		if i == #shown then -- there is something to scroll, or the room under the last one isn't needed
			local all = 0
			for at, entry in ipairs(shown) do
				all = all + Gap(self, entry, shown[at - 1]) + Height(self, entry)
				if all > room then -- it scrolls: how much longer it is doesn't matter
					break
				end
			end
			if all <= room then
				return 0
			end
			used = used + (self.opts.under or 0)
		end
		used = used + Gap(self, shown[i], shown[i - 1])
	end
	return 0
end

function List:SetEntries(entries, emptyText, emptyNote, emptyIcon)
	self.entries = entries
	if self.fold then
		self.fold.full = nil
	end
	Unfolded(self)
	self.offset = min(self.offset, self:MaxOffset())
	if emptyText then
		self.empty:SetText(emptyText, emptyNote, emptyIcon)
	end
	self.empty:SetShown(#entries == 0)
	self:Update()
end

-- How tall the lines of the group that folds are together.
local function FoldHeight(list)
	local shown, current, full = list.visible, nil, 0
	for i, entry in ipairs(shown) do
		if entry.header then
			current = FoldKey(entry)
		elseif current == list.fold.key then
			full = full + Gap(list, entry, shown[i - 1]) + Height(list, entry)
		end
	end
	return full
end

function List:Update()
	local opts, shown, room = self.opts, self.visible, self.room
	local y, rowCount, headingCount = 0, 0, 0
	-- a folding group (self.fold): its lines show only above the cut, which moves up as p goes from 0 (open) to 1
	local fold, group, foldStart, foldY = self.fold, nil, nil, nil
	if fold and not fold.full then -- once for the whole animation, unless the entries change under it
		fold.full = FoldHeight(self)
	end
	for i = self.offset + 1, #shown do
		local entry = shown[i]
		if entry.header then
			group = FoldKey(entry)
		end
		local height = Height(self, entry)
		local gap = i > self.offset + 1 and Gap(self, entry, shown[i - 1]) or 0
		local folding = fold and not entry.header and group == fold.key
		if folding then
			if not foldStart then
				foldStart, foldY = y, y
			end
		else
			foldStart = nil
		end
		local top = (folding and foldY or y) + gap
		local cut = folding and foldStart + fold.full * (1 - fold.p)
		local hidden = folding and top + height > cut + 0.5
		if not hidden and top >= room then
			break
		end
		if folding then
			foldY = top + height
			y = cut -- what is under the group slides with the cut
		else
			y = top + height
		end
		local alone = not shown[i + 1] or shown[i + 1].header -- the last of its group
		local frame
		if entry.header then
			headingCount = headingCount + 1
			frame = self.headings[headingCount]
			frame.entry = entry
			frame:SetText(entry.title, entry.note, entry.value)
			frame:SetOpen(not self.collapsed[FoldKey(entry)])
			Widget.SetRoundCorners(frame.fill, true, alone)
			if opts.onHeading then
				opts.onHeading(frame, entry)
			end
		elseif not hidden and self.rows[rowCount + 1] then
			rowCount = rowCount + 1
			frame = self.rows[rowCount]
			if frame.entry ~= entry then -- another than it showed: its colours change at once
				Widget.ForgetColors(frame)
			end
			frame.entry = entry
			frame:SetHeight(height)
			opts.updateRow(frame, entry)
			if frame.SetEnds then
				frame:SetEnds(i == 1, alone)
				frame:Paint()
			end
		end
		if frame then
			frame:SetPoint("TOPLEFT", 0, -top)
			frame:SetAlpha(folding and 1 - fold.p or 1)
			frame:Show()
		end
	end
	for i = rowCount + 1, #self.rows do
		self.rows[i].entry = nil
		self.rows[i]:Hide()
	end
	for i = headingCount + 1, #self.headings do
		self.headings[i].entry = nil
		self.headings[i]:Hide()
	end
	self.bar:Update(self.offset, self:MaxOffset(), (rowCount + headingCount) / max(#shown, 1))
end

---------------------------------------------------------------------------------------------------------------------
-- What stands where there is nothing to list
---------------------------------------------------------------------------------------------------------------------

local EMPTY_HEIGHT, EMPTY_WIDTH, EMPTY_GAP = 240, 400, Widget.SPACE.s4
local EMPTY_ICON_GAP = Widget.SPACE.s12

-- icon (optional): over the title, and the note in the small font.
local function SetEmpty(empty, title, note, icon)
	local font = icon and "ThePodFontSmall" or "ThePodFontBody"
	empty.title:SetText(title or "")
	empty.note:SetFontObject(font)
	Widget.SetTextColor(empty.note, COLORS.onSurfaceVariant)
	Widget.Wrap(empty.note, font)
	empty.note:SetText(note or "")
	local over = icon and Widget.LARGE_ICON_SIZE + EMPTY_ICON_GAP or 0
	local y = (EMPTY_HEIGHT - over - 24 - EMPTY_GAP - Widget.TextHeight(empty.note)) / 2
	empty.icon:SetShown(icon ~= nil)
	if icon then
		Widget.SetIcon(empty.icon, icon, true)
		empty.icon:SetPoint("TOP", 0, -y)
	end
	empty.title:ClearAllPoints()
	empty.title:SetPoint("TOP", 0, -(y + over + 4))
end

function Widget.CreateEmpty(parent, width)
	local empty = CreateFrame("Frame", nil, parent)
	empty:SetSize(width, EMPTY_HEIGHT)
	empty.icon = Widget.CreateIcon(empty, nil, Widget.LARGE_ICON_SIZE)
	empty.title = Widget.CreateText(empty, "ThePodFontTitle", "CENTER")
	empty.note = Widget.Wrap(Widget.CreateText(empty, "ThePodFontBody", "CENTER", COLORS.onSurfaceVariant), "ThePodFontBody")
	empty.note:SetWidth(min(width - 2 * Widget.PAD, EMPTY_WIDTH))
	empty.note:SetPoint("TOP", empty.title, "BOTTOM", 0, -(4 + EMPTY_GAP + 3))
	empty.SetText = SetEmpty
	empty:Hide()
	return empty
end
