--!strict
-- DoorService: puertas de 2 hojas de las casas.
--
-- Con [E] la puerta se abre o se cierra al instante (sin animación): las
-- hojas saltan a su posición guardada en PivotAbierta / PivotCerrada.
--   * Dueño (atributo OwnerUserId de la casa): abre y cierra desde los 2 lados.
--   * Casa sin dueño: abierta y cualquiera la usa (hasta que exista la pieza G).
--   * Quien está adentro puede abrir para salir.
--   * Los demás, desde afuera y con la puerta cerrada, tocan la puerta: suena
--     y al dueño le llega el aviso.
--   * Se abre y se cierra aunque haya alguien en la entrada (decisión de Max).
--
-- Para probar en Studio (chat):
--   /dueno          te hace dueño de la casa más cercana (se cierra su puerta)
--   /dueno 1        pone de dueño a otro UserId (para probar tocar y la tranca)
--   /dueno quitar   la deja sin dueño (se abre)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tags = require(Shared.Tags)
local DoorRules = require(Shared.DoorRules)
local DoorsConfig = require(Shared.Config:WaitForChild("Doors"))
local Net = require(script.Parent.Parent.Util.Net)

local DoorService = {}

local lastUse: { [Instance]: number } = {}
local lastKnock: { [Instance]: number } = {}
local watchedHouses: { [Instance]: RBXScriptConnection } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function playSound(door: Instance, name: string, soundId: string)
	if soundId == "" then
		return
	end
	local aviso = door:FindFirstChild("Aviso")
	if not aviso then
		return
	end
	local sound = aviso:FindFirstChild(name)
	if not sound then
		local newSound = Instance.new("Sound")
		newSound.Name = name
		newSound.SoundId = soundId
		newSound.Volume = DoorsConfig.SoundVolume
		newSound.RollOffMaxDistance = DoorsConfig.SoundMaxDistance
		newSound.Parent = aviso
		sound = newSound
	end
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

function DoorService.SetOpen(door: Instance, open: boolean, silent: boolean?)
	for _, leafName in { "Hoja_I", "Hoja_D" } do
		local leaf = door:FindFirstChild(leafName)
		if leaf and leaf:IsA("Model") then
			local pivot = leaf:GetAttribute(if open then "PivotAbierta" else "PivotCerrada")
			if typeof(pivot) == "CFrame" then
				leaf:PivotTo(pivot)
			end
		end
	end
	local changed = DoorRules.IsOpen(door) ~= open
	door:SetAttribute("Abierta", open)
	if changed and not silent then
		if open then
			playSound(door, "SonidoAbrir", DoorsConfig.OpenSoundId)
		else
			playSound(door, "SonidoCerrar", DoorsConfig.CloseSoundId)
		end
	end
end

local function onTriggered(door: Instance, player: Player)
	local root = rootOf(player)
	local aviso = door:FindFirstChild("Aviso")
	if not root or not (aviso and aviso:IsA("BasePart")) then
		return
	end
	if (root.Position - aviso.Position).Magnitude > DoorsConfig.MaxDistance + 4 then
		return
	end

	local now = os.clock()
	local open = DoorRules.IsOpen(door)
	if DoorRules.CanUse(door, player.UserId, root.Position) then
		if now - (lastUse[door] or 0) < DoorsConfig.Cooldown then
			return
		end
		lastUse[door] = now
		DoorService.SetOpen(door, not open)
	elseif not open then
		if now - (lastKnock[door] or 0) < DoorsConfig.KnockCooldown then
			return
		end
		lastKnock[door] = now
		playSound(door, "SonidoTocar", DoorsConfig.KnockSoundId)
		local ownerId = DoorRules.GetOwner(door)
		local owner = ownerId and Players:GetPlayerByUserId(ownerId)
		if owner and owner ~= player then
			Net.Fire(owner, "Notify", "DOOR_KNOCKED", { name = player.DisplayName })
		end
	end
end

-- Estado según el dueño: sin dueño abierta (si la config lo pide), con dueño cerrada.
local function applyOwnerState(door: Instance)
	local hasOwner = DoorRules.GetOwner(door) ~= nil
	local open = if hasOwner then false else DoorsConfig.OpenWithoutOwner
	DoorService.SetOpen(door, open, true)
