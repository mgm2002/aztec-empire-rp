--!strict
-- El barquero en su muelle: empuja con la pértiga, despacio y sin parar.

local rad = math.rad

return {
	FadeIn = 0.5,
	FadeOut = 0.5,
	Pose = function(t: number, set: (string, CFrame) -> (), _info: any)
		local w = math.sin(t * math.pi * 2 / 3.2)
		local push = (w + 1) / 2 -- 0 arriba, 1 empujando
		set("Waist", CFrame.Angles(rad(-6 - 14 * push), rad(-20), 0))
		set("RightShoulder", CFrame.Angles(rad(70 - 35 * push), 0, rad(-10)))
		set("LeftShoulder", CFrame.Angles(rad(95 - 30 * push), 0, rad(30)))
		set("RightElbow", CFrame.Angles(rad(40 - 20 * push), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(50 - 25 * push), 0, 0))
		set("RightHip", CFrame.Angles(rad(12 * push), 0, 0))
		set("LeftHip", CFrame.Angles(rad(-10 * push), 0, 0))
		set("RightKnee", CFrame.Angles(rad(-14 * push), 0, 0))
		set("Root", CFrame.new(0, -0.2 * push, 0))
	end,
}
