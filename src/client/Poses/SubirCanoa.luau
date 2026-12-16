--!strict
-- Subirse a la canoa: paso alto con la pierna derecha, apoyo y se agacha para
-- sentarse (después la pantalla se va a negro).

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.12,
	FadeOut = 0.3,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 1.6
		local step = smooth(t / (total * 0.35)) * (1 - smooth((t - total * 0.35) / (total * 0.2)))
		local sit = smooth((t - total * 0.45) / (total * 0.3))
		set("RightHip", CFrame.Angles(rad(70 * step + 80 * sit), 0, 0))
		set("RightKnee", CFrame.Angles(rad(-80 * step - 80 * sit), 0, 0))
		set("LeftHip", CFrame.Angles(rad(80 * sit), 0, 0))
		set("LeftKnee", CFrame.Angles(rad(-80 * sit), 0, 0))
		set("Root", CFrame.new(0, 0.4 * step - 1.4 * sit, 0))
		set("Waist", CFrame.Angles(rad(-10 * step + 6 * sit), 0, 0))
		set("RightShoulder", CFrame.Angles(rad(30 * step), 0, rad(-25 * step)))
		set("LeftShoulder", CFrame.Angles(rad(20 * step + 30 * sit), 0, rad(25 * step)))
	end,
}
