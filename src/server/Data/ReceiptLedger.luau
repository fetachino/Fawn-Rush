--!nonstrict
-- Idempotency ledger for Marketplace receipts. Memory is the test backend; a DataStore supplies
-- atomic UpdateAsync claims on a live server. A claim is released if granting fails.

local ReceiptLedger = {}
ReceiptLedger.__index = ReceiptLedger

local MAX_ENTRIES = 250
local LEASE_SECONDS = 300

function ReceiptLedger.new(store, key: string?)
	return setmetatable({
		store = store,
		key = key,
		processing = {},
		completed = {},
	}, ReceiptLedger)
end

local function validId(purchaseId): boolean
	return type(purchaseId) == "string" and #purchaseId > 0 and #purchaseId <= 64
end

function ReceiptLedger:status(purchaseId: string): string?
	if not validId(purchaseId) then return nil end
	if self.completed[purchaseId] then return "completed" end
	if self.processing[purchaseId] then return "processing" end
	if self.store and self.key then
		local ok, value = pcall(function()
			return self.store:GetAsync(self.key)
		end)
		if ok and type(value) == "table" and type(value.receipts) == "table" then
			local entry = value.receipts[purchaseId]
			if type(entry) == "table" then return entry.status end
		end
	end
	return nil
end

function ReceiptLedger:claim(purchaseId: string)
	if not validId(purchaseId) then return false, "invalid_receipt" end
	if self.completed[purchaseId] then return false, "already_processed" end
	if self.processing[purchaseId] then return false, "in_progress" end
	if not self.store or not self.key then
		self.processing[purchaseId] = true
		return true, nil
	end
	local claimed = false
	local blockedReason = "already_processed"
	local ok = pcall(function()
		self.store:UpdateAsync(self.key, function(old)
			old = old or { receipts = {} }
			old.receipts = old.receipts or {}
			local existing = old.receipts[purchaseId]
			if type(existing) == "table" then
				local age = os.time() - (tonumber(existing.at) or 0)
				if existing.status == "completed" then return old end
				if existing.status == "processing" and age < LEASE_SECONDS then
					blockedReason = "in_progress"
					return old
				end
			elseif existing ~= nil then
				return old
			end
			old.receipts[purchaseId] = { status = "processing", at = os.time() }
			claimed = true
			return old
		end)
	end)
	if not ok then return false, "ledger_unavailable" end
	if not claimed then return false, blockedReason end
	return true, nil
end

function ReceiptLedger:complete(purchaseId: string): boolean
	if not validId(purchaseId) then return false end
	self.processing[purchaseId] = nil
	self.completed[purchaseId] = true
	if not self.store or not self.key then return true end
	local ok = pcall(function()
		self.store:UpdateAsync(self.key, function(old)
			old = old or { receipts = {} }
			old.receipts = old.receipts or {}
			old.receipts[purchaseId] = { status = "completed", at = os.time() }
			local count = 0
			for id, entry in pairs(old.receipts) do
				count += 1
				if count > MAX_ENTRIES and type(entry) == "table" and entry.status == "completed" then
					old.receipts[id] = nil
				end
			end
			return old
		end)
	end)
	return ok
end

function ReceiptLedger:release(purchaseId: string): boolean
	if not validId(purchaseId) then return false end
	self.processing[purchaseId] = nil
	if not self.store or not self.key then return true end
	local ok = pcall(function()
		self.store:UpdateAsync(self.key, function(old)
			if type(old) ~= "table" or type(old.receipts) ~= "table" then return old end
			local entry = old.receipts[purchaseId]
			if type(entry) == "table" and entry.status == "processing" then
				old.receipts[purchaseId] = nil
			end
			return old
		end)
	end)
	return ok
end

return ReceiptLedger