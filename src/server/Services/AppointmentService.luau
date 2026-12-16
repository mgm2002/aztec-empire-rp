--!strict
-- AppointmentService: el Emperador nombra Nobles y Sumos Sacerdotes (Max, 13-dic).
--
-- Cupos: 4 Nobles y 4 Sumos Sacerdotes (Config.Roles: Quota).
-- * Solo el Emperador nombra y quita, desde su ventana Gobierno
--   (RequestAction "Gobierno": { op = "nombrar", userId, role } /
--   { op = "quitar", userId }).
-- * Se puede nombrar a quien ya es Ciudadano (o tiene otro rol de ciudad);
--   los Campesinos primero compran la ciudadanía.
-- * El nombrado recibe una tarjeta con Aceptar y Rechazar.
-- * El puesto se pierde si lo quitan, si muere o si sale del juego; vuelve
--   al rol que tenía antes del nombramiento.
-- * Si un Noble sube al trono, deja su puesto (al bajar del trono vuelve a
--   su rol de antes del nombramiento: SuccessionService usa BaseRole).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local LawState = require(Shared.LawState)
local Net = require(script.Parent.Parent.Util.Net)
local Requests = require(script.Parent.Parent.Util.Requests)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local AppointmentService = {
	Priority = 94,
}

-- Puestos que nombra el Emperador.
local APPOINTED: { [string]: boolean } = { Noble = true, HighPriest = true }
-- Roles que no se pueden nombrar.
local NOT_ELIGIBLE: { [string]: boolean } = { Emperor = true, Peasant = true, Criminal = true }

local baseRole: { [Player]: string } = {} -- rol antes del nombramiento
local pendingOffer: { [Player]: boolean } = {}

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function roleName(roleId: string): string
	local role = Config.Roles.ById[roleId]
	return if role then Strings.Get(role.Name) else roleId
end

function AppointmentService.Count(roleId: string): number
	local role = Config.Roles.ById[roleId]
	local count = 0
	for _, player in Players:GetPlayers() do
		if player.Team and role and player.Team.Name == role.Team then
			count += 1
		end
	end
	return count
end

-- ¿Es un puesto que nombra el Emperador (Noble, Sumo Sacerdote)?
function AppointmentService.IsAppointed(roleId: string): boolean
	return APPOINTED[roleId] == true
end

function AppointmentService.Quota(roleId: string): number
	local role = Config.Roles.ById[roleId]
	return role and role.Quota or 0
end

-- El rol que tenía antes de su nombramiento (y lo olvida).
function AppointmentService.BaseRole(player: Player): string
	local base = baseRole[player]
	baseRole[player] = nil
	return base or RoleSpawnService.RoleOf(player).Id
end

local function isEmperor(player: Player): boolean
	return EconomyService.GetEmperor() == player
end

local function dismiss(player: Player, noticeKey: string)
	local current = RoleSpawnService.RoleOf(player).Id
	if not APPOINTED[current] then
		return
	end
	local back = baseRole[player] or "Citizen"
	baseRole[player] = nil
	RoleSpawnService.SetRole(player, back)
	Net.FireAll("Notify", noticeKey, { name = player.DisplayName, role = roleName(current) })
end

local function appoint(emperor: Player, target: Player, roleId: string)
	if not APPOINTED[roleId] or target == emperor or target.Parent ~= Players then
		return
	end
	local current = RoleSpawnService.RoleOf(target).Id
	if current == roleId then
		notify(emperor, "APPOINT_ALREADY", { name = target.DisplayName, role = roleName(roleId) })
		return
	elseif NOT_ELIGIBLE[current] then
		notify(emperor, if current == "Peasant" then "APPOINT_NEEDS_CITIZEN" else "APPOINT_NOT_ELIGIBLE", {
			name = target.DisplayName,
		})
		return
	elseif AppointmentService.Count(roleId) >= AppointmentService.Quota(roleId) then
		notify(emperor, "APPOINT_FULL", { role = roleName(roleId), quota = AppointmentService.Quota(roleId) })
		return
	elseif pendingOffer[target] then
		notify(emperor, "APPOINT_PENDING", { name = target.DisplayName })
		return
	end
	pendingOffer[target] = true
	notify(emperor, "APPOINT_SENT", { name = target.DisplayName, role = roleName(roleId) })
	Requests.Ask(target, "APPOINT_OFFER", { emperor = emperor.DisplayName, role = roleName(roleId) }, function(accepted)
		pendingOffer[target] = nil
		if target.Parent ~= Players then
			return
		end
		if not accepted then
			if emperor.Parent == Players then
				notify(emperor, "APPOINT_DECLINED", { name = target.DisplayName, role = roleName(roleId) })
			end
			return
		end
		-- Se revisa otra vez: pudo cambiar algo mientras decidía.
		local now = RoleSpawnService.RoleOf(target).Id
		if not isEmperor(emperor) or NOT_ELIGIBLE[now] or now == roleId then
			return
		end
		-- Ley EmperorTitles: si se apagó mientras decidía, ya no se nombra.
		if not LawState.IsOn("EmperorTitles") then
			notify(target, "APPOINT_LAW_OFF")
			return
		end
		if AppointmentService.Count(roleId) >= AppointmentService.Quota(roleId) then
			notify(target, "APPOINT_FULL", { role = roleName(roleId), quota = AppointmentService.Quota(roleId) })
			return
		end
		if not APPOINTED[now] then
			baseRole[target] = now
		end
		RoleSpawnService.SetRole(target, roleId)
		Net.FireAll("Notify", "APPOINT_DONE", { name = target.DisplayName, role = roleName(roleId) })
	end)
end

local function onGobierno(player: Player, data: any)
	if type(data) ~= "table" or not isEmperor(player) then
		return
	end
	EconomyService.EmperorActive:Fire(player)
	-- Ley EmperorTitles (Max, 15-dic): el Consejo podrá quitarle este poder.
	if (data.op == "nombrar" or data.op == "quitar") and not LawState.IsOn("EmperorTitles") then
		notify(player, "APPOINT_LAW_OFF")
		return
	end
	local target = if type(data.userId) == "number" then Players:GetPlayerByUserId(data.userId) else nil
	if not target then
		return
	end
	if data.op == "nombrar" and type(data.role) == "string" then
		appoint(player, target, data.role)
	elseif data.op == "quitar" then
		dismiss(target, "APPOINT_REMOVED")
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				dismiss(player, "APPOINT_LOST_DEATH")
			end)
		end
	end)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		-- Si dejó el puesto por otra vía (trono, /rol), ya no hay a dónde regresar.
		if not APPOINTED[RoleSpawnService.RoleOf(player).Id] and RoleSpawnService.RoleOf(player).Id ~= "Emperor" then
			baseRole[player] = nil
		end
	end)
end

function AppointmentService.Start()
	Net.OnAction("Gobierno", onGobierno)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		baseRole[player] = nil
		pendingOffer[player] = nil
	end)
end

return AppointmentService
