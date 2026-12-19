--!strict
-- OnboardingService: creación de personaje al entrar (Max, 19-dic; Config.Onboarding).
--
-- Al entrar, el jugador aparece quieto en el escenario (frente al Templo Mayor)
-- con el atributo Onboarding = true. Mientras tanto:
--   * elige género, piel y rostro (RequestAction "Outfit", lo viste OutfitService)
--     y mira qué rol quiere (RequestAction "Onboarding" { Step = "Preview", Role });
--   * "Confirm" { Role }: se revisa que haya elegido todo, que el rol sea de
--     los del menú y esté abierto (ley, cupo, Game Pass), se cobra con el cacao
--     ya guardado (el pago va al Emperador si hay, como en CitizenshipService y
--     WarriorService), se pone el rol y la edad, y se mueve a su lugar:
--     Campesino = chinampa, Ciudadano = mercado, Guerrero = salón del trono y
--     Emperador = trono (Config.Onboarding.SpawnTags);
--   * si el trono estaba vacío, al terminar sube el mejor candidato
--     (SuccessionService.Refill: mayor rango, luego edad; con uno solo, ese);
--   * "Fallback": el cliente no pudo dibujar las pantallas; se termina con
--     Campesino y lo que haya elegido (o los valores por defecto).
--
-- Nada se guarda: ni género, ni piel, ni rostro, ni rol. Solo el cacao.
--
-- Atributos del Player: Onboarding (true mientras crea su personaje),
-- PreviewRole (rol que mira), OnboardingMsg ("CLAVE|n" con el último error;
-- el cliente lo muestra), OnboardingCrowned (true si subió al trono al terminar).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LawState = require(Shared.LawState)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local Spawns = require(script.Parent.Parent.Util.Spawns)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)
local SuccessionService = require(script.Parent.SuccessionService)

local Settings = Config.Onboarding

local OnboardingService = {
	Priority = 96, -- después de RoleSpawnService (90) y SuccessionService (95)
}

local messageCount: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}

local function say(player: Player, key: string)
	local n = (messageCount[player] or 0) + 1
	messageCount[player] = n
	player:SetAttribute("OnboardingMsg", `{key}|{n}`)
end

-- Escenario -----------------------------------------------------------------

local stageCache: CFrame? = nil

-- Dónde se para el personaje: el suelo bajo Stage.Position (rayo hacia abajo)
-- de cara a Stage.Facing. Se calcula una vez por servidor.
local function stageCFrame(): CFrame
	if stageCache then
		return stageCache
	end
	local stage = Settings.Stage
	local origin = stage.Position + Vector3.yAxis * stage.RaycastUp
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local groundY = stage.Position.Y
	local ok, hit = pcall(function()
		return Workspace:Raycast(origin, Vector3.new(0, -(stage.RaycastUp + 80), 0), params)
	end)
	-- El rayo solo cuenta si cae cerca del suelo esperado: si empezó dentro de
	-- una malla (no la ve) o pegó en un toldo, se queda con Position.Y.
	local maxDiff = stage.MaxGroundDiff or 6
	local accepted = ok and hit ~= nil and math.abs(hit.Position.Y - stage.Position.Y) <= maxDiff
	if accepted and hit then
		groundY = hit.Position.Y
	end
	if RunService:IsStudio() then
		local rayText = if ok and hit then hit.Instance:GetFullName() .. " y=" .. tostring(hit.Position.Y) else "sin choque"
		print(`[Onboarding] suelo del escenario y={groundY} (rayo: {rayText}, {if accepted then "aceptado" else "se usa Position.Y"})`)
	end
	local facing = Vector3.new(stage.Facing.X, 0, stage.Facing.Z)
	facing = if facing.Magnitude > 1e-3 then facing.Unit else Vector3.new(-1, 0, 0)
	local position = Vector3.new(stage.Position.X, groundY, stage.Position.Z)
	stageCache = CFrame.lookAt(position, position + facing) -- en el suelo; la altura de la cadera la pone placeOnStage
	-- El suelo se publica para que el cliente dibuje su tarima justo debajo.
	Workspace:SetAttribute("OnboardingGroundY", groundY)
	return stageCache :: CFrame
end

