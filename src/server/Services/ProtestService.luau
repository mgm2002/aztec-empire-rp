--!strict
-- ProtestService: ley "La protesta es legal" (LegalProtest). Números en
-- Config.Laws.Protest.
--
-- Cualquiera menos el Emperador (y los presos) puede protestar con el botón
-- "Protestar" de la ventana Leyes (RequestAction "Protesta": { on = true/false }).
-- Mientras protesta:
--   * lleva un letrero "¡Protesta!" sobre la cabeza que ven todos;
--   * su aprobación del Emperador cuenta como la mínima (ApprovalService);
--   * al llegar a 3, 6 y 10 manifestantes se avisa a todo el servidor.
-- Se acaba al pedirlo, al morir, a los MaxSeconds o si la ley la prohíbe.
--
-- Con la ley apagada:
--   * sin crimen (v1): no se puede protestar y quien protestaba se detiene;
--   * con crimen (1 ene): sí se puede, pero quien protesta queda buscado.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CrimeRules = require(Shared.CrimeRules)
local LawState = require(Shared.LawState)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local Sign = require(script.Parent.Parent.Util.Sign)
local ApprovalService = require(script.Parent.ApprovalService)
local CrimeService = require(script.Parent.CrimeService)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local Protest = Config.Laws.Protest

local ProtestService = {
	Priority = 99,
}

local SIGN = "Protesta"
local SIGN_COLOR = Color3.fromRGB(196, 120, 24)

local startedAt: { [Player]: number } = {}
local cooldownUntil: { [Player]: number } = {}
local lastCrowd = 0 -- último aviso de multitud que se dio

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function count(): number
	local n = 0
	for _ in startedAt do
		n += 1
	end
	return n
end

local function updateCrowd()
	local n = count()
	local reached = 0
	for _, threshold in Protest.CrowdNotices do
		if n >= threshold then
			reached = threshold
		end
	end
	if reached > lastCrowd then
		Net.FireAll("Notify", "PROTEST_CROWD", { count = n })
	end
	lastCrowd = reached
end

local function stop(player: Player, noticeKey: string?)
	if not startedAt[player] then
		return
	end
	startedAt[player] = nil
	cooldownUntil[player] = now() + Protest.Cooldown
	player:SetAttribute("Protestando", nil)
	Sign.Clear(player, SIGN)
	ApprovalService.SetProtesting(player, false)
	if noticeKey and player.Parent == Players then
		notify(player, noticeKey)
	end
	updateCrowd()
end

local function start(player: Player)
	if startedAt[player] then
		return
	end
	local roleId = RoleSpawnService.RoleOf(player).Id
	if EconomyService.GetEmperor() == player or roleId == "Emperor" then
		notify(player, "PROTEST_EMPEROR")
		return
	end
	if roleId == "Criminal" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local legal = LawState.IsOn("LegalProtest")
	if not legal and not CrimeRules.Enabled() then
		notify(player, "PROTEST_ILLEGAL")
		return
	end
	local wait = (cooldownUntil[player] or 0) - now()
	if wait > 0 then
		notify(player, "PROTEST_WAIT", { seconds = math.ceil(wait) })
		return
	end
	startedAt[player] = now()
	player:SetAttribute("Protestando", true)
	Sign.Set(player, SIGN, Strings.Get("PROTEST_SIGN"), SIGN_COLOR, 4.6)
	ApprovalService.SetProtesting(player, true)
	notify(player, if legal then "PROTEST_STARTED" else "PROTEST_STARTED_ILLEGAL")
	if not legal then
		CrimeService.Report(player, "Protest")
	end
	updateCrowd()
end

local function onAction(player: Player, data: any)
	if type(data) ~= "table" or type(data.on) ~= "boolean" then
		return
	end
	if data.on then
		start(player)
	else
		stop(player, "PROTEST_STOPPED")
	end
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			stop(player)
		end)
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	player:GetPropertyChangedSignal("Team"):Connect(function()
		-- Si sube al trono o va a prisión, deja de protestar.
		local roleId = RoleSpawnService.RoleOf(player).Id
		if roleId == "Emperor" or roleId == "Criminal" then
			stop(player)
		end
	end)
end

function ProtestService.Start()
	Net.OnAction("Protesta", onAction)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		stop(player)
		cooldownUntil[player] = nil
	end)
	LawState.Changed("LegalProtest"):Connect(function()
		if LawState.IsOn("LegalProtest") then
			return
		end
		-- Prohibida: sin crimen se acaban todas; con crimen quien siga queda buscado.
		for player in table.clone(startedAt) do
			if CrimeRules.Enabled() then
				CrimeService.Report(player, "Protest")
			else
				stop(player, "PROTEST_BANNED_NOW")
			end
		end
	end)
	while true do
		task.wait(5)
		local t = now()
		for player, at in table.clone(startedAt) do
			if t - at >= Protest.MaxSeconds then
				stop(player, "PROTEST_TIMEOUT")
			end
		end
	end
end

return ProtestService
