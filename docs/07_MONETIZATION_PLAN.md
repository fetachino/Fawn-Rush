# 07 — Monetization Plan

Owner: Monetization Specialist. Implementation owner: `MonetizationService`, `ShopService`,
`UI/Screens/GamepassShop`.

---

## 1. Principles

1. **Nothing that affects survival is for sale.** No speed, no hitbox, no hazard density, no
   leaderboard weighting. A paying player and a free player cross identically.
2. **Two currencies, one of them never sold.** Golden Acorns are earned only (`00` D6). This keeps a
   visible skill ladder and stops every interesting item from becoming a Robux item in disguise.
3. **No paid randomness.** No crate, no wheel, no roll, no Fortune-style product. Acorn-priced caches
   exist; their odds are published in the UI and they are duplicate-protected.
4. **Disclosed in plain language.** Every purchase states exactly and only what it does.
5. **Nothing expires that the player bought.** Passes are permanent. Limited cosmetics may leave the
   shop but never leave an inventory.
6. **No fake urgency.** No countdown on a normal item, no "only 3 left", no invented discount.
7. **Players can play the entire game for free.** All five worlds, all thirteen animals (skill routes),
   all missions, all achievements.

Realistic target: ARPDAU driven by cosmetics and convenience, not by spending walls. The economy is
designed so that the *only* thing money buys is time and expression, and the game stays legible to a
player who spends nothing.

---

## 2. Gamepasses

All IDs are `0` in `MonetizationConfig` until created in the Creator Dashboard. Price bands below are
launch-intent ranges, not commitments — Roblox requires the price to be set in the Dashboard, and the
source of truth for the *displayed* price is always `MarketplaceService:GetProductInfo`, never a
hard-coded number.

| # | Pass | Config key | Intent price (Robux) | Grants | Disclosure line |
|---|---|---|---|---|---|
| 1 | **VIP Pass** | `passes.vip` | 199–399 | VIP nameplate tag, 3 VIP cosmetics (crown, cape, gold trail), VIP lobby corner, exclusive emote, +250 acorns once | "Permanent. Cosmetic only. Does not affect gameplay." |
| 2 | **Extra Loadout Slots** | `passes.loadoutSlots` | 99–149 | 3 additional saved cosmetic loadouts (4 total) | "Permanent. Saves cosmetic sets. No gameplay effect." |
| 3 | **Cosmetic Bundle** | `passes.cosmeticBundle` | 299–499 | Exclusive animal colour variant set, matching scarf + back item, unique trail | "Permanent. Cosmetic only." |
| 4 | **Premium Trail Pack** | `passes.trailPack` | 149–249 | 5 exclusive trail effects | "Permanent. Cosmetic only." |
| 5 | **Double Acorns** | `passes.doubleAcorns` | 399–599 | ×2 on **standard earned acorns** (run pickups, row bonus, near-miss acorns) | "Permanent. Doubles acorns earned from runs. Does **not** affect Golden Acorns, mission rewards, achievements, purchases or event bonuses." |

### 2.1 The Double Acorns whitelist

This is the one pass that touches the economy, so it is implemented as an explicit source whitelist,
not a global multiplier:

```lua
-- EconomyConfig
DoubleAcornsSources = {
	acorn_safe = true, acorn_road = true, row_bonus = true,
	near_miss = true, run_completion = true,
	world_spotlight = false,     -- event bonus already boosted; never stacked
	mission = false, achievement = false, daily_login = false,
	purchase = false, golden = false,
}

-- CurrencyService:Grant
local mul = 1
if currency == "acorns" and profile.purchases.owned[PASS.DOUBLE_ACORNS]
	and EconomyConfig.DoubleAcornsSources[source] == true then
	mul = 2
end
```

A unit test asserts that every source key in the game appears in this table (default false) so a new
reward type can never silently become doubled.

---

## 3. Developer products

