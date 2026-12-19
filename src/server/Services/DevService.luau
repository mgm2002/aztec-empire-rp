--!strict
-- DevService: comandos de prueba que SOLO funcionan en Roblox Studio.
-- En un servidor publicado no hace nada.
--
-- Escribe en el chat mientras pruebas:
--   /cacao 100    suma 100 cacao
--   /cacao -30    gasta 30 cacao (falla si no alcanza)
--   /cacao 300 Player2   se lo da a otro jugador (p. ej. uno que aún crea su personaje)
--   /estado       imprime en la consola tu cacao y el estado del servidor
--
-- Para probar el HUD mientras no existan los servicios de vida, edad,
-- necesidades y roles (cuando existan, ellos mandan):
--   /set Hunger 20   pone un atributo: Age, Hunger, Thirst, Energy, Cleanliness, Wisdom
--   /vida 40         pone tu vida en 40
--   /rol Noble       te pasa a un Team por su Id de Config.Roles (Emperor, Noble, Eagle...)
--                    (también los que aún no salen, para probarlos antes)
--   /funciones       imprime qué interruptores de Config.Features están prendidos
--   /aviso           muestra un aviso de prueba arriba en la pantalla
--   /dioses 40       pone la Alegría de los Dioses en 40 (de 0 a 100)
--   /reputacion 40   pone la Reputación del Imperio en 40 (de 0 a 100)
--   /ir <lugar>      te lleva junto a un lugar del mapa (pescaderia, granero, puesto,
--                    minerales, barquero, embarcadero, capataz, poza, veta, fogon,
--                    nopalera, vendedor, trono, mostrador, cantera)
--   /ir <x> <z>      te lleva a esas coordenadas del mundo (cae al suelo)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local PlayerState = require(Shared.PlayerState)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)

local DevService = {}

-- Solo para pruebas: usa el Team del rol y lo crea si todavía no existe.
local function setRole(player: Player, roleId: string): boolean
	local role = Config.Roles.ById[roleId]
	if not role then
		return false
	end
	local team = Teams:FindFirstChild(role.Team)
	if not team or not team:IsA("Team") then
		local newTeam = Instance.new("Team")
		newTeam.Name = role.Team
		newTeam.TeamColor = BrickColor.new(role.Color)
		newTeam.AutoAssignable = false
		newTeam.Parent = Teams
		team = newTeam
	end
	-- Con /rol el jugador elige su rol a mano: el trono ya no lo toma solo
	-- (si no, con un solo jugador siempre volvería a ser Emperador).
	player:SetAttribute("DevRole", roleId ~= "Emperor")
	player.Team = team :: Team
	return true
end

-- /ir: lugares por etiqueta de CollectionService (solo lo que está en Workspace).
local PLACE_TAGS: { [string]: string } = {
	pescaderia = "Pescaderia",
	granero = "Granero",
	puesto = "PuestoComida",
	minerales = "PuestoMinerales",
	barquero = "MuelleBarquero",
	embarcadero = "Embarcadero",
	capataz = "Capataz",
	poza = "PozaOro",
	veta = "Veta",
	fogon = "FogonComunal",
	nopalera = "Nopalera",
	vendedor = "VendedorLocal",
	trono = "ThroneSpawn",
}

-- Lugares por coordenadas (x, z) cuando no hay etiqueta.
local PLACE_XZ: { [string]: Vector2 } = {
	cantera = Vector2.new(1470, 4020),
}

local function teleportTo(player: Player, position: Vector3): boolean
	local character = player.Character
	if not character then
		return false
	end
	-- Con StreamingEnabled hay que pedir el mapa de ahí antes de llegar.
	pcall(function()
		player:RequestStreamAroundAsync(position, 5)
	end)
	character:PivotTo(CFrame.new(position))
	return true
end

-- Del cielo hacia abajo hasta el primer suelo que choca (ignora el personaje).
local function groundAt(x: number, z: number, character: Model?): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	if character then
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
	end
	local hit = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
	return if hit then hit.Position else Vector3.new(x, 100, z)
end

