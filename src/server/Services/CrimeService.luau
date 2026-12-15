--!strict
-- CrimeService: golpes, delitos, buscados, arrestos, prisión y justicia, según
-- las leyes de Orden e Inmunidad (Config.Laws). Números en Config.Crime y
-- reglas en Shared.CrimeRules.
--
-- APAGADO hasta que Config.Features.Crime = true (viernes 1 ene). Apagado, no
-- escucha nada: nadie golpea, nadie es buscado ni arrestado.
--
-- Cómo funciona:
--   * Golpear (tecla F, RequestAction "Golpe": { userId }): daño de puño o de
--     arma. Es delito (corto) si la violencia es ilegal, salvo defensa propia
--     con su ley. Si el golpeado muere, es asesinato (largo).
--   * Armas: quien no es militar y trae en la mano una herramienta con el
--     atributo Arma = true es buscado si portar armas es ilegal.
--   * Buscado: letrero "BUSCADO" sobre la cabeza; se le quita al arrestarlo,
--     al perdonarlo o a los Config.Crime.WantedSeconds. Los inmunes (Emperador
--     siempre; Nobles, Sumos Sacerdotes y Guerreros según su ley) nunca son
--     buscados ni arrestados.
--   * Arrestar (RequestAction "Arrestar": { userId }): el General siempre y los
--     Guerreros Águila con la ley EagleArrests, junto al buscado. El preso pasa
--     al Team Criminals en la celda (PrisonSpawn) por su condena (LongPrison
--     la alarga). Quien arresta gana cacao.
--   * Justicia (RequestAction "Justicia": { op = "perdonar" | "condenar", userId }):
--     el Emperador y quien permita su ley perdonan (sacan de prisión o quitan
--     el "buscado") o condenan (orden de arresto).
--   * Apelar (RequestAction "Apelar"): con la ley PrisonerAppeal el preso pide
--     una vez por condena que revisen su caso; se avisa a quienes pueden perdonar.
--   * Al salir de prisión regresa a su rol (Nobles y Sumos Sacerdotes pierden
--     el puesto y salen como Ciudadanos) donde aparece ese rol.
--   * La condena no se guarda: si el preso sale del juego, al volver está libre.
--
-- API para otros sistemas (toque de queda, protesta):
--   CrimeService.Report(player, kind)   --> true si quedó buscado por ese delito
--   CrimeService.IsWanted(player) / CrimeService.IsPrisoner(player)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CrimeRules = require(Shared.CrimeRules)
local LawState = require(Shared.LawState)
local Strings = require(Shared.Strings)
local Tags = require(Shared.Tags)
local Net = require(script.Parent.Parent.Util.Net)
local Sign = require(script.Parent.Parent.Util.Sign)
local Spawns = require(script.Parent.Parent.Util.Spawns)
local DataService = require(script.Parent.DataService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local Crime = Config.Crime

local CrimeService = {
	Priority = 98,
}

local WANTED_SIGN = "Buscado"
local WANTED_COLOR = Color3.fromRGB(178, 34, 24)
local LEVEL_RANK: { [string]: number } = { Short = 1, Long = 2 }

type HitRecord = { by: Player, at: number }

local lastHitBy: { [Player]: HitRecord } = {} -- quién le pegó a este jugador y cuándo
local lastSwing: { [Player]: number } = {}
local lastJudge: { [Player]: number } = {}
local prisonRole: { [Player]: string } = {} -- rol al que regresa al salir

local loseTitle: { [string]: boolean } = {}
for _, id in Crime.LoseTitleOnPrison do
	loseTitle[id] = true
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function roleIdOf(player: Player): string
	return RoleSpawnService.RoleOf(player).Id
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function aliveHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function distance(a: Player, b: Player): number
	local ra, rb = rootOf(a), rootOf(b)
	if not (ra and rb) then
		return math.huge
	end
	return (ra.Position - rb.Position).Magnitude
end

local function playerFrom(userId: any): Player?
	return if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

function CrimeService.IsWanted(player: Player): boolean
	return player:GetAttribute("Buscado") == true
end

function CrimeService.IsPrisoner(player: Player): boolean
	return roleIdOf(player) == "Criminal"
end

local function crimeName(kind: string): string
	local info = (Crime.Crimes :: any)[kind]
	return Strings.Get(if info then info.Name else "CRIME_SENTENCED")
end

-- Avisa a quienes pueden arrestar o juzgar.
local function tellAuthorities(key: string, args: { [string]: any })
	for _, other in Players:GetPlayers() do
		local role = roleIdOf(other)
		if CrimeRules.CanArrest(role) or CrimeRules.CanJudge(role) then
			notify(other, key, args)
		end
	end
end

local function showWantedSign(player: Player)
	Sign.Set(player, WANTED_SIGN, Strings.Get("CRIME_WANTED_SIGN"), WANTED_COLOR, 3)
end

local function clearWanted(player: Player)
	player:SetAttribute("Buscado", nil)
	player:SetAttribute("BuscadoCrimen", nil)
	player:SetAttribute("BuscadoNivel", nil)
	player:SetAttribute("BuscadoHasta", nil)
	Sign.Clear(player, WANTED_SIGN)
end

-- Marca al jugador como buscado por un delito, si la ley lo permite.
-- Un delito largo reemplaza a uno corto; uno corto no rebaja a uno largo.
local function markWanted(player: Player, kind: string): boolean
	local info = (Crime.Crimes :: any)[kind]
	if not info or not CrimeRules.Enabled() or CrimeService.IsPrisoner(player) then
		return false
	end
	if CrimeRules.IsImmune(roleIdOf(player)) then
		return false
	end
	local current = player:GetAttribute("BuscadoNivel")
	if type(current) == "string" and (LEVEL_RANK[current] or 0) > (LEVEL_RANK[info.Level] or 0) then
		player:SetAttribute("BuscadoHasta", now() + Crime.WantedSeconds)
		return true
	end
	local wasWanted = CrimeService.IsWanted(player)
	player:SetAttribute("Buscado", true)
	player:SetAttribute("BuscadoCrimen", info.Name)
	player:SetAttribute("BuscadoNivel", info.Level)
	player:SetAttribute("BuscadoHasta", now() + Crime.WantedSeconds)
	showWantedSign(player)
	notify(player, "CRIME_WANTED_YOU", { crime = crimeName(kind) })
	if not wasWanted or info.Level == "Long" then
		tellAuthorities("CRIME_WANTED_ALERT", { name = player.DisplayName, crime = crimeName(kind) })
	end
	return true
end

-- Para otros sistemas: el jugador hizo algo; si es delito con las leyes de hoy, queda buscado.
function CrimeService.Report(player: Player, kind: string): boolean
	if not CrimeRules.IsCrime(kind, { roleId = roleIdOf(player) }) then
		return false
	end
	return markWanted(player, kind)
end

---------------------------------------------------------------- prisión

local function prisonPoint(): CFrame
	return Spawns.PointForTag(Tags.PrisonSpawn) or CFrame.new(Crime.PrisonFallback)
end

local function imprison(player: Player, by: Player?): boolean
	if CrimeService.IsPrisoner(player) or CrimeRules.IsImmune(roleIdOf(player)) then
		return false
	end
	local level = player:GetAttribute("BuscadoNivel")
	local levelName = if level == "Long" then "Long" else "Short"
	local crimeKey = player:GetAttribute("BuscadoCrimen")
	local current = roleIdOf(player)
	prisonRole[player] = if loseTitle[current] then "Citizen" else current
	clearWanted(player)
	if not RoleSpawnService.SetRole(player, "Criminal") then
		prisonRole[player] = nil
		return false
	end
	local seconds = CrimeRules.SentenceSeconds(levelName)
	player:SetAttribute("PrisionHasta", now() + seconds)
	player:SetAttribute("PrisionCrimen", if type(crimeKey) == "string" then crimeKey else "CRIME_SENTENCED")
	player:SetAttribute("Apelo", nil)
	Spawns.Move(player, prisonPoint())
	Net.FireAll("Notify", if by then "CRIME_IMPRISONED_BY" else "CRIME_IMPRISONED", {
		name = player.DisplayName,
		by = if by then by.DisplayName else "",
		minutes = math.ceil(seconds / 60),
	})
	if by then
		local reward = (Crime.Arrest.Reward :: any)[levelName] or 0
		if reward > 0 then
			DataService.AddCacao(by, reward, "Arresto")
			notify(by, "CRIME_ARREST_REWARD", { amount = reward, name = player.DisplayName })
		end
	end
	return true
end

local function release(player: Player, noticeKey: string, args: { [string]: any }?)
	if not CrimeService.IsPrisoner(player) then
		return
	end
	local back = prisonRole[player] or Config.Roles.StartingRole
	prisonRole[player] = nil
	player:SetAttribute("PrisionHasta", nil)
	player:SetAttribute("PrisionCrimen", nil)
	player:SetAttribute("Apelo", nil)
	if not RoleSpawnService.SetRole(player, back) then
		back = Config.Roles.StartingRole
		RoleSpawnService.SetRole(player, back)
	end
	local point = Spawns.PointFor(back)
	if point then
		Spawns.Move(player, point)
	end
	notify(player, noticeKey, args)
end

---------------------------------------------------------------- golpes

local function heldWeapon(player: Player): boolean
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("Arma") == true
end

local function isSelfDefense(attacker: Player, target: Player): boolean
	local record = lastHitBy[attacker]
	return record ~= nil and record.by == target and now() - record.at <= Crime.Hit.SelfDefenseSeconds
end

local function onHit(attacker: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	local target = playerFrom(data.userId)
	if not target or target == attacker then
		return
	end
	local t = os.clock()
	if t - (lastSwing[attacker] or -math.huge) < Crime.Hit.Cooldown then
		return
	end
	-- En la prisión no hay peleas: ni el preso golpea ni lo golpean.
	if CrimeService.IsPrisoner(attacker) or CrimeService.IsPrisoner(target) then
		return
	end
	local mine, theirs = aliveHumanoid(attacker), aliveHumanoid(target)
	if not (mine and theirs) or distance(attacker, target) > Crime.Hit.Range then
		return
	end
	lastSwing[attacker] = t
	local selfDefense = isSelfDefense(attacker, target)
	theirs:TakeDamage(if heldWeapon(attacker) then Crime.Hit.WeaponDamage else Crime.Hit.FistDamage)
	lastHitBy[target] = { by = attacker, at = now() }
	if CrimeRules.IsCrime("Assault", { selfDefense = selfDefense }) then
		markWanted(attacker, "Assault")
	end
end

local function onDied(victim: Player)
	local record = lastHitBy[victim]
	lastHitBy[victim] = nil
	if not record or now() - record.at > Crime.Hit.KillCreditSeconds then
		return
	end
	local killer = record.by
	if killer.Parent ~= Players then
		return
	end
	if CrimeRules.IsCrime("Murder", { selfDefense = isSelfDefense(killer, victim) }) then
		markWanted(killer, "Murder")
	end
end

---------------------------------------------------------------- arrestos y justicia

local function onArrest(officer: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	local target = playerFrom(data.userId)
	if not target or target == officer then
		return
	end
	if not CrimeRules.CanArrest(roleIdOf(officer)) then
		notify(officer, "CRIME_CANT_ARREST")
		return
	end
	if not aliveHumanoid(officer) or distance(officer, target) > Crime.Arrest.Range then
		return
	end
	if not CrimeService.IsWanted(target) then
		notify(officer, "CRIME_NOT_WANTED", { name = target.DisplayName })
		return
	end
	if CrimeRules.IsImmune(roleIdOf(target)) then
		-- Pudo cambiar la ley de inmunidad después de que lo buscaran.
		clearWanted(target)
		notify(officer, "CRIME_IMMUNE", { name = target.DisplayName })
		return
	end
	imprison(target, officer)
end

local function onJustice(judge: Player, data: any)
	if type(data) ~= "table" or (data.op ~= "perdonar" and data.op ~= "condenar") then
		return
	end
	if not CrimeRules.CanJudge(roleIdOf(judge)) then
		notify(judge, "JUSTICE_NOT_ALLOWED")
		return
	end
	local target = playerFrom(data.userId)
	if not target or target == judge then
		return
	end
	local t = os.clock()
	if t - (lastJudge[judge] or -math.huge) < Crime.Justice.Cooldown then
		return
	end
	lastJudge[judge] = t
	if data.op == "perdonar" then
		if CrimeService.IsPrisoner(target) then
			release(target, "JUSTICE_PARDONED_YOU", { judge = judge.DisplayName })
		elseif CrimeService.IsWanted(target) then
			clearWanted(target)
			notify(target, "JUSTICE_PARDONED_YOU", { judge = judge.DisplayName })
		else
			notify(judge, "JUSTICE_NOTHING_TO_PARDON", { name = target.DisplayName })
			return
		end
		Net.FireAll("Notify", "JUSTICE_PARDONED", { judge = judge.DisplayName, name = target.DisplayName })
	else
		if CrimeService.IsPrisoner(target) then
			notify(judge, "JUSTICE_ALREADY_PRISONER", { name = target.DisplayName })
			return
		end
		if CrimeRules.IsImmune(roleIdOf(target)) then
			notify(judge, "CRIME_IMMUNE", { name = target.DisplayName })
			return
		end
		if markWanted(target, "Sentenced") then
			Net.FireAll("Notify", "JUSTICE_SENTENCED", { judge = judge.DisplayName, name = target.DisplayName })
		end
	end
end

local function onAppeal(player: Player, _data: any)
	if not CrimeService.IsPrisoner(player) then
		return
	end
	if not LawState.IsOn("PrisonerAppeal") then
		notify(player, "JUSTICE_APPEAL_OFF")
		return
	end
	if player:GetAttribute("Apelo") == true then
		notify(player, "JUSTICE_APPEAL_DONE")
		return
	end
	player:SetAttribute("Apelo", true)
	local judges = 0
	for _, other in Players:GetPlayers() do
		if other ~= player and CrimeRules.CanJudge(roleIdOf(other)) then
			judges += 1
			notify(other, "JUSTICE_APPEAL_ALERT", { name = player.DisplayName })
		end
	end
	notify(player, if judges > 0 then "JUSTICE_APPEAL_SENT" else "JUSTICE_APPEAL_NOBODY")
end

---------------------------------------------------------------- vigilancia

-- Cada segundo: condenas cumplidas, buscados que vencen, armas en la mano y
-- leyes de inmunidad que se prendieron.
local function tick()
	local t = now()
	for _, player in Players:GetPlayers() do
		local role = roleIdOf(player)
		if role == "Criminal" then
			-- Sin PrisionHasta = lo puso /rol en Studio: se queda hasta que cambie a mano.
			local untilAt = player:GetAttribute("PrisionHasta")
			if type(untilAt) == "number" and t >= untilAt then
				release(player, "CRIME_RELEASED")
			end
		elseif CrimeService.IsWanted(player) then
			local untilAt = player:GetAttribute("BuscadoHasta")
			if CrimeRules.IsImmune(role) then
				clearWanted(player)
				notify(player, "CRIME_WANTED_IMMUNE")
			elseif type(untilAt) ~= "number" or t >= untilAt then
				clearWanted(player)
				notify(player, "CRIME_WANTED_EXPIRED")
			end
		end
		if heldWeapon(player) and not CrimeService.IsWanted(player) and role ~= "Criminal" then
			CrimeService.Report(player, "Weapons")
		end
	end
end

local function onCharacter(player: Player, character: Model)
	do
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				onDied(player)
			end)
		end
		character:WaitForChild("Head", 10)
		if CrimeService.IsWanted(player) then
			showWantedSign(player)
		end
		-- Si el mapa no tiene celdas (PrisonSpawn), el preso reaparece en el lugar de repuesto.
		if CrimeService.IsPrisoner(player) and Spawns.PointForTag(Tags.PrisonSpawn) == nil then
			task.wait(0.2)
			Spawns.Move(player, prisonPoint())
		end
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

-- Comandos en Studio: /buscado (te marca como buscado por golpear) y /libre
-- (te quita la búsqueda o te saca de prisión).
local function onDevChat(player: Player, message: string)
	if message == "/buscado" then
		markWanted(player, "Assault")
	elseif message == "/libre" then
		if CrimeService.IsPrisoner(player) then
			release(player, "CRIME_RELEASED")
		else
			clearWanted(player)
		end
	end
end

function CrimeService.Start()
	if not CrimeRules.Enabled() then
		return
	end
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
	Net.OnAction("Golpe", onHit)
	Net.OnAction("Arrestar", onArrest)
	Net.OnAction("Justicia", onJustice)
	Net.OnAction("Apelar", onAppeal)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastHitBy[player] = nil
		lastSwing[player] = nil
		lastJudge[player] = nil
		prisonRole[player] = nil
		for victim, record in lastHitBy do
			if record.by == player then
				lastHitBy[victim] = nil
			end
		end
	end)
	-- Si cambia una ley (inmunidad, armas), tick() lo nota en un segundo.
	while true do
		task.wait(1)
		local ok, err = pcall(tick)
		if not ok then
			warn("[Crimen]", err)
		end
	end
end

return CrimeService