local function placeOnStage(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (root and root:IsA("BasePart")) then
		return
	end
	local cf = stageCFrame()
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	if player:GetAttribute("Onboarding") ~= true or player.Character ~= character then
		return
	end
	-- De pie sobre el suelo: la cadera cambia con el cuerpo (hombre/mujer, escalas
	-- de la descripción), así que se vuelve a acomodar cada vez que cambia.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local function snap()
		if player:GetAttribute("Onboarding") ~= true or player.Character ~= character or not root.Parent then
			return
		end
		local hip = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight else 2
		character:PivotTo(cf + Vector3.yAxis * (hip + root.Size.Y / 2))
	end
	snap()
	root.Anchored = true
	player:SetAttribute("OnboardingStage", cf.Position)
	if humanoid then
		local hipConnection: RBXScriptConnection? = nil
		hipConnection = humanoid:GetPropertyChangedSignal("HipHeight"):Connect(function()
			if player:GetAttribute("Onboarding") ~= true then
				if hipConnection then
					hipConnection:Disconnect()
				end
				return
			end
			snap()
		end)
	end
	if RunService:IsStudio() then
		task.delay(4, function()
			local foot = character:FindFirstChild("LeftFoot")
			local footText = if foot and foot:IsA("BasePart") then tostring(foot.Position) else "?"
			local hipText = if humanoid then tostring(humanoid.HipHeight) else "?"
			local stateText = if humanoid then humanoid:GetState().Name else "?"
			print(`[Onboarding] raíz {root.Position} anclada={root.Anchored} pie={footText} cadera={hipText} estado={stateText}`)
		end)
	end
end

-- Terminar ------------------------------------------------------------------

-- Quita el escenario y manda al jugador al lugar de su rol (el de ahora: puede
-- haber subido a Emperador).
local function release(player: Player)
	player:SetAttribute("PreviewRole", nil)
	player:SetAttribute("Onboarding", false)
	-- El trono vacío lo ocupa quien termina de crear su personaje.
	pcall(SuccessionService.Refill)
	local role = RoleSpawnService.RoleOf(player)
	if role.Id == "Emperor" then
		player:SetAttribute("OnboardingCrowned", true)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
	local point = Spawns.PointFor(role.Id)
	if point and character then
		pcall(function()
			player:RequestStreamAroundAsync(point.Position, 5)
		end)
		character:PivotTo(point)
	elseif character then
		-- Sin ninguna pieza de aparición en el mapa: que Roblox lo ponga en su SpawnLocation.
		task.defer(function()
			if player.Parent == Players then
				pcall(function()
					player:LoadCharacter()
				end)
			end
		end)
	end
	player:SetAttribute("OnboardingStage", nil)
end

-- Por qué un rol no se puede elegir ahora (nil = se puede).
local function blockedReason(choice: any): string?
	if choice.Locked then
		return "ONB_ERR_LOCKED"
	end
	if choice.LawId and not LawState.IsOn(choice.LawId) then
		return "ONB_ERR_LAW"
	end
	local role = Config.Roles.ById[choice.Id]
	if not role or not role.Enabled then
		return "ONB_ERR_LOCKED"
	end
	if role.Quota then
		local count = 0
		for _, other in Players:GetPlayers() do
			if other.Team and other.Team.Name == role.Team and other:GetAttribute("Onboarding") ~= true then
				count += 1
			end
		end
		if count >= role.Quota then
			return "ONB_ERR_FULL"
		end
	end
	return nil
end

local function chosenEverything(player: Player): boolean
	local gender = player:GetAttribute("Gender")
	return (gender == "H" or gender == "M")
		and (player:GetAttribute("SkinTone") :: any) ~= 0
		and (player:GetAttribute("Face") :: any) ~= 0
end

local function confirm(player: Player, roleId: any)
	if player:GetAttribute("Onboarding") ~= true or busy[player] then
		return
	end
	if type(roleId) ~= "string" then
		return
	end
	local choice = Settings.Choice(roleId)
	if not choice then
		say(player, "ONB_ERR_LOCKED")
		return
	end
	if not chosenEverything(player) then
		say(player, "ONB_ERR_INCOMPLETE")
		return
	end
	local reason = blockedReason(choice)
	if reason then
		say(player, reason)
		return
	end
	busy[player] = true
	local price = Settings.PriceOf(choice) -- fijo: la inflación no toca los roles
	if price > 0 then
		if not DataService.SpendCacao(player, price, `Creacion_{roleId}`) then
			busy[player] = nil
			say(player, "ONB_ERR_CACAO")
			return
		end
		local emperor = EconomyService.GetEmperor(player)
		if emperor then
			DataService.AddCacao(emperor, price, `Creacion_{roleId}`)
		end
	end
	if not RoleSpawnService.SetRole(player, roleId) then
		-- No debería pasar (ya se revisó): se devuelve el cacao.
		if price > 0 then
			DataService.AddCacao(player, price, "Creacion_devuelto")
		end
		busy[player] = nil
		say(player, "ONB_ERR_FAILED")
		return
	end
	-- Edad con la que nace (Guerrero: 16, que es lo que pide alistarse).
	player:SetAttribute("Age", choice.StartAge or Config.Needs.Age.Start)
	release(player)
	busy[player] = nil
end

-- Sin pantallas (error del cliente) o jugador que nunca contesta: Campesino con
-- lo que haya elegido y valores por defecto en lo demás.
local function fallback(player: Player)
	if player:GetAttribute("Onboarding") ~= true or busy[player] then
		return
	end
	busy[player] = true
	RoleSpawnService.SetRole(player, Config.Roles.StartingRole)
	player:SetAttribute("Age", Config.Needs.Age.Start)
	release(player)
	busy[player] = nil
end

-- Peticiones ----------------------------------------------------------------

local function onAction(player: Player, data: any)
	if type(data) ~= "table" or player:GetAttribute("Onboarding") ~= true then
		return
	end
	if data.Step == "Preview" then
		local choice = if type(data.Role) == "string" then Settings.Choice(data.Role) else nil
		if choice then
			player:SetAttribute("PreviewRole", choice.Id)
		end
	elseif data.Step == "Confirm" then
		confirm(player, data.Role)
	elseif data.Step == "Fallback" then
		fallback(player)
	end
end

local function onPlayerAdded(player: Player)
	if not Settings.Enabled then
		return
	end
	-- RoleSpawnService ya le puso Onboarding = true (si no, se espera un instante).
	if player:GetAttribute("Onboarding") == nil then
		player:SetAttribute("Onboarding", true)
	end
	player.CharacterAdded:Connect(function(character)
		if player:GetAttribute("Onboarding") == true then
			task.spawn(placeOnStage, player, character)
		end
	end)
	if player.Character and player:GetAttribute("Onboarding") == true then
		task.spawn(placeOnStage, player, player.Character)
	end
	-- Si el cliente nunca termina, no se queda para siempre en el escenario.
	task.delay(Settings.FallbackSeconds, function()
		if player.Parent == Players then
			fallback(player)
		end
	end)
end

-- Puntos de aparición de Config.Onboarding.SpawnPoints que el mapa no trae
-- (pieza invisible con la etiqueta; RoleSpawnService y Spawns los usan igual
-- que los que se ponen a mano).
local function createSpawnPoints()
	local folder: Folder? = nil
	for tag, point in Settings.SpawnPoints or {} do
		if #Tagged.Get(tag) > 0 then
			continue -- el mapa ya tiene los suyos
		end
		if not folder then
			local newFolder = Instance.new("Folder")
			newFolder.Name = "Apariciones_Codigo"
			newFolder.Parent = Workspace
			folder = newFolder
		end
		local facing = Vector3.new(point.Facing.X, 0, point.Facing.Z)
		facing = if facing.Magnitude > 1e-3 then facing.Unit else Vector3.new(0, 0, 1)
		local part = Instance.new("Part")
		part.Name = tag
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = point.Size
		-- La cara de arriba de la pieza queda al ras del suelo.
		local center = point.Position - Vector3.yAxis * (point.Size.Y / 2)
		part.CFrame = CFrame.lookAt(center, center + facing)
		CollectionService:AddTag(part, tag)
		part.Parent = folder
	end
end

function OnboardingService.Init()
	Net.OnAction("Onboarding", onAction)
	createSpawnPoints()
end

function OnboardingService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		messageCount[player] = nil
		busy[player] = nil
	end)
end

return OnboardingService
