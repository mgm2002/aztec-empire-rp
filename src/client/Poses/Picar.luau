--!strict
-- Picar una veta: golpes de pico con las dos manos cada 0.8 s. En cada golpe
-- saltan astillas frente al personaje y suena la piedra.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mining = require(ReplicatedStorage:WaitForChild("Shared").Config.Mining)

local rad = math.rad
local PERIOD = 0.8
local STRIKE = 0.7 -- momento del golpe dentro del ciclo (0 a 1)

-- Ángulo del hombro en el ciclo: sube despacio, baja de golpe y se recupera.
local function swing(p: number): number
	if p < 0.6 then
		local k = p / 0.6
		return 60 + 105 * (k * k * (3 - 2 * k))
	elseif p < STRIKE then
		local k = (p - 0.6) / (STRIKE - 0.6)
		return 165 - 140 * k
	end
	local k = (p - STRIKE) / (1 - STRIKE)
	return 25 + 35 * k
end

return {
	FadeIn = 0.2,
	FadeOut = 0.25,
	Start = function(model: Model, info: any): (() -> ())?
		local root = model:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			return nil
		end
		local holder = Instance.new("Attachment")
		holder.Name = "PicoAstillas"
		holder.Position = Vector3.new(0.4, 0.2, -3)
		holder.Parent = root
		local chips = Instance.new("ParticleEmitter")
		chips.Acceleration = Vector3.new(0, -50, 0)
		chips.Color = ColorSequence.new(Color3.fromRGB(70, 64, 60), Color3.fromRGB(150, 138, 124))
		chips.Enabled = false
		chips.EmissionDirection = Enum.NormalId.Back
		chips.Lifetime = NumberRange.new(0.35, 0.7)
		chips.Rotation = NumberRange.new(0, 360)
		chips.RotSpeed = NumberRange.new(-300, 300)
		chips.Size = NumberSequence.new(0.22, 0.12)
		chips.Speed = NumberRange.new(8, 15)
		chips.SpreadAngle = Vector2.new(55, 55)
		chips.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		chips.Parent = holder
		local dust = Instance.new("ParticleEmitter")
		dust.Color = ColorSequence.new(Color3.fromRGB(176, 162, 144))
		dust.Enabled = false
		dust.Lifetime = NumberRange.new(0.6, 1)
		dust.Size = NumberSequence.new(0.6, 2)
		dust.Speed = NumberRange.new(1, 3)
		dust.SpreadAngle = Vector2.new(180, 180)
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Transparency = NumberSequence.new(0.5, 1)
		dust.Parent = holder
		local sound = Instance.new("Sound")
		sound.SoundId = Mining.Sounds.Pick
		sound.PlaybackSpeed = Mining.Sounds.PickSpeed
		sound.Volume = 0.7
		sound.RollOffMaxDistance = 80
		sound.Parent = holder
		info.State.Strike = function()
			chips:Emit(9)
			dust:Emit(3)
			sound.TimePosition = 0
			sound:Play()
		end
		info.State.Strikes = 0
		return function()
			info.State.Strike = nil
			holder:Destroy()
		end
	end,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local p = (t % PERIOD) / PERIOD
		local shoulder = swing(p)
		local windup = math.clamp((shoulder - 60) / 105, 0, 1)
		set("Waist", CFrame.Angles(rad(8 * windup - 22 * (1 - windup)), rad(-10), 0))
		set("Neck", CFrame.Angles(rad(-10), rad(8), 0))
		set("RightShoulder", CFrame.Angles(rad(shoulder), 0, rad(-16)))
		set("LeftShoulder", CFrame.Angles(rad(shoulder - 6), 0, rad(22)))
		set("RightElbow", CFrame.Angles(rad(10 + 35 * windup), 0, 0))
		set("LeftElbow", CFrame.Angles(rad(20 + 35 * windup), 0, 0))
		set("RightHip", CFrame.Angles(rad(14), 0, rad(4)))
		set("LeftHip", CFrame.Angles(rad(-8), 0, rad(-4)))
		set("RightKnee", CFrame.Angles(rad(-18), 0, 0))
		set("Root", CFrame.new(0, -0.25, 0))
		-- Un golpe por ciclo, justo al bajar el pico.
		local strikes = math.floor((t - STRIKE * PERIOD) / PERIOD) + 1
		local state = info.State
		if strikes > (state.Strikes or 0) then
			state.Strikes = strikes
			local strike: any = state.Strike
			if type(strike) == "function" then
				(strike :: any)()
			end
		end
	end,
}
