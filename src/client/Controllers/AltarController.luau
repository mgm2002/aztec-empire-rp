--!strict
-- AltarController: en cada altar, cada jugador ve un solo aviso:
--   roles que ofrendan a ese dios (Config.Altars) -> "Ofrendar"
--   los demás                                     -> "Rezar"
-- Si el dios pide ofrenda, el aviso lo dice. Los cambios son solo para este
-- jugador; el servidor (AltarService) vuelve a revisar todo al pulsar [E].

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Tags = require(Shared.Tags)
local Strings = require(Shared.Strings)

local AltarController = {}

local function roleId(): string?
	local team = Players.LocalPlayer.Team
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

local function refresh(altar: Instance)
	local god = Config.Altars.Gods[altar:GetAttribute("Dios") :: any]
	local aviso = altar:FindFirstChild("Aviso")
	if not (god and aviso) then
		return
	end
	local offer = aviso:FindFirstChild("Ofrendar")
	local pray = aviso:FindFirstChild("Rezar")
	if not (offer and offer:IsA("ProximityPrompt") and pray and pray:IsA("ProximityPrompt")) then
		return
	end
	local id = roleId()
	local priest = id ~= nil and table.find(god.Roles, id) ~= nil
	offer.Enabled = priest
	pray.Enabled = not priest and not (id ~= nil and table.find(Config.Altars.Prayer.ExcludedRoles, id) ~= nil)
	local name = Strings.Get(god.Name)
	offer.ObjectText = if altar:GetAttribute("Pide") == true then Strings.Get("ALTAR_WANTS_TAG", { god = name }) else name
end

local function watch(altar: Instance)
	refresh(altar)
	altar:GetAttributeChangedSignal("Pide"):Connect(function()
		refresh(altar)
	end)
	local aviso = altar:WaitForChild("Aviso", 10)
	if aviso then
		aviso.ChildAdded:Connect(function()
			refresh(altar)
		end)
	end
	refresh(altar)
end

function AltarController.Start()
	for _, altar in CollectionService:GetTagged(Tags.Altar) do
		task.spawn(watch, altar)
	end
	CollectionService:GetInstanceAddedSignal(Tags.Altar):Connect(function(altar)
		task.spawn(watch, altar)
	end)
	Players.LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function()
		for _, altar in CollectionService:GetTagged(Tags.Altar) do
			refresh(altar)
		end
	end)
end

return AltarController
