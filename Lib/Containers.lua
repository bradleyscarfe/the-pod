--[[
Containers: reading and moving what is in the game's containers (the bags and the bank), for every module. For
one slot's other details, call C_Container directly.

	for bag, slot in Containers.IterateSlots(Containers.GetBagIds()) do
		local itemId, count, link, isLocked, isBound = Containers.GetItem(bag, slot)
	end
	Containers.Count(Containers.GetBankIds(), "i:2447")   Containers.Scan(Containers.GetBagIds())   -- { [itemKey] = count }
	Containers.FindEmptySlot(Containers.GetBagIds(), itemId)   Containers.MoveTo(bag, slot, destBag, destSlot, count)

Forever's containers (Enum.BagIndex): -1 keyring, 0 backpack, 1-4 bag slots, 5 reagent bag, 6-14 bank tabs. The
keyring is left out on purpose: keys are never counted, moved, sold or mailed. The bank is tabs only and can only be
read while it is open.
]]

local _, Pod = ...
local ipairs, select = ipairs, select
local Util = Pod.Util
local Containers = {}
Pod.Containers = Containers

local BAG_INDEX = Enum.BagIndex
local BAG_IDS = { BAG_INDEX.Backpack, BAG_INDEX.Bag_1, BAG_INDEX.Bag_2, BAG_INDEX.Bag_3, BAG_INDEX.Bag_4,
	BAG_INDEX.ReagentBag }
-- All nine bank tabs: a tab not bought yet has 0 slots, so one fixed list works.
local BANK_IDS = {}
for tab = 1, 9 do
	BANK_IDS[tab] = BAG_INDEX["CharacterBankTab_"..tab]
end

-- The carried bags: backpack, the four bag slots and the reagent bag.
function Containers.GetBagIds()
	return BAG_IDS
end

function Containers.GetBankIds()
	return BANK_IDS
end

-- itemId, count, link, isLocked, isBound of one slot; nil when it is empty.
function Containers.GetItem(bag, slot)
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if info then
		return info.itemID, info.stackCount, info.hyperlink, info.isLocked, info.isBound
	end
end

-- The game writes in red, in an item's tooltip, what keeps this character from using it: a level, class or skill it
-- needs, an armour or weapon type, a recipe already known.
local function IsRed(color)
	local red, green, blue = Util.Plain(color and color.r), Util.Plain(color and color.g), Util.Plain(color and color.b)
	return red ~= nil and green ~= nil and blue ~= nil and red > 0.9 and green < 0.2 and blue < 0.2
end

function Containers.IsUnusable(bag, slot)
	local data = C_TooltipInfo.GetBagItem(bag, slot)
	for _, line in ipairs(data and data.lines or Util.EMPTY) do
		if IsRed(line.leftColor) or IsRed(line.rightColor) then
			return true
		end
	end
	return false
end

-- The first of a combined row's stacks ({ { bag, slot }, ... }) that still holds that item and is not locked (a stack
-- already attached to a mail, on the cursor, or being moved is locked); nil when there is none.
function Containers.FirstUnlocked(stacks, link)
	for _, stack in ipairs(stacks) do
		local _, _, slotLink, isLocked = Containers.GetItem(stack[1], stack[2])
		if slotLink == link and not isLocked then
			return stack[1], stack[2]
		end
	end
end

-- Every slot of the bags given, in order: for bag, slot in Containers.IterateSlots(bagIds) do ... end
function Containers.IterateSlots(bagIds)
	local index, slot = 1, 0
	local numSlots = C_Container.GetContainerNumSlots(bagIds[1])
	return function()
		slot = slot + 1
		while slot > numSlots do
			index = index + 1
			if not bagIds[index] then
				return nil
			end
			slot, numSlots = 1, C_Container.GetContainerNumSlots(bagIds[index])
		end
		return bagIds[index], slot
	end
end

-- { [itemKey] = count } of everything in the bags given.
function Containers.Scan(bagIds)
	local counts = {}
	for bag, slot in Containers.IterateSlots(bagIds) do
		local itemId, count = Containers.GetItem(bag, slot)
		if itemId then
			local key = "i:"..itemId
			counts[key] = (counts[key] or 0) + count
		end
	end
	return counts
end

-- How many of an item the bags given hold. Inside a cached refresh (Util.Cached) each set of bags is scanned once.
function Containers.Count(bagIds, itemKey)
	local cache = Util.cache
	if cache then
		local counts = cache[bagIds]
		if not counts then
			counts = Containers.Scan(bagIds)
			cache[bagIds] = counts
		end
		return counts[Util.ToItemKey(itemKey)] or 0
	end
	local itemId, total = Util.GetItemId(itemKey), 0
	for bag, slot in Containers.IterateSlots(bagIds) do
		local slotItemId, count = Containers.GetItem(bag, slot)
		if slotItemId == itemId then
			total = total + count
		end
	end
	return total
end

-- A special bag (a quiver, an herb bag) only takes items of its own family.
-- An item the game has not loaded has no family yet, and goes in no special bag.
local function Fits(bag, itemId)
	local _, family = C_Container.GetContainerNumFreeSlots(bag)
	if family == 0 then
		return true
	end
	local itemFamily = C_Item.GetItemFamily(itemId)
	return itemFamily ~= nil and bit.band(itemFamily, family) ~= 0
end

function Containers.FindEmptySlot(bagIds, itemId)
	for bag, slot in Containers.IterateSlots(bagIds) do
		if not Containers.GetItem(bag, slot) and Fits(bag, itemId) then
			return bag, slot
		end
	end
end

function Containers.GetNumFreeSlots(bagIds)
	local free = 0
	for _, bag in ipairs(bagIds) do
		free = free + C_Container.GetContainerNumFreeSlots(bag)
	end
	return free
end

-- True while any slot in the sets of bags given is locked (an item on its way somewhere).
function Containers.IsLocked(...)
	for i = 1, select("#", ...) do
		for bag, slot in Containers.IterateSlots((select(i, ...))) do
			local _, _, _, isLocked = Containers.GetItem(bag, slot)
			if isLocked then
				return true
			end
		end
	end
	return false
end

-- Moves a stack, or `count` of it, onto an empty slot. False when the game refused (the item came back to the cursor).
function Containers.MoveTo(bag, slot, destBag, destSlot, count)
	if count then
		C_Container.SplitContainerItem(bag, slot, count)
	else
		C_Container.PickupContainerItem(bag, slot)
	end
	C_Container.PickupContainerItem(destBag, destSlot)
	if CursorHasItem() then
		ClearCursor()
		return false
	end
	return true
end
