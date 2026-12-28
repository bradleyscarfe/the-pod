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
check(ThePodOptions:IsVisible() and words("Animations") and not words("Colours"), "/pod doesn't open The Pod's own page")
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
-- The parts an addon builds its own windows from
---------------------------------------------------------------------------------------------------------------------

game = start()
local Widget = ThePod.Widget
local function at(frame) local x, y, wide, high = game.rect(frame); return { x = x, y = y, wide = wide, high = high, right = x + wide, top = y + high } end
local function near(a, b, what) check(math.abs(a - b) < 0.6, what .. ": " .. a .. ", not " .. b) end
local picked
local window = Widget.Window:New(UIParent, { name = "ExampleWindow", title = "Vendor", width = 624, height = 640,
	buttons = { { icon = "swap", onClick = function() end } } })
window:AddTabs({ { value = "buy", text = "Buy" }, { value = "sell", text = "Sell" } }, function(value) picked = value end)
window.tabs:SetValue("buy")
window:Show()
game.tick(0.5)
local buy, sell = window.tabs.items[1], window.tabs.items[2]
check(buy.mark:IsVisible() and not sell.mark:IsVisible(), "the open tab has no line, or another has")
game.click(sell)
check(picked == "sell" and window.tabs.value == "buy", "a tab does more than ask")
near(at(window.tabs).right + 16, at(window.header.last).x, "the tabs end at")
near(at(window.tabs).high, 64, "the tabs are as tall as")
window.tabs:SetOptions({ { value = "sell", text = "Sell" } })
check(not sell:IsVisible() and buy.value == "sell" and not buy.mark:IsVisible(), "a tab too many still shows")

window:AddActions()
window.actions.note:SetText("Gold")
local second = window.actions:AddNote(Widget.Bar:New(window.actions, 160))
near(at(second).x - at(window.actions.note).right, 16, "the second note starts after the first by")
local red = window.actions:Add(Widget.Button:New(window, { label = "Clear", danger = true, kind = "filled" }))
check(red.paintTarget.fill == Widget.COLORS.error or red.paintTarget.fill[1] == Widget.COLORS.error[1], "a button that loses something isn't red")

-- A table: columns to choose, totals, a button in a row, lines of more than one height
local list = Widget.Table:New(window.content, { width = 590, height = 300, headings = true,
	columns = { { key = "name", title = "Item" }, { key = "count", title = "Qty", width = 56, right = true }, { key = "price", title = "Vendor", width = 88, right = true } },
	createRow = function(row)
		row.text = Widget.CreateText(row.cells.name)
		row.remove = Widget.AddRowButton(row, "destroy", function(button) picked = button:GetParent().entry.name end)
		row.remove:SetPoint("RIGHT", row.cells.name)
	end,
	updateRow = function(row, entry)
		row.text:SetText(entry.name)
		row.remove.unused = entry.kept
	end,
	onClick = function(row) picked = row.entry.name end })
list:SetPoint("TOPLEFT")
list:SetEntries({ { header = true, title = "Backpack", note = "2/16", totals = { price = "20c" } }, { name = "Cloth" }, { name = "Stone", kept = true } })
local name, price = list.names.name, list.names.price
near(at(name).wide, 590 - 56 - 88 - 32 - 12, "the first column is wide")
near(at(list.headings[1].totals.price).right, at(price).right, "a total ends at")
check(list.headings[1].totals.price:GetText() == "20c" and list.headings[1].totals.count:GetText() == "", "the totals are wrong")
local cloth, stone = list.rows[1], list.rows[2]
check(not cloth.remove:IsShown(), "a row's button shows without the mouse")
cloth._.scripts.OnEnter(cloth)
stone._.scripts.OnEnter(stone)
check(cloth.remove:IsShown() and not stone.remove:IsShown(), "a row's button doesn't show under the mouse, or shows where there is none")
game.over = cloth
cloth._.scripts.OnLeave(cloth)
check(cloth.remove:IsShown(), "a row's button goes when the mouse goes onto it")
game.click(cloth.remove)
check(picked == "Cloth", "a row's button does nothing")
game.over = nil
cloth.remove._.scripts.OnLeave(cloth.remove)
check(not cloth.remove:IsShown(), "a row's button stays when the mouse has left it")
list:ShowColumns({ price = false })
check(not price:IsShown() and not list.headings[1].totals.price:IsShown() and not cloth.cells.price:IsShown(), "a column that is off still shows")
near(at(list.names.count).right, at(list).right - 12, "the last column ends at")
list:ShowColumns()
near(at(name).wide, 590 - 56 - 88 - 32 - 12, "all the columns are back, the first is wide")
list:SetEntries({}, "Nothing here", "A hint", "mail")
check(list.empty.icon:IsVisible() and not cloth:IsVisible(), "an empty list has no icon")

