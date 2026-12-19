--!strict
-- SuccessionService: quién es el Emperador (Max, 13-dic).
--
-- No hay Emperador NPC. Cuando el trono está vacío lo toma el jugador de
-- mayor rango (orden de Config.Roles), y en el mismo rol el de más edad;
-- si empatan, el de más cacao. Con un solo jugador, ese es el Emperador.
-- Si después llega alguien de rango más alto, NO le quita el trono a quien
-- ya lo tiene: solo se elige de nuevo cuando el trono queda vacío.
--
-- El trono se vacía cuando el Emperador:
--   * sale del juego,
--   * muere (por edad o por lo que sea),
--   * pasa Config.Economy.Throne.AfkSeconds sin moverse ni usar su panel
--     (solo si hay alguien más que pueda tomarlo).
--   * renuncia desde Gobierno (solo si hay alguien más que pueda tomarlo;
--     no vuelve a subir en Config.Economy.Throne.ResignSeconds, salvo que
--     no haya nadie más).
-- Al perder el trono vuelve al rol que tenía antes de subir; un Noble o
-- Sumo Sacerdote regresa a Ciudadano (Max, 14-dic).
--
-- El Emperador tiene impunidad (Max, 13-dic): nunca se vuelve criminal; el
-- sistema de crimen debe preguntar SuccessionService.HasImpunity(player).
-- Los criminales nunca suben al trono. En Studio, quien usó /rol tampoco
-- (DevService le pone el atributo DevRole) para poder probar otros roles solo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)
local AppointmentService = require(script.Parent.AppointmentService)

local Throne = Config.Economy.Throne

local SuccessionService = {
	Priority = 95,
}

local rankOf: { [string]: number } = {}
for index, role in Config.Roles.List do
	rankOf[role.Id] = index
end

local previousRole: { [Player]: string } = {} -- rol antes de subir al trono
local lastActive: { [Player]: number } = {}
local lastPosition: { [Player]: Vector3 } = {}
local choosing = false
local notBefore: { [Player]: number } = {} -- recién muerto: no vuelve al trono enseguida
local resignedUntil: { [Player]: number } = {} -- renunció: otros van primero

local function isAfk(player: Player): boolean
	local at = lastActive[player]
	return at ~= nil and os.clock() - at >= Throne.AfkSeconds
end

local function markActive(player: Player)
	lastActive[player] = os.clock()
end

local function canRule(player: Player, except: Player?, allowResigned: boolean?): boolean
	if player == except or player.Parent ~= Players or not DataService.IsLoaded(player) then
		return false
	end
	if (notBefore[player] or 0) > os.clock() then
		return false
	end
	if not allowResigned and (resignedUntil[player] or 0) > os.clock() then
		return false
	end
	if player:GetAttribute("DevRole") == true then -- /rol en Studio
		return false
	end
	if player:GetAttribute("Onboarding") == true then -- todavía crea su personaje
		return false
	end
	return RoleSpawnService.RoleOf(player).Id ~= "Criminal"
end

-- Mejor candidato: rango, luego edad, luego cacao.
local function bestCandidate(except: Player?, skipAfk: boolean, allowResigned: boolean?): Player?
	local best: Player? = nil
	local bestKey: { number }? = nil
	for _, player in Players:GetPlayers() do
		if canRule(player, except, allowResigned) and not (skipAfk and isAfk(player)) then
			local role = RoleSpawnService.RoleOf(player)
			local roleId = if role.Id == "Emperor" then (previousRole[player] or Config.Roles.StartingRole) else role.Id
			local key = {
				-(rankOf[roleId] or 99),
				tonumber(player:GetAttribute("Age")) or 0,
				DataService.GetCacao(player),
			}
			local better = bestKey == nil
			if bestKey then
				for index = 1, #key do
					if key[index] ~= bestKey[index] then
						better = key[index] > bestKey[index]
						break
					end
				end
			end
			if better then
				best, bestKey = player, key
			end
		end
	end
	return best
end

