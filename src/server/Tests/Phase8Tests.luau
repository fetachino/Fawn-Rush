--!nonstrict
-- Phase 8: leaderboard keys, ranking, memory backend, OrderedDataStore cache and stale fallback.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TestKit = require(script.Parent.TestKit)
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local LeaderboardRules = require(Shared.Progression.LeaderboardRules)
local LeaderboardStore = require(script.Parent.Parent.Data.LeaderboardStore)

local Phase8Tests = {}

local EPOCH = LeaderboardConfig.WEEK_EPOCH

local function newFakeStore()
	local fake = { values = {}, reads = 0, writes = 0, sorts = 0, fail = false }
	function fake:GetAsync(key)
		self.reads += 1
		if self.fail then error("store down") end
		return self.values[key]
	end
	function fake:SetAsync(key, value)
		self.writes += 1
		if self.fail then error("store down") end
		self.values[key] = value
	end
	function fake:UpdateAsync(key, transform)
		self.writes += 1
		if self.fail then error("store down") end
		local result = transform(self.values[key])
		if result ~= nil then self.values[key] = result end
		return result
	end
	function fake:GetSortedAsync(_ascending, limit)
		self.sorts += 1
		if self.fail then error("store down") end
		local list = {}
		for key, value in pairs(self.values) do list[#list + 1] = { key = key, value = value } end
		table.sort(list, function(a, b)
			if a.value ~= b.value then return a.value > b.value end
			return tonumber(a.key) < tonumber(b.key)
		end)
		local page = {}
		for index = 1, math.min(#list, limit) do page[index] = list[index] end
		return { GetCurrentPage = function() return page end }
	end
	return fake
end

local function newFakeStores()
	return { global = newFakeStore(), weekly = newFakeStore() }
end

function Phase8Tests.run()
	TestKit.describe("Leaderboard keys and validation", function()
		TestKit.it("weekly keys rotate on Monday 00:00 UTC", function()
			TestKit.expectEqual(LeaderboardRules.weekKey(EPOCH), "w0001", "epoch week")
			TestKit.expectEqual(LeaderboardRules.weekKey(EPOCH + LeaderboardConfig.WEEK_SECONDS - 1), "w0001", "last second")
			TestKit.expectEqual(LeaderboardRules.weekKey(EPOCH + LeaderboardConfig.WEEK_SECONDS), "w0002", "next week")
			TestKit.expectEqual(LeaderboardRules.weekResetAt(EPOCH + 10), EPOCH + LeaderboardConfig.WEEK_SECONDS, "reset instant")
		end)
		TestKit.it("scopes and rows are bounded", function()
			TestKit.expectEqual(LeaderboardRules.scopeKey("global", EPOCH), "global", "global key")
			TestKit.expectEqual(LeaderboardRules.scopeKey("weekly", EPOCH), "weekly_w0001", "weekly key")
			TestKit.expectEqual(LeaderboardRules.scopeKey("friends", EPOCH), nil, "unknown scope")
			TestKit.expectEqual(LeaderboardRules.sanitizeRows(42.9), 42, "whole rows")
			TestKit.expectEqual(LeaderboardRules.sanitizeRows(-1), nil, "negative rows")
			TestKit.expectEqual(LeaderboardRules.sanitizeRows(math.huge), nil, "infinite rows")
			TestKit.expectEqual(LeaderboardRules.sanitizeLimit(0), 1, "limit floor")
			TestKit.expectEqual(LeaderboardRules.sanitizeLimit(9999), LeaderboardConfig.MAX_ROWS, "limit cap")
		end)
		TestKit.it("ties sort by user id after rows", function()
			local ranked = LeaderboardRules.rank({ { userId = 9, rows = 10 }, { userId = 3, rows = 10 }, { userId = 4, rows = 20 } }, 10)
			TestKit.expectEqual(ranked[1].userId, 4, "higher rows first")
			TestKit.expectEqual(ranked[2].userId, 3, "lower id tie-break")
			TestKit.expectEqual(ranked[3].rank, 3, "rank sequence")
		end)
	end)

	TestKit.describe("Leaderboard memory backend", function()
		TestKit.it("keeps each player's best and ranks them", function()
			local board = LeaderboardStore.new(nil, function() return EPOCH end)
			TestKit.expectTrue(board:submit(1, 100), "first submit")
			TestKit.expectTrue(board:submit(1, 80), "lower submit")
			TestKit.expectTrue(board:submit(2, 120), "second player")
			local entries = board:get("global", 10)
			TestKit.expectEqual(#entries, 2, "two rows")
			TestKit.expectEqual(entries[1].userId, 2, "top player")
			TestKit.expectEqual(entries[1].rows, 120, "top rows")
			TestKit.expectEqual(entries[2].rows, 100, "best kept")
		end)
		TestKit.it("global and weekly stores are separate and weekly rotates", function()
			local clock = EPOCH
			local globalStore = newFakeStore()
			local weeklyByKey = {}
			local function factory(scope, now)
				if scope == "global" then return globalStore end
				local key = LeaderboardRules.weekKey(now)
				weeklyByKey[key] = weeklyByKey[key] or newFakeStore()
				return weeklyByKey[key]
			end
			local board = LeaderboardStore.new(factory, function() return clock end)
			TestKit.expectTrue(board:submit(7, 70), "submit")
			TestKit.expectEqual(#board:get("global", 10), 1, "global row")
			TestKit.expectEqual(#board:get("weekly", 10), 1, "weekly row")
			TestKit.expectEqual(weeklyByKey.w0001.values["7"], 70, "week one store written")
			clock += LeaderboardConfig.WEEK_SECONDS
			TestKit.expectEqual(#board:get("weekly", 10), 0, "new week starts empty")
			TestKit.expectEqual(#board:get("global", 10), 1, "global survives the week")
			TestKit.expectTrue(weeklyByKey.w0002 ~= nil, "week two gets a fresh store")
			TestKit.expectEqual(weeklyByKey.w0002.values["7"], nil, "old weekly row is absent")
		end)
		TestKit.it("invalid submissions are refused", function()
			local board = LeaderboardStore.new(nil, function() return EPOCH end)
			TestKit.expectFalse(board:submit(0, 10), "zero user")
			TestKit.expectFalse(board:submit(1, -5), "negative rows")
			TestKit.expectFalse(board:submit(1, 0 / 0), "NaN rows")
		end)
	end)

	TestKit.describe("Leaderboard cache and store failures", function()
		TestKit.it("serves a 60 second cache", function()
			local stores = newFakeStores()
			local fake = stores.global
			fake.values["1"] = 55
			local clock = EPOCH
			local board = LeaderboardStore.new(stores, function() return clock end)
			board:get("global", 10)
			TestKit.expectEqual(fake.sorts, 1, "first read")
			board:get("global", 10)
			TestKit.expectEqual(fake.sorts, 1, "cached read")
			clock += LeaderboardConfig.CACHE_SECONDS
			board:get("global", 10)
			TestKit.expectEqual(fake.sorts, 2, "cache expiry")
		end)
		TestKit.it("a store error serves the last cache as stale", function()
			local stores = newFakeStores()
			local fake = stores.global
			fake.values["1"] = 55
			local clock = EPOCH
			local board = LeaderboardStore.new(stores, function() return clock end)
			board:get("global", 10)
			fake.fail = true
			clock += LeaderboardConfig.CACHE_SECONDS
			local entries, meta = board:get("global", 10)
			TestKit.expectEqual(entries[1].rows, 55, "cached row kept")
			TestKit.expectTrue(meta.stale, "stale flagged")
			TestKit.expectEqual(meta.error, "store_unavailable", "error surfaced")
		end)
		TestKit.it("a store error without cache returns an empty stale board", function()
			local stores = newFakeStores()
			stores.global.fail = true
			local board = LeaderboardStore.new(stores, function() return EPOCH end)
			local entries, meta = board:get("global", 10)
			TestKit.expectEqual(#entries, 0, "no rows")
			TestKit.expectTrue(meta.stale, "stale flagged")
		end)
		TestKit.it("callers cannot mutate the cached rows", function()
			local stores = newFakeStores()
			stores.global.values["1"] = 55
			local board = LeaderboardStore.new(stores, function() return EPOCH end)
			local first = board:get("global", 10)
			first[1].rows = 999
			local second = board:get("global", 10)
			TestKit.expectEqual(second[1].rows, 55, "cache isolated")
		end)
		TestKit.it("store writes keep the maximum and skip lower runs", function()
			local stores = newFakeStores()
			local board = LeaderboardStore.new(stores, function() return EPOCH end)
			TestKit.expectTrue(board:submit(1, 50), "first write")
			TestKit.expectTrue(board:submit(1, 30), "lower write")
			TestKit.expectEqual(stores.global.values["1"], 50, "global maximum kept")
			TestKit.expectEqual(stores.weekly.values["1"], 50, "weekly maximum kept")
			TestKit.expectEqual(stores.global.writes, 2, "global updated atomically twice")
			TestKit.expectEqual(stores.weekly.writes, 2, "weekly updated atomically twice")
		end)
	end)
end

return Phase8Tests