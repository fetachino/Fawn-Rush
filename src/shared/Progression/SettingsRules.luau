--!nonstrict
-- Accessibility settings that persist with the profile. Values are bounded here, not trusted from
-- the client; the server applies them through one atomic profile mutation.

local SettingsRules = {}

SettingsRules.MIN_TEXT_SCALE = 0.9
SettingsRules.MAX_TEXT_SCALE = 1.4
SettingsRules.DEFAULT_TEXT_SCALE = 1.0
SettingsRules.STEP = 0.1

local function finite(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function SettingsRules.normalize(values)
	local source = type(values) == "table" and values or {}
	local scale = finite(source.textScale) and source.textScale or SettingsRules.DEFAULT_TEXT_SCALE
	return {
		reducedMotion = source.reducedMotion == true,
		textScale = math.clamp(scale, SettingsRules.MIN_TEXT_SCALE, SettingsRules.MAX_TEXT_SCALE),
	}
end

function SettingsRules.validSaved(values): boolean
	return type(values) == "table"
		and type(values.reducedMotion) == "boolean"
		and finite(values.textScale)
		and values.textScale >= SettingsRules.MIN_TEXT_SCALE
		and values.textScale <= SettingsRules.MAX_TEXT_SCALE
end

function SettingsRules.validRequest(reducedMotion, textScale): boolean
	return type(reducedMotion) == "boolean"
		and finite(textScale)
		and textScale >= SettingsRules.MIN_TEXT_SCALE
		and textScale <= SettingsRules.MAX_TEXT_SCALE
end

-- Writes an already-validated choice. Returns whether anything changed.
function SettingsRules.apply(profile, reducedMotion: boolean, textScale: number): boolean
	local clean = SettingsRules.normalize({ reducedMotion = reducedMotion, textScale = textScale })
	local current = SettingsRules.normalize(profile.settings)
	local changed = current.reducedMotion ~= clean.reducedMotion or current.textScale ~= clean.textScale
	profile.settings = clean
	return changed
end

return SettingsRules
