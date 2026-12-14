--!nonstrict
-- Presentation-only formatting for the run results card. Kept out of the screen so the rules are
-- deterministic and testable without Roblox instances.

local ResultsViewRules = {}

local function count(value): number
	return math.max(0, math.floor(tonumber(value) or 0))
end

function ResultsViewRules.progressLine(payload): string
	if type(payload) ~= "table" then return "" end
	local progression = type(payload.progression) == "table" and payload.progression or nil
	local best = progression and progression.newBest == true
		or (tonumber(payload.rows) or 0) > 0
			and tonumber(payload.bestRows) ~= nil
			and (tonumber(payload.rows) or 0) >= (tonumber(payload.bestRows) or 0)
	local parts = {}
	if best then
		table.insert(parts, "NEW BEST")
	end
	if progression then
		local before = count(progression.levelBefore)
		local after = count(progression.levelAfter)
		if after > before then
			table.insert(parts, ("LEVEL %d"):format(after))
		end
		local xp = count(progression.xpEarned)
		if xp > 0 then
			table.insert(parts, ("+%d XP"):format(xp))
		end
		local saved = count(progression.accountAcornsEarned)
		if saved > 0 and not best and after <= before then
			table.insert(parts, ("+%d SAVED"):format(saved))
		end
	end
	return table.concat(parts, "  ·  ")
end

return ResultsViewRules