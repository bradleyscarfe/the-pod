--[[
Pages: the settings of every addon, for the one options menu (Window.lua). An addon registers its pages as it loads; the
menu is built from them and knows none by name.

	MyAddon.AddPage({
		key = "bags", title = "Bags", order = 70,
		icon = "list",                            -- a name in Media/Icons (Widget.SetIcon), or a function(texture) that sets its own
		refreshOn = { "BAGS_CHANGED" },           -- the addon's messages after which the page shows the values again (optional)
		changed = function() end,                 -- after any setting of the page was changed (optional)
		aside = true,                             -- no page of settings: only opens when it is asked for by name (optional)
		settings = { ... },                       -- in the order they show; or a function that gives them, called when the
	})                                            --   page is first opened

A setting has get() and set(value), or store and key when it is only a value in a saved table:

	{ type = "toggle", label = "Auto repair", note = "At every vendor.", get = fn, set = fn }
	{ type = "toggle", label = "Auto repair", store = function() return MyAddonDB end, key = "repair" }

and these if it wants them: note (a line under it), changed(value) (after it was changed), shown() (false: left out now).
The types:

	toggle    a switch
	choice    values = { { value, "Text" }, ... } or a function that gives them; chips = true: side by side, not in a menu
	slider    low, high, step, unit
	text      hint; check(text) returns true, or false and what is wrong (optional). set gets nil for an empty field
	number    hint; set(number or nil)
	money     set(copper or nil)
	button    text (on the button), onClick; no get or set
	heading   what follows is under it. fold = true: a click folds that away; folded = true: it starts so

and for lists, each with a heading of its own that folds:

	itemList  get() returns { { itemId or itemKey, name, texture, quality }, ... }; remove(itemId or itemKey): an X on each;
	          add(text) (optional): a field over them that takes an item; it returns what is wrong, or nil. columns = 2
	          (optional): two side by side
	itemRows  items with a value each, in groups: get() returns { { key, title, note, rows = { { itemKey or texture (or icon) and name,
	          value, money = true, set = function(value) end, remove = function() end } },
	          remove = { title, text, label, run } } } (the group's own X, which asks first). Over them a field, a number and
	          choices(), for add(text, choice, number). newChoice = { label, title, placeholder, add = function(text) end }: a
	          last line in the choices that asks for a name; add returns the choice to pick then
	namedTexts   get() returns { { name, text } }; add(name, text), set(name, text): what is wrong, or nil; remove(name);
	          hint
	groupEditor  named groups at the left, the chosen one's fields and items at the right: Groups.lua

The items of these lists have a small picture; pictures = 40: a bigger one, with an edge in the colour of the item's quality.

A page can also be drawn by the addon itself. It gets a frame, how big it is, and with actions = true the window's bottom
section (Window.lua: AddActions):

	{ key = "quests", title = "Quests", icon = "list", actions = true,
	  create = function(page, width, height, actions) end, refresh = function() end }

	Options.Open("MyAddon", "bags")   Options.Toggle("MyAddon")   Options.Refresh()
	Options.Toggle()     -- open where the player left it, or close it
]]

local _, Pod = ...
local ipairs, sort, type = ipairs, sort, type
local Options = {}
Pod.Options = Options

-- The Pod's own page, over those of the addons.
Options.own = { name = "ThePod", title = "The Pod", pages = {} }

local function ByOrder(a, b)
	if a.order ~= b.order then
		return a.order < b.order
	end
	return a.at < b.at
end

function Options.AddPage(info, page)
	page.addon, page.at, page.order = info, #info.pages + 1, page.order or 100
	info.pages[page.at] = page
	sort(info.pages, ByOrder)
	for _, message in ipairs(page.refreshOn or {}) do
		info.addon.RegisterMessage(message, function() Options.RefreshPage(page) end)
	end
end

function Options.GetPage(info, key)
	for _, page in ipairs(info.pages) do
		if page.key == key then
			return page
		end
	end
end

-- The page's settings, each with a get and a set.
function Options.GetSettings(page)
	local settings = type(page.settings) == "function" and page.settings() or page.settings
	for _, setting in ipairs(settings) do
		if setting.store then
			setting.get = function() return setting.store()[setting.key] end
			setting.set = function(value) setting.store()[setting.key] = value end
		end
	end
	return settings
end

-- What the addons share, on a page of its own. The colours of what is drawn can't change, so another theme needs a reload.
Options.AddPage(Options.own, { key = "general", title = "General", icon = "general", settings = {
	{ type = "choice", label = "Colours", note = "Dark or light, for every window. Reloads the interface.", chips = true,
		values = { { "dark", "Dark" }, { "light", "Light" } }, get = Pod.GetTheme, set = function(theme)
			Pod.Widget.Ask({ title = "Change to "..theme.."?", text = "The interface reloads, which takes a moment.", action = "Reload",
				onAccept = function()
					Pod.SetTheme(theme)
					ReloadUI()
				end })
		end },
	{ type = "toggle", label = "Animations", note = "Windows fade, and lists slide open and closed.", get = Pod.HasMotion, set = Pod.SetMotion },
} })

SLASH_THEPOD1 = "/pod"
SlashCmdList.THEPOD = function()
	Options.Toggle()
end
