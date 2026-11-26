--!nonstrict
-- Receipt transaction core. Pure with respect to Roblox services: the caller supplies a ledger and
-- a grant function, so replay tests can prove exactly-once behaviour without Marketplace or DataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MonetizationConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.MonetizationConfig)

local ReceiptProcessor = {}

local function validReceipt(receipt): boolean
	return type(receipt) == "table"
		and type(receipt.PurchaseId) == "string"
		and #receipt.PurchaseId > 0
		and #receipt.PurchaseId <= 64
		and type(receipt.ProductId) == "number"
		and receipt.ProductId > 0
end

function ReceiptProcessor.process(receipt, ledger, grant, catalog)
	if not validReceipt(receipt) then return false, "invalid_receipt" end
	local offer
	if catalog then
		offer = catalog[receipt.ProductId]
	else
		offer = MonetizationConfig.productForId(receipt.ProductId)
	end
	if not offer or not MonetizationConfig.isConfigured(offer) then return false, "unconfigured_product" end
	if not ledger then return false, "ledger_unavailable" end
	local claimed, claimReason = ledger:claim(receipt.PurchaseId)
	if not claimed then return false, claimReason or "already_processed" end
	local ok, granted, grantReason = pcall(grant, receipt, offer)
	if not ok or granted == false then
		ledger:release(receipt.PurchaseId)
		return false, (ok and grantReason) or "grant_failed"
	end
	ledger:complete(receipt.PurchaseId)
	return true, "granted"
end

return ReceiptProcessor