--!nonstrict
-- 58 cosmetic definitions across ten slots. Asset ids and mesh geometry are deliberately absent: the
-- catalogue is name/price/fit data until real art is delivered. Ownership lives in the profile.

local CosmeticConfig = {}

CosmeticConfig.SLOTS = {
	{ id = "Hat", label = "HAT" },
	{ id = "Face", label = "FACE" },
	{ id = "Neck", label = "NECK" },
	{ id = "Back", label = "BACK" },
	{ id = "Feet", label = "FEET" },
	{ id = "Trail", label = "TRAIL" },
	{ id = "Aura", label = "AURA" },
	{ id = "Victory", label = "VICTORY" },
	{ id = "Emote", label = "EMOTE" },
	{ id = "Colour", label = "COLOUR" },
}

CosmeticConfig.SLOT_IDS = {}
for _, slot in ipairs(CosmeticConfig.SLOTS) do
	CosmeticConfig.SLOT_IDS[slot.id] = true
end

local ITEMS = {}
CosmeticConfig.ITEMS = ITEMS
CosmeticConfig.BY_ID = {}

local function add(slot: string, id: string, name: string, rarity: string, price: number, warning: string?)
	local item = {
		id = id,
		name = name,
		slot = slot,
		rarity = rarity,
		price = price,
		warning = warning,
	}
	ITEMS[#ITEMS + 1] = item
	CosmeticConfig.BY_ID[id] = item
end

add("Hat", "hat_leaf", "Leaf Cap", "Common", 400)
add("Hat", "hat_acorn", "Acorn Beanie", "Uncommon", 650)
add("Hat", "hat_mushroom", "Mushroom Hat", "Rare", 1200)
add("Hat", "hat_flower", "Flower Crown", "Uncommon", 800)
add("Hat", "hat_antler", "Antler Charm", "Epic", 2400, "May clip long ears")
add("Hat", "hat_crown", "Tiny Crown", "Legendary", 4200, "May clip long ears")

add("Face", "face_glasses", "Round Glasses", "Common", 400)
add("Face", "face_stars", "Star Stickers", "Common", 450)
add("Face", "face_freckles", "Freckles", "Common", 400)
add("Face", "face_sleepy", "Sleepy Mask", "Uncommon", 700)
add("Face", "face_blush", "Blush", "Uncommon", 750)
add("Face", "face_monocle", "Monocle", "Rare", 1400)

add("Neck", "neck_scarf", "Red Scarf", "Common", 500)
add("Neck", "neck_bell", "Bell Collar", "Common", 500)
add("Neck", "neck_leaves", "Leaf Necklace", "Uncommon", 850)
add("Neck", "neck_bow", "Bow Tie", "Uncommon", 900)
add("Neck", "neck_bandana", "Bandana", "Rare", 1500)
add("Neck", "neck_pearl", "Pearl Collar", "Epic", 2600)

add("Back", "back_pack", "Tiny Backpack", "Common", 600)
add("Back", "back_shell", "Shell Pack", "Uncommon", 950)
add("Back", "back_lantern", "Glow Lantern", "Rare", 1600)
add("Back", "back_kite", "Pocket Kite", "Rare", 1800)
add("Back", "back_satchel", "Trail Satchel", "Epic", 2700)
add("Back", "back_cape", "Feather Cape", "Legendary", 4400)

add("Feet", "feet_boots", "Mud Boots", "Common", 450)
add("Feet", "feet_sneakers", "Sneakers", "Common", 500)
add("Feet", "feet_wraps", "Leaf Wraps", "Uncommon", 800)
add("Feet", "feet_socks", "Striped Socks", "Uncommon", 850)
add("Feet", "feet_guards", "Hoof Guards", "Rare", 1500)
add("Feet", "feet_sandals", "Trail Sandals", "Epic", 2400)

add("Trail", "trail_leaves", "Falling Leaves", "Common", 550)
add("Trail", "trail_bubbles", "Bubbles", "Uncommon", 900)
add("Trail", "trail_fireflies", "Fireflies", "Rare", 1700)
add("Trail", "trail_dust", "Dust Puffs", "Common", 600)
add("Trail", "trail_snow", "Snowflakes", "Epic", 2800)
add("Trail", "trail_petals", "Petal Path", "Legendary", 4600)

add("Aura", "aura_warm", "Warm Glow", "Common", 650)
add("Aura", "aura_halo", "Firefly Halo", "Uncommon", 1000)
add("Aura", "aura_mist", "Soft Mist", "Uncommon", 1100)
add("Aura", "aura_sun", "Sunbeam", "Rare", 1900)
add("Aura", "aura_stars", "Star Dust", "Epic", 3000)
add("Aura", "aura_ember", "Ember Ring", "Legendary", 4800)

add("Victory", "victory_spin", "Happy Spin", "Common", 700)
add("Victory", "victory_leaves", "Leaf Burst", "Uncommon", 1100)
add("Victory", "victory_confetti", "Confetti", "Rare", 2000)
add("Victory", "victory_howl", "Moon Howl", "Epic", 3200)
add("Victory", "victory_dance", "Victory Dance", "Legendary", 5000)

add("Emote", "emote_wave", "Wave", "Common", 500)
add("Emote", "emote_sit", "Sit", "Common", 550)
add("Emote", "emote_stretch", "Stretch", "Uncommon", 900)
add("Emote", "emote_cheer", "Cheer", "Rare", 1600)
add("Emote", "emote_look", "Look Around", "Epic", 2500)

add("Colour", "colour_gold", "Golden Coat", "Rare", 1800)
add("Colour", "colour_midnight", "Midnight Coat", "Rare", 2000)
add("Colour", "colour_moss", "Moss Coat", "Uncommon", 1200)
add("Colour", "colour_snow", "Snow Coat", "Uncommon", 1200)
add("Colour", "colour_sunset", "Sunset Coat", "Epic", 3000)
add("Colour", "colour_ocean", "Ocean Coat", "Legendary", 5200)

function CosmeticConfig.get(id: string)
	return CosmeticConfig.BY_ID[id]
end

function CosmeticConfig.forSlot(slot: string)
	local list = {}
	for _, item in ipairs(ITEMS) do
		if item.slot == slot then
			list[#list + 1] = item
		end
	end
	return list
end

return CosmeticConfig