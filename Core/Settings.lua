--[[
Settings: what the player chose for all of the addons at once (saved in ThePodDB), and help for the addons' own saved
settings, which stay in each addon's own saved variables.

	ThePod.GetTheme()                      -- "dark" or "light", for every window; a change needs the interface to reload
	ThePod.SetTheme("light")
	ThePod.HasMotion()                     -- whether things move and fade; ThePod.SetMotion(false)
	ThePod.AdoptSettings({ theme = "light", motion = false })   -- what an addon had saved before The Pod kept it
	ThePod.FillDefaults(saved, defaults)   -- adds what is missing, in tables inside it too; never replaces what is there
]]

local FOLDER, Pod = ...
local pairs, type = pairs, type

local DEFAULTS = { theme = "dark", motion = true }
local db = {} -- only what the player changed

function Pod.FillDefaults(saved, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(saved[key]) ~= "table" then
				saved[key] = {}
			end
			Pod.FillDefaults(saved[key], value)
		elseif saved[key] == nil then
			saved[key] = value
		end
	end
	return saved
end

local function Get(key)
	if db[key] == nil then
		return DEFAULTS[key]
	end
	return db[key]
end

function Pod.GetTheme()
	return Get("theme")
end

-- Saved now, and seen once the interface has loaded again: what is drawn keeps the colours it was made with.
function Pod.SetTheme(theme)
	db.theme = theme
end

function Pod.HasMotion()
	return Get("motion")
end

function Pod.SetMotion(on)
	db.motion = on and true or false
end

-- Takes over a choice an addon used to keep itself, as long as the player has not made that choice here. One that is the
-- same as the default says nothing (another addon may have the other one), so it is not taken.
function Pod.AdoptSettings(old)
	for key, default in pairs(DEFAULTS) do
		if db[key] == nil and type(old[key]) == type(default) and old[key] ~= default then
			db[key] = old[key]
		end
	end
	Pod.Widget.SetTheme(Pod.GetTheme()) -- no window has been made yet
end

local function OnLoaded(event, name)
	if name == FOLDER then
		Pod.UnregisterEvent(event, OnLoaded)
		ThePodDB = type(ThePodDB) == "table" and ThePodDB or {}
		db = ThePodDB
		Pod.Widget.SetTheme(Pod.GetTheme())
	end
end
Pod.RegisterEvent("ADDON_LOADED", OnLoaded)
