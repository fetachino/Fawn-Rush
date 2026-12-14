--!nonstrict
-- Platform offer catalogue. Every id is intentionally 0 until the owner creates the real passes and
-- products; `visible()` hides unconfigured offers, so no purchase UI can promise an unbuyable item.
-- Prices and grant amounts are server config, never client input. Disclosure copy is rendered as-is.

local MonetizationConfig = {}

MonetizationConfig.PASSES = {
	{
		id = "vip", gamepassId = 0, name = "VIP Pass", robux = 299, kind = "vip",
		disclosure = "VIP nameplate, three cosmetic colour variants, a lobby badge and one emote. No gameplay advantage.",
	},
	{
		id = "extra_loadouts", gamepassId = 0, name = "Extra Loadout Slots", robux = 99, kind = "loadouts",
		disclosure = "Three extra saved outfits. The server enforces the slot count.",
	},
	{
		id = "cosmetic_bundle", gamepassId = 0, name = "Cosmetic Bundle", robux = 349, kind = "cosmetic_bundle",
		disclosure = "A fixed bundle of colour variants for animals you already own. No animal is exclusive to this pass.",
	},
	{
		id = "premium_trails", gamepassId = 0, name = "Premium Trail Pack", robux = 199, kind = "trails",
		disclosure = "Five trail effects. Trails are visual only and never affect movement or scoring.",
	},
	{
		id = "double_acorns", gamepassId = 0, name = "Double Acorns", robux = 499, kind = "double_acorns",
		disclosure = "Doubles acorns from the listed run sources only. Golden Acorns, purchases and bonuses are never doubled.",
	},
}

MonetizationConfig.PRODUCTS = {
	{
		id = "acorns_small", productId = 0, name = "Small Acorn Pouch", robux = 49, kind = "acorns", acorns = 1000,
		disclosure = "1,000 acorns. One-time purchase; the amount is fixed by the server.",
	},
	{
		id = "acorns_medium", productId = 0, name = "Medium Acorn Pack", robux = 149, kind = "acorns", acorns = 3300,
		disclosure = "3,300 acorns. One-time purchase; the amount is fixed by the server.",
	},
	{
		id = "acorns_large", productId = 0, name = "Large Acorn Crate", robux = 399, kind = "acorns", acorns = 9500,
		disclosure = "9,500 acorns. One-time purchase; the amount is fixed by the server.",
	},
	{
		id = "revive", productId = 0, name = "Revive", robux = 49, kind = "revive", revives = 1,
		disclosure = "One revive for the current run. It returns you to the last safe tile and clears your combo. One per run.",
	},
	{
		id = "seasonal_bundle", productId = 0, name = "Seasonal Bundle", robux = 299, kind = "bundle", acorns = 500,
		disclosure = "500 acorns and the seasonal cosmetic when it is configured. The seasonal cosmetic returns every year.",
	},
}

MonetizationConfig.BY_ID = {}
MonetizationConfig.BY_PRODUCT_ID = {}
MonetizationConfig.BY_GAMEPASS_ID = {}

for _, offer in ipairs(MonetizationConfig.PASSES) do
	MonetizationConfig.BY_ID[offer.id] = offer
	if offer.gamepassId > 0 then
		MonetizationConfig.BY_GAMEPASS_ID[offer.gamepassId] = offer
	end
end
for _, offer in ipairs(MonetizationConfig.PRODUCTS) do
	MonetizationConfig.BY_ID[offer.id] = offer
	if offer.productId > 0 then
		MonetizationConfig.BY_PRODUCT_ID[offer.productId] = offer
	end
end

function MonetizationConfig.get(id: string)
	return MonetizationConfig.BY_ID[id]
end

function MonetizationConfig.isConfigured(offer): boolean
	if not offer then return false end
	if offer.gamepassId ~= nil then return offer.gamepassId > 0 end
	if offer.productId ~= nil then return offer.productId > 0 end
	return false
end

function MonetizationConfig.visible()
	local offers = {}
	for _, offer in ipairs(MonetizationConfig.PASSES) do
		if MonetizationConfig.isConfigured(offer) then
			offers[#offers + 1] = offer
		end
	end
	for _, offer in ipairs(MonetizationConfig.PRODUCTS) do
		if MonetizationConfig.isConfigured(offer) then
			offers[#offers + 1] = offer
		end
	end
	return offers
end

function MonetizationConfig.acornsPerRobux(offer): number?
	if not offer or offer.kind ~= "acorns" or offer.robux <= 0 then return nil end
	return offer.acorns / offer.robux
end

function MonetizationConfig.productForId(productId: number)
	return MonetizationConfig.BY_PRODUCT_ID[productId]
end

function MonetizationConfig.gamepassForId(gamepassId: number)
	return MonetizationConfig.BY_GAMEPASS_ID[gamepassId]
end

return MonetizationConfig