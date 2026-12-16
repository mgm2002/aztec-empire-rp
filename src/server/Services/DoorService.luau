--!strict
-- DoorService: puertas de 2 hojas de las casas.
--
-- Con [E] la puerta se abre o se cierra al instante (sin animación): las
-- hojas saltan a su posición guardada en PivotAbierta / PivotCerrada.
--   * Dueño (atributo OwnerUserId de la casa): abre y cierra desde los 2 lados.
--   * Casa sin dueño: abierta; su [E] abre el menú de casas (HouseController).
--   * Con llave o con la casa "abierta para todos" (HouseService) también abren.
--   * Quien está adentro puede abrir para salir.
--   * Los demás, desde afuera y con la puerta cerrada, tocan la puerta: suena
--     y al dueño le llega el aviso.
--   * Se abre y se cierra aunque haya alguien en la entrada (decisión de Max).
--   * Puertas de un solo rol (Config.Doors.OnlyRoleByName, atributo SoloRol):
--     solo ese rol las abre y las cierra; empiezan abiertas.
--   * Las 2 de la barda además obedecen la ley "Recinto imperial abierto al
--     pueblo" (Config.Doors.LawByName, atributo LeyPuerta): con la ley apagada
--     las usan el Emperador, los Nobles, los Sumos Sacerdotes y los Guerreros;
--     con la ley encendida, cualquiera. Además siguen a la ley (Max, 14-dic):
--     al decretarla se abren solas y al derogarla se cierran solas; al
--     arrancar el servidor quedan como diga la ley (apagada = cerradas).
--
-- Para probar en Studio (chat):
--   /dueno          te hace dueño de la casa más cercana (se cierra su puerta)
--   /dueno 1        pone de dueño a otro UserId (para probar tocar y la tranca)
--   /dueno quitar   la deja sin dueño (se abre)
--
-- Solo se atienden las puertas que están dentro de Workspace. Las casas
-- plantilla guardadas en ServerStorage se ignoran; sus copias se preparan al
-- entrar al mundo (aunque se muevan o giren después: ver followHouse).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Tags = require(Shared.Tags)
local DoorRules = require(Shared.DoorRules)
local LawState = require(Shared.LawState)
local DoorsConfig = require(Shared.Config:WaitForChild("Doors"))
local Net = require(script.Parent.Parent.Util.Net)

local DoorService = {}

local lastUse: { [Instance]: number } = {}
local lastKnock: { [Instance]: number } = {}
local watchedHouses: { [Instance]: RBXScriptConnection } = {}
local readyDoors: { [Instance]: RBXScriptConnection } = {}

local function inWorld(instance: Instance): boolean
	return instance:IsDescendantOf(Workspace)
end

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

local followHouse: (door: Instance) -> ()

function DoorService.SetOpen(door: Instance, open: boolean, silent: boolean?)
	-- Por si la casa se movió después de prepararla (p. ej. una copia que se
	-- metió al mundo y luego se giró hacia su canal).
	followHouse(door)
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

	-- Casa libre: su [E] abre el menú de casas en el cliente (HouseController).
	if DoorRules.IsForSale(door) then
		return
	end

	local now = os.clock()
	local open = DoorRules.IsOpen(door)
	local roleId = DoorRules.RoleIdOf(player)
	if DoorRules.OnlyRole(door) and not DoorRules.CanUse(door, player.UserId, root.Position, roleId) then
		Net.Fire(player, "Notify", if DoorRules.GateLaw(door) then "DOOR_ONLY_GROUNDS" else "DOOR_ONLY_EMPEROR")
		return
	end
	if DoorRules.CanUse(door, player.UserId, root.Position, roleId) then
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
-- Las puertas de la barda (LeyPuerta) siguen a su ley: encendida = abiertas.
local function applyOwnerState(door: Instance)
	local gateLaw = DoorRules.GateLaw(door)
	if gateLaw then
		DoorService.SetOpen(door, LawState.IsOn(gateLaw), true)
		return
	end
	local hasOwner = DoorRules.GetOwner(door) ~= nil
	local open = if hasOwner then false else DoorsConfig.OpenWithoutOwner
	DoorService.SetOpen(door, open, true)
end

