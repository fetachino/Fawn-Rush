--!nonstrict
-- OrderedDataStore leaderboard with a 60 s cache. A store error serves the last cache rather than an
-- empty board. Tests inject a fake store and clock; the memory backend is used when Studio has no
-- DataStore and by the test suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local LeaderboardRules = require(Shared.Progression.LeaderboardRules)

local LeaderboardStore = {}
LeaderboardStore.__index = LeaderboardStore

local function cloneEntries(entries)
	local copy = {}
	for index, entry in ipairs(entries) do
		copy[index] = { rank = entry.rank, userId = entry.userId, rows = entry.rows }
	end
	return copy
end

function LeaderboardStore.new(stores, clock)
	return setmetatable({
		stores = stores,
		clock = clock or os.time,
		rows = {},
		cache = {},
	}, LeaderboardStore)
end

function LeaderboardStore:_storeFor(scope: string, now: number)
	if type(self.stores) == "function" then
		return self.stores(scope, now)
	end
	return self.stores and self.stores[scope] or nil
end

function LeaderboardStore:isPersistent(now: number): boolean
	return self:_storeFor("global", now) ~= nil and self:_storeFor("weekly", now) ~= nil
end

function LeaderboardStore:_readMemory(key: string, limit: number)
	local source = self.rows[key] or {}
	local entries = {}
	for userId, rows in pairs(source) do
		entries[#entries + 1] = { userId = userId, rows = rows }
	end
	return LeaderboardRules.rank(entries, limit)
end

function LeaderboardStore:_readStore(scope: string, limit: number, now: number)
	local store = self:_storeFor(scope, now)
	if not store then return nil, "store_unavailable" end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, limit)
	end)
	if not ok or not pages then return nil, "store_unavailable" end
	local pageOk, page = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not pageOk or type(page) ~= "table" then return nil, "store_unavailable" end
	local entries = {}
	for _, record in ipairs(page) do
		local userId = tonumber(record.key)
		local rows = tonumber(record.value)
		if userId and userId > 0 and userId % 1 == 0 and rows then
			local clean = LeaderboardRules.sanitizeRows(rows)
			if clean then
				entries[#entries + 1] = { userId = userId, rows = clean }
			end
		end
	end
	return LeaderboardRules.rank(entries, limit)
end

function LeaderboardStore:get(scope: string, limit: number?)
	local now = self.clock()
	local key = LeaderboardRules.scopeKey(scope, now)
	if not key then return {}, { stale = true, persistent = self:isPersistent(now), error = "invalid_scope" } end
	local capped = LeaderboardRules.sanitizeLimit(limit)
	local cached = self.cache[key]
	if cached and now - cached.fetchedAt < LeaderboardConfig.CACHE_SECONDS then
		return cloneEntries(cached.entries), {
			stale = false,
			persistent = self:isPersistent(now),
			updatedAt = cached.fetchedAt,
			weekResetAt = scope == "weekly" and LeaderboardRules.weekResetAt(now) or nil,
		}
	end
	local entries, readError
	if self:_storeFor(scope, now) then
		entries, readError = self:_readStore(scope, capped, now)
	else
		entries = self:_readMemory(key, capped)
	end
	if entries then
		self.cache[key] = { entries = entries, fetchedAt = now }
		return cloneEntries(entries), {
			stale = false,
			persistent = self:isPersistent(now),
			updatedAt = now,
			weekResetAt = scope == "weekly" and LeaderboardRules.weekResetAt(now) or nil,
		}
	end
	if cached then
		return cloneEntries(cached.entries), {
			stale = true,
			persistent = self:isPersistent(now),
			updatedAt = cached.fetchedAt,
			error = readError,
			weekResetAt = scope == "weekly" and LeaderboardRules.weekResetAt(now) or nil,
		}
	end
	return {}, { stale = true, persistent = self:isPersistent(now), error = readError }
end

function LeaderboardStore:submit(userId: number, rows): (boolean, string?)
	if type(userId) ~= "number" or userId <= 0 or userId % 1 ~= 0 then return false, "invalid_user" end
	local clean = LeaderboardRules.sanitizeRows(rows)
	if not clean then return false, "invalid_rows" end
	local now = self.clock()
	for _, scope in ipairs({ "global", "weekly" }) do
		local key = LeaderboardRules.scopeKey(scope, now)
		local store = self:_storeFor(scope, now)
		if store then
			local writeOk = pcall(function()
				store:UpdateAsync(tostring(userId), function(current)
					local existing = tonumber(current)
					if existing and existing >= clean then
						return existing
					end
					return clean
				end)
			end)
			if not writeOk then return false, "store_unavailable" end
		else
			self.rows[key] = self.rows[key] or {}
			self.rows[key][userId] = math.max(self.rows[key][userId] or 0, clean)
		end
		self.cache[key] = nil
	end
	return true, nil
end

return LeaderboardStore