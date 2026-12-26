-- Loads The Pod and an example addon in the stand-in for the game, and uses all of the options menu.
-- Usage, from the repo's root: lua5.1 tools/test/run.lua
local checks = 0
local function check(ok, what)
	checks = checks + 1
	if not ok then
		error(what, 2)
	end
end

-- A fresh game: what is saved, and what an addon does before the player is in the world.
local function start(saved, example, before)
	for name in pairs(_G) do
		if type(name) == "string" and (name:find("^ThePod") or name:find("^SLASH_") or name:find("^Example")) then
			_G[name] = nil
		end
	end
	ThePodDB, ExampleDB = saved, example
	local game = dofile("tools/test/game.lua")
	game.items = { [2447] = { "Peacebloom", 1 }, [765] = { "Silverleaf", 2 }, [118] = { "Minor Healing Potion", 1 } }
	game.load("ThePod", ".")
	local Example = game.load("Example", "tools/test/Example")
	if before then
		before(game, Example)
	end
	game.login()
	game.tick(0.5)
	return game, Example
end

---------------------------------------------------------------------------------------------------------------------
-- Joining
---------------------------------------------------------------------------------------------------------------------

local order = {}
local game, Example = start(nil, nil, function(_, Example)
	check(Example.db == ExampleDB and ExampleDB.cap == 5, "the saved variables weren't there for onLoad")
	local part = Example.NewModule("Part")
	function part:OnInitialize() order[#order + 1] = "initialize" end
	function part:OnEnable() order[#order + 1] = "enable" end
	function part:OnLogout() order[#order + 1] = "logout" end
	Example.OnLogin(function() order[#order + 1] = "login" end)
end)
check(table.concat(order, " ") == "initialize login enable", "the start ran as: " .. table.concat(order, " "))
check(Example.name == "Example" and Example.title == "The Example", "the addon's name is " .. tostring(Example.title))
check(not pcall(ThePod.RegisterAddon, "Example", {}), "one addon joined twice")
check(not pcall(Example.NewModule, "Part"), "two parts have one name")

local heard
Example.RegisterMessage("HELLO", function(...) heard = { ... } end)
Example.SendMessage("HELLO", 1, "b")
check(heard and heard[1] == "HELLO" and heard[2] == 1 and heard[3] == "b", "a message didn't arrive")
local other = ThePod.RegisterAddon("Other", {}, { title = "Other" })
heard = nil
other.SendMessage("HELLO")
check(not heard, "one addon hears another's messages")

local jobs = {}
Example.WhenSafe("a", function() jobs[#jobs + 1] = "now" end)
game.fight(true)
Example.WhenSafe("a", function() jobs[#jobs + 1] = "old" end)
Example.WhenSafe("a", function() jobs[#jobs + 1] = "new" end)
check(table.concat(jobs, " ") == "now", "a job ran in a fight")
game.fight(false)
check(table.concat(jobs, " ") == "now new", "after a fight ran: " .. table.concat(jobs, " "))

---------------------------------------------------------------------------------------------------------------------
-- The options menu
---------------------------------------------------------------------------------------------------------------------

local db = ExampleDB
local function visible(test)
	for _, o in ipairs(game.made) do
		if o.IsVisible and o:IsVisible() and test(o) then
			return o
		end
	end
end
local function words(text) return visible(function(o) return o._.kind == "FontString" and o._.words == text end) end
-- The page's line with that label, and what stands at its right.
local function line(label)
	local text = words(label)
	check(text, "no line " .. label)
	local p = text
	while p and not p.control do
		p = p._.parent
	end
	return p
end
local function box(label) return line(label).control.box end
local function hinted(hint) return visible(function(o) return o._.kind == "EditBox" and o.hint and o.hint._.words == hint end) end
local function button(text) return visible(function(o) return o._.kind == "Button" and o.label and type(o.label) == "table" and o.label._ and o.label._.words == text end) end
local function open(key)
	Example.OpenOptions(key)
	game.tick(0.5)
end

SlashCmdList.THEPOD()
game.tick(0.5)
check(ThePodOptions:IsVisible() and words("Colours") and words("Animations"), "/pod doesn't open The Pod's own page")
SlashCmdList.THEPOD()
game.tick(0.5)
check(not ThePodOptions:IsVisible(), "/pod doesn't close the menu")

open()
check(words("Auto repair"), "an addon's first page doesn't open")
game.click(line("Use guild funds first").control)
check(db.guild == true and Example.changes == 1, "a switch isn't saved")
game.click(line("Auto repair").control)
game.tick(0.5)
check(db.repair == false and not words("Use guild funds first"), "a line shows that shouldn't")
Example.db.repair = true
Example.SendMessage("CHANGED")
check(words("Use guild funds first"), "a message doesn't show the page's values again")

local price = box("Post price")
game.type(price, "bad")
check(db.price == nil and words("Unknown price source: bad"), "a wrong text is saved, or nothing says it is wrong")
game.type(price, "vendor_buy")
check(db.price == "vendor_buy" and not words("Unknown price source: bad"), "a text isn't saved")
game.type(price, "")
check(db.price == nil, "an empty text isn't nothing")
game.type(box("Post cap"), "12")
check(db.cap == 12, "a number is saved as " .. tostring(db.cap))
game.type(box("Undercut"), "1g 5s")
check(db.undercut == 10500, "money is saved as " .. tostring(db.undercut))
game.click(button("Open the bags"))
check(Example.opened, "a button does nothing")
local track = line("Size").control.track
local left, bottom, width, height = game.rect(track)
game.cursor = { left + width / 2, bottom + height / 2 }
track._.scripts.OnMouseDown(track, "LeftButton")
check(db.size == 125, "a slider's middle is saved as " .. db.size)
game.click(line("Colour").control.items[1])
check(db.colour == "a", "a chip isn't saved")
game.click(line("View").control)
game.tick(0.5)
local pick = words("Grid")
check(pick, "a choice doesn't open")
local row = pick
while row and not (row._.scripts and row._.scripts.OnClick) do
	row = row._.parent
end
game.click(row)
game.tick(0.5)
check(db.view == "grid", "a choice is saved as " .. tostring(db.view))

open("lists")
check(words("Peacebloom") and words("matcost"), "the lists are empty")
game.type(hinted("Name"), "crafted")
game.type(hinted("Formula, such as min(vendor_buy, auction_min)"), "max(a, b)")
game.click(button("Add"))
check(db.names.crafted == "max(a, b)", "a named text isn't added")

open("rows")
game.type(hinted("Drag an item here, or type its name or id"), "i:118")
game.type(hinted("Qty"), "7")
game.click(button("Add"))
check(#db.stock == 3 and db.stock[3].itemKey == "i:118" and db.stock[3].value == 7, "an item isn't added")

open("groups")
check(words("Max restock"), "the first group doesn't show")
game.type(box("Max restock"), "9")
check(db.groups[1].settings.max == 9 and db.groups[2].settings.max == 10, "a group's number isn't saved in it")
game.click(line("Cancel when price rose").control)
game.tick(0.5)
check(db.groups[1].settings.repost == false and not words("Price rose by at least"), "a group's switch isn't saved")

game.click(button("Queue group"))
check(db.queued == db.groups[1].name, "a group's own button does nothing")

-- A page aside opens by its name alone, and isn't the one the addon opens on.
open("start")
check(words("Welcome"), "a page aside doesn't open")
open()
check(not words("Welcome"), "an addon opens on a page aside")

open("own")
check(Example.page:IsVisible() and Example.size[1] > 800 and Example.refreshed, "an addon's own page doesn't show")
check(words("12 of 36"), "its bottom section doesn't show")
Example.ToggleOptions("own")
game.tick(0.5)
check(not ThePodOptions:IsVisible(), "ToggleOptions doesn't close its page")
game.fire("PLAYER_LOGOUT")
check(order[#order] == "logout", "a part isn't told of the logout")

---------------------------------------------------------------------------------------------------------------------
-- What is saved, for all of them
---------------------------------------------------------------------------------------------------------------------

-- An addon's old choice is taken over, once, and one made here wins.
local function adopt(old) return function() ThePod.AdoptSettings(old) end end
start(nil, nil, adopt({ theme = "light", motion = false }))
check(ThePod.GetTheme() == "light" and not ThePod.HasMotion() and ThePodDB.theme == "light", "an addon's old colours aren't taken over")
start({ theme = "dark" }, nil, adopt({ theme = "light" }))
check(ThePod.GetTheme() == "dark" and ThePod.HasMotion(), "an addon's old colours win over The Pod's")
start(nil, nil, adopt({ theme = "dark", motion = true }))
check(next(ThePodDB) == nil, "a default is saved")

-- What an addon had saved stays as it is, and only what is missing is added.
start(nil, { repair = false, stock = { { itemKey = "i:118", value = 1 } } })
check(ExampleDB.repair == false and ExampleDB.stock[1].value == 1 and ExampleDB.cap == 5, "FillDefaults replaced something")

-- Without motion a fade is there at once.
local still = start({ motion = false })
local frame = CreateFrame("Frame", nil, UIParent)
frame:SetAlpha(0)
ThePod.Anim.Fade(frame, 1)
check(frame:GetAlpha() == 1, "things move with animations off")

print("All good: " .. checks .. " checks, " .. #still.made .. " frames, pictures and texts")
