--!strict
-- CapatazService: el capataz de la chinampa de los campesinos.
--
-- Max (12-dic): los campesinos cosechan los sembríos que crecen solos en su
-- chinampa y llevan los costales al capataz, que los compra más barato que el
-- Granero (Config.Agriculture.Campesinos.PayFraction). Lo que compra va a las
-- existencias del Granero, con su tope: si el Granero ya está lleno de un
-- cultivo, el capataz tampoco lo recibe.
--
-- En el lugar: una pieza con la etiqueta "Capataz" (la pone el script de
-- tools/campesinos). Aquí se pone encima un personaje y el [E] "Vender costales".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GraneroService = require(script.Parent.GraneroService)
local InventoryService = require(script.Parent.InventoryService)

local Agriculture = Config.Agriculture
local Campesinos = Agriculture.Campesinos
local PEASANT_TEAM = Config.Roles.ById.Peasant.Team

local CapatazService = {
	Priority = 80,
}

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

-- Lo que paga el capataz por un costal (con la inflación).
function CapatazService.SackPrice(crop: any): number
	return math.max(1, math.floor(EconomyService.Price(crop.SackPrice) * Campesinos.PayFraction))
end

local function sellAll(player: Player, spot: BasePart)
	if player.Team and player.Team.Name ~= PEASANT_TEAM then -- sin Team = rol inicial (campesino)
		notify(player, "CAPATAZ_ONLY_PEASANTS")
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - spot.Position).Magnitude > Campesinos.MaxDistance then
		return
	end
	local count, total, had = 0, 0, 0
	for _, crop in Agriculture.Crops do
		local have = InventoryService.Count(player, crop.Sack)
		if have > 0 then
			had += have
			local amount = math.min(have, GraneroService.Room(crop))
			if amount < 1 then
				notify(player, "CAPATAZ_FULL", { crop = Strings.Get(crop.Name) })
			elseif InventoryService.Remove(player, crop.Sack, amount) then
				local accepted = GraneroService.AddRaw(crop, amount)
				if accepted < amount then
					-- No debería pasar (se revisó el espacio), pero no se pierden.
					InventoryService.Add(player, crop.Sack, amount - accepted)
				end
				count += accepted
				total += accepted * CapatazService.SackPrice(crop)
			end
		end
	end
	if had == 0 then
		notify(player, "CAPATAZ_NO_SACKS")
	elseif count > 0 then
		DataService.AddCacao(player, total, "Capataz")
		notify(player, "CAPATAZ_SOLD", { count = count, price = total })
	end
end

-- Un personaje sencillo parado en la pieza del capataz.
local function makeNpc(spot: BasePart)
	if spot:FindFirstChild("CapatazPersonaje") then
		return
	end
	local description = Instance.new("HumanoidDescription")
	local skin = Color3.fromRGB(150, 100, 66)
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.LeftLegColor = skin
	description.RightLegColor = skin
	description.TorsoColor = Color3.fromRGB(226, 214, 186) -- manta
	local ok, npc = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not npc then
		warn("[Capataz] No se pudo crear el personaje:", npc)
		return
	end
	local model = npc :: Model
	model.Name = "CapatazPersonaje"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = Strings.Get("CAPATAZ_TITLE")
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.NameDisplayDistance = 40
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	-- De pie sobre la pieza, mirando hacia donde mira la pieza.
	local _, size = model:GetBoundingBox()
	local floor = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	local look = spot.CFrame.LookVector
	model:PivotTo(CFrame.lookAt(floor + Vector3.new(0, size.Y / 2, 0), floor + Vector3.new(0, size.Y / 2, 0) + Vector3.new(look.X, 0, look.Z)))
	model.Parent = spot
end

local function setupSpot(instance: Instance)
	if not instance:IsA("BasePart") or instance:FindFirstChild("CapatazPrompt") then
		return
	end
	local spot = instance :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CapatazPrompt"
	prompt.ActionText = Strings.Get("CAPATAZ_ACTION")
	prompt.ObjectText = Strings.Get("CAPATAZ_TITLE")
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		sellAll(player, spot)
	end)
	prompt.Parent = spot
	task.spawn(makeNpc, spot)
end

function CapatazService.Start()
	for _, instance in CollectionService:GetTagged(Campesinos.CapatazTag) do
		setupSpot(instance)
	end
	CollectionService:GetInstanceAddedSignal(Campesinos.CapatazTag):Connect(setupSpot)
end

return CapatazService
