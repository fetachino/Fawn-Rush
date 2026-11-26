--!nonstrict
-- Server-owned cosmetic ownership and free-after-unlock equipping. Purchases spend acorns through
-- CurrencyService so the spend and the grant commit in one profile mutation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local CosmeticRules = require(Shared.Progression.CosmeticRules)
local PlayerDataService = require(script.Parent.PlayerDataService)
local CurrencyService = require(script.Parent.CurrencyService)

local InventoryService = {}

local function grantToProfile(profile, itemId: string): boolean
	if profile.cosmetics.owned[itemId] then return false, "already_owned" end
	profile.cosmetics.owned[itemId] = true
	return true
end

function InventoryService.purchase(player, itemId: string)
	local profile = PlayerDataService.get(player)
	if not profile then return false, "profile_unavailable" end
	local item = CosmeticConfig.get(itemId)
	if not item then return false, "unknown_cosmetic" end
	if CosmeticRules.owned(profile, itemId) then return false, "already_owned" end
	if profile.currencies.acorns < item.price then return false, "insufficient_funds" end
	local success, result = CurrencyService.trySpend(player, "acorns", item.price, "cosmetic_unlock", function(draft)
		return grantToProfile(draft, itemId)
	end)
	return success, success and "unlocked" or result
end

function InventoryService.equip(player, slot: string, itemId: string?)
	local selected = false
	local ok, reason = PlayerDataService.mutate(player, "cosmetic_equip", function(profile)
		if not CosmeticConfig.SLOT_IDS[slot] then return false, "unknown_slot" end
		if itemId then
			local allowed, selectReason = CosmeticRules.validSelection(profile, slot, itemId)
			if not allowed then return false, selectReason end
		end
		profile.cosmetics.selected[slot] = itemId
		selected = true
		return true
	end)
	return ok and selected, reason
end

return InventoryService