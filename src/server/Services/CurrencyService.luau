--!nonstrict
-- Sole currency mutation gateway. Clients never provide amounts, balances, sources or sinks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.ProgressionConfig)
local CurrencyRules = require(Shared.Progression.CurrencyRules)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Logger = require(Shared.Util.Logger)

local CurrencyService = {}

local GRANT_SOURCES = {
	run_reward = true,
	mission = true,
	achievement = true,
	daily_reward = true,
	level_reward = true,
	purchase = true,
}
local SPEND_SINKS = { animal_unlock = true, cosmetic_unlock = true }

local function fieldNames(currency: string)
	if currency == "acorns" then return "acorns", "acornsEarned", "acornsSpent" end
	return nil
end

function CurrencyService.grant(player, currency: string, amount: number, source: string)
	if currency ~= "acorns" or not GRANT_SOURCES[source] or not CurrencyRules.isAmount(amount) then
		return false, "invalid_grant", 0
	end
	local balanceKey, earnedKey = fieldNames(currency)
	local actual = 0
	local newBalance = 0
	local ok, reason = PlayerDataService.mutate(player, "currency_grant:" .. source, function(profile)
		local balance, granted = CurrencyRules.grant(profile.currencies[balanceKey], amount, Config.MAX_CURRENCY)
		actual = granted
		newBalance = balance
		profile.currencies[balanceKey] = balance
		profile.currencies[earnedKey] = math.min(Config.MAX_CURRENCY, profile.currencies[earnedKey] + granted)
	end)
	if not ok then return false, reason, 0 end
	if actual < amount then
		Logger.warn("Economy", ("Currency cap clipped %d acorn(s) for %d"):format(amount - actual, player.UserId))
	end
	return true, newBalance, actual
end

-- afterSpend is a server-only transaction hook used to atomically grant the purchased animal.
-- Receipt-backed grant. The purchase marker and the acorns are written in one profile mutation,
-- then flushed before the receipt is acknowledged. Repeating the id returns already=true.
function CurrencyService.grantPurchase(player, amount: number, purchaseId: string)
	if not CurrencyRules.isAmount(amount) or type(purchaseId) ~= "string" or #purchaseId == 0 or #purchaseId > 64 then
		return false, "invalid_purchase", false
	end
	local already = false
	local ok, reason = PlayerDataService.mutate(player, "purchase:" .. purchaseId, function(profile)
		profile.purchases = profile.purchases or { processed = {} }
		profile.purchases.processed = profile.purchases.processed or {}
		if profile.purchases.processed[purchaseId] == true then
			already = true
			return true
		end
		local balance, granted = CurrencyRules.grant(profile.currencies.acorns, amount, Config.MAX_CURRENCY)
		profile.currencies.acorns = balance
		profile.currencies.acornsEarned = math.min(Config.MAX_CURRENCY, profile.currencies.acornsEarned + granted)
		profile.purchases.processed[purchaseId] = true
		return true
	end)
	if not ok then return false, reason, false end
	local saved, saveReason = PlayerDataService.flush(player)
	if not saved then return false, "save_failed:" .. tostring(saveReason), false end
	return true, nil, already
end

function CurrencyService.trySpend(player, currency: string, amount: number, sink: string, afterSpend)
	if currency ~= "acorns" or not SPEND_SINKS[sink] or not CurrencyRules.isAmount(amount) then
		return false, "invalid_spend", nil
	end
	local balanceKey, _, spentKey = fieldNames(currency)
	local newBalance
	local ok, result, detail = PlayerDataService.mutate(player, "currency_spend:" .. sink, function(profile)
		local allowed, balance, reason = CurrencyRules.spend(profile.currencies[balanceKey], amount, Config.MAX_CURRENCY)
		if not allowed then return false, reason end
		profile.currencies[balanceKey] = balance
		profile.currencies[spentKey] = math.min(Config.MAX_CURRENCY, profile.currencies[spentKey] + amount)
		newBalance = balance
		if afterSpend then
			local committed, commitReason = afterSpend(profile)
			if committed == false then return false, commitReason or "transaction_rejected" end
		end
		return true
	end)
	if not ok then return false, result, nil end
	return true, newBalance, detail
end

return CurrencyService
