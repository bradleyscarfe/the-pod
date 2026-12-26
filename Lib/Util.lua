--[[
Util: small helpers every addon shares: money, item keys and names, character names,
batching event bursts and caching a refresh's look-ups.

	local Util = Pod.Util
	Util.FormatMoney(12345)            -- "1g 23s 45c" in the money colours (true as 2nd argument: no colours)
	Util.ToItemKey(link)               -- "i:2447": how the addons name an item everywhere
	local Refresh = Util.Batch(0.2, Update, IsShown)   -- many calls close together run Update once, only while shown
]]

local _, Pod = ...
local error, select, type, tonumber, tostring, pcall, setmetatable, floor, format, strlower, strupper, strsub,
	strmatch, gsub, gmatch, concat, pairs, sort =
	error, select, type, tonumber, tostring, pcall, setmetatable, math.floor, format, strlower, strupper,
	strsub, strmatch, gsub, gmatch, table.concat, pairs, sort
local Util = {}
Pod.Util = Util

-- An empty table that can't be written to: a default for "nothing" without making a new table each time.
Util.EMPTY = setmetatable({}, { __newindex = function() error("Util.EMPTY is read-only", 2) end })

local COPPER_PER_SILVER = 100
local COPPER_PER_GOLD = 10000

---------------------------------------------------------------------------------------------------------------------
-- Game windows and timing
---------------------------------------------------------------------------------------------------------------------

-- Many calls close together run the callback once, `delay` seconds after the first. With `condition`, a call while it
-- says no is dropped (a window that is hidden does no work).
function Util.Batch(delay, callback, condition)
	local pending = false
	local function Run()
		pending = false
		callback()
	end
	return function()
		if pending or (condition and not condition()) then
			return
		end
		pending = true
		C_Timer.After(delay, Run)
	end
end

-- Util.Cached(fn): while it runs, Util.cache is a table the look-ups it makes can keep their answers in (the bag
-- counts, the groups an item is in), so one refresh asks each question once. Nested cached calls share the table.
local function EndCache(ok, ...)
	Util.cache = nil
	if not ok then
		error((...), 0) -- the cache is cleared first, then the error goes on to the caller unchanged
	end
	return ...
end

function Util.Cached(fn)
	return function(...)
		if Util.cache then
			return fn(...)
		end
		Util.cache = {}
		return EndCache(pcall(fn, ...))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Text and money
---------------------------------------------------------------------------------------------------------------------

function Util.Plural(count, word)
	return format("%d %s%s", count, word, count == 1 and "" or "s")
end

local function MoneyPart(amount, color, unit, plain)
	return amount..(plain and unit or Pod.Widget.ColorText(Pod.Widget.COLORS[color], unit))
end

-- "1g 23s 45c": only the parts that are there (no "0s"), copper alone when it is all copper. plain = no colours.
function Util.FormatMoney(copper, plain)
	copper = floor(copper)
	local sign = ""
	if copper < 0 then
		sign = "-"
		copper = -copper
	end
	local gold = floor(copper / COPPER_PER_GOLD)
	local silver = floor((copper % COPPER_PER_GOLD) / COPPER_PER_SILVER)
	local rest = copper % COPPER_PER_SILVER
	local text = gold > 0 and MoneyPart(gold, "coinGold", "g", plain) or nil
	if silver > 0 or (gold > 0 and rest > 0) then
		local part = MoneyPart(silver, "coinSilver", "s", plain)
		text = text and (text.." "..part) or part
	end
	if rest > 0 or not text then
		local part = MoneyPart(rest, "coinCopper", "c", plain)
		text = text and (text.." "..part) or part
	end
	return sign..text
end