| # | Product | Config key | Robux | Grants | Notes |
|---|---|---|---|---|---|
| 1 | Small Acorn Pouch | `products.acornsSmall` | 49–99 | 1,000 acorns | |
| 2 | Medium Acorn Pack | `products.acornsMedium` | 149–249 | 3,300 acorns | Best-value-flag honest: 10% more per Robux |
| 3 | Large Acorn Crate | `products.acornsLarge` | 399–599 | 9,500 acorns | |
| 4 | Single Revive | `products.revive` | 49–99 | One revive, this run only | Max 1 per run; **does not restore combo** |
| 5 | Limited Cosmetic Bundle | `products.cosmeticBundle` | 249–449 | 1 outfit set + trail, seasonally rotated | Returns annually |

**Revive rules (the only gameplay-adjacent product).** It resurrects the player on the same tile with
0.6 s of invulnerability, keeps distance and acorns, and explicitly loses the combo (which is lost on
death anyway). It cannot be bought after the results screen, cannot be used twice in a run, and cannot
be used at all in Daily Gauntlet mode. It is disclosed as "saves your run, not your combo".

---

## 4. Never sold

Survival advantages · speed · extra lives beyond the single revive · leaderboard position · XP boosts
that affect rank · mission skips · access to worlds (worlds unlock by level and rows only) · animals
that are skill-exclusive (Bear Cub, Moonlit Fawn) · Golden Acorns · any randomised paid reward · any
mechanic that punishes non-payers.

---

## 5. Configuration file

`src/shared/Config/MonetizationConfig.luau` — the only file in the repository permitted to contain
product or pass ids.

```lua
--!nonstrict
local MonetizationConfig = {}

MonetizationConfig.PASSES = {
  { id = "vip", gamepassId = 0, name = "VIP Pass", robux = 299, kind = "vip",
    disclosure = "..." },
  -- extra_loadouts, cosmetic_bundle, premium_trails, double_acorns
}

MonetizationConfig.PRODUCTS = {
  { id = "acorns_small", productId = 0, name = "Small Acorn Pouch", robux = 49,
    kind = "acorns", acorns = 1000, disclosure = "..." },
  -- acorns_medium (3300), acorns_large (9500), revive, seasonal_bundle
}

MonetizationConfig.isConfigured(offer): boolean      -- id > 0
MonetizationConfig.visible(): { offer }              -- configured entries only
MonetizationConfig.productForId(productId): offer?
MonetizationConfig.gamepassForId(passId): offer?
MonetizationConfig.acornsPerRobux(offer): number?
```

Every UI surface uses `visible()`, which drops entries whose id is `0`, so an unconfigured offer is
never a dead tile (`02` §14). Tests assert 5 passes + 5 products, unique ids and non-empty disclosure;
a boot-time `validate()` is not implemented yet, so id collisions are caught by tests rather than at runtime.

---

## 6. Disclosure copy (UI-facing, final text)

- **Pass tiles:** name, what it grants (bullet list, max 3 lines), the permanent/cosmetic disclaimer,
  and the platform-reported price.
- **Product tiles:** name, exact acorn amount, price, and for the revive, "One use. Your combo is lost
  either way."
- **Shop footer:** "Purchases never affect how far you can run. Every world and every animal can be
  earned for free."
- **Pre-confirm modal** for every Robux purchase: item name, price, what changes, and a Cancel that is
  the same size as Confirm.
- **Post-purchase:** a `Toast` naming exactly what was granted, plus the item already being equipped
  where relevant.

---

## 7. `ProcessReceipt` implementation

The contract: return `PurchaseGranted` **only** after the grant is durably saved, and tolerate repeated calls for the same `PurchaseId`.

Current flow (`MonetizationService` + `ReceiptProcessor` + `ReceiptLedger`):

```lua
MarketplaceService.ProcessReceipt = function(receiptInfo)
  local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
  if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end

  local offer = MonetizationConfig.productForId(receiptInfo.ProductId)
  if not offer or not MonetizationConfig.isConfigured(offer) then
    return Enum.ProductPurchaseDecision.NotProcessedYet
  end

  local ok, status = ReceiptProcessor.process(
    receiptInfo,
    ledgerFor(receiptInfo.PlayerId),
    function(receipt, product) return grantProduct(player, product, receipt) end
  )
  if ok or status == "already_processed" then
    return Enum.ProductPurchaseDecision.PurchaseGranted
  end
  return Enum.ProductPurchaseDecision.NotProcessedYet
end
```

