--!nonstrict
-- Leaderboard limits and cadence. Global is all-time best rows; weekly uses a new store each Monday
-- 00:00 UTC so the previous week's rows cannot leak into the new board.

local LeaderboardConfig = {
	CACHE_SECONDS = 60,
	MAX_ROWS = 100,
	DEFAULT_LIMIT = 25,
	MAX_ROWS_PER_RUN = 10000000,
	SUBMIT_COOLDOWN = 5,
	WEEK_SECONDS = 604800,
	WEEK_EPOCH = 1704067200, -- 2024-01-01 00:00:00 UTC, a Monday
	STORE_PREFIX = "FawnRush_Leaderboard_v1",
	SCOPES = { global = true, weekly = true },
}

function LeaderboardConfig.validScope(scope: string): boolean
	return LeaderboardConfig.SCOPES[scope] == true
end

return LeaderboardConfig