end

-- Si la casa se movió en Studio después de colocar la puerta, los atributos
-- PivotAbierta / PivotCerrada (en coordenadas del mundo) apuntan al lugar viejo
-- y las hojas "desaparecen" al jugar. Se calcula cuánto se movió la hoja desde
-- su posición guardada y se corrigen los atributos (y el vector Interior).
local function rebaseDoor(door: Instance)
	local ref = if DoorRules.IsOpen(door) then "PivotAbierta" else "PivotCerrada"
	local moved: CFrame? = nil
	for _, leafName in { "Hoja_I", "Hoja_D" } do
		local leaf = door:FindFirstChild(leafName)
		if leaf and leaf:IsA("Model") then
			local saved = leaf:GetAttribute(ref)
			local open = leaf:GetAttribute("PivotAbierta")
			local closed = leaf:GetAttribute("PivotCerrada")
			if typeof(saved) == "CFrame" and typeof(open) == "CFrame" and typeof(closed) == "CFrame" then
				local delta = leaf:GetPivot() * saved:Inverse()
				local angle = math.acos(math.clamp((delta.XVector.X + delta.YVector.Y + delta.ZVector.Z - 1) / 2, -1, 1))
				if delta.Position.Magnitude > 0.05 or angle > 0.001 then
					leaf:SetAttribute("PivotAbierta", delta * open)
					leaf:SetAttribute("PivotCerrada", delta * closed)
					moved = delta
				end
			end
		end
	end
	if moved then
		local interior = door:GetAttribute("Interior")
		if typeof(interior) == "Vector3" then
			door:SetAttribute("Interior", moved:VectorToWorldSpace(interior))
		end
		print(`[Puertas] {door:GetFullName()}: la casa se movió, posiciones de las hojas corregidas`)
	end
end

local function setupDoor(door: Instance)
	rebaseDoor(door)
	local aviso = door:FindFirstChild("Aviso")
	local prompt = aviso and aviso:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		warn(`[Puertas] {door:GetFullName()} no tiene Aviso > ProximityPrompt`)
		return
	end
	prompt.MaxActivationDistance = DoorsConfig.MaxDistance
	prompt.HoldDuration = 0
	prompt.Triggered:Connect(function(player)
		onTriggered(door, player)
	end)

	local house = door.Parent
	if house and not watchedHouses[house] then
		watchedHouses[house] = house:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			for _, d in house:GetChildren() do
				if CollectionService:HasTag(d, Tags.HouseDoor) then
					applyOwnerState(d)
				end
			end
		end)
	end
	applyOwnerState(door)
end

local function nearestDoor(position: Vector3, maxDistance: number): Instance?
	local best: Instance? = nil
	local bestDistance = maxDistance
	for _, door in CollectionService:GetTagged(Tags.HouseDoor) do
		local aviso = door:FindFirstChild("Aviso")
		if aviso and aviso:IsA("BasePart") then
			local distance = (aviso.Position - position).Magnitude
			if distance < bestDistance then
				best = door
				bestDistance = distance
			end
		end
	end
	return best
end

local function onDevChat(player: Player, message: string)
	local arg = string.match(message, "^/dueno%s*(.*)$")
	if arg == nil then
		return
	end
	local root = rootOf(player)
	local door = root and nearestDoor(root.Position, 150)
	local house = door and door.Parent
	if not house then
		print("[Dev] /dueno: no hay una casa con puerta a menos de 150 studs")
		return
	end
	if arg == "quitar" then
		house:SetAttribute("OwnerUserId", nil)
	else
		house:SetAttribute("OwnerUserId", tonumber(arg) or player.UserId)
	end
	print(`[Dev] {house.Name}: dueño = {house:GetAttribute("OwnerUserId")}`)
end

function DoorService.Start()
	for _, door in CollectionService:GetTagged(Tags.HouseDoor) do
		task.spawn(setupDoor, door)
	end
	CollectionService:GetInstanceAddedSignal(Tags.HouseDoor):Connect(setupDoor)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				onDevChat(player, message)
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end
	print(`[Puertas] {#CollectionService:GetTagged(Tags.HouseDoor)} puertas de casa listas`)
end

return DoorService
