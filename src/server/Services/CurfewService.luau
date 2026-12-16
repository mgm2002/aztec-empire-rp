--!strict
-- CurfewService: ley "Toque de queda nocturno" (Curfew). Números en
-- Config.Laws.Curfew.
--
-- Con la ley activa, de 22:00 a 5:00 del reloj del juego:
--   * Al empezar y al terminar se avisa a todos (GameState.CurfewActive).
--   * Quien no tenga un rol que pueda andar de noche (Exempt) y esté en la
--     calle (fuera de toda casa y sin techo encima) recibe un aviso con cuenta
--     atrás (atributo CurfewDeadline, que dibuja el HUD).
--   * Si sigue afuera al terminar la cuenta:
--       - sin crimen (v1): los guardias lo llevan adentro de su casa o, si no
--         tiene, a donde aparece su rol; debe quedarse cerca hasta las 5:00.
--       - con crimen (Config.Features.Crime, 1 ene): queda buscado por
--         romper el toque de queda (CrimeService.Report).
--
-- Comandos en Studio (para probar las leyes sin esperar):
--   /hora 22             mueve el reloj a las 22:00
--   /ley Curfew on       prende o apaga una ley sin ser Emperador (Id de Config.Laws)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clock = require(Shared.Clock)
local Config = require(Shared.Config)
local CrimeRules = require(Shared.CrimeRules)
local GameState = require(Shared.GameState)
local LawState = require(Shared.LawState)
local Net = require(script.Parent.Parent.Util.Net)
local Spawns = require(script.Parent.Parent.Util.Spawns)
local CrimeService = require(script.Parent.CrimeService)
local HouseService = require(script.Parent.HouseService)
local LawService = require(script.Parent.LawService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)
local TimeService = require(script.Parent.TimeService)

local Curfew = Config.Laws.Curfew

local CurfewService = {
	Priority = 99,
}

local exempt: { [string]: boolean } = {}
for _, id in Curfew.Exempt do
	exempt[id] = true
end

local deadline: { [Player]: number } = {} -- hora del servidor en que se acaba su aviso
local sentTo: { [Player]: Vector3 } = {} -- adonde lo llevaron los guardias
local reported: { [Player]: boolean } = {} -- ya quedó buscado esta noche

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function inCurfewHours(): boolean
	local hours = Clock.GetHours()
	if Curfew.FromHour > Curfew.ToHour then
		return hours >= Curfew.FromHour or hours < Curfew.ToHour
	end
	return hours >= Curfew.FromHour and hours < Curfew.ToHour
end

function CurfewService.IsActive(): boolean
	return LawState.IsOn("Curfew") and inCurfewHours()
end

local function clearWarning(player: Player)
	if deadline[player] then
		deadline[player] = nil
		player:SetAttribute("CurfewDeadline", nil)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- ¿Hay un techo encima? (templos, pórticos, puestos del mercado, casas)
local function hasRoof(root: BasePart, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local hit = Workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, Curfew.RoofStuds, 0), params)
	return hit ~= nil and hit.Instance ~= Workspace.Terrain
end

local function isSheltered(player: Player, root: BasePart, ignore: { Instance }): boolean
	return HouseService.IsInsideAnyHouse(player) or hasRoof(root, ignore)
end

-- Los guardias lo llevan a su casa o, si no tiene, a donde aparece su rol.
local function sendHome(player: Player, roleId: string)
	if HouseService.SendInside(player) then
		Net.Fire(player, "Notify", "CURFEW_SENT_HOME")
	else
		local point = Spawns.PointFor(roleId)
		if point then
			Spawns.Move(player, point)
		end
		Net.Fire(player, "Notify", "CURFEW_SENT_SPAWN")
	end
	task.defer(function()
		local root = rootOf(player)
		if root then
			sentTo[player] = root.Position
		end
	end)
end

local function checkPlayer(player: Player, ignore: { Instance })
	local roleId = RoleSpawnService.RoleOf(player).Id
	local root = rootOf(player)
	if exempt[roleId] or not root or reported[player] then
		clearWarning(player)
		return
	end
	local home = sentTo[player]
	if home and (root.Position - home).Magnitude <= Curfew.StayRadius then
		clearWarning(player)
		return
	end
	if isSheltered(player, root, ignore) then
		clearWarning(player)
		return
	end
	local endsAt = deadline[player]
	if not endsAt then
		endsAt = now() + Curfew.GraceSeconds
		deadline[player] = endsAt
		player:SetAttribute("CurfewDeadline", endsAt)
		Net.Fire(player, "Notify", "CURFEW_WARN", { seconds = Curfew.GraceSeconds })
		return
	end
	if now() < endsAt then
		return
	end
	clearWarning(player)
	sentTo[player] = nil
	if CrimeRules.Enabled() then
		if CrimeService.Report(player, "Curfew") then
			reported[player] = true
			return
		end
	end
	sendHome(player, roleId)
end

local function endCurfew()
	for _, player in Players:GetPlayers() do
		clearWarning(player)
	end
	table.clear(sentTo)
	table.clear(reported)
end

local function onDevChat(player: Player, message: string)
	local hour = string.match(message, "^/hora%s+(%d+)$")
	if hour then
		TimeService.SetHour((tonumber(hour) :: number) % 24)
		return
	end
	local id, value = string.match(message, "^/ley%s+(%w+)%s+(%a+)$")
	if id and (value == "on" or value == "off") then
		if LawService.Apply(id, value == "on") then
			GameState.Set("LawsNextChange", 0) -- en pruebas no hay espera
		end
	end
end

function CurfewService.Start()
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
	Players.PlayerRemoving:Connect(function(player)
		deadline[player] = nil
		sentTo[player] = nil
		reported[player] = nil
	end)
	local wasActive = false
	while true do
		task.wait(Curfew.CheckEvery)
		local active = CurfewService.IsActive()
		if active ~= wasActive then
			wasActive = active
			GameState.Set("CurfewActive", active)
			Net.FireAll("Notify", if active then "CURFEW_START" else "CURFEW_END")
			if not active then
				endCurfew()
			end
		end
		if active then
			local ignore: { Instance } = {}
			for _, player in Players:GetPlayers() do
				if player.Character then
					table.insert(ignore, player.Character)
				end
			end
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(checkPlayer, player, ignore)
				if not ok then
					warn("[Toque de queda]", err)
				end
			end
		end
	end
end

return CurfewService
