--[[
Class: the one way to make a (non-frame) class. Widgets are frames and use Widget.Register instead.

	local Queue = Pod.Class("Queue")          -- a new class, stored as Pod.Queue
	local Special = Pod.Class("Special", Queue)   -- built on another class
	local queue = Queue:New(options)          -- makes an object and calls queue:Init(options)

A child that needs its parent's set-up calls it by name: Pod.Queue.Init(self, options).
]]

local _, Pod = ...
local setmetatable = setmetatable

local Base = {}
Base.__index = Base

function Base:New(...)
	local object = setmetatable({}, self)
	object:Init(...)
	return object
end

function Base:Init()
end

function Pod.Class(name, parent)
	local class = setmetatable({}, parent or Base)
	class.__index = class
	Pod[name] = class
	return class
end
