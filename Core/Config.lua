--[[
Config: every colour and gap the windows of all the addons use, as the shared design has them.

Config.colors has the colours. A thing is painted by what the colour is for, never by the colour itself: primary is what
matters most, onPrimary what stands on it, and so on.

Config.space has the gaps and paddings: every one of them is one of these six.
]]

local _, Pod = ...
local Config = {}
Pod.Config = Config

Config.colors = {
	primary = "D6B380", onPrimary = "14212E", -- the main button, what is on, chosen tabs
	secondaryContainer = "2B4A64", onSecondaryContainer = "E4E8ED", -- the chosen line of a list, menu or table
	error = "EA716C", onError = "25090A",
	surface = "0F1B28", -- a window's header, the lines of its lists, labels over the game
	surfaceContainer = "172A3D", -- a window's body, menus, dialogs
	surfaceContainerHighest = "2A3F55", -- headings that fold, fields, slots, tooltips
	onSurface = "E4E8ED", onSurfaceVariant = "A9B2BD", -- text and icons, and the quiet ones
	outlineVariant = "6F6A5B", -- thin lines
	coinGold = "FFD700", coinSilver = "C7C7CF", coinCopper = "EDA55F",
	-- by the game's number for an item's quality
	quality = { [0] = "A8A8A8", [1] = "FFFFFF", [2] = "1EFF00", [3] = "4A9CF5", [4] = "C583F6", [5] = "FF8F26",
		[6] = "E6CC80", [7] = "00CCFF" },
}
Config.themes = { dark = Config.colors, light = Config.colors } -- there were two sets once: for an addon that still asks for one

-- How much of its own colour a thing takes on under the mouse and while it is pressed, and what is left of one that is off.
Config.opacity = { hover = 0.08, pressed = 0.10, off = 0.38, offFill = 0.10, scrim = 0.50 }

Config.space = { s2 = 2, s4 = 4, s8 = 8, s12 = 12, s16 = 16, s24 = 24 }
