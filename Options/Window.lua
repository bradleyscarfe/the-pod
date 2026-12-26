--[[
Window: the one options menu (/pod, and each addon's own command). At the left The Pod's own page and the addons; the one you
are in shows its pages under its name. At the right the page: settings one under another, or what the addon draws there.

A page is made when it is first opened. What its settings are made of (Column.lua) gets from it:

	page.view, page.height       the part of the window that shows it, and how tall that is
	page.Refresh()               shows every saved value again, and lays the page out
	page.Layout()                only lays it out
	page.changed                 what the addon wants to know after a change
]]

local _, Pod = ...
local ipairs, max, min = ipairs, math.max, math.min
local Widget = Pod.Widget
local Options = Pod.Options
local SPACE = Widget.SPACE

local WIDTH, HEIGHT, RAIL = Widget.LARGE_WIDTH, Widget.WINDOW_HEIGHT, 200
local PAGE = WIDTH - RAIL - 2 * (Widget.PAD + Widget.LINE)
local VIEW = HEIGHT - 2 * Widget.LINE - Widget.HEADER_HEIGHT - Widget.PAD
local LINE, LINE_GAP, SECTION_GAP, INDENT = 40, SPACE.s4, SPACE.s12, SPACE.s16
local STEP = 60 -- one turn of the mouse wheel

local window, menu
local current -- the page that shows
local last = {} -- addon -> its page that was open last

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------

-- A page of settings: a column that scrolls in its view.
local function FillSettings(page, view, info)
	page.view, page.height, page.changed = view, VIEW, info.changed
	view:SetClipsChildren(true)
	local column = Options.CreateColumn(view, PAGE, Options.GetSettings(info), page)
	page.column, page.offset = column, 0
	local bar = Widget.CreateScrollBar(view, nil, window.content)
	page.bar = bar
	function page.Layout()
		column:Layout()
		local furthest = max(0, column:GetHeight() + (column:GetHeight() > VIEW and Widget.PAD or 0) - VIEW)
		page.offset = max(0, min(page.offset, furthest))
		column:SetPoint("TOPLEFT", 0, page.offset)
		bar:Update(page.offset, furthest, VIEW / max(column:GetHeight(), 1))
	end
	function page.Refresh()
		column:Refresh()
		page.Layout()
	end
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(_, delta)
		page.offset = page.offset - delta * STEP
		page.Layout()
	end)
end

local function CreatePage(info)
	local page = { info = info }
	local view = CreateFrame("Frame", nil, window.content)
	view:SetPoint("TOPLEFT")
	view:SetSize(PAGE, info.actions and VIEW - Widget.ACTIONS_HEIGHT + Widget.PAD or VIEW)
	page.frame = view
	if info.create then
		page.Refresh = info.refresh or function() end
		info.create(view, PAGE, view:GetHeight() - (info.actions and Widget.PAD or 0), info.actions and window.actions or nil)
	else
		FillSettings(page, view, info)
	end
	info.page = page
	return page
end

---------------------------------------------------------------------------------------------------------------------
-- The menu at the left
---------------------------------------------------------------------------------------------------------------------

local function PlaceMenu()
	local y = 0
	local function Place(item, x)
		item:ClearAllPoints()
		item:SetPoint("TOPLEFT", x, -y)
		item:SetWidth(RAIL - 2 * Widget.RAIL_PAD - x)
		item:Show()
		y = y + LINE + LINE_GAP
	end
	for _, section in ipairs(menu.sections) do
		local open = current.addon == section.info
		if section.head then
			y = y + SECTION_GAP - LINE_GAP
			Place(section.head, 0)
		end
		for i, item in ipairs(section.items) do
			item:SetSelected(section.info.pages[i] == current)
			if open or not section.head then
				Place(item, section.head and INDENT or 0)
			else
				item:Hide()
			end
		end
	end
	local room = menu:GetHeight()
	menu.last = max(0, y - LINE_GAP - room)
	menu.offset = max(0, min(menu.offset, menu.last))
	menu.lines:SetPoint("TOPLEFT", 0, menu.offset)
	menu.lines:SetHeight(max(1, y))
end

local function CreateSection(info, isOwn)
	local section = { info = info, items = {} }
	if not isOwn then
		section.head = Widget.NavItem:New(menu.lines, info.title, info.logo and function(texture)
			texture:SetTexture(info.logo)
			return not info.tintLogo
		end, function() Options.Open(info.name) end)
	end
	for i, page in ipairs(info.pages) do
		section.items[i] = Widget.NavItem:New(menu.lines, page.title, page.icon, function() Options.Open(info.name, page.key) end)
	end
	return section
