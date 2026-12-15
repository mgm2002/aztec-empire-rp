--!strict
-- Remar sentado en la canoa: los dos brazos van adelante y atrás (como una
-- palada) y el torso acompaña. Dura mientras la canoa avanza.

local rad = math.rad

return {
	FadeIn = 0.25,
	FadeOut = 0.35,
	Pose = function(t: number, set: (string, CFrame) -> (), _info: any)
		local stroke = math.sin(t * 3.2)
		set("RightShoulder", CFrame.Angles(rad(-35 + 40 * stroke), 0, rad(-12)))
		set("LeftShoulder", CFrame.Angles(rad(-35 - 40 * stroke), 0, rad(12)))
		set("RightElbow", CFrame.Angles(rad(35 - 20 * stroke), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(35 + 20 * stroke), 0, 0))
		set("Waist", CFrame.Angles(rad(-8 + 5 * stroke), rad(-4 * stroke), 0))
	end,
}
