--!nonstrict
-- Presentation-only projections of a server-authored profile snapshot. No authority, no mutation:
-- the client uses these to render progress and to decide whether a claim button can be pressed.

local ProfileViewRules = {}

local function withCommas(value: number): string
	local whole = math.max(0, math.floor(tonumber(value) or 0))
	local text = tostring(whole)
	local grouped = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (grouped:gsub("^,", ""))
end

ProfileViewRules.formatCount = withCommas

function ProfileViewRules.summary(snapshot)
	if type(snapshot) ~= "table" or snapshot.status ~= "ready" then
		return { ready = false, levelText = "LV —", xpText = "", acornText = "—", xpRatio = 0 }
	end
	local into = math.max(0, tonumber(snapshot.xpIntoLevel) or 0)
	local needed = math.max(0, tonumber(snapshot.xpNeeded) or 0)
	local ratio = needed > 0 and math.clamp(into / needed, 0, 1) or (needed == 0 and 1 or 0)
	local acorns = type(snapshot.currencies) == "table" and tonumber(snapshot.currencies.acorns) or 0
	return {
		ready = true,
		level = math.max(1, math.floor(tonumber(snapshot.level) or 1)),
		levelText = "LV " .. tostring(math.max(1, math.floor(tonumber(snapshot.level) or 1))),
		xpText = ("%d / %d XP"):format(math.floor(into), math.floor(needed)),
		acornText = withCommas(acorns),
		xpRatio = ratio,
	}
end

-- WorldUnlock accepts either a full profile or this compact projection.
function ProfileViewRules.worldProgress(snapshot)
	if type(snapshot) ~= "table" or snapshot.status ~= "ready" then return nil end
	local stats = type(snapshot.stats) == "table" and snapshot.stats or {}
	return {
		level = math.max(1, math.floor(tonumber(snapshot.level) or 1)),
		lifetimeRows = math.max(0, math.floor(tonumber(stats.totalDistance) or 0)),
		worlds = snapshot.worlds,
	}
end

-- A button model for the lobby daily-reward entry point.
function ProfileViewRules.dailyButton(snapshot)
	local empty = { visible = false, enabled = false, text = "DAILY", detail = "" }
	if type(snapshot) ~= "table" or snapshot.status ~= "ready" then return empty end
	local daily = snapshot.dailyReward
	if type(daily) ~= "table" then return empty end
	if daily.claimedToday then
		return { visible = true, enabled = false, text = "CLAIMED", detail = "Back tomorrow" }
	end
	if daily.eligible then
		local slot = math.max(1, math.floor(tonumber(daily.nextSlot) or 1))
		local reward = math.max(0, math.floor(tonumber(daily.nextReward) or 0))
		return {
			visible = true,
			enabled = true,
			text = ("DAILY +%d"):format(reward),
			detail = ("Day %d of 7"):format(slot),
		}
	end
	return { visible = true, enabled = false, text = "DAILY", detail = "Unavailable" }
end

return ProfileViewRules