local function crown(player: Player)
	local role = RoleSpawnService.RoleOf(player)
	if role.Id == "Emperor" then
		return
	end
	-- Un Noble o Sumo Sacerdote deja su puesto: al bajar del trono regresa a
	-- Ciudadano (Max, 14-dic). Los demás regresan a su rol.
	local base = AppointmentService.BaseRole(player)
	previousRole[player] = if AppointmentService.IsAppointed(role.Id) then "Citizen" else base
	markActive(player)
	RoleSpawnService.SetRole(player, "Emperor")
	Net.FireAll("Notify", "EMPEROR_NEW", { name = player.DisplayName })
	Net.Fire(player, "Notify", "EMPEROR_YOU")
end

-- Si el trono está vacío, sube el mejor candidato.
local function fillThrone(except: Player?)
	if choosing then
		return
	end
	choosing = true
	if not EconomyService.GetEmperor(except) then
		local candidate = bestCandidate(except, true)
			or bestCandidate(except, false)
			or bestCandidate(except, false, true)
		if candidate then
			crown(candidate)
		end
	end
	choosing = false
end

-- Quita el trono y regresa al rol de antes. noticeKey = aviso para todos.
local function dethrone(player: Player, noticeKey: string?)
	if RoleSpawnService.RoleOf(player).Id ~= "Emperor" then
		return
	end
	local back = previousRole[player] or Config.Roles.StartingRole
	previousRole[player] = nil
	if noticeKey then
		Net.FireAll("Notify", noticeKey, { name = player.DisplayName })
	end
	RoleSpawnService.SetRole(player, back)
end

-- El Emperador no puede ser acusado ni arrestado.
-- Si el trono está vacío, sube el mejor candidato (lo llama OnboardingService
-- cuando alguien termina de crear su personaje).
function SuccessionService.Refill()
	fillThrone(nil)
end

function SuccessionService.HasImpunity(player: Player): boolean
	return RoleSpawnService.RoleOf(player).Id == "Emperor"
end

function SuccessionService.GetPreviousRole(player: Player): string?
	return previousRole[player]
end

-- El Emperador deja el trono por su voluntad (botón en Gobierno).
local function resign(player: Player)
	if RoleSpawnService.RoleOf(player).Id ~= "Emperor" then
		return
	end
	if not (bestCandidate(player, true) or bestCandidate(player, false)) then
		Net.Fire(player, "Notify", "EMPEROR_RESIGN_ALONE")
		return
	end
	resignedUntil[player] = os.clock() + (Throne.ResignSeconds or 300)
	dethrone(player, "EMPEROR_RESIGNED")
	fillThrone(player)
end

local function watchCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	markActive(player)
	lastPosition[player] = nil
	humanoid.Died:Connect(function()
		if RoleSpawnService.RoleOf(player).Id == "Emperor" then
			notBefore[player] = os.clock() + 4
			dethrone(player, "EMPEROR_LOST_DEATH")
		end
	end)
end

local function onPlayerAdded(player: Player)
	markActive(player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
	player:GetPropertyChangedSignal("Team"):Connect(function()
		task.defer(fillThrone, nil)
	end)
	task.spawn(function()
		if DataService.WaitForProfile(player) then
			task.wait(1) -- deja que RoleSpawnService le ponga su Team
			fillThrone(nil)
		end
	end)
end

function SuccessionService.Start()
	EconomyService.EmperorActive:Connect(markActive)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Net.OnAction("RenunciarTrono", function(player, _data)
		resign(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		previousRole[player] = nil
		resignedUntil[player] = nil
		lastActive[player] = nil
		lastPosition[player] = nil
		notBefore[player] = nil
		fillThrone(player)
	end)

	-- Actividad (moverse) y Emperador inactivo.
	while true do
		task.wait(Throne.CheckSeconds)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local last = lastPosition[player]
				if not last or (root.Position - last).Magnitude >= Throne.AfkMoveStuds then
					lastPosition[player] = root.Position
					markActive(player)
				end
			end
		end
		local emperor = EconomyService.GetEmperor()
		if emperor and isAfk(emperor) and bestCandidate(emperor, true) then
			dethrone(emperor, "EMPEROR_LOST_AFK")
			fillThrone(emperor)
		end
		if not emperor then
			fillThrone(nil)
		end
	end
end

return SuccessionService
