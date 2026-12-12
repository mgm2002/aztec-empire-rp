--!strict
-- IdolService: rezar a los ídolos y figuras de los dioses en los templos.
-- Reglas y números en Config.Idols.
--
-- Cada ídolo es una pieza o Model con la etiqueta "Idolo" (Tags.Idol) y el
-- atributo Dios. Este servicio le pone un ProximityPrompt "RezarIdolo"
-- ([E] Rezar a Tláloc) en su "Aviso" (Attachment o Part hija), o en la
-- pieza misma si no tiene.
--
-- Al pulsar [E]: el jugador mira al ídolo, se hinca con las manos juntas
-- unos segundos (Config.Idols.KneelSeconds) y el dios le sube una barra
-- (LifeService.AddNeed). Una vez cada Config.Idols.Cooldown segundos.
--
-- Publica en el jugador el atributo RezoIdoloHasta (hora del servidor,
-- workspace:GetServerTimeNow()) para que el pergamino del cliente
-- (IdolController) muestre cuánto falta para volver a rezar.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Tags = require(Shared.Tags)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local LifeService = require(script.Parent.LifeService)

local I = Config.Idols

local IdolService = {}

type IdolGod = { Name: string, Title: string, Info: string, Need: string, Amount: number }

local PROMPT_NAME = "RezarIdolo"
local lastPrayer: { [Player]: number } = {}
local praying: { [Player]: boolean } = {}

local function roleIdOf(player: Player): string?
	local team = player.Team
	if not team then
		return nil
	end
	for _, role in Config.Roles.List do
		if role.Team == team.Name then
			return role.Id
		end
	end
	return nil
end

-- Texto de lo que da el dios: "+1% Hidratación" o "+1 Sabiduría".
function IdolService.GiftText(god: IdolGod): string
	local need = Strings.Get("NEED_" .. string.upper(god.Need))
	local key = if god.Need == "Wisdom" then "IDOL_GIFT_POINTS" else "IDOL_GIFT_PERCENT"
	return Strings.Get(key, { amount = god.Amount, need = need })
end

local function idolPosition(idol: Instance): Vector3?
	if idol:IsA("BasePart") then
		return idol.Position
	elseif idol:IsA("Model") then
		return idol:GetPivot().Position
	end
	return nil
end

---------------------------------------------------------------- hincarse

type Saved = {
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
	autoRotate: boolean,
	hipHeight: number,
	joints: { [Motor6D]: CFrame },
	track: AnimationTrack?,
}

local function joint(character: Model, partName: string, jointName: string): Motor6D?
	local part = character:FindFirstChild(partName)
	local motor = part and part:FindFirstChild(jointName)
	return if motor and motor:IsA("Motor6D") then motor else nil
end

-- Pose hecha por código para R15: rodillas al suelo, manos juntas al pecho
-- y cabeza baja. Se cambia C0 en el servidor para que todos la vean.
local function posePorCodigo(character: Model, humanoid: Humanoid, saved: Saved)
	local function turn(partName: string, jointName: string, rotation: CFrame)
		local motor = joint(character, partName, jointName)
		if motor then
			saved.joints[motor] = motor.C0
			motor.C0 = motor.C0 * rotation
		end
	end
	local rad = math.rad
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		local upper = character:FindFirstChild("RightUpperLeg")
		local lower = character:FindFirstChild("RightLowerLeg")
		local foot = character:FindFirstChild("RightFoot")
		if upper and lower and foot and upper:IsA("BasePart") and lower:IsA("BasePart") and foot:IsA("BasePart") then
			local leg = upper.Size.Y + lower.Size.Y + foot.Size.Y
			-- de rodillas: la cadera queda a la altura del muslo
			humanoid.HipHeight = math.max(0.2, saved.hipHeight * (upper.Size.Y + lower.Size.Z * 0.5) / leg)
		end
		turn("RightLowerLeg", "RightKnee", CFrame.Angles(rad(-90), 0, 0))
		turn("LeftLowerLeg", "LeftKnee", CFrame.Angles(rad(-90), 0, 0))
		turn("RightUpperArm", "RightShoulder", CFrame.Angles(rad(28), 0, rad(-18)))
		turn("LeftUpperArm", "LeftShoulder", CFrame.Angles(rad(28), 0, rad(18)))
		turn("RightLowerArm", "RightElbow", CFrame.Angles(rad(100), 0, 0))
		turn("LeftLowerArm", "LeftElbow", CFrame.Angles(rad(100), 0, 0))
		turn("UpperTorso", "Waist", CFrame.Angles(rad(-8), 0, 0))
		turn("Head", "Neck", CFrame.Angles(rad(-22), 0, 0))
	else
		-- R6: solo agacha la cabeza
		turn("Torso", "Neck", CFrame.Angles(rad(22), 0, 0))
	end
end

