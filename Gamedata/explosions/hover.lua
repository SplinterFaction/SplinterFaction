-- hoverspray: fine spray blown out from under a hover's skirt on water
-- hoverdust: the same on land, dust
-- Scripts/headers/hover_includes_lus.lua spawns both at the skirt corners, direction = outwards.

local function Puff(color, size, grow, life)
	return {
		air        = true,
		class      = [[CSimpleParticleSystem]],
		count      = 1,
		ground     = true,
		water      = true,
		properties = {
			airdrag             = 0.86,
			colormap            = color,
			directional         = false,
			emitrot             = 0,
			emitrotspread       = 38,
			emitvector          = [[dir]],
			gravity             = [[0, 0.01, 0]],
			numparticles        = 2,
			particlelife        = life,
			particlelifespread  = 8,
			particlesize        = size,
			particlesizespread  = 1.5,
			particlespeed       = 0.5,
			particlespeedspread = 1.4,
			pos                 = [[r-5 r5, 2 r2, r-5 r5]],
			sizegrowth          = grow,
			sizemod             = 1.0,
			texture             = [[dirt]],
			useairlos           = true,
		},
	}
end

return {
	["hoverspray"] = {
		mist = Puff([[0.16 0.17 0.18 0.12   0.28 0.30 0.32 0.24   0.14 0.15 0.16 0.12   0 0 0 0]], 3, 0.5, 15),
		drops = {
			class      = [[CSimpleParticleSystem]],
			count      = 1,
			water      = true,
			properties = {
				airdrag             = 0.95,
				colormap            = [[0.60 0.64 0.68 0.50   0.40 0.44 0.50 0.34   0 0 0 0]],
				directional         = false,
				emitrot             = 10,
				emitrotspread       = 40,
				emitvector          = [[dir]],
				gravity             = [[0, -0.07, 0]],
				numparticles        = 1,
				particlelife        = 12,
				particlelifespread  = 8,
				particlesize        = 2.5,
				particlesizespread  = 1.5,
				particlespeed       = 0.6,
				particlespeedspread = 0.9,
				pos                 = [[r-4 r4, 1, r-4 r4]],
				sizegrowth          = 0.12,
				sizemod             = 1.0,
				texture             = [[randomdots]],
				useairlos           = true,
			},
		},
	},

	["hoverdust"] = {
		dust = Puff([[0.13 0.115 0.09 0.15   0.23 0.20 0.155 0.27   0.11 0.10 0.08 0.14   0 0 0 0]], 3.5, 0.55, 18),
	},
}
