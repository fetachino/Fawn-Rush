--!nonstrict
-- Marketplace receipt handler. A purchase is granted only after a server-side product lookup, ledger
-- claim and profile mutation. Client prompts are never evidence of ownership.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Logger = require(Shared.Util.Logger)
local CurrencyService = require(script.Parent.CurrencyService)
local ReceiptLedger = require(script.Parent.Parent.Data.ReceiptLedger)
local ReceiptProcessor = require(script.Parent.Parent.Data.ReceiptProcessor)

local MonetizationService = {}

local PURCHASE_GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_PROCESSED = Enum.ProductPurchaseDecision.NotProcessedYet

local store = nil
local storeAttempted = false
local ledgers = {}
local ownershipCache = {}

local function receiptStore()
	if storeAttempted then return store end
	storeAttempted = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("FawnRushReceipts_v1")
	end)
	if ok then
		store = result
	else
		Logger.warn("Monetization", "Receipt DataStore unavailable: " .. tostring(result))
	end
	return store
end

local function ledgerFor(userId: number)
	local existing = ledgers[userId]
	if existing then return existing end
	local ledger = ReceiptLedger.new(receiptStore(), "player_" .. tostring(userId))
	ledgers[userId] = ledger
	return ledger
end

local function grantProduct(player, offer, receipt)
	if offer.kind == "acorns" or offer.kind == "bundle" then
		local amount = offer.acorns or 0
		if amount <= 0 then return false, "grant_unavailable" end
		local ok, reason = CurrencyService.grantPurchase(player, amount, receipt.PurchaseId)
		if not ok then return false, reason or "grant_failed" end
		return true
	end
	if offer.kind == "revive" then
		-- Revives are run-scoped and require the run inventory; do not silently bank a consumable.
		return false, "grant_unavailable"
	end
	return false, "grant_unavailable"
end

function MonetizationService.processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then return NOT_PROCESSED end
	local offer = MonetizationConfig.productForId(receipt.ProductId)
	if not offer or not MonetizationConfig.isConfigured(offer) then
		Logger.warn("Monetization", ("Unconfigured product receipt %s"):format(tostring(receipt.ProductId)))
		return NOT_PROCESSED
	end
	local ok, status = ReceiptProcessor.process(receipt, ledgerFor(receipt.PlayerId), function(grantedReceipt, product)
		return grantProduct(player, product, grantedReceipt)
	end)
	if ok then return PURCHASE_GRANTED end
	Logger.warn("Monetization", ("Receipt %s not granted: %s"):format(tostring(receipt.PurchaseId), tostring(status)))
	if status == "already_processed" then return PURCHASE_GRANTED end
	return NOT_PROCESSED
end

function MonetizationService.init()
	MarketplaceService.ProcessReceipt = function(receipt)
		return MonetizationService.processReceipt(receipt)
	end
end

function MonetizationService.ownsPass(player, gamepassId: number): boolean
	if gamepassId <= 0 then return false end
	local cached = ownershipCache[player.UserId]
	if cached and cached[gamepassId] ~= nil then return cached[gamepassId] == true end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamepassId)
	end)
	if not ok then return false end
	cached = cached or {}
	cached[gamepassId] = owns == true
	ownershipCache[player.UserId] = cached
	return owns == true
end

function MonetizationService.forget(player)
	ownershipCache[player.UserId] = nil
	ledgers[player.UserId] = nil
end

return MonetizationService