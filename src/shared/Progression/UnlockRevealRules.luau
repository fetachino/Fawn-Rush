--!nonstrict
-- Seven rarity presentations for unlock reveals. Colours and timings follow docs/01 §9.2. Sound
-- cue names are reserved for the audio system; no uploaded sound ids are invented here.

local UnlockRevealRules = {}

UnlockRevealRules.ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

UnlockRevealRules.PRESENTATIONS = {
	Common = {
		color = "#B8C2CC", duration = 0.6, shape = "circle", motion = "pop", soundCue = "chime_soft",
	},
	Uncommon = {
		color = "#6FCF97", duration = 0.9, shape = "diamond", motion = "rise", soundCue = "chime_two",
	},
	Rare = {
		color = "#4A90E2", duration = 1.4, shape = "ring", motion = "spin", soundCue = "arpeggio_three",
	},
	Epic = {
		color = "#9B6DFF", duration = 2.0, shape = "star", motion = "sweep", soundCue = "string_rise",
	},
	Legendary = {
		color = "#F2A33C", duration = 2.6, shape = "crown", motion = "slow", soundCue = "brass_motif",
	},
	Mythic = {
		color = "#FF4D6D", duration = 3.2, shape = "burst", motion = "bloom", soundCue = "choir_swell",
	},
	Secret = {
		color = "#3ECFB2", duration = 3.6, shape = "prism", motion = "held", soundCue = "reverse_sting",
	},
}

function UnlockRevealRules.get(rarity: string)
	return UnlockRevealRules.PRESENTATIONS[rarity] or UnlockRevealRules.PRESENTATIONS.Common
end

function UnlockRevealRules.color(rarity: string): Color3
	return Color3.fromHex(UnlockRevealRules.get(rarity).color)
end

return UnlockRevealRules