1. `ReceiptLedger:claim(PurchaseId)` uses one `UpdateAsync`: a completed id is refused, a processing claim younger than 300 s is refused as `in_progress`, and a stale processing claim may be reclaimed after a crash.
2. `CurrencyService.grantPurchase` writes the acorns **and** `profile.purchases.processed[PurchaseId]` in one profile mutation, then calls `PlayerDataService.flush` and waits for a successful DataStore save.
3. Only after that flush does `ReceiptProcessor` mark the ledger entry completed and the service return `PurchaseGranted`.

This closes the crash cases: if the save failed, the ledger claim is released and the profile marker prevents a double grant on retry; if the save succeeded but ledger completion failed, the retry finds the profile marker, skips the grant, flushes and completes the ledger.

Known limits:
- The proof is edit-mode with the memory ledger backend; no published-place receipt has been replayed.
- `grantPurchase` handles acorns and the acorn half of a bundle. The seasonal cosmetic is not granted and no seasonal item is configured.
- Revive receipts return `grant_unavailable` until run-scoped revive inventory exists; a configured revive id must not ship before that.
- Gamepass purchases do not use `ProcessReceipt`; no pass perk consumes `ownsPass` yet.

---

## 8. Ownership checks and restore

- `MonetizationService.ownsPass(player, gamepassId)` calls `MarketplaceService:UserOwnsGamePassAsync`
  once per pass per session, caches the boolean in memory and returns `false` on error (fail closed).
  Ownership is re-queried on the next join because it is not written into the profile yet.
- Passes are **not** consumed by any perk yet. When they are, the check belongs at the point of effect,
  not in the purchase prompt, so a spoofed client event cannot grant anything.
- `PromptGamePassPurchaseFinished` is not implemented. The client prompt is only a hint; grants must come
  from the ownership query.
- Products are consumed by receipt. The per-purchase marker in `profile.purchases.processed` is the
  support record; there is no product count or refund surface.

---

## 9. Failure handling and edge cases

| Case | Behaviour |
|---|---|
| MarketplaceService unavailable at boot | The service still boots; `ownsPass` returns `false` and receipts stay unconsumed. No outage banner is built yet. |
| Purchase prompt cancelled | Nothing happens; no error toast (cancelling is not an error) |
| Receipt for an unknown product | Unconsumed and logged; there is no support overlay yet. |
| Receipt while the profile failed to load | Unconsumed |
| Player leaves mid-purchase | Unconsumed; retried on next join |
| Duplicate receipt delivery | Existing ledger record → no second grant, returns `PurchaseGranted` |
| Grant succeeded but save failed | The claim is released and the receipt stays unconsumed; the in-profile marker prevents a second grant when the same server retries. |
| Refund (support-initiated) | Not implemented. No pass perk consumes ownership yet, so there is nothing to revoke. |
| Region / age restriction | Roblox handles the prompt; our UI only hides nothing (no region gating of content) |

---

## 10. Analytics for monetization

Events (names fixed once shipped): `shop_open`, `shop_purchase`, `robux_purchase_attempt`,
`robux_purchase_complete`, `robux_purchase_fail`, `pass_ownership_refresh`, `revive_used`.
Tracked dimensions: product key, price band, player level bucket, session count bucket, whether the
player had already earned the equivalent acorns. No personal data. This exists to find *friction*, not
to build a spending-pressure model, and it never drives dynamic pricing (Roblox sets prices; we do not
personalise them).

---

## 11. Revenue sanity check

At a hypothetical 10,000 DAU with 2.5% paying and an average of 180 Robux per payer per month, gross is
~4,500,000 Robux/month before Roblox's cut. The economy is tuned so that a free player reaches every
animal's skill route in 6–10 hours, which is the actual retention lever; the shop is a tail, not the
engine. If the shop ever becomes the retention lever, the design has failed and this document should be
revisited.