-- Si la casa se movió o giró en Studio después de colocar la puerta, las
-- posiciones guardadas (PivotAbierta/PivotCerrada, Interior) quedaron en el
-- lugar viejo. Se recalculan con la parte "Colision" de cada hoja, que sí se
-- movió junto con la casa.
function followHouse(door: Instance)
	local open = DoorRules.IsOpen(door)
	local moved: CFrame? = nil
	for _, leafName in { "Hoja_I", "Hoja_D" } do
		local leaf = door:FindFirstChild(leafName)
		local col = leaf and leaf:FindFirstChild("Colision")
		if not (leaf and leaf:IsA("Model") and col and col:IsA("BasePart")) then
			continue
		end
		local abierta = leaf:GetAttribute("PivotAbierta")
		local cerrada = leaf:GetAttribute("PivotCerrada")
		if typeof(abierta) ~= "CFrame" or typeof(cerrada) ~= "CFrame" then
			continue
		end
		local current = col.CFrame * CFrame.new(-col.Size.X / 2, -col.Size.Y / 2, 0)
		local saved = if open then abierta else cerrada
		local delta = current * saved:Inverse()
		local _, angle = delta:ToAxisAngle()
		if delta.Position.Magnitude > 0.05 or math.abs(angle) > 0.01 then
			leaf:SetAttribute("PivotAbierta", delta * abierta)
			leaf:SetAttribute("PivotCerrada", delta * cerrada)
			moved = moved or delta
		end
		leaf.WorldPivot = current
	end
	local interior = door:GetAttribute("Interior")
	if moved and typeof(interior) == "Vector3" then
		door:SetAttribute("Interior", moved:VectorToWorldSpace(interior))
	end
	if moved then
		print(`[Puertas] {door:GetFullName()}: la casa se movió, ajusté la puerta`)
	end
end

local function setupDoor(door: Instance)
	-- Plantillas en ServerStorage: no se tocan. Una puerta ya lista no se repite.
	if readyDoors[door] or not inWorld(door) then
		return
	end
	followHouse(door)
	local onlyRole = DoorsConfig.OnlyRoleByName[door.Name]
	if onlyRole and not DoorRules.OnlyRole(door) then
		door:SetAttribute("SoloRol", onlyRole)
	end
	local gateLaw = DoorsConfig.LawByName[door.Name]
	if gateLaw and not DoorRules.GateLaw(door) then
		door:SetAttribute("LeyPuerta", gateLaw)
	end
	local aviso = door:FindFirstChild("Aviso")
	local prompt = aviso and aviso:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		warn(`[Puertas] {door:GetFullName()} no tiene Aviso > ProximityPrompt`)
		return
	end
	prompt.MaxActivationDistance = DoorsConfig.MaxDistance
	prompt.HoldDuration = 0
	readyDoors[door] = prompt.Triggered:Connect(function(player)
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
	for _, door in Tagged.Get(Tags.HouseDoor) do
		local aviso = door:FindFirstChild("Aviso")
		if aviso and aviso:IsA("BasePart") and inWorld(door) then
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
	-- Solo puertas en Workspace; Tagged.Each también avisa cuando una casa de
	-- ServerStorage se mueve al mundo.
	Tagged.Each(Tags.HouseDoor, setupDoor)
	-- Puertas de la barda: al decretar la ley se abren y al derogarla se cierran.
	local gateLaws: { [string]: boolean } = {}
	for _, lawId in DoorsConfig.LawByName do
		gateLaws[lawId] = true
	end
	for lawId in gateLaws do
		LawState.Changed(lawId):Connect(function()
			local open = LawState.IsOn(lawId)
			for door in readyDoors do
				if DoorRules.GateLaw(door) == lawId then
					DoorService.SetOpen(door, open)
				end
			end
		end)
	end
	CollectionService:GetInstanceRemovedSignal(Tags.HouseDoor):Connect(function(door)
		local connection = readyDoors[door]
		if connection then
			connection:Disconnect()
			readyDoors[door] = nil
		end
		lastUse[door] = nil
		lastKnock[door] = nil
	end)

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
	local count = 0
	for _ in readyDoors do
		count += 1
	end
	print(`[Puertas] {count} puertas de casa listas`)
end

return DoorService
