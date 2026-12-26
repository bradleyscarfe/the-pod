--[[
Controls: what stands at the right of a setting's line, by its type (Pages.lua). Each function gets the list the line is in,
the setting, a function to call with a changed value, and one that lays the page out again. It returns the frame, a function
that shows the setting's value, and (a switch) what a click on the whole line does.
]]

local _, Pod = ...
local type = type
local Widget = Pod.Widget
local Options = Pod.Options

local CHOICE_WIDTH, TEXT_WIDTH, NUMBER_WIDTH, LONG_WIDTH = 200, 200, 120, 280

local Controls = {}
Options.Controls = Controls

function Controls.toggle(parent, setting, change)
	local switch = Widget.Switch:New(parent, change)
	switch.setting = setting.label
	return switch, function()
		local on = setting.get() and true or false
		if switch.checked ~= on then
			switch:SetChecked(on)
		end
	end, function() switch:Toggle() end
end

function Controls.choice(parent, setting, change)
	if setting.chips then
		local options = {}
		for i, value in ipairs(setting.values) do
			options[i] = { value = value[1], text = value[2] }
		end
		local chips = Widget.Chips:New(parent, options, change)
		return chips, function() chips:SetValue(setting.get()) end
	end
	local dropdown = Widget.Dropdown:New(parent, { width = CHOICE_WIDTH, maxRows = 8, side = "BOTTOMRIGHT", menuParent = UIParent,
		options = setting.values, onPick = change })
	return dropdown, function() dropdown:SetValue(setting.get()) end
end

function Controls.slider(parent, setting, change)
	local slider = Widget.Slider:New(parent, { low = setting.low, high = setting.high, step = setting.step or 1, unit = setting.unit, onChange = change })
	return slider, function() slider:SetValue(setting.get()) end
end

local function Field(kind, width)
	return function(parent, setting, change)
		local box = Widget.TextBox:New(parent, { width = setting.check and LONG_WIDTH or width, hint = setting.hint, kind = kind, onCommit = function(value)
			if value and setting.check then
				local fine, problem = setting.check(value)
				if not fine then
					return problem
				end
			end
			change(value)
		end })
		local holder = box.holder
		holder.box = box
		return holder, function() box:SetValue(setting.get()) end
	end
end
Controls.text, Controls.number, Controls.money = Field("text", TEXT_WIDTH), Field("number", NUMBER_WIDTH), Field("money", TEXT_WIDTH)

function Controls.button(parent, setting)
	return Widget.Button:New(parent, { label = setting.text, onClick = setting.onClick }), function() end
end

-- What is being typed in a field of The Pod's is saved: before another page, another group or no window at all.
function Options.LeaveField()
	local focus = GetCurrentKeyBoardFocus()
	if focus and focus.holder and focus.ClearFocus then
		focus:ClearFocus()
	end
end

function Options.IsShown(setting)
	return not setting.shown or setting.shown()
end