local function kneel(character: Model, humanoid: Humanoid, root: BasePart, target: Vector3): Saved
	local saved: Saved = {
		walkSpeed = humanoid.WalkSpeed,
		jumpPower = humanoid.JumpPower,
		jumpHeight = humanoid.JumpHeight,
		autoRotate = humanoid.AutoRotate,
		hipHeight = humanoid.HipHeight,
		joints = {},
		track = nil,
	}
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.AutoRotate = false
	local flat = Vector3.new(target.X, root.Position.Y, target.Z)
	if (flat - root.Position).Magnitude > 0.5 then
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if I.KneelAnimation ~= "" and animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = I.KneelAnimation
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = true
			track:Play(0.3)
			saved.track = track
			return saved
		end
	end
	posePorCodigo(character, humanoid, saved)
	return saved
end

local function standUp(humanoid: Humanoid, saved: Saved)
	if saved.track then
		saved.track:Stop(0.3)
	end
	for motor, c0 in saved.joints do
		if motor.Parent then
			motor.C0 = c0
		end
	end
	if humanoid.Parent then
		humanoid.HipHeight = saved.hipHeight
		humanoid.WalkSpeed = saved.walkSpeed
		humanoid.JumpPower = saved.jumpPower
		humanoid.JumpHeight = saved.jumpHeight
		humanoid.AutoRotate = saved.autoRotate
	end
end

---------------------------------------------------------------- rezar

local function onPray(idol: Instance, aviso: Instance, player: Player)
	local godId = idol:GetAttribute("Dios")
	local god = if type(godId) == "string" then I.Gods[godId] else nil
	if not god or praying[player] then
		return
	end
	local roleId = roleIdOf(player)
	if roleId and table.find(I.ExcludedRoles, roleId) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) or humanoid.Health <= 0 then
		return
	end
	local avisoPos = if aviso:IsA("Attachment") then aviso.WorldPosition elseif aviso:IsA("BasePart") then aviso.Position else root.Position
	if (root.Position - avisoPos).Magnitude > I.MaxDistance + 6 then
		return
	end
	local now = os.clock()
	if now - (lastPrayer[player] or -math.huge) < I.Cooldown then
		local left = math.ceil(I.Cooldown - (now - lastPrayer[player]))
		Net.Fire(player, "Notify", "IDOL_WAIT", { seconds = left })
		return
	end
	lastPrayer[player] = now
	player:SetAttribute("RezoIdoloHasta", Workspace:GetServerTimeNow() + I.Cooldown)
	praying[player] = true

	local saved = kneel(character, humanoid, root, idolPosition(idol) or avisoPos)
	local finished = false
	local died = humanoid.Died:Connect(function()
		finished = true
	end)
	local t = 0
	while t < I.KneelSeconds and not finished and character.Parent and player.Parent do
		t += task.wait(0.1)
	end
	died:Disconnect()
	standUp(humanoid, saved)
	praying[player] = nil

	if finished or not player.Parent or humanoid.Health <= 0 then
		return
	end
	LifeService.AddNeed(player, god.Need, god.Amount)
	Net.Fire(player, "NeedGain", god.Need, god.Amount)
	Net.Fire(player, "Notify", "IDOL_PRAYED", { god = Strings.Get(god.Name), gift = IdolService.GiftText(god) })
end

local function setupIdol(idol: Instance)
	local godId = idol:GetAttribute("Dios")
	local god = if type(godId) == "string" then I.Gods[godId] else nil
	if not god then
		warn(`[Ídolos] {idol:GetFullName()} no tiene un atributo Dios válido ({tostring(godId)})`)
		return
	end
	local aviso: Instance? = idol:FindFirstChild("Aviso", true)
	if not (aviso and (aviso:IsA("Attachment") or aviso:IsA("BasePart"))) then
		aviso = if idol:IsA("BasePart") then idol elseif idol:IsA("Model") then idol.PrimaryPart or idol:FindFirstChildWhichIsA("BasePart", true) else nil
	end
	if not aviso then
		warn(`[Ídolos] {idol:GetFullName()} no tiene dónde poner el aviso`)
		return
	end
	local place = aviso :: Instance
	local prompt = place:FindFirstChild(PROMPT_NAME)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		local p = Instance.new("ProximityPrompt")
		p.Name = PROMPT_NAME
		p.Parent = place
		prompt = p
	end
	local pp = prompt :: ProximityPrompt
	pp.ActionText = Strings.Get("IDOL_PRAY")
	pp.ObjectText = Strings.Get(god.Name)
	pp.HoldDuration = I.HoldDuration
	pp.MaxActivationDistance = I.MaxDistance
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp:SetAttribute("Dios", godId)
	pp.Triggered:Connect(function(player)
		onPray(idol, place, player)
	end)
end

function IdolService.Start()
	for _, idol in CollectionService:GetTagged(Tags.Idol) do
		task.spawn(setupIdol, idol)
	end
	CollectionService:GetInstanceAddedSignal(Tags.Idol):Connect(setupIdol)
	Players.PlayerRemoving:Connect(function(player)
		lastPrayer[player] = nil
		praying[player] = nil
	end)
	print(`[Ídolos] {#CollectionService:GetTagged(Tags.Idol)} ídolos listos`)
end

return IdolService