local function goToPlace(player: Player, arg: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local fromPosition = root.Position

	local xText, zText = string.match(arg, "^(%-?%d+%.?%d*)%s+(%-?%d+%.?%d*)$")
	if xText and zText then
		local ground = groundAt(tonumber(xText) :: number, tonumber(zText) :: number, character)
		teleportTo(player, ground + Vector3.new(0, 5, 0))
		print(`[Dev] /ir {xText} {zText}: ok`)
		return
	end

	local xz = PLACE_XZ[arg]
	if xz then
		local ground = groundAt(xz.X, xz.Y, character)
		teleportTo(player, ground + Vector3.new(0, 5, 0))
		print(`[Dev] /ir {arg}: ok`)
		return
	end

	local candidates: { Instance } = {}
	if arg == "mostrador" then
		local counter = Workspace:FindFirstChild("Herramientas_Mostrador")
		if counter then
			table.insert(candidates, counter)
		end
	else
		local tag = PLACE_TAGS[arg]
		if tag then
			candidates = Tagged.Get(tag)
		end
	end

	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, instance in candidates do
		if instance:IsA("PVInstance") then
			local position = instance:GetPivot().Position
			local distance = (position - fromPosition).Magnitude
			if distance < bestDistance then
				best = position
				bestDistance = distance
			end
		end
	end

	if best then
		-- Un poco al lado y arriba: el personaje cae al suelo junto al lugar.
		teleportTo(player, best + Vector3.new(0, 6, 7))
		print(`[Dev] /ir {arg}: ok ({math.floor(bestDistance)} studs)`)
	else
		print("[Dev] /ir: no encontré ese lugar. Usa /ir <x> <z> o uno de: pescaderia, granero, puesto, minerales, barquero, embarcadero, capataz, poza, veta, fogon, nopalera, vendedor, trono, mostrador, cantera")
	end
end

local function onHudCommand(player: Player, message: string): boolean
	local name, valueText = string.match(message, "^/set%s+(%a+)%s+(%-?%d+)$")
	if name and valueText then
		if name ~= "Cacao" and (PlayerState.Defaults :: { [string]: number })[name] ~= nil then
			player:SetAttribute(name, tonumber(valueText))
			print(`[Dev] {player.Name}: {name} = {valueText}`)
		else
			print(`[Dev] /set no conoce "{name}". Usa Age, Hunger, Thirst, Energy, Cleanliness o Wisdom`)
		end
		return true
	end

	local healthText = string.match(message, "^/vida%s+(%d+)$")
	if healthText then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = math.clamp(tonumber(healthText) :: number, 1, humanoid.MaxHealth)
			print(`[Dev] {player.Name}: vida = {humanoid.Health}`)
		end
		return true
	end

	local roleId = string.match(message, "^/rol%s+(%a+)$")
	if roleId then
		local ok = setRole(player, roleId)
		local role = Config.Roles.ById[roleId]
		local note = if ok and role and not role.Enabled
			then ` (OJO: este rol aún no sale, Config.Features.{role.Feature} = false)`
			else ""
		print(`[Dev] /rol {roleId} para {player.Name}: {if ok then "ok" else "ese rol no existe"}{note}`)
		return true
	end

	if message == "/funciones" then
		local flags: { string } = {}
		for flag in Config.Features.Flags do
			table.insert(flags, flag)
		end
		table.sort(flags)
		for _, flag in flags do
			print(`[Dev] {flag}: {if Config.Features.IsOn(flag) then "PRENDIDO" else "apagado"}`)
		end
		return true
	end

	local empire, empireText = string.match(message, "^/(%a+)%s+(%d+)$")
	if empire == "dioses" or empire == "reputacion" then
		local stateName = if empire == "dioses" then "GodsJoy" else "Reputation"
		GameState.Set(stateName, math.clamp(tonumber(empireText) :: number, 0, 100))
		print(`[Dev] {stateName} = {GameState.Get(stateName)}`)
		return true
	end

	if message == "/aviso" then
		Net.Fire(player, "Notify", "NOT_ENOUGH_CACAO")
		return true
	end

	local placeArg = string.match(message, "^/ir%s+(.+)$")
	if placeArg then
		goToPlace(player, string.lower(placeArg))
		return true
	end

	return false
end

local function onChatted(player: Player, message: string)
	if onHudCommand(player, message) then
		return
	end

	local amountText, targetName = string.match(message, "^/cacao%s+(%-?%d+)%s*(%S*)$")
	if amountText then
		local amount = tonumber(amountText) :: number
		local target = player
		if targetName and targetName ~= "" then
			local found = Players:FindFirstChild(targetName)
			if not (found and found:IsA("Player")) then
				print(`[Dev] /cacao: no hay jugador "{targetName}"`)
				return
			end
			target = found
		end
		local ok = if amount >= 0
			then DataService.AddCacao(target, amount, "Prueba")
			else DataService.SpendCacao(target, -amount, "Prueba")
		print(`[Dev] /cacao {amount} para {target.Name}: {if ok then "ok" else "falló"}; total {DataService.GetCacao(target)}`)
		return
	end

	if message == "/estado" then
		print(
			`[Dev] {player.Name}: cacao {DataService.GetCacao(player)} | salario {GameState.Get("Wage")}`
				.. ` | tributo {GameState.Get("Tax")} | precios x{GameState.Get("PriceIndex")}`
				.. ` | emperador {GameState.Get("EmperorUserId")}`
		)
	end
end

function DevService.Start()
	if not RunService:IsStudio() then
		return
	end
	local function hook(player: Player)
		player.Chatted:Connect(function(message)
			onChatted(player, message)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	print("[Dev] Comandos de prueba activos: /cacao <n>, /estado, /set <atributo> <n>, /vida <n>, /rol <Id>, /funciones, /aviso, /dioses <n>, /reputacion <n>, /ir <lugar>")
end

return DevService
