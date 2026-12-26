-- Aegis: shield support ship. No guns: the shield comes from the ball over the well.
common = include("headers/common_includes_lus.lua")

local base, ball, ring1 = piece("base", "ball", "ring1")

local function Bob()
	while true do
		Move(ball, y_axis, 1, 0.8)
		WaitForMove(ball, y_axis)
		Move(ball, y_axis, -1, 0.8)
		WaitForMove(ball, y_axis)
	end
end

function script.Create()
	StartThread(common.SmokeUnit, { base })
	Spin(ring1, y_axis, 1.2)
	StartThread(Bob)
end

function script.AimFromWeapon() return ball end
function script.QueryWeapon() return ball end
function script.AimWeapon() return true end
function script.FireWeapon() end

function script.Killed()
	common.ExplodePieces({ ball, ring1 })
	return 1 -- leave the wreck
end
