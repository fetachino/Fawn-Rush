--!nonstrict
-- Read-only leaderboard client. Sends a scope and request id, never a row or a user id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Constants.Net)
local Remotes = require(Shared.Net.Remotes)

local LeaderboardController = {}

local started = false
local connection = nil
local nextRequestId = 0
local pending = {}

function LeaderboardController.start()
	if started then return end
	local remote = Remotes.get(Net.REMOTES.LeaderboardData)
	if not remote then return end
	started = true
	connection = remote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		local callback = pending[payload.requestId]
		if not callback then return end
		pending[payload.requestId] = nil
		callback(type(payload.entries) == "table" and payload.entries or {}, type(payload.meta) == "table" and payload.meta or {})
	end)
end

function LeaderboardController.stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	started = false
	pending = {}
end

function LeaderboardController.request(scope: string, callback)
	if not started then
		LeaderboardController.start()
	end
	nextRequestId += 1
	if nextRequestId > 2147483000 then
		nextRequestId = 1
	end
	local requestId = nextRequestId
	pending[requestId] = callback
	local remote = Remotes.get(Net.REMOTES.LeaderboardRequest)
	if not remote then
		pending[requestId] = nil
		callback({}, { error = "remote_unavailable", persistent = false })
		return
	end
	remote:FireServer({ requestId = requestId, scope = scope })
	task.delay(12, function()
		local late = pending[requestId]
		if late then
			pending[requestId] = nil
			late({}, { error = "timeout", persistent = false })
		end
	end)
end

return LeaderboardController