-- "1g 50s" (any order, colours allowed) to copper; nil when there is no amount in it.
function Util.ParseMoney(text)
	text = strlower(gsub(gsub(text, "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
	local total, matched = 0, false
	for amountText, unit in gmatch(text, "(%d+)%s*([gsc])") do
		matched = true
		local amount = tonumber(amountText)
		if unit == "g" then
			total = total + amount * COPPER_PER_GOLD
		elseif unit == "s" then
			total = total + amount * COPPER_PER_SILVER
		else
			total = total + amount
		end
	end
	return matched and total or nil
end

-- The game hides some values from addons at times (a "secret" value: a unit's name or id in some places).
-- A secret value cannot be compared, matched or saved; this returns nil for one, and the value itself otherwise.
function Util.Plain(value)
	if issecretvalue(value) then
		return nil
	end
	return value
end

---------------------------------------------------------------------------------------------------------------------
-- Items. The addons name an item by its key, "i:" and its id ("i:2447"), everywhere they save or compare one.
---------------------------------------------------------------------------------------------------------------------

-- The item id in an id, a key ("i:2447"), a link or a string of digits; nil when there is none.
function Util.GetItemId(item)
	if type(item) == "number" then
		return item
	elseif type(item) ~= "string" then
		return nil
	end
	return tonumber(strmatch(item, "item:(%d+)") or strmatch(item, "^i:(%d+)") or strmatch(item, "^(%d+)$"))
end

function Util.ToItemKey(item)
	local itemId = Util.GetItemId(item)
	return itemId and ("i:"..itemId) or nil
end

-- C_Item.GetItemInfo for any form of item (key, id, link). nil until the game has the item loaded.
function Util.GetItemInfo(item)
	local itemId = Util.GetItemId(item)
	if itemId then
		return C_Item.GetItemInfo(itemId)
	end
end

function Util.GetItemName(itemKey)
	return (Util.GetItemInfo(itemKey))
end

-- The item's link, its name while the game has no link yet, or "item:id".
function Util.GetItemLink(itemKey)
	local name, link = Util.GetItemInfo(itemKey)
	return link or name or ("item:"..tostring(Util.GetItemId(itemKey)))
end

-- Asks the game to load an item; GET_ITEM_INFO_RECEIVED follows when it has.
function Util.RequestItem(itemKey)
	C_Item.RequestLoadItemDataByID(Util.GetItemId(itemKey))
end

function Util.ByName(a, b)
	return a.name < b.name
end

function Util.ByItemName(a, b)
	return (Util.GetItemName(a.itemKey) or a.itemKey) < (Util.GetItemName(b.itemKey) or b.itemKey)
end

-- The items typed or linked in a text (item links, "i:2447" or ids of 3 digits and more), each once, and the words
-- left over (a name to search for).
function Util.ParseItems(text)
	local keys, seen = {}, {}
	local function Add(itemId)
		local key = "i:"..itemId
		if not seen[key] then
			seen[key] = true
			keys[#keys + 1] = key
		end
	end
	for itemId in gmatch(text, "|Hitem:(%d+)") do
		Add(itemId)
	end
	local rest = gsub(gsub(text, "|c[^|]*|H.-|h.-|h|r", " "), "|H.-|h.-|h", " ")
	local words = {}
	for word in gmatch(rest, "%S+") do
		local itemId = strmatch(word, "^i:(%d+)$") or strmatch(word, "^(%d%d%d+)$")
		if itemId then
			Add(itemId)
		else
			words[#words + 1] = word
		end
	end
	return keys, concat(words, " ")
end

-- An attachment as GetInboxItem gives it, read the same whichever order the client returns its values in:
-- itemId, texture, count, quality (quality from the item when the mail has none).
function Util.ParseMailItem(link, second, third, fourth, fifth)
	local linkId = link and Util.GetItemId(link)
	local itemId, texture, count, quality
	if (linkId and second == linkId) or (not linkId and type(third) ~= "number" and type(fourth) == "number") then
		itemId, texture, count, quality = second, third, fourth, fifth
	else
		itemId, texture, count, quality = linkId, second, third, fourth
	end
	if itemId and (not quality or quality < 0) then
		quality = select(3, Util.GetItemInfo(itemId))
	end
	return itemId, texture, tonumber(count) or 1, quality
end

local function ByNameThenId(a, b)
	if a.name ~= b.name then
		return a.name < b.name
	end
	return a.itemId < b.itemId
end

-- The items of a set of item ids ({ [itemId] = true }) as list entries, A to Z. Used by the ignore lists.
function Util.GetItemList(ids)
	local list = {}
	for itemId in pairs(ids) do
		local name, _, quality, _, _, _, _, _, _, texture = Util.GetItemInfo(itemId)
		if not name then
			Util.RequestItem(itemId)
		end
		list[#list + 1] = { itemId = itemId, name = name or ("item:"..itemId), texture = texture, quality = quality }
	end
	sort(list, ByNameThenId)
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- Character names
---------------------------------------------------------------------------------------------------------------------

-- "First Surname" on Forever (UnitName gives the two parts apart). nil when the game hides the name (a secret value).
function Util.GetUnitName(unit)
	local name, surname = UnitName(unit)
	name, surname = Util.Plain(name), Util.Plain(surname)
	if name and surname and surname ~= "" then
		return name.." "..surname
	end
	return name
end

-- The player's own name never changes in a session, and loops over characters ask for it often, so it is read once
-- at login (before that, each call asks the game).
local playerName, playerLower

function Util.GetPlayerName()
	return playerName or Util.GetUnitName("player")
end

-- "Name - Realm": how a character is saved.
function Util.GetCharacterKey()
	return Util.GetPlayerName().." - "..GetRealmName()
end

local function IsOwnRealm(realm)
	return gsub(strlower(realm), "[%s']", "") == gsub(strlower(GetRealmName()), "[%s']", "")
end

-- A typed or mailed name without our own realm, "-" as a space.
function Util.SplitCharacterName(name)
	name = strmatch(name, "^%s*(.-)%s*$")
	local base, realm = strmatch(name, "^(.+)%-([^%-]+)$")
	if base and IsOwnRealm(realm) then
		name = base
	end
	return (gsub(gsub(name, "%-", " "), "%s+", " "))
end

-- "anna smith" to "Anna Smith"; nil for nothing.
function Util.FormatCharacterName(name)
	if not name or name == "" then
		return nil
	end
	return strsub((gsub(" "..strlower(Util.SplitCharacterName(name)), " %S", strupper)), 2)
end

-- Two character names are the same person: case, "-" for a space and our own realm suffix don't count.
function Util.IsSameName(a, b)
	a, b = Util.Plain(a), Util.Plain(b)
	if type(a) ~= "string" or type(b) ~= "string" then
		return false
	end
	return strlower(Util.SplitCharacterName(a)) == strlower(Util.SplitCharacterName(b))
end

function Util.IsPlayer(name)
	return name ~= nil and strlower(Util.SplitCharacterName(name)) == (playerLower or strlower(Util.GetPlayerName()))
end

Pod.RegisterEvent("PLAYER_LOGIN", function()
	playerName = Util.GetUnitName("player")
	playerLower = playerName and strlower(playerName)
end)

---------------------------------------------------------------------------------------------------------------------
-- Where the player stands (a vendor's location)
---------------------------------------------------------------------------------------------------------------------

-- The map the player is on and where on it (0..1), or nil (in an instance, say).
function Util.GetPlayerMapPosition()
	local mapId = C_Map.GetBestMapForUnit("player")
	local position = mapId and C_Map.GetPlayerMapPosition(mapId, "player")
	if position then
		local x, y = position:GetXY()
		return mapId, x, y
	end
end
