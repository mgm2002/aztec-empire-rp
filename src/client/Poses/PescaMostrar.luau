--!strict
-- Levantar lo que pescaste con la mano izquierda para que se vea (1 s); la
-- derecha sigue con la red. El pez lo pone FishingController en la mano.

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.12,
	FadeOut = 0.25,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 1
		local up = smooth(t / (total * 0.3))
		local wiggle = math.sin(t * 9) * 4 * up
		set("LeftShoulder", CFrame.Angles(rad(135 * up), 0, rad(20 * up + wiggle)))
		set("LeftElbow", CFrame.Angles(rad(25 * up), 0, 0))
		set("LeftWrist", CFrame.Angles(0, rad(wiggle * 3), 0))
		set("RightShoulder", CFrame.Angles(rad(20), 0, rad(-6)))
		set("Neck", CFrame.Angles(rad(14 * up), rad(-12 * up), 0))
		set("Waist", CFrame.Angles(rad(4 * up), rad(-8 * up), 0))
	end,
}
