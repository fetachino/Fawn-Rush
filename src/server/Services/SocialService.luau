--!nonstrict
-- Leaderboard service. Writes only server-owned run rows, reads through a 60 s cache and never
-- exposes a write remote. Names are resolved server-side; the client only chooses global or weekly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Constants.Net)
local Remotes = require(Shared.Net.Remotes)
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local LeaderboardRules = require(Shared.Progression.LeaderboardRules)
local Logger = require(Shared.Util.Logger)
local LeaderboardStore = require(script.Parent.Parent.Data.LeaderboardStore)

local SocialService = {}

local store = nil
local globalStore = nil
local weeklyStores = {}
local weeklyOrder = {}
local running = false
local lastSubmit = {}
local nameCache = {}

-- Each week gets its own OrderedDataStore. Reusing one weekly store would keep last week's rows.
local function weeklyStore(now: number)
	local key = LeaderboardRules.weekKey(now)
	local existing = weeklyStores[key]
	if existing then return existing end
	local ok, created = pcall(function()
		return DataStoreService:GetOrderedDataStore(LeaderboardConfig.STORE_PREFIX .. "_weekly_" .. key)
	end)
	if not ok or not created then
		Logger.warnOnce("social-weekly-store", "Social", "Weekly leaderboard store unavailable; using the session cache")
		return nil
	end
	weeklyStores[key] = created
	table.insert(weeklyOrder, key)
	while #weeklyOrder > 4 do
		weeklyStores[table.remove(weeklyOrder, 1)] = nil
	end
	return created
end

local function storeFor(scope: string, now: number)
	if game.GameId == 0 or not globalStore then return nil end
	if scope == "weekly" then return weeklyStore(now) end
	return globalStore
end

local function nameFor(userId: number): string
	local cached = nameCache[userId]
	if cached then return cached end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local resolved = ok and type(name) == "string" and name ~= "" and name or "Runner"
	nameCache[userId] = resolved
	return resolved
end

function SocialService.init()
	if game.GameId ~= 0 then
		local ok, created = pcall(function()
			return DataStoreService:GetOrderedDataStore(LeaderboardConfig.STORE_PREFIX .. "_global")
		end)
		if ok and created then
			globalStore = created
		else
			Logger.warnOnce("social-global-store", "Social", "Leaderboard stores unavailable; using a session-local board")
		end
	end
	store = LeaderboardStore.new(storeFor)
end

function SocialService.start()
	if running then return end
	running = true
	task.spawn(function()
		while running do
			task.wait(LeaderboardConfig.CACHE_SECONDS)
			if #Players:GetPlayers() > 0 then
				store:get("global", LeaderboardConfig.MAX_ROWS)
				store:get("weekly", LeaderboardConfig.MAX_ROWS)
			end
		end
	end)
end

function SocialService.stop()
	running = false
end

function SocialService.forget(player)
	lastSubmit[player] = nil
end

function SocialService.recordRun(player, run)
	if not player or type(run) ~= "table" or not store then return end
	local rows = LeaderboardRules.sanitizeRows(run.rows)
	if not rows then return end
	local now = os.clock()
	if lastSubmit[player] and now - lastSubmit[player] < LeaderboardConfig.SUBMIT_COOLDOWN then return end
	lastSubmit[player] = now
	local userId = player.UserId
	task.spawn(function()
		local ok, reason = store:submit(userId, rows)
		if not ok then
			Logger.warn("Social", ("Leaderboard write failed for %d: %s"):format(userId, tostring(reason)))
		end
	end)
end

function SocialService.request(player, payload)
	if not player or not store or type(payload) ~= "table" then return end
	local requestId = payload.requestId
	local scope = payload.scope
	if type(requestId) ~= "number" or requestId < 1 or requestId > 2147483000 or requestId % 1 ~= 0 then return end
	if type(scope) ~= "string" or not LeaderboardConfig.validScope(scope) then return end
	local entries, meta = store:get(scope, 10)
	local data = { requestId = requestId, scope = scope, entries = {}, meta = meta }
	for _, entry in ipairs(entries) do
		data.entries[#data.entries + 1] = {
			rank = entry.rank,
			name = nameFor(entry.userId),
			rows = entry.rows,
			isSelf = entry.userId == player.UserId,
		}
	end
	local remote = Remotes.get(Net.REMOTES.LeaderboardData)
	if remote then
		remote:FireClient(player, data)
	end
end

return SocialService