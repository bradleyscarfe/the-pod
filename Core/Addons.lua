--[[
Addons: how an addon joins The Pod. Its .toc says "## Dependencies: ThePod", and its first file:

	local FOLDER, MyAddon = ...
	ThePod.RegisterAddon(FOLDER, MyAddon, {
		logo = "Interface\\AddOns\\MyAddon\\Media\\Logo",   -- in the options menu: the IconTexture in its .toc, unless given
		tintLogo = true,                                     -- the logo is white, and takes the colour of the menu's words
		order = 10,                                          -- where in the options menu
		onLoad = function() end,                             -- its saved variables are there: before anything below runs
	})

That gives MyAddon (a table, its own) these. They are called with a dot:

	MyAddon.name, MyAddon.title                   -- its folder, and the Title in its .toc
	MyAddon.RegisterEvent(event, callback)        MyAddon.UnregisterEvent(event, callback)
	MyAddon.RegisterMessage(message, callback)    -- callback(message, ...): between the parts of this addon only
	MyAddon.SendMessage(message, ...)
	MyAddon.OnLogin(fn)                           -- once, when the player is in the world: build frames here
	MyAddon.WhenSafe(key, fn)                     -- now, or when the fight ends: the game locks clickable frames in a fight
	MyAddon.Print(text, ...)
	MyAddon.AddPage(page)                         -- its settings, in the options menu (Options/Pages.lua)
	MyAddon.OpenOptions(key)                      -- the options menu on that page, or on this addon's last one
	MyAddon.ToggleOptions(key)                    -- the same, or closes it when it shows that already

	local Bags = MyAddon.NewModule("Bags")        -- a part, kept as MyAddon.Bags, with these if it wants them:
	function Bags:OnInitialize() end              --   once the addon has loaded
	function Bags:OnEnable() end                  --   once the player is in the world
	function Bags:OnLogout() end                  --   as the player logs out
]]

local _, Pod = ...
local assert, ipairs, sort, wipe = assert, ipairs, sort, wipe

local addons, byName = {}, {}
local loggedIn = false

local function ByOrder(a, b)
	if a.order ~= b.order then
		return a.order < b.order
	end
	return a.title < b.title
end

-- The addons that joined, in the menu's order: { name, title, logo, pages, ... }. Read only.
function Pod.GetAddons()
	return addons
end

function Pod.GetAddon(name)
	return byName[name]
end

---------------------------------------------------------------------------------------------------------------------
-- What each addon is given
---------------------------------------------------------------------------------------------------------------------

local function AddMessages(addon)
	local handlers = {}
	function addon.RegisterMessage(message, callback)
		handlers[message] = Pod.ListWith(handlers[message], callback)
	end
	function addon.SendMessage(message, ...)
		Pod.RunList(handlers[message], message, ...)
	end
end

-- The key keeps one waiting job for each subject: asking twice in a fight runs the newest one, once.
local function AddWhenSafe(addon)
	local waiting, order = {}, {}
	function addon.WhenSafe(key, job)
		if not InCombatLockdown() then
			waiting[key] = nil
			job()
			return
		end
		if not waiting[key] then
			order[#order + 1] = key
		end
		waiting[key] = job
	end
	Pod.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		local due = order
		order = {}
		for _, key in ipairs(due) do
			local job = waiting[key]
			waiting[key] = nil
			if job then
				Pod.Run(job)
			end
		end
	end)
end

local function AddModules(addon, info)
	local modules = {}
	local ran = { OnInitialize = {}, OnEnable = {}, OnLogout = {} } -- the parts each start-up function has run for
	function addon.NewModule(name)
		assert(addon[name] == nil, "Name already taken: "..name)
		local module = { name = name }
		addon[name] = module
		modules[#modules + 1] = module
		return module
	end
	-- Runs a start-up function on every part it has not run on yet.
	function info.CallModules(method)
		for _, module in ipairs(modules) do
			if not ran[method][module] then
				ran[method][module] = true
				if module[method] then
					Pod.Run(module[method], module)
				end
			end
		end
	end
	function info.LogOut()
		info.CallModules("OnLogout")
		wipe(ran.OnLogout)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Joining and starting
---------------------------------------------------------------------------------------------------------------------

function Pod.RegisterAddon(name, addon, opts)
	assert(not byName[name], "Registered twice: "..name)
	opts = opts or {}
	local info = { name = name, title = opts.title or C_AddOns.GetAddOnMetadata(name, "Title") or name, logo = opts.logo or C_AddOns.GetAddOnMetadata(name, "IconTexture"),
		tintLogo = opts.tintLogo, order = opts.order or 100, onLoad = opts.onLoad, startup = {}, pages = {}, addon = addon }
	byName[name] = info
	addons[#addons + 1] = info
	sort(addons, ByOrder)

	addon.name, addon.title = name, info.title
	addon.RegisterEvent, addon.UnregisterEvent, addon.Print = Pod.RegisterEvent, Pod.UnregisterEvent, Pod.Print
	AddMessages(addon)
	AddWhenSafe(addon)
	AddModules(addon, info)
	function addon.OnLogin(fn)
		info.startup[#info.startup + 1] = fn
	end
	function addon.AddPage(page)
		Pod.Options.AddPage(info, page)
	end
	function addon.OpenOptions(key)
		Pod.Options.Open(name, key)
	end
	function addon.ToggleOptions(key)
		Pod.Options.Toggle(name, key)
	end
	return addon
end

local function LogIn(info)
	info.CallModules("OnInitialize")
	for _, fn in ipairs(info.startup) do
		Pod.Run(fn)
	end
	info.CallModules("OnEnable")
end

Pod.RegisterEvent("ADDON_LOADED", function(_, name)
	local info = byName[name]
	if info and not info.loaded then
		info.loaded = true
		if info.onLoad then
			Pod.Run(info.onLoad)
		end
		info.CallModules("OnInitialize")
		if loggedIn then -- an addon that is loaded later
			LogIn(info)
		end
	end
end)

Pod.RegisterEvent("PLAYER_LOGIN", function()
	loggedIn = true
	for _, info in ipairs(addons) do
		LogIn(info)
	end
end)

Pod.RegisterEvent("PLAYER_LOGOUT", function()
	for _, info in ipairs(addons) do
		info.LogOut()
	end
end)
