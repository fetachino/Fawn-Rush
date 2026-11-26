--!nonstrict
-- Presentation-only projections for the tasks and rewards screen. No mutation and no trust: the
-- server owns completion, rewards and claims; these rows only describe a ProfileSync snapshot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MissionConfig = require(Shared.Config.MissionConfig)
local AchievementConfig = require(Shared.Config.AchievementConfig)
local DailyRewardConfig = require(Shared.Config.DailyRewardConfig)

local RewardViewRules = {}

local PERIOD_LABEL = { daily = "Daily", weekly = "Weekly" }
local METRIC_LABEL = {
	bestDistance = "Best distance",
	totalNearMisses = "Near-misses",
	standardAnimalsOwned = "Animals owned",
	level = "Level",
	worldsUnlocked = "Worlds unlocked",
	totalRuns = "Runs",
}

local function missionDefinition(kind: string, id: string)
	local list = kind == "weekly" and MissionConfig.WEEKLY or MissionConfig.DAILY
	for _, definition in ipairs(list) do
		if definition.id == id then return definition end
	end
	return nil
end

local function rewardText(reward): string
	if type(reward) ~= "table" then return "" end
	local acorns = math.max(0, math.floor(tonumber(reward.acorns) or 0))
	local xp = math.max(0, math.floor(tonumber(reward.xp) or 0))
	local parts = {}
	if acorns > 0 then
		table.insert(parts, ("+%d acorns"):format(acorns))
	end
	if xp > 0 then
		table.insert(parts, ("+%d XP"):format(xp))
	end
	return table.concat(parts, " · ")
end

local function missionRow(kind: string, entry, previous: boolean)
	if type(entry) ~= "table" then return nil end
	local definition = missionDefinition(kind, entry.id)
	local target = math.max(1, math.floor(tonumber(entry.target) or (definition and definition.target) or 1))
	local progress = math.clamp(math.floor(tonumber(entry.progress) or 0), 0, target)
	local ready = entry.complete == true and entry.claimed ~= true
	local state = entry.claimed == true and "claimed" or (ready and "ready" or "active")
	return {
		id = entry.id,
		kind = "mission",
		title = (definition and definition.description) or ("Mission " .. tostring(entry.id)),
		detail = table.concat({
			previous and "Previous period" or (PERIOD_LABEL[kind] or "Mission"),
			("%d / %d"):format(progress, target),
		}, " · "),
		progress = progress,
		target = target,
		ratio = progress / target,
		reward = rewardText(entry.reward or (definition and definition.reward)),
		state = state,
	}
end

function RewardViewRules.missionRows(snapshot, kind: string)
	if type(snapshot) ~= "table" or type(snapshot.missions) ~= "table" then return {} end
	local state = snapshot.missions[kind]
	if type(state) ~= "table" then return {} end
	local rows = {}
	for _, entry in ipairs(type(state.pending) == "table" and state.pending or {}) do
		local row = missionRow(kind, entry, true)
		if row then
			table.insert(rows, row)
		end
	end
	for _, definition in ipairs(kind == "weekly" and MissionConfig.WEEKLY or MissionConfig.DAILY) do
		local entry = type(state.entries) == "table" and state.entries[definition.id] or nil
		if not entry then
			entry = { id = definition.id, target = definition.target, progress = 0, complete = false, claimed = false, reward = definition.reward }
		end
		local row = missionRow(kind, entry, false)
		if row then
			table.insert(rows, row)
		end
	end
	return rows
end

local function metricValue(snapshot, metric: string): number
	local stats = type(snapshot.stats) == "table" and snapshot.stats or {}
	if metric == "bestDistance" then return math.max(0, math.floor(tonumber(stats.bestDistance) or 0)) end
	if metric == "totalNearMisses" then return math.max(0, math.floor(tonumber(stats.totalNearMisses) or 0)) end
	if metric == "totalRuns" then return math.max(0, math.floor(tonumber(stats.totalRuns) or 0)) end
	if metric == "level" then return math.max(0, math.floor(tonumber(snapshot.level) or 0)) end
	if metric == "standardAnimalsOwned" then
		local animals = type(snapshot.animals) == "table" and snapshot.animals or {}
		return math.max(0, math.floor(tonumber(animals.standardOwned) or 0))
	end
	if metric == "worldsUnlocked" then
		local count = 0
		for _, unlocked in pairs(type(snapshot.worlds) == "table" and snapshot.worlds.unlocked or {}) do
			if unlocked then
				count += 1
			end
		end
		return count
	end
	return 0
end

function RewardViewRules.achievementRows(snapshot)
	if type(snapshot) ~= "table" then return {} end
	local entries = type(snapshot.achievements) == "table" and snapshot.achievements.entries or {}
	local rows = {}
	for _, definition in ipairs(AchievementConfig.LIST) do
		local entry = type(entries) == "table" and entries[definition.id] or nil
		local target = math.max(1, math.floor(tonumber(definition.target) or 1))
		local value = math.clamp(metricValue(snapshot, definition.metric), 0, target)
		local ready = entry and entry.complete == true and entry.claimed ~= true
		local state = entry and entry.claimed == true and "claimed" or (ready and "ready" or "active")
		if entry and entry.complete == true then
			value = target
		end
		table.insert(rows, {
			id = definition.id,
			kind = "achievement",
			title = definition.description,
			detail = ("%s · %d / %d"):format(METRIC_LABEL[definition.metric] or definition.category, value, target),
			progress = value,
			target = target,
			ratio = value / target,
			reward = rewardText(definition.reward),
			state = state,
		})
	end
	return rows
end

function RewardViewRules.dailySlots(snapshot)
	local rewards = DailyRewardConfig.REWARDS
	local slots = {}
	local daily = type(snapshot) == "table" and snapshot.dailyReward or nil
	if type(daily) ~= "table" then return slots end
	local nextSlot = math.clamp(math.floor(tonumber(daily.nextSlot) or 1), 1, #rewards)
	local claimedSlot = ((nextSlot - 2) % #rewards) + 1
	local todaySlot = daily.claimedToday == true and claimedSlot or nextSlot
	for slot, amount in ipairs(rewards) do
		local state = "upcoming"
		if slot == todaySlot then
			state = daily.claimedToday == true and "claimed" or (daily.eligible == true and "today" or "locked")
		end
		table.insert(slots, {
			id = slot,
			kind = "daily",
			slot = slot,
			amount = amount,
			detail = daily.claimedToday == true and "Today's reward is saved" or "Reward schedule",
			state = state,
			label = ("Day %d"):format(slot),
			reward = ("+%d acorns"):format(amount),
		})
	end
	return slots
end

function RewardViewRules.summary(snapshot)
	if type(snapshot) ~= "table" then
		return { missions = 0, achievements = 0, daily = 0, total = 0 }
	end
	local missions = math.max(0, math.floor(tonumber(snapshot.missionReadyCount) or 0))
	local achievements = 0
	if type(snapshot.achievements) == "table" then
		achievements = math.max(0, math.floor(tonumber(snapshot.achievements.ready) or 0))
	end
	local daily = 0
	if type(snapshot.dailyReward) == "table" and snapshot.dailyReward.eligible == true then
		daily = 1
	end
	return { missions = missions, achievements = achievements, daily = daily, total = missions + achievements + daily }
end

return RewardViewRules