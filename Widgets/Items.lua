--[[
Items: a short list that is all on show: lines 2 apart that together are one round card. Each has words, a small line under
them if you like, and perhaps an icon at the left and a control or a few words at the right.

	local items = Widget.Items:New(parent, width)
	local item = items:Add({ title = "Compass", note = "At the top of the screen.", control = switch, onClick = fn })
	items:Add({ icon = "map", large = true, title = ..., note = ... })    -- 20, or 40 at the top beside the words
	item:SetWords("Duskwood", "67 quests around your level")
	item:SetEnd("Best for you", true)          -- true: not quiet
	items:Add({ picture = true, title = ... })  -- a picture of the game's: item:SetPicture(texture)
	item.tint = color                          -- its title in this colour (an item's quality)
	item:SetWrong("Enter a number")            -- in red, in the place of the note; nil takes it away. Then items:Layout()
	item.selected = true   item:Paint()
	items:Layout()                             -- after showing, hiding or changing some: places them, and sets the height
	Widget.Items:New(parent, width, 2)         -- two side by side, still one card
	items:Add({ picture = 40, title = ... })   -- a picture this big, in a frame: item:SetPicture(texture, color) colours that
	item:SetPicture(nil, nil, "buy")           -- an icon in its place, without a frame

What stands over a list: Widget.CreateTitle(parent), title:SetText("Rares", "3"): its name and a small note, 8 above.
]]

local _, Pod = ...
local ipairs, floor, max = ipairs, math.floor, math.max
local Widget = Pod.Widget
local COLORS = Widget.COLORS
local Items = Widget.Register("Items")

local PAD, PAD_Y, GAP, BETWEEN = Widget.PAD, Widget.SPACE.s8, Widget.SPACE.s12, Widget.SPACE.s2
local LINE = 20 -- a line of words
local PICTURE = 28
local CONTROL = 48 -- at least, with a control

local function PaintContent(item, content, quiet)
	Widget.SetTextColor(item.title, item.tint or content)
	Widget.SetTextColor(item.note, item.wrong and COLORS.error or quiet)
	Widget.SetTextColor(item.side, item.sideLoud and content or quiet)
	if item.icon then
		Widget.SetColor(item.icon, quiet)
	end
end

local function SetWords(item, title, note)
	item.title:SetText(title)
	item.words.note = note
	item.note:SetText(item.wrong or note or "")
	item:PaintContent(Widget.RowColors(item))
end

local function SetWrong(item, wrong)
	item.wrong = wrong
	item:SetWords(item.title:GetText(), item.words.note)
end

local function SetPicture(item, texture, color, icon)
	item.picture:SetTexture(texture or Widget.QUESTION_MARK)
	Widget.CropIcon(item.picture)
	item.picture:SetShown(not icon)
	if icon and not item.icon then
		item.icon = Widget.CreateIcon(item)
		item.icon:SetPoint("CENTER", item.picture)
	end
	if item.icon then
		item.icon:SetShown(icon ~= nil)
		if icon then
			Widget.SetIcon(item.icon, icon)
		end
	end
	if item.edge then
		Widget.PaintSlices(item.edge, not icon and (color or COLORS.outlineVariant) or COLORS.clear)
	end
end

local function SetEnd(item, text, loud)
	item.side:SetText(text or "")
	item.sideLoud = loud
	item:PaintContent(Widget.RowColors(item))
end

function Items:Init(width, columns)
	self:SetSize(width, 1)
	self.items, self.columns = {}, columns or 1
	self.itemWidth = floor((width - (self.columns - 1) * BETWEEN) / self.columns)
end

function Items:Add(opts)
	local item = CreateFrame("Button", nil, self)
	local width = self.itemWidth
	item:SetWidth(width)
	local x, right = PAD, PAD
	if opts.icon then
		local size = opts.large and Widget.LARGE_ICON_SIZE or Widget.ICON_SIZE
		item.icon = Widget.CreateIcon(item, opts.icon, size)
		if opts.large then
			item.icon:SetPoint("TOPLEFT", x, -PAD_Y)
		else
			item.icon:SetPoint("LEFT", x, 0)
		end
		x = x + size + GAP
	end
	if opts.picture then
		item.picture = Widget.CreateTexture(item, "ARTWORK")
		local size = opts.picture == true and PICTURE or opts.picture
		if size ~= PICTURE then
			item.edge = Widget.CreateOutline(item, "ARTWORK", 3, item.picture, Widget.RADIUS.menu)
			Widget.PaintSlices(item.edge, COLORS.outlineVariant)
		end
		item.picture:SetPoint("LEFT", x, 0)
		item.picture:SetSize(size, size)
		x = x + size + GAP
	end
	if opts.control then
		opts.control:SetParent(item)
		opts.control:SetPoint("RIGHT", -PAD, 0)
		right = right + opts.control:GetWidth() + GAP
		item.control = opts.control
	end
	item.side = Widget.CreateText(item, nil, "RIGHT")
	item.side:SetPoint("RIGHT", -right, 0)
	item.words = CreateFrame("Frame", nil, item)
	item.words:SetPoint(opts.large and "TOPLEFT" or "LEFT", x, opts.large and -PAD_Y or 0)
	item.words:SetWidth(width - x - right)
	item.title = Widget.CreateText(item)
	item.title:SetPoint("TOPLEFT", item.words, "TOPLEFT", 0, -3)
	if opts.control or opts.picture then
		item.title:SetWidth(width - x - right) -- cut off before what stands at the right
	end
	item.note = Widget.Wrap(Widget.CreateText(item, "ThePodFontSmall"), "ThePodFontSmall")
	item.note:SetPoint("TOPLEFT", item.words, "TOPLEFT", 0, -(LINE + 2))
	item.note:SetWidth(width - x - right)
	item.least = opts.control and CONTROL or 0
	item.SetWords, item.SetWrong, item.SetEnd, item.SetPicture, item.PaintContent = SetWords, SetWrong, SetEnd, SetPicture, PaintContent
	Widget.MakeRow(item, opts.onClick)
	item:SetWords(opts.title, opts.note)
	self.items[#self.items + 1] = item
	return item
end

-- One of several side by side: what touches another is square, only the corners of the whole card are round.
local function PlaceBeside(self, item, i, count, y)
	local column, left = (i - 1) % self.columns, count - i
	item:SetPoint("TOPLEFT", column * (self.itemWidth + BETWEEN), -y)
	Widget.SetRoundCorners(item.fill, i <= self.columns, left < self.columns, column == 0, column == self.columns - 1 or left == 0)
end

function Items:Layout()
	local shown, y = {}, 0
	for _, item in ipairs(self.items) do
		if item:IsShown() then
			shown[#shown + 1] = item
		end
	end
	for i, item in ipairs(shown) do
		local note = item.note:GetText()
		local words = LINE + (note and note ~= "" and Widget.TextHeight(item.note) or 0)
		item.words:SetHeight(words)
		local picture = item.edge and item.picture:IsShown() and item.picture:GetHeight() or 0
		item:SetHeight(max(words + 2 * PAD_Y, picture + 2 * PAD_Y, item.least))
		item:ClearAllPoints()
		if self.columns > 1 then
			PlaceBeside(self, item, i, #shown, y)
		else
			item:SetPoint("TOPLEFT", 0, -y)
			item:SetEnds(i == 1, i == #shown)
		end
		if i % self.columns == 0 or i == #shown then
			y = y + item:GetHeight() + BETWEEN
		end
	end
	self:SetHeight(max(1, y - BETWEEN))
end

---------------------------------------------------------------------------------------------------------------------
-- What stands over a list
---------------------------------------------------------------------------------------------------------------------

Widget.TITLE_HEIGHT, Widget.TITLE_GAP = 24, Widget.SPACE.s8
Widget.BLOCK_GAP = Widget.SPACE.s16 -- between one list and the next one's title

local function SetTitle(title, text, note)
	title.name:SetText(text)
	title.note:SetText(note or "")
end

function Widget.CreateTitle(parent)
	local title = CreateFrame("Frame", nil, parent)
	title:SetHeight(Widget.TITLE_HEIGHT)
	title.name = Widget.CreateText(title, "ThePodFontTitle")
	title.name:SetPoint("LEFT")
	title.note = Widget.CreateText(title, "ThePodFontSmall")
	title.note:SetPoint("LEFT", title.name, "RIGHT", Widget.SPACE.s8, 0)
	title.SetText = SetTitle
	return title
end
