--!strict
-- CitizenshipService: el señor que te hace ciudadano (Max, 12-dic).
--
-- Un señor azteca parado junto a donde aparecen los campesinos. Con [E]
-- (mantener 1 s) un campesino paga Config.Economy.Citizenship (50 cacao, con
-- la inflación) y pasa al rol Citizen. Es para quien no vio el tutorial o no
-- sabe usar el menú de roles; el menú hará la misma compra.
--
-- El pago va al Emperador si hay uno; si no, se pierde.
--
-- En el lugar: piezas con la etiqueta "CitizenGate" (Tags.CitizenGate); aquí
-- se pone encima el personaje y el [E]. Se pueden poner más (por ejemplo en
-- las calzadas) y todas funcionan igual.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Tags = require(Shared.Tags)
local LawState = require(Shared.LawState)
local Net = require(script.Parent.Parent.Util.Net)
local Npc = require(script.Parent.Parent.Util.Npc)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local CitizenshipService = {
	Priority = 80,
}

local MAX_DISTANCE = 14
local PROMPT_NAME = "CiudadaniaPrompt"

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

-- Fijo (Max, 19-dic): la inflación no cambia el precio de los roles.
function CitizenshipService.Price(): number
	return Config.Economy.Citizenship
end

-- Compra la ciudadanía. También la puede llamar el menú de roles.
function CitizenshipService.Buy(player: Player): boolean
	local role = RoleSpawnService.RoleOf(player)
	if role.Id == "Citizen" then
		notify(player, "CITIZEN_ALREADY")
		return false
	elseif role.Id == "Criminal" then
		notify(player, "CITIZEN_NO_CRIMINALS")
		return false
	elseif role.Id ~= "Peasant" then
		notify(player, "CITIZEN_HIGHER_ROLE", { role = Strings.Ref(role.Name) })
		return false
	end
	-- Ley "Los Campesinos pueden comprar la ciudadanía" (Config.Laws).
	if not LawState.IsOn("PeasantCitizenship") then
		notify(player, "CITIZEN_LAW_CLOSED")
		return false
	end
	local price = CitizenshipService.Price()
	local have = DataService.GetCacao(player)
	if have < price then
		notify(player, "CITIZEN_NO_CACAO", { price = price, missing = price - have })
		return false
	end
	if not DataService.SpendCacao(player, price, "Ciudadania") then
		return false
	end
	local emperor = EconomyService.GetEmperor(player)
	if emperor then
		DataService.AddCacao(emperor, price, "Ciudadania")
	end
	RoleSpawnService.SetRole(player, "Citizen")
	notify(player, "CITIZEN_DONE", { price = price })
	return true
end

local function refreshText(prompt: ProximityPrompt)
	Strings.Bind(prompt, "ObjectText", "CITIZEN_OBJECT", { price = CitizenshipService.Price() })
end

local function setupSpot(instance: Instance)
	if not instance:IsA("BasePart") or instance:FindFirstChild(PROMPT_NAME) then
		return
	end
	local spot = instance :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	Strings.Bind(prompt, "ActionText", "CITIZEN_ACTION")
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	refreshText(prompt)
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - spot.Position).Magnitude <= MAX_DISTANCE then
			CitizenshipService.Buy(player)
		end
	end)
	prompt.Parent = spot
	task.spawn(Npc.Spawn, spot, "SenorCiudadania", Strings.Ref("CITIZEN_NPC"), Color3.fromRGB(214, 190, 120))
end

function CitizenshipService.Start()
	-- Compra desde el menú de roles (sin ir con el señor).
	Net.OnAction("Ciudadania", function(player: Player, _data: any)
		CitizenshipService.Buy(player)
	end)
	Tagged.Each(Tags.CitizenGate, setupSpot)
	-- El precio sigue a la inflación.
	task.spawn(function()
		while true do
			task.wait(30)
			for _, instance in Tagged.Get(Tags.CitizenGate) do
				local prompt = instance:FindFirstChild(PROMPT_NAME)
				if prompt and prompt:IsA("ProximityPrompt") then
					refreshText(prompt)
				end
			end
		end
	end)
end

return CitizenshipService
