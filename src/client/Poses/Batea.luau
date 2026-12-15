--!strict
-- Lavar arena con la batea: hincado en la poza, inclinado al frente, con los
-- dos brazos girando la batea en círculos. Salpica agua y arena.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mining = require(ReplicatedStorage:WaitForChild("Shared").Config.Mining)

local rad = math.rad

local function kneel(set: (string, CFrame) -> ())
	set("Root", CFrame.new(0, -1.2, 0))
	set("RightHip", CFrame.Angles(0, 0, 0))
	set("RightKnee", CFrame.Angles(rad(-95), 0, 0))
	set("RightAnkle", CFrame.Angles(rad(40), 0, 0))
	set("LeftHip", CFrame.Angles(rad(85), 0, 0))
	set("LeftKnee", CFrame.Angles(rad(-85), 0, 0))
	set("LeftAnkle", CFrame.Angles(0, 0, 0))
end

local function handleOf(model: Model): BasePart?
	local tool = model:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle
	end
	local hand = model:FindFirstChild("RightHand")
	return if hand and hand:IsA("BasePart") then hand else nil
end

return {
	FadeIn = 0.35,
	FadeOut = 0.3,
	Start = function(model: Model, _info: any): (() -> ())?
		local handle = handleOf(model)
		if not handle then
			return nil
		end
		local drops = Instance.new("ParticleEmitter")
		drops.Name = "BateaAgua"
		drops.Acceleration = Vector3.new(0, -30, 0)
		drops.Color = ColorSequence.new(Color3.fromRGB(150, 200, 210), Color3.fromRGB(190, 160, 110))
		drops.Lifetime = NumberRange.new(0.4, 0.7)
		drops.Rate = 14
		drops.Size = NumberSequence.new(0.18, 0.05)
		drops.Speed = NumberRange.new(2, 5)
		drops.SpreadAngle = Vector2.new(180, 40)
		drops.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		drops.Transparency = NumberSequence.new(0.2, 1)
		drops.Parent = handle
		local sound = Instance.new("Sound")
		sound.SoundId = Mining.Sounds.Water
		sound.Volume = 0.25
		sound.PlaybackSpeed = 0.7
		sound.Looped = true
		sound.RollOffMaxDistance = 60
		sound.Parent = handle
		sound:Play()
		return function()
			drops:Destroy()
			sound:Destroy()
		end
	end,
	Pose = function(t: number, set: (string, CFrame) -> (), _info: any)
		kneel(set)
		local w = t * math.pi * 2 * 0.9
		local lift = 6 * math.sin(w)
		local sway = 10 * math.cos(w)
		set("Waist", CFrame.Angles(rad(-28), rad(4 * math.cos(w)), 0))
		set("Neck", CFrame.Angles(rad(-18), 0, 0))
		set("RightShoulder", CFrame.Angles(rad(52 + lift), 0, rad(-12 + sway)))
		set("LeftShoulder", CFrame.Angles(rad(52 + lift), 0, rad(12 + sway)))
		set("RightElbow", CFrame.Angles(rad(38), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(38), 0, 0))
		set("RightWrist", CFrame.Angles(0, 0, rad(-sway * 0.6)))
	end,
}
