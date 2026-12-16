--!strict
-- Regresar el ajolote al agua: agacharse con las manos juntas al frente,
-- soltarlo y volver a pararse (Config.Fishing.ReleaseSeconds).

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.15,
	FadeOut = 0.3,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 1.8
		local down = smooth(t / (total * 0.4))
		local up = smooth((t - total * 0.75) / (total * 0.25))
		local c = down * (1 - up) -- qué tan agachado
		local open = smooth((t - total * 0.5) / (total * 0.15)) -- abrir las manos
		set("Root", CFrame.new(0, -1.25 * c, 0))
		set("RightHip", CFrame.Angles(rad(75 * c), 0, 0))
		set("LeftHip", CFrame.Angles(rad(60 * c), 0, 0))
		set("RightKnee", CFrame.Angles(rad(-95 * c), 0, 0))
		set("LeftKnee", CFrame.Angles(rad(-80 * c), 0, 0))
		set("RightAnkle", CFrame.Angles(rad(20 * c), 0, 0))
		set("LeftAnkle", CFrame.Angles(rad(20 * c), 0, 0))
		set("Waist", CFrame.Angles(rad(-28 * c), 0, 0))
		set("Neck", CFrame.Angles(rad(-18 * c), 0, 0))
		set("RightShoulder", CFrame.Angles(rad(55 * c), 0, rad(14 * c - 20 * open * c)))
		set("LeftShoulder", CFrame.Angles(rad(55 * c), 0, rad(-14 * c + 20 * open * c)))
		set("RightElbow", CFrame.Angles(rad(30 * c), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(30 * c), 0, 0))
	end,
}
