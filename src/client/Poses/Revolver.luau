--!strict
-- Revolver la olla mientras se cocina en el fogón (cualquier receta). La mano
-- derecha da vueltas con la cuchara; la izquierda detiene la olla. Dura lo que
-- tarda la receta.

local rad = math.rad

return {
	FadeIn = 0.2,
	FadeOut = 0.25,
	Pose = function(t: number, set: (string, CFrame) -> (), _info: any)
		local turn = t * math.pi * 1.6
		set("RightShoulder", CFrame.Angles(rad(48 + 10 * math.sin(turn)), 0, rad(-4 + 12 * math.cos(turn))))
		set("RightElbow", CFrame.Angles(rad(48 + 8 * math.cos(turn)), 0, 0))
		set("RightWrist", CFrame.Angles(rad(-12), 0, 0))
		set("LeftShoulder", CFrame.Angles(rad(34), 0, rad(16)))
		set("LeftElbow", CFrame.Angles(rad(40), 0, 0))
		set("Waist", CFrame.Angles(rad(-12), rad(4 * math.sin(turn)), 0))
		set("Neck", CFrame.Angles(rad(-16), 0, 0))
	end,
}