local mixed = Widget.List:New(window.content, { width = 390, height = 260, rowHeight = 56, leastRow = 38, headings = true, overItems = true, groupGap = 16,
	createRow = function(row) Widget.MakeRow(row) end, updateRow = function() end })
mixed:SetPoint("TOPLEFT")
mixed:SetEntries({ { header = true, title = "Buy", value = "1s" }, { height = 36 }, {}, { gap = 0 }, { header = true, title = "Sell" } })
local rows = mixed.rows
near(at(rows[1]).high, 36, "a row's own height is")
near(at(rows[1]).y - at(rows[2]).top, 2, "between two rows is")
near(at(rows[2]).y - at(rows[3]).top, 0, "a row's own gap is")
near(at(rows[3]).y - at(mixed.headings[2]).top, 16, "between two groups is")
check(mixed.headings[1].value:GetText() == "1s" and mixed.headings[2].value == nil or mixed.headings[2].value:GetText() == "", "a heading's value is wrong")
local count = #rows
mixed:SetRoom(400)
check(#mixed.rows > count and mixed.body:GetHeight() == 400, "a list doesn't grow")

-- Fields that are off, and one for more lines
local off = Widget.Dropdown:New(window.content, { width = 160, options = { { "a", "A" } }, onPick = function() end })
off:Disable()
check(off.off and not off:IsEnabled() and off.label:GetAlpha() < 1, "a dropdown that is off looks as if it weren't")
off:Enable()
check(not off.off and off.label:GetAlpha() == 1, "a dropdown stays grey")
local typed
local message = Widget.TextBox:New(window.content, { width = 300, height = 72, hint = "Message", onType = function(text) typed = text end })
check(message.holder:GetHeight() == 72 and not message:GetScript("OnEnterPressed"), "Enter leaves a field for more lines")
message:SetText("Hello")
message._.scripts.OnTextChanged(message, true)
check(typed == "Hello", "what is typed isn't told")
message:SetOff(true)
check(message.holder.off and not message:IsEnabled(), "a field isn't off")

-- Items two side by side, with bigger pictures
local pairsOfItems = Widget.Items:New(window.content, 402, 2)
pairsOfItems:SetPoint("TOPLEFT")
for i = 1, 3 do
	pairsOfItems:Add({ title = "Item " .. i, picture = 40 }):SetPicture(nil, Widget.QUALITY_COLORS[2])
end
pairsOfItems:Layout()
local one, two, three = unpack(pairsOfItems.items)
near(at(two).x - at(one).right, 2, "between two items side by side is")
near(at(one).y - at(three).top, 2, "between two lines of them is")
near(at(one).high, 56, "an item with a big picture is tall")
near(pairsOfItems:GetHeight(), 114, "three items in two lines are tall")
check(one.edge and not one.fill.round[9] and one.fill.round[1] and two.fill.round[9] and three.fill.round[9], "the wrong corners are round")
three:SetPicture(nil, nil, "buy")
pairsOfItems:Layout()
check(three.icon:IsVisible() and not three.picture:IsVisible(), "an icon doesn't take the picture's place")

-- Chips that change, and are asked for more
local chips = Widget.Chips:New(window.content, { { value = "all", text = "All" } }, function(value) picked = value end)
chips.onRightClick = function(value) picked = "more " .. value end
chips:SetValue("all")
chips:SetOptions({ { value = "all", text = "All" }, { value = "new", text = "New" } })
chips:SetPoint("TOPLEFT")
check(chips.items[1].selected and #chips.items == 2, "the chosen chip is forgotten")
game.click(chips.items[2])
check(picked == "new", "a new chip does nothing")
game.click(chips.items[2], "RightButton")
check(picked == "more new", "a right-click does nothing")

-- Dialogs
local answer
Widget.Ask({ title = "Buy how many?", input = { kind = "number", text = "5", name = "Quantity", max = 20 }, action = "Buy",
	facts = function(value) return { { "Total", value and value * 4 .. "c" or "none" } } end, onAccept = function(value) answer = value end })
local ask = ThePodDialog.dialog
check(words("20c") and words("Quantity"), "a dialog's facts are missing")
near(at(ask).high, 24 + 32 + 16 + 32 + 12 + 20 + 24 + 32 + 24, "it is tall")
ask.input:SetText("30")
ask.input._.scripts.OnTextChanged(ask.input, true)
check(words("80c"), "the facts don't follow what is typed")
game.click(ask.accept)
check(answer == 20 and not ThePodDialog:IsShown(), "more than there is was accepted: " .. tostring(answer))
Widget.Ask({ title = "Queue", input = { kind = "number", text = "2", stepper = true, min = 1 }, action = "Confirm", onAccept = function(value) answer = value end })
game.click(ask.more)
check(ask.input:GetText() == "3", "one more is " .. ask.input:GetText())
for _ = 1, 5 do
	game.click(ask.less)
end
check(ask.input:GetText() == "1" and not words("Total"), "one less goes below the least, or old facts stay")
Widget.Ask({ title = "Delete mail?", text = "It is lost.", action = "Delete", danger = true, onAccept = function(value) answer = value end })
check(ask.accept.danger and not ask.less:IsVisible() and not ask.input:IsVisible(), "a dialog keeps parts of the one before")
game.click(ask.accept)
check(answer == nil, "a question without an input answers with something")
local own = Widget.Dialog:New(UIParent, { name = "ExampleDialog", title = "Buy item", action = "Buy", width = Widget.LARGE_DIALOG, onAccept = function(dialog) dialog:Close() end })
own:Open(260)
check(own:IsVisible() and own.content:GetWidth() == 512, "an own dialog doesn't open")
game.click(own.accept)
check(not own:IsVisible(), "an own dialog doesn't close")

local menu = Widget.Menu:New(window, Widget.MENU_WIDTH, {})
menu:SetItems({ { title = "Linen Cloth" }, { text = "Rename", icon = "pencil", onClick = function() end }, { text = "Anna", note = "Banker", onClick = function() end } })
menu:Open(window, "BOTTOMLEFT")
check(words("Banker") and menu.first.items[2].icon:IsVisible() and not menu.first.items[3].icon, "a menu's icon or note is missing")

local handle = Widget.CreateHandle(window, function() picked = "back" end, "Show queue")
handle:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -16)
game.click(handle.button)
check(picked == "back", "a handle does nothing")

---------------------------------------------------------------------------------------------------------------------
-- What is saved, for all of them
---------------------------------------------------------------------------------------------------------------------

-- An addon's old choice is taken over, once, and one made here wins.
local function adopt(old) return function() ThePod.AdoptSettings(old) end end
start(nil, nil, adopt({ motion = false }))
check(not ThePod.HasMotion() and ThePodDB.motion == false, "an addon's old choice isn't taken over")
start({ motion = true }, nil, adopt({ motion = false }))
check(ThePod.HasMotion(), "an addon's old choice wins over The Pod's")
start(nil, nil, adopt({ motion = true }))
check(next(ThePodDB) == nil, "a default is saved")

-- Light colours, saved here or by an addon, are dark now, and an addon that still asks for a theme gets dark.
start({ theme = "light", motion = false }, nil, adopt({ theme = "light" }))
check(ThePodDB.theme == nil and not ThePod.HasMotion(), "the old colours are still saved, or more than them is gone")
ThePod.SetTheme("light")
ThePod.Widget.SetTheme("light")
local told = 0
ThePod.Widget.OnTheme(function() told = told + 1 end)
local surface = ThePod.Widget.COLORS.surface
check(ThePod.GetTheme() == "dark" and ThePod.Widget.theme == "dark" and told == 1 and ThePodDB.theme == nil, "a theme isn't always dark")
check(surface[1] == 15 / 255 and surface[2] == 27 / 255 and surface[3] == 40 / 255, "a window isn't dark")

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
