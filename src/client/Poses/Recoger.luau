--!strict
-- Agacharse a recoger del suelo (al romperse la veta) y volver a pararse.

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.1,
	FadeOut = 0.25,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 1.2
		local a = smooth(t / (total * 0.35)) * (1 - smooth((t - total * 0.7) / (total * 0.3)))
		set("Root", CFrame.new(0, -1.5 * a, 0.2 * a))
		set("RightHip", CFrame.Angles(rad(85 * a), 0, 0))
		set("LeftHip", CFrame.Angles(rad(70 * a), 0, 0))
		set("RightKnee", CFrame.Angles(rad(-105 * a), 0, 0))
		set("LeftKnee", CFrame.Angles(rad(-95 * a), 0, 0))
		set("RightAnkle", CFrame.Angles(rad(20 * a), 0, 0))
		set("LeftAnkle", CFrame.Angles(rad(25 * a), 0, 0))
		set("Waist", CFrame.Angles(rad(-30 * a), 0, 0))
		set("Neck", CFrame.Angles(rad(-15 * a), 0, 0))
		set("RightShoulder", CFrame.Angles(rad(75 * a), 0, rad(-8 * a)))
		set("RightElbow", CFrame.Angles(rad(10 * a), 0, 0))
	end,
}
