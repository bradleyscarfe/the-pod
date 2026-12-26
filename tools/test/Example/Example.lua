-- An addon of nothing but settings, one of every type The Pod has: for the tests, and to see how an addon joins.
local FOLDER, Example = ...

ThePod.RegisterAddon(FOLDER, Example, {
	order = 5,
	onLoad = function()
		ExampleDB = ThePod.FillDefaults(ExampleDB or {}, { repair = true, view = "list", size = 100, colour = "b", cap = 5, ignored = { [2447] = true, [765] = true },
			stock = { { itemKey = "i:2447", value = 20 }, { itemKey = "i:765", value = 5 } }, gold = 150000, names = { matcost = "min(a, b)" },
			groups = { { name = "Herbs", items = { "i:2447", "i:765" }, settings = {} }, { name = "Potions", items = {}, settings = { max = 10 } } } })
		Example.db = ExampleDB
	end,
})

local function DB() return ExampleDB end
local function Check(text) return not text:find("bad"), "Unknown price source: bad" end
local function Remove(list, item)
	for i, each in ipairs(list) do
		if each == item then
			table.remove(list, i)
		end
	end
end

Example.AddPage({ key = "lines", title = "Lines", icon = "list", order = 1, refreshOn = { "CHANGED" }, changed = function() Example.changes = (Example.changes or 0) + 1 end, settings = {
	{ type = "toggle", label = "Auto repair", note = "At every vendor that can.", store = DB, key = "repair" },
	{ type = "toggle", label = "Use guild funds first", store = DB, key = "guild", shown = function() return DB().repair end },
	{ type = "heading", label = "Looks", note = "of the bags" },
	{ type = "choice", label = "View", store = DB, key = "view", values = { { "list", "List" }, { "grid", "Grid" }, { "both", "List and grid" } } },
	{ type = "choice", label = "Colour", store = DB, key = "colour", chips = true, values = { { "a", "Blue" }, { "b", "Tan" } } },
	{ type = "slider", label = "Size", store = DB, key = "size", low = 50, high = 200, step = 5, unit = "%" },
	{ type = "heading", label = "Selling", fold = true },
	{ type = "text", label = "Post price", note = "A price formula.", store = DB, key = "price", hint = "auction_min", check = Check },
	{ type = "number", label = "Post cap", store = DB, key = "cap", hint = "5" },
	{ type = "money", label = "Undercut", store = DB, key = "undercut" },
	{ type = "button", label = "Bags", text = "Open the bags", onClick = function() Example.opened = true end },
} })

Example.AddPage({ key = "lists", title = "Lists", icon = "types", order = 2, settings = {
	{ type = "itemList", label = "Ignored items", get = function()
		local list = {}
		for itemId in pairs(DB().ignored) do
			list[#list + 1] = { itemId = itemId }
		end
		return list
	end, remove = function(itemId) DB().ignored[itemId] = nil end },
	{ type = "namedTexts", label = "Custom sources", hint = "Formula, such as min(vendor_buy, auction_min)", get = function()
		local list = {}
		for name, text in pairs(DB().names) do
			list[#list + 1] = { name = name, text = text }
		end
		return list
	end, add = function(name, text)
		if name == "" then
			return "Give it a name"
		end
		DB().names[name] = text
	end, set = function(name, text)
		if not Check(text) then
			return "Unknown price source: bad"
		end
		DB().names[name] = text
	end, remove = function(name) DB().names[name] = nil end },
} })

Example.AddPage({ key = "rows", title = "Restock", icon = "loot", order = 3, settings = {
	{ type = "itemRows", placeholder = "Drag an item here, or type its name or id", choices = function() return { { "Anna", "Anna" }, { "Bert", "Bert" } } end,
		newChoice = { label = "Add character", title = "Add character", placeholder = "Character name", add = function(text) return text end },
		add = function(text, choice, count)
			local key = ThePod.Util.ParseItems(text)[1]
			if not key then
				return "Unknown item: " .. text
			end
			table.insert(DB().stock, { itemKey = key, value = count, choice = choice })
		end, get = function()
			local rows = { { texture = "Interface\\Icons\\INV_Misc_Coin_01", name = "Gold", money = true, value = DB().gold, set = function(copper) DB().gold = copper end, remove = function() DB().gold = nil end } }
			for _, row in ipairs(DB().stock) do
				rows[#rows + 1] = { itemKey = row.itemKey, value = row.value, set = function(count) row.value = count end, remove = function() Remove(DB().stock, row) end }
			end
			return { { key = "Anna", title = "Anna", note = #DB().stock .. " items", rows = rows }, { key = "Bert", title = "Bert", note = "0 items", rows = {},
				remove = { title = "Remove Bert?", text = "Their list is deleted.", label = "Remove", run = function() Example.removed = true end } } }
		end },
} })

local DEFAULTS = { max = 5, repost = true }
Example.AddPage({ key = "start", title = "Start", aside = true, order = 0, settings = { { type = "heading", label = "Welcome" } } })
Example.AddPage({ key = "groups", title = "Groups", icon = "columns", order = 4, settings = {
	{ type = "groupEditor", groups = function() return DB().groups end,
		create = function(name) local group = { name = name, items = {}, settings = {} }; table.insert(DB().groups, group); return group end,
		rename = function(group, name) group.name = name end, delete = function(group) Remove(DB().groups, group) end, deleteText = "The items stay in your bags.",
		actions = { { label = "Queue group", run = function(group) DB().queued = group.name end } },
		fields = {
			{ type = "heading", label = "Crafting" },
			{ type = "number", key = "max", label = "Max restock", hint = "5" },
			{ type = "text", key = "price", label = "Normal price", hint = "auction_avg", check = Check },
			{ type = "heading", label = "Cancelling" },
			{ type = "toggle", key = "repost", label = "Cancel when price rose" },
			{ type = "money", key = "least", label = "Price rose by at least", shown = function(group) return group.settings.repost ~= false end },
		},
		get = function(group, key) return group.settings[key] end,
		value = function(group, key) if group.settings[key] == nil then return DEFAULTS[key] end return group.settings[key] end,
		set = function(group, key, value) group.settings[key] = value end,
		items = function(group)
			local list = {}
			for i, key in ipairs(group.items) do
				list[i] = { itemKey = key }
			end
			return list
		end,
		addItem = function(group, text)
			local key = ThePod.Util.ParseItems(text)[1]
			if not key then
				return "Unknown item: " .. text
			end
			table.insert(group.items, key)
		end, removeItem = function(group, key) Remove(group.items, key) end },
} })

Example.AddPage({ key = "own", title = "Its own page", icon = "map", order = 5, actions = true, create = function(page, width, height, actions)
	Example.page, Example.size = page, { width, height }
	actions.note:SetText("12 of 36")
end, refresh = function() Example.refreshed = (Example.refreshed or 0) + 1 end })
