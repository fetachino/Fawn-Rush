--!nonstrict
-- Client mirror of the server profile plus the only legal progression intents. The server stays
-- authoritative: this controller never edits XP, currency, ownership or claim state locally.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Constants.Net)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)

local ProfileController = {}
ProfileController.updated = Signal.new()
ProfileController.result = Signal.new()

local snapshot = nil
local status = "loading"
local reason = nil
local started = false
local nextRequestId = 0
local pending = {}

local function publish()
	ProfileController.updated:Fire(snapshot, status, reason)
end

local function apply(payload)
	if type(payload) ~= "table" then return end
	if payload.status == "ready" then
		snapshot = payload
		status = "ready"
		reason = nil
		pending.sync = nil
	else
		snapshot = nil
		status = type(payload.status) == "string" and payload.status or "unavailable"
		reason = type(payload.reason) == "string" and payload.reason or nil
	end
	publish()
end

function ProfileController.get()
	return snapshot
end

function ProfileController.status(): string
	return status
end

function ProfileController.reason(): string?
	return reason
end

function ProfileController.isReady(): boolean
	return status == "ready" and snapshot ~= nil
end

function ProfileController.isPending(action: string): boolean
	return pending[action] ~= nil
end

-- A dropped remote must not leave a claim button permanently busy.
function ProfileController.clearPending(action: string)
	pending[action] = nil
end

local function send(payload): boolean
	local remote = Remotes.get(Net.REMOTES.ProfileRequest)
	if not remote then return false end
	remote:FireServer(payload)
	return true
end

local function begin(action: string, id: string?, slot: string?, extra: { [string]: any }?): number
	nextRequestId += 1
	if nextRequestId > 2147483000 then
		nextRequestId = 1
	end
	local requestId = nextRequestId
	pending[action] = requestId
	local payload = { requestId = requestId, action = action }
	if id then
		payload.id = id
	end
	if slot then
		payload.slot = slot
	end
	if type(extra) == "table" then
		for key, value in pairs(extra) do
			payload[key] = value
		end
	end
	if not send(payload) then
		pending[action] = nil
		ProfileController.result:Fire({
			requestId = requestId,
			action = action,
			success = false,
			reason = "network_unavailable",
		})
	end
	return requestId
end

function ProfileController.request(action: string): number
	return begin(action)
end

function ProfileController.claimDaily(): number
	return ProfileController.request("claim_daily")
end

function ProfileController.claimMissions(): number
	return ProfileController.request("claim_missions_ready")
end

function ProfileController.claimAchievements(): number
	return ProfileController.request("claim_achievements_ready")
end

function ProfileController.unlockAnimal(animalId: string): number
	return begin("unlock_animal", animalId)
end

function ProfileController.selectAnimal(animalId: string): number
	return begin("select_animal", animalId)
end

function ProfileController.buyCosmetic(itemId: string): number
	return begin("buy_cosmetic", itemId)
end

function ProfileController.equipCosmetic(slot: string, itemId: string?): number
	return begin("equip_cosmetic", itemId, slot)
end

function ProfileController.updateSettings(reducedMotion: boolean, textScale: number): number
	return begin("update_settings", nil, nil, { reducedMotion = reducedMotion, textScale = textScale })
end

function ProfileController.start()
	if started then return end
	started = true
	task.spawn(function()
		local syncOk, syncRemote = pcall(Remotes.await, Net.REMOTES.ProfileSync, 20)
		if not syncOk then
			warn("[Profile] ProfileSync unavailable: " .. tostring(syncRemote))
			return
		end
		syncRemote.OnClientEvent:Connect(apply)

		local resultOk, resultRemote = pcall(Remotes.await, Net.REMOTES.ProgressionResult, 20)
		if resultOk then
			resultRemote.OnClientEvent:Connect(function(payload)
				if type(payload) ~= "table" then return end
				if type(payload.action) == "string" then
					pending[payload.action] = nil
				end
				ProfileController.result:Fire(payload)
			end)
		else
			warn("[Profile] ProgressionResult unavailable: " .. tostring(resultRemote))
		end

		-- The server may have pushed the profile before this controller connected.
		ProfileController.request("sync")
	end)
end

return ProfileController