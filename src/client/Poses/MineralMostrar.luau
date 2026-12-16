--!strict
-- Levantar lo que encontraste para verlo (mineral de la batea o de la veta).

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
		local a = smooth(t / 0.3) * (1 - smooth((t - total + 0.3) / 0.3))
		set("RightShoulder", CFrame.Angles(rad(125 * a), 0, rad(-10 * a)))
		set("RightElbow", CFrame.Angles(rad(30 * a), 0, 0))
		set("Neck", CFrame.Angles(rad(14 * a), 0, 0))
		set("Waist", CFrame.Angles(rad(4 * a), 0, 0))
	end,
}