end

local function CreateMenu()
	local rail = window.rail
	local top = Widget.LINE + Widget.HEADER_HEIGHT
	local name = Widget.CreateText(rail, "ThePodFontHeadline")
	name:SetPoint("LEFT", rail, "TOPLEFT", Widget.LINE + 2 * SPACE.s12, -(Widget.LINE + Widget.HEADER_HEIGHT / 2))
	name:SetText(Options.own.title)
	menu = CreateFrame("Frame", nil, rail)
	menu:SetPoint("TOPLEFT", Widget.LINE + Widget.RAIL_PAD, -top)
	menu:SetSize(RAIL - 2 * Widget.RAIL_PAD, HEIGHT - top - Widget.LINE - Widget.RAIL_PAD)
	menu:SetClipsChildren(true)
	menu.lines = CreateFrame("Frame", nil, menu)
	menu.lines:SetSize(menu:GetWidth(), 1)
	menu.offset, menu.last = 0, 0
	menu:EnableMouseWheel(true)
	menu:SetScript("OnMouseWheel", function(_, delta)
		menu.offset = menu.offset - delta * (LINE + LINE_GAP)
		PlaceMenu()
	end)
	menu.sections = { CreateSection(Options.own, true) }
	for _, info in ipairs(Pod.GetAddons()) do
		if #info.pages > 0 then
			menu.sections[#menu.sections + 1] = CreateSection(info)
		end
	end
	window.menu = menu
end

---------------------------------------------------------------------------------------------------------------------
-- Opening
---------------------------------------------------------------------------------------------------------------------

local function CreateWindow()
	window = Widget.Window:New(UIParent, { name = "ThePodOptions", width = WIDTH, height = HEIGHT, rail = true, railWidth = RAIL })
	local content = window.content
	window:AddActions()
	-- the settings reach down to the window's edge, the pages with a bottom section end over it
	content:ClearAllPoints()
	content:SetPoint("TOPLEFT", window.left, -(Widget.LINE + Widget.HEADER_HEIGHT + Widget.PAD))
	content:SetSize(PAGE, VIEW)
	CreateMenu()
	window:HookScript("OnShow", Options.Refresh)
	window:HookScript("OnHide", Options.LeaveField)
end

local function Choose(info)
	if current == info then
		return
	end
	Options.LeaveField()
	if current then
		current.page.frame:Hide()
		if current.page.bar then
			current.page.bar:Hide()
		end
	end
	current = info
	if not info.aside then
		last[info.addon] = info
	end
	window.actions.note:SetText("") -- the page's own Refresh writes it
	local frame = (info.page or CreatePage(info)).frame
	window.actions:SetShown(info.actions == true)
	window:SetTitle(info.title)
	frame:Show()
	Pod.Anim.Stop(frame, "fade")
	if window:IsShown() then
		frame:SetAlpha(0)
		Pod.Anim.Fade(frame, 1)
	else
		frame:SetAlpha(1) -- it comes in with the window
	end
	PlaceMenu()
end

-- The page to open: the one named, or else the one of that addon that was open last, or its first.
local function Find(name, key)
	local info = name == Options.own.name and Options.own or Pod.GetAddon(name)
	local page = key and Options.GetPage(info, key) or last[info]
	if not page then
		page = info.pages[1]
		for i = #info.pages, 1, -1 do
			page = not info.pages[i].aside and info.pages[i] or page
		end
	end
	return page
end

function Options.Open(name, key)
	if not window then
		CreateWindow()
	end
	local page = Find(name, key)
	Choose(page)
	if window:IsShown() then
		Options.Refresh()
	end
	window:Show()
	window:Raise() -- over the other windows of its layer that are open
end

function Options.Toggle(name, key)
	if not name and window and window:IsShown() and not window.closing then
		window:Hide()
		return
	elseif not name then
		local page = current or Options.own.pages[1]
		name, key = page.addon.name, page.key
	end
	if window and window:IsShown() and not window.closing and current == Find(name, key) then
		window:Hide()
	else
		Options.Open(name, key)
	end
end

function Options.Refresh()
	if window and window:IsShown() and current then
		current.page.Refresh()
	end
end

function Options.RefreshPage(page)
	if page == current then
		Options.Refresh()
	end
end

-- The name of an item may only be there a moment after it was asked for.
Pod.RegisterEvent("GET_ITEM_INFO_RECEIVED", Pod.Util.Batch(0.3, Options.Refresh, function()
	return window ~= nil and window:IsShown()
end))
