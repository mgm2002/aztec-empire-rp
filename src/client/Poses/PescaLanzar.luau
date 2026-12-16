--!strict
-- Lanzar la red (pesca): el brazo derecho se va arriba y atrás, el torso gira,
-- y luego la red sale hacia el frente; el brazo queda estirado al final.
-- Dura lo que diga el servidor (Config.Fishing.CastSeconds).

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.08,
	FadeOut = 0.2,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 0.9
		local wind = smooth(t / (total * 0.4)) -- echar el brazo atrás
		local throw = smooth((t - total * 0.4) / (total * 0.25)) -- soltar la red
		-- Hombro: de abajo a arriba-atrás (150°) y de ahí al frente (75°).
		local shoulder = 150 * wind + (75 - 150) * throw
		local elbow = 70 * wind * (1 - throw) + 8 * throw
		local twist = 28 * wind - 46 * throw
		set("RightShoulder", CFrame.Angles(rad(shoulder), 0, rad(-12 * wind)))
		set("RightElbow", CFrame.Angles(rad(elbow), 0, 0))
		set("RightWrist", CFrame.Angles(rad(-20 * throw), 0, 0))
		set("LeftShoulder", CFrame.Angles(rad(35 + 10 * throw), 0, rad(18)))
		set("LeftElbow", CFrame.Angles(rad(30), 0, 0))
		set("Waist", CFrame.Angles(rad(8 * wind - 16 * throw), rad(twist), 0))
		set("Neck", CFrame.Angles(rad(-6 * throw), rad(-twist * 0.4), 0))
		-- Un paso: la pierna izquierda al frente al lanzar.
		set("LeftHip", CFrame.Angles(rad(22 * throw), 0, 0))
		set("LeftKnee", CFrame.Angles(rad(-10 * throw), 0, 0))
	end,
}
