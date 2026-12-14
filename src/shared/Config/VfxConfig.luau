--!nonstrict
-- Static effects budget. These are safety ceilings, not measured performance claims; a published
-- place still needs tier profiling. Reduced motion suppresses transients entirely.

local VfxConfig = {}

VfxConfig.DEFAULT_TIER = "medium"
VfxConfig.TIERS = {
	low = { maxEmitters = 8, maxParticlesPerBurst = 24, maxParticlesPerSecond = 60 },
	medium = { maxEmitters = 20, maxParticlesPerBurst = 48, maxParticlesPerSecond = 160 },
	high = { maxEmitters = 36, maxParticlesPerBurst = 80, maxParticlesPerSecond = 300 },
}
VfxConfig.MAX_CAMERA_SHAKE = 0.5
VfxConfig.SPEED_LINE_MAX_ALPHA = 0.22
VfxConfig.SPARKLE_PARTICLES = 10
VfxConfig.EMITTER_LIFETIME_SECONDS = 1

return VfxConfig
