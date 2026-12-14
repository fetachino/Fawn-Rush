--!nonstrict
-- Pure leaderboard keys, ranking and row validation. No Roblox services.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LeaderboardConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.LeaderboardConfig)

local LeaderboardRules = {}

local function isFinite(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function LeaderboardRules.weekIndex(now: number): number
	if not isFinite(now) then return 0 end
	return math.max(0, math.floor((now - LeaderboardConfig.WEEK_EPOCH) / LeaderboardConfig.WEEK_SECONDS))
end

function LeaderboardRules.weekKey(now: number): string
	return ("w%04d"):format(LeaderboardRules.weekIndex(now) + 1)
end

function LeaderboardRules.scopeKey(scope: string, now: number): string?
	if scope == "global" then return "global" end
	if scope == "weekly" then return "weekly_" .. LeaderboardRules.weekKey(now) end
	return nil
end

function LeaderboardRules.weekResetAt(now: number): number
	local index = LeaderboardRules.weekIndex(now)
	return LeaderboardConfig.WEEK_EPOCH + (index + 1) * LeaderboardConfig.WEEK_SECONDS
end

function LeaderboardRules.sanitizeRows(value): number?
	if not isFinite(value) then return nil end
	local rows = math.floor(value)
	if rows < 0 or rows > LeaderboardConfig.MAX_ROWS_PER_RUN then return nil end
	return rows
end

function LeaderboardRules.sanitizeLimit(value): number
	if not isFinite(value) then return LeaderboardConfig.DEFAULT_LIMIT end
	return math.clamp(math.floor(value), 1, LeaderboardConfig.MAX_ROWS)
end

function LeaderboardRules.compare(a, b): boolean
	if a.rows ~= b.rows then return a.rows > b.rows end
	return a.userId < b.userId
end

function LeaderboardRules.rank(entries, limit: number?)
	local sorted = table.clone(entries)
	table.sort(sorted, LeaderboardRules.compare)
	local capped = math.min(#sorted, LeaderboardRules.sanitizeLimit(limit))
	local ranked = {}
	for index = 1, capped do
		local entry = sorted[index]
		ranked[index] = { rank = index, userId = entry.userId, rows = entry.rows }
	end
	return ranked
end

return LeaderboardRules