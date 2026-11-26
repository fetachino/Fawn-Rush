--!nonstrict
-- Pure cosmetic ownership, selection and fit checks. Asset meshes are not represented here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local AnimalConfig = require(Shared.Config.AnimalConfig)

local CosmeticRules = {}

function CosmeticRules.item(id: string)
	return type(id) == "string" and CosmeticConfig.BY_ID[id] or nil
end

function CosmeticRules.owned(profile, id: string): boolean
	return type(profile) == "table" and type(profile.cosmetics) == "table"
		and type(profile.cosmetics.owned) == "table" and profile.cosmetics.owned[id] == true
end

function CosmeticRules.selectedFor(profile, slot: string): string?
	if type(profile) ~= "table" or type(profile.cosmetics) ~= "table" then return nil end
	local selected = type(profile.cosmetics.selected) == "table" and profile.cosmetics.selected or {}
	local id = selected[slot]
	return type(id) == "string" and id or nil
end

function CosmeticRules.validSelection(profile, slot: string, id: string): (boolean, string?)
	if not CosmeticConfig.SLOT_IDS[slot] then return false, "unknown_slot" end
	local item = CosmeticRules.item(id)
	if not item then return false, "unknown_cosmetic" end
	if item.slot ~= slot then return false, "slot_mismatch" end
	if not CosmeticRules.owned(profile, id) then return false, "not_owned" end
	return true, nil
end

function CosmeticRules.warningFor(animalId: string, id: string): string?
	local item = CosmeticRules.item(id)
	local animal = AnimalConfig.animals[animalId]
	if not item or not animal then return nil end
	if item.warning == "May clip long ears" then
		local earLength = animal.build and tonumber(animal.build.earLength) or 0
		if earLength >= 1.2 then return item.warning end
		return nil
	end
	return item.warning
end

return CosmeticRules