--[[
Queue: the one engine for what an addon does step by step (mail, buying, selling, banking).
A queue holds a list of jobs and runs them one at a time. It moves on the moment the game reports the result,
never after a fixed wait; a once-a-second check and a timeout are only there in case an event never comes.

  local queue = Pod.Queue:New({ onChange = function(queue) end, onFinish = function(queue, reason) end,
      stopOnFail = true })
  queue:Add(job)   queue:Start()   queue:Cancel(reason)

A job is a plain table. Its state is "pending", "running", "done", "failed" or "skipped".
  label     text for progress displays
  run       function(job, queue): does the action. Returns "done", "skipped" or "failed" (with a reason) when the
            result is known at once, "retry" when it could not act yet (run again at the next event), or nothing
            to wait for the game.
  on        list of game events that can settle or retry the job
  check     function(job, event, ...): called for each of those events and once a second (event is nil then).
            Returns a state like run does, or nothing to keep waiting.
  timeout   seconds to wait before the job fails (default 10)
  tick      seconds between the fallback checks (default 1)
]]

local _, Pod = ...
local ipairs, wipe = ipairs, wipe
local Util = Pod.Util

local Queue = Pod.Class("Queue")

local TICK = 1
local DEFAULT_TIMEOUT = 10
local FINAL = { done = true, failed = true, skipped = true }

function Queue:Init(options)
	self.options = options or {}
	self.jobs = {}
	self.index = 1
	self.state = "idle" -- "idle" or "running"
	self.listening = {}
	self.tickId = 0
end

function Queue:Add(job)
	job.state = "pending"
	self.jobs[#self.jobs + 1] = job
	self:Listen(job)
	return job
end

function Queue:IsBusy()
	return self.state ~= "idle"
end

function Queue:Current()
	return self:IsBusy() and self.jobs[self.index] or nil
end

-- How many jobs ended in the given state ("done" when none is named), and how many jobs there are.
function Queue:Count(state)
	local count = 0
	for _, job in ipairs(self.jobs) do
		if job.state == (state or "done") then
			count = count + 1
		end
	end
	return count, #self.jobs
end

function Queue:Start()
	if self.state == "idle" and #self.jobs > 0 then
		self.state = "running"
		self:Advance()
	end
end

-- Stops the queue: every job not finished yet is skipped. `reason` is handed to options.onFinish.
function Queue:Cancel(reason)
	if not self:IsBusy() then
		return
	end
	for _, job in ipairs(self.jobs) do
		if not FINAL[job.state] then
			job.state = "skipped"
		end
	end
	self:Finish(reason or "cancelled")
end

function Queue:Changed()
	if self.options.onChange then
		self.options.onChange(self)
	end
end

function Queue:Finish(reason)
	self.state = "idle"
	self.tickId = self.tickId + 1
	if self.options.onFinish then
		self.options.onFinish(self, reason)
	end
	wipe(self.jobs)
	self.index = 1
	self:Changed()
end

function Queue:Listen(job)
	for _, event in ipairs(job.on or Util.EMPTY) do
		if not self.listening[event] then
			self.listening[event] = true
			Pod.RegisterEvent(event, function(...)
				self:Poke(...)
			end)
		end
	end
end

local function Listens(job, event)
	for _, name in ipairs(job.on or Util.EMPTY) do
		if name == event then
			return true
		end
	end
	return false
end

-- An event arrived (or, with no event, a second passed): retry or check the running job.
function Queue:Poke(event, ...)
	local job = self:Current()
	if not job or job.state ~= "running" or (event and not Listens(job, event)) then
		return
	end
	if job.retrying then
		self:Run(job)
	elseif job.check then
		self:Settle(job, job.check(job, event, ...))
	end
end

function Queue:Tick(tickId)
	local job = self:Current()
	if tickId ~= self.tickId or not job or job.state ~= "running" then
		return
	end
	if GetTime() - job.startedAt >= (job.timeout or DEFAULT_TIMEOUT) then
		return self:Settle(job, "failed", "The game did not answer.")
	end
	self:Poke()
	if tickId == self.tickId then
		C_Timer.After(job.tick or TICK, function() self:Tick(tickId) end)
	end
end

function Queue:Run(job)
	job.retrying = nil
	if job.state == "pending" then
		job.state = "running"
		job.startedAt = GetTime()
		self.tickId = self.tickId + 1
		local tickId = self.tickId
		C_Timer.After(job.tick or TICK, function() self:Tick(tickId) end)
		self:Changed()
	end
	self:Settle(job, job.run(job, self))
end

function Queue:Settle(job, result, reason)
	if job.state ~= "running" or not result then
		return
	end
	if result == "retry" then
		job.retrying = true
		return
	end
	job.state, job.reason = result, reason
	if result == "failed" and self.options.stopOnFail then
		return self:Cancel(reason or "failed")
	end
	self.index = self.index + 1
	self:Changed()
	self:Advance()
end

function Queue:Advance()
	if self.state ~= "running" then
		return
	end
	local job = self.jobs[self.index]
	if not job then
		return self:Finish()
	elseif job.state == "pending" then
		self:Run(job)
	elseif job.retrying then
		self:Run(job)
	end
end
