--!nonstrict
-- Strict, small client-intent envelope. No progression values are accepted from clients.

local ProfileRequestRules = {}

local ACTIONS = {
	sync = true,
	claim_daily = true,
	claim_missions_ready = true,
	claim_achievements_ready = true,
	unlock_animal = true,
	select_animal = true,
	buy_cosmetic = true,
	equip_cosmetic = true,
}

local function validId(value, maximum: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maximum
end

function ProfileRequestRules.validate(payload)
	if type(payload) ~= "table" then
		return false, "payload"
	end
	local count = 0
	for key in pairs(payload) do
		count += 1
		if key ~= "action" and key ~= "id" and key ~= "slot" and key ~= "requestId" then
			return false, "unexpected_field"
		end
	end
	if count < 2 or count > 4 then
		return false, "shape"
	end
	if type(payload.action) ~= "string" or not ACTIONS[payload.action] then
		return false, "action"
	end
	if type(payload.requestId) ~= "number" or payload.requestId ~= payload.requestId
		or payload.requestId == math.huge or payload.requestId == -math.huge
		or payload.requestId < 1 or payload.requestId > 2147483647 or payload.requestId % 1 ~= 0 then
		return false, "request_id"
	end
	if payload.action == "unlock_animal" or payload.action == "select_animal" or payload.action == "buy_cosmetic" then
		if not validId(payload.id, 24) then
			return false, "id"
		end
		if payload.slot ~= nil then
			return false, "unexpected_slot"
		end
	elseif payload.action == "equip_cosmetic" then
		if not validId(payload.slot, 16) then
			return false, "slot"
		end
		if payload.id ~= nil and not validId(payload.id, 24) then
			return false, "id"
		end
	elseif payload.id ~= nil or payload.slot ~= nil then
		return false, "unexpected_id"
	end
	return true, { action = payload.action, id = payload.id, slot = payload.slot, requestId = payload.requestId }
end

return ProfileRequestRules