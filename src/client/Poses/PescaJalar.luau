--!strict
-- Jalar la red (pesca): dos tirones fuertes con los dos brazos, echándose
-- para atrás. Dura lo que diga el servidor (Config.Fishing.PullSeconds).

local rad = math.rad

return {
	FadeIn = 0.05,
	FadeOut = 0.2,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 0.6
		-- Dos tirones: el brazo va del frente (70°) al cuerpo (5°).
		local phase = math.clamp(t / total, 0, 1) * 2
		local pull = phase % 1
		pull = pull * pull * (3 - 2 * pull)
		local shoulder = 70 - 65 * pull
		local lean = 14 * pull
		set("RightShoulder", CFrame.Angles(rad(shoulder), 0, rad(-8)))
		set("LeftShoulder", CFrame.Angles(rad(shoulder - 4), 0, rad(12)))
		set("RightElbow", CFrame.Angles(rad(20 + 70 * pull), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(20 + 70 * pull), 0, 0))
		set("Waist", CFrame.Angles(rad(lean), 0, 0))
		set("Root", CFrame.new(0, -0.25 * pull, 0))
		set("RightHip", CFrame.Angles(rad(-6 * pull), 0, 0))
		set("LeftHip", CFrame.Angles(rad(18 * pull), 0, 0))
		set("LeftKnee", CFrame.Angles(rad(-16 * pull), 0, 0))
		set("Neck", CFrame.Angles(rad(-8), 0, 0))
	end,
}
