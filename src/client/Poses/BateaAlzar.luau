--!strict
-- "¡Brilla algo!": sigue hincado y levanta la batea para ver lo que brilla.

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.2,
	FadeOut = 0.35,
	Start = function(model: Model, _info: any): (() -> ())?
		local tool = model:FindFirstChildOfClass("Tool")
		local handle = tool and tool:FindFirstChild("Handle")
		if not (handle and handle:IsA("BasePart")) then
			return nil
		end
		local sparkles = Instance.new("Sparkles")
		sparkles.Name = "BateaBrillo"
		sparkles.SparkleColor = Color3.fromRGB(255, 214, 90)
		sparkles.Parent = handle
		return function()
			sparkles:Destroy()
		end
	end,
	Pose = function(t: number, set: (string, CFrame) -> (), _info: any)
		local up = smooth(t / 0.35)
		set("Root", CFrame.new(0, -1.2, 0))
		set("RightHip", CFrame.Angles(0, 0, 0))
		set("RightKnee", CFrame.Angles(rad(-95), 0, 0))
		set("RightAnkle", CFrame.Angles(rad(40), 0, 0))
		set("LeftHip", CFrame.Angles(rad(85), 0, 0))
		set("LeftKnee", CFrame.Angles(rad(-85), 0, 0))
		set("Waist", CFrame.Angles(rad(-28 + 18 * up), 0, 0))
		set("Neck", CFrame.Angles(rad(-18 - 6 * up), 0, 0))
		local shoulder = 52 + 30 * up + 2 * math.sin(t * 14)
		set("RightShoulder", CFrame.Angles(rad(shoulder), 0, rad(-12)))
		set("LeftShoulder", CFrame.Angles(rad(shoulder), 0, rad(12)))
		set("RightElbow", CFrame.Angles(rad(38 - 10 * up), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(38 - 10 * up), 0, 0))
	end,
}
