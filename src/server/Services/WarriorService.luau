--!strict
-- WarriorService: alistarse como Guerrero (Max, 13-dic).
--
-- Un Ciudadano de Config.Economy.WarriorMinAge años o más paga
-- Config.Economy.Warrior (250 cacao, con la inflación) y pasa al rol
-- Warrior, si hay lugar en el cupo (Config.Roles: Quota). El pago va al
-- Emperador si hay uno; si no, se pierde.
--
-- Se puede alistar en dos lugares:
--   * el menú de roles: RequestAction("Alistarse") llama WarriorService.Enlist(player);
--   * el letrero del cuartel: piezas con la etiqueta "WarriorSign"
--     (Tags.WarriorSign), que reciben un [E] (mantener 1 s). Se pueden poner
--     varias y todas funcionan igual.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local PlayerState = require(Shared.PlayerState)
local Strings = require(Shared.Strings)
local Tags = require(Shared.Tags)
local LawState = require(Shared.LawState)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local WarriorService = {
	Priority = 80,
}

local ROLE_ID = "Warrior"
local MAX_DISTANCE = 14
local PROMPT_NAME = "GuerreroPrompt"

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

-- Fijo (Max, 19-dic): la inflación no cambia el precio de los roles.
function WarriorService.Price(): number
	return Config.Economy.Warrior
end

-- Cuántos Guerreros hay ahorita.
function WarriorService.Count(): number
	local team = Config.Roles.ById[ROLE_ID].Team
	local count = 0
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Team and player.Team.Name == team then
			count += 1
		end
	end
	return count
end

-- Se alista como Guerrero. También la llama el menú de roles.
function WarriorService.Enlist(player: Player): boolean
	local role = RoleSpawnService.RoleOf(player)
	local warrior = Config.Roles.ById[ROLE_ID]
	if role.Id == ROLE_ID then
		notify(player, "WARRIOR_ALREADY")
		return false
	elseif role.Id ~= "Citizen" then
		notify(player, "WARRIOR_ONLY_CITIZENS")
		return false
	end
	-- Ley "El alistamiento de Guerreros está abierto" (Config.Laws).
	if not LawState.IsOn("WarriorEnlistment") then
		notify(player, "WARRIOR_LAW_CLOSED")
		return false
	end
	local minAge = Config.Economy.WarriorMinAge
	if PlayerState.Get(player, "Age") < minAge then
		notify(player, "WARRIOR_TOO_YOUNG", { age = minAge })
		return false
	end
	if warrior.Quota and WarriorService.Count() >= warrior.Quota then
		notify(player, "WARRIOR_FULL", { quota = warrior.Quota })
		return false
	end
	local price = WarriorService.Price()
	local have = DataService.GetCacao(player)
	if have < price then
		notify(player, "WARRIOR_NO_CACAO", { price = price, missing = price - have })
		return false
	end
	if not DataService.SpendCacao(player, price, "Guerrero") then
		return false
	end
	local emperor = EconomyService.GetEmperor(player)
	if emperor then
		DataService.AddCacao(emperor, price, "Guerrero")
	end
	RoleSpawnService.SetRole(player, ROLE_ID)
	notify(player, "WARRIOR_DONE", { price = price })
	return true
end

local function refreshText(prompt: ProximityPrompt)
	Strings.Bind(prompt, "ObjectText", "WARRIOR_OBJECT", { price = WarriorService.Price() })
end

local function setupSign(instance: Instance)
	if not instance:IsA("BasePart") or instance:FindFirstChild(PROMPT_NAME) then
		return
	end
	local sign = instance :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	Strings.Bind(prompt, "ActionText", "WARRIOR_ACTION")
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	refreshText(prompt)
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - sign.Position).Magnitude <= MAX_DISTANCE then
			WarriorService.Enlist(player)
		end
	end)
	prompt.Parent = sign
end

function WarriorService.Start()
	-- Botón "Alistarme" del menú de roles (RoleController).
	Net.OnAction("Alistarse", function(player, _data)
		WarriorService.Enlist(player)
	end)
	Tagged.Each(Tags.WarriorSign, setupSign)
	-- El precio sigue a la inflación.
	task.spawn(function()
		while true do
			task.wait(30)
			for _, instance in Tagged.Get(Tags.WarriorSign) do
				local prompt = instance:FindFirstChild(PROMPT_NAME)
				if prompt and prompt:IsA("ProximityPrompt") then
					refreshText(prompt)
				end
			end
		end
	end)
end

return WarriorService
