--[[
Init: The Pod's start, and the game events every addon hears through it.

	ThePod.RegisterEvent("BAG_UPDATE", callback)     -- callback(event, ...); one game frame for all of the addons
	ThePod.UnregisterEvent("BAG_UPDATE", callback)
	ThePod.Print("Sent %d mails.", count)

An error in one callback is reported to the game's error handler, and the others carry on.
]]

local FOLDER, Pod = ...
local ipairs, select, tostring, pcall, format, geterrorhandler = ipairs, select, tostring, pcall, format, geterrorhandler
_G.ThePod = Pod

Pod.folder = FOLDER

function Pod.Print(text, ...)
	DEFAULT_CHAT_FRAME:AddMessage(select("#", ...) > 0 and format(text, ...) or tostring(text))
end

-- Runs a function; an error in it is reported and goes no further.
function Pod.Run(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		geterrorhandler()(err)
	end
end

-- Lists of callbacks. Adding or taking away makes a new list, so one that is being run never changes under it.
function Pod.ListWith(callbacks, callback)
	local copy = {}
	for i, each in ipairs(callbacks or {}) do
		copy[i] = each
	end
	copy[#copy + 1] = callback
	return copy
end

function Pod.ListWithout(callbacks, callback)
	local kept = {}
	for _, each in ipairs(callbacks or {}) do
		if each ~= callback then
			kept[#kept + 1] = each
		end
	end
	return #kept > 0 and kept or nil
end

function Pod.RunList(callbacks, ...)
	if callbacks then
		for _, callback in ipairs(callbacks) do
			Pod.Run(callback, ...)
		end
	end
end

local frame, handlers = CreateFrame("Frame"), {}

function Pod.RegisterEvent(event, callback)
	if not handlers[event] then
		frame:RegisterEvent(event)
	end
	handlers[event] = Pod.ListWith(handlers[event], callback)
end

function Pod.UnregisterEvent(event, callback)
	if handlers[event] then
		handlers[event] = Pod.ListWithout(handlers[event], callback)
		if not handlers[event] then
			frame:UnregisterEvent(event)
		end
	end
end

frame:SetScript("OnEvent", function(_, event, ...)
	Pod.RunList(handlers[event], event, ...)
end)
