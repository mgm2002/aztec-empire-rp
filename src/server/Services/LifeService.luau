--!strict
-- LifeService (pieza D): edad, necesidades, enfermedad y vida.
--
-- Todo se calcula en el servidor y se publica como atributos del Player
-- (Shared.PlayerState: Age, Hunger, Thirst, Energy, Cleanliness, Wisdom,
-- Sick), que el HUD ya lee. Valores en Config.Needs.
--
-- Reglas de Max:
--   * Empiezas a los 13 años; cada año del calendario (Config.Time) todos
--     cumplen uno. Mueres de viejo a una edad secreta entre 80 y 100.
--   * Al morir por cualquier causa, o al salir y volver, empiezas una vida
--     nueva: 13 años y barras al 100. Solo el cacao se conserva siempre;
--     la sabiduría se conserva al salir y volver, pero no al morir.
--   * Cada barra en rojo quita vida. Estar sucio mucho tiempo o nadar en
--     el lago enferma; la enfermedad quita vida hasta que te curan.
--   * Los muebles del lugar (SistemaMuebles) rellenan las barras: comer,
--     beber, lavarse, dormir en el petate, estudiar en la mesa del tlacuilo.
--
-- API para otros sistemas:
--   LifeService.AddNeed(player, "Hunger", 30)
--   LifeService.SetSick(player, true, "SICK_LAKE") / LifeService.Cure(player)
--   LifeService.IsSick(player), LifeService.GetAge(player)
-- Señal: LifeService.NewLife(player) cuando empieza una vida nueva.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local HouseRules = require(Shared.HouseRules)
local Strings = require(Shared.Strings)
local Tags = require(Shared.Tags)
local Signal = require(Shared.Util.Signal)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local TimeService = require(script.Parent.TimeService)
local WeatherService = require(script.Parent.WeatherService)

local canUseInHouse: (player: Player, point: Instance) -> boolean

local Needs = Config.Needs
local MAX = Needs.Max
local NEEDS = { "Hunger", "Thirst", "Energy", "Cleanliness" }
local LOW_NOTICE: { [string]: string } = {
	Hunger = "NEED_LOW_HUNGER",
	Thirst = "NEED_LOW_THIRST",
	Energy = "NEED_LOW_ENERGY",
	Cleanliness = "NEED_LOW_CLEANLINESS",
}
local FURNITURE_TAG = "MuebleInteractivo" -- etiqueta de SistemaMuebles (el script de Max)
local TICK = 1

local LifeService = {
	Priority = 30,
	NewLife = Signal.new(),
}

type LifeState = {
	values: { [string]: number }, -- necesidades y sabiduría, con decimales
	written: { [string]: number }, -- último valor entero publicado en el atributo
	age: number,
	deathAge: number,
	sick: boolean,
	dirtyTime: number,
	swimTime: number,
	damageTimer: number,
	sickTimer: number,
	regenTimer: number,
	studyTimer: number,
	warned: { [string]: boolean },
	elderWarned: boolean,
	pendingNewLife: boolean,
	diedThisLife: boolean,
	posePoint: Instance?, -- último mueble de "pose" que usó (para saber si estudia)
	cooldowns: { [Instance]: number },
}

local states: { [Player]: LifeState } = {}
local random = Random.new()

-- Atributos ---------------------------------------------------------------

local function publish(player: Player, state: LifeState, name: string)
	local value = math.floor(state.values[name] + 0.5)
	if state.written[name] ~= value then
		state.written[name] = value
		player:SetAttribute(name, value)
		if name == "Wisdom" then
			DataService.SetSaved(player, "Wisdom", value)
		end
	end
end

local function publishAll(player: Player, state: LifeState)
	for _, name in NEEDS do
		publish(player, state, name)
	end
	publish(player, state, "Wisdom")
	player:SetAttribute("Age", state.age)
	player:SetAttribute("Sick", if state.sick then 1 else 0)
end

-- Si alguien cambió un atributo desde fuera (comando /set de Studio),
-- se respeta ese valor en lugar de pisarlo.
local function adoptExternal(player: Player, state: LifeState)
	for name, written in state.written do
		local value = player:GetAttribute(name)
		if type(value) == "number" and value ~= written then
			state.values[name] = math.clamp(value, 0, MAX)
			state.written[name] = value
		end
	end
	local age = player:GetAttribute("Age")
	if type(age) == "number" and age ~= state.age then
		state.age = math.floor(age)
	end
	local sick = player:GetAttribute("Sick")
	if type(sick) == "number" and (sick ~= 0) ~= state.sick then
		state.sick = sick ~= 0
	end
end

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

-- Vida nueva ----------------------------------------------------------------

local function startNewLife(player: Player, state: LifeState, afterDeath: boolean)
	for _, name in NEEDS do
		state.values[name] = MAX
	end
	if afterDeath then
		state.values.Wisdom = Needs.Bars.Wisdom.Start
	end
	state.age = Needs.Age.Start
	state.deathAge = random:NextInteger(Needs.Age.DeathMin, Needs.Age.DeathMax)
	state.sick = false
	state.dirtyTime = 0
	state.swimTime = 0
	state.damageTimer = 0
	state.sickTimer = 0
	state.regenTimer = 0
	state.studyTimer = 0
	state.warned = {}
	state.elderWarned = false
	state.pendingNewLife = false
	state.diedThisLife = false
	state.posePoint = nil
	publishAll(player, state)
	LifeService.NewLife:Fire(player)
	if afterDeath then
		notify(player, "NEW_LIFE", { age = state.age })
	end
end

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

-- La vida se recupera con las reglas de Config.Needs.Health, no con el
-- script "Health" que Roblox mete en cada personaje.
local function removeDefaultRegen(character: Model)
	local health = character:FindFirstChild("Health")
	if health and health:IsA("Script") then
		health:Destroy()
	end
end

local function onCharacter(player: Player, character: Model)
	local state = states[player]
	if not state then
		return
	end
	removeDefaultRegen(character)
	task.defer(removeDefaultRegen, character)
	if state.pendingNewLife then
		startNewLife(player, state, true)
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			if states[player] == state and not state.diedThisLife then
				state.diedThisLife = true
				state.pendingNewLife = true
				DataService.IncrementStat(player, "Deaths", 1)
			end
		end)
	end
end

local function onPlayerAdded(player: Player)
	if not DataService.WaitForProfile(player) then
		return
	end
	local state: LifeState = {
		values = { Wisdom = DataService.GetSaved(player, "Wisdom") or Needs.Bars.Wisdom.Start },
		written = {},
		age = Needs.Age.Start,
		deathAge = Needs.Age.DeathMax,
		sick = false,
		dirtyTime = 0,
		swimTime = 0,
		damageTimer = 0,
		sickTimer = 0,
		regenTimer = 0,
		studyTimer = 0,
		warned = {},
		elderWarned = false,
		pendingNewLife = false,
		diedThisLife = false,
		posePoint = nil,
		cooldowns = {},
	}
	states[player] = state
	startNewLife(player, state, false)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

-- Cambiar barras ---------------------------------------------------------

local function add(player: Player, state: LifeState, name: string, amount: number)
	if state.values[name] == nil then
		return
	end
	state.values[name] = math.clamp(state.values[name] + amount, 0, MAX)
	publish(player, state, name)
end

local function setSick(player: Player, state: LifeState, sick: boolean, noticeKey: string?)
	if state.sick == sick then
		return
	end
	state.sick = sick
	state.sickTimer = 0
	player:SetAttribute("Sick", if sick then 1 else 0)
	if noticeKey then
		notify(player, noticeKey)
	end
end

-- Agua del lago --------------------------------------------------------------

-- Nadar = hay agua 2 studs abajo del HumanoidRootPart (a la altura de la
-- cintura; nadando, el torso queda casi a ras del agua). Así no cuenta
-- caminar por un puente o un embarcadero ni ir en canoa sobre el lago.
local function isInWater(root: BasePart): boolean
	local position = root.Position - Vector3.new(0, 2, 0)
	local region = Region3.new(position - Vector3.new(0.1, 0.1, 0.1), position + Vector3.new(0.1, 0.1, 0.1)):ExpandToGrid(4)
	local materials, occupancies = Workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] >= 0.5 then
					return true
				end
			end
		end
	end
	return false
end

-- Cada segundo ---------------------------------------------------------------

local function isStudying(state: LifeState, pose: any): boolean
	local point = state.posePoint
	if pose == nil or point == nil or point.Parent == nil then
		return false
	end
	local model = point:FindFirstAncestorOfClass("Model")
	return model ~= nil and Needs.Furniture.StudyModels[model.Name] == true
end

-- Puede usar un mueble o petate (los de las casas tienen reglas de dueño).
function canUseInHouse(player: Player, point: Instance): boolean
	local house = HouseRules.HouseOf(point)
	return house == nil or HouseRules.CanEnter(house, player.UserId)
end

-- Comer o beber de un mueble de una casa: el dueño, llaves con permiso de
-- comer o casa abierta para todos (HouseRules.CanEat).
local function canEatInHouse(player: Player, point: Instance): boolean
	local house = HouseRules.HouseOf(point)
	return house == nil or HouseRules.CanEat(house, player.UserId)
end

local function tickPlayer(player: Player, state: LifeState, dt: number)
	adoptExternal(player, state)
	local humanoid = getHumanoid(player)
	if not humanoid or state.pendingNewLife then
		return
	end
	local character = humanoid.Parent :: Model
	local pose = character:GetAttribute("PoseMueble")
	local sleeping = pose == "acostado"
	-- Dormir en un petate de casa ajena (sin llave) no da energía.
	if sleeping and state.posePoint and not canUseInHouse(player, state.posePoint) then
		sleeping = false
	end
	local sitting = (pose ~= nil and not sleeping) or humanoid.Sit

	-- Necesidades
	for _, name in NEEDS do
		local bar = Needs.Bars[name]
		local change = bar.Amount / bar.Every * dt * WeatherService.GetNeedRate(name)
		if name == "Energy" then
			if sleeping then
				change = Needs.Rest.SleepEnergyPerSecond * dt
			elseif sitting then
				change *= Needs.Rest.SitDrainMultiplier
			end
		end
		state.values[name] = math.clamp(state.values[name] + change, 0, MAX)
		publish(player, state, name)
	end

	-- Estudiar
	if isStudying(state, pose) then
		state.studyTimer += dt
		if state.studyTimer >= Needs.Study.Every then
			state.studyTimer = 0
			add(player, state, "Wisdom", Needs.Study.Amount)
		end
	else
		state.studyTimer = 0
	end

	-- Barras en rojo
	local red = 0
	local allHigh = true
	for _, name in NEEDS do
		local value = state.values[name]
		local limit = Needs.Bars[name].DamageBelow :: number
		if value < limit then
			red += 1
			if not state.warned[name] then
				state.warned[name] = true
				notify(player, LOW_NOTICE[name])
			end
		elseif value > limit + 10 then
			state.warned[name] = false
		end
		if value < Needs.Health.RegenAbove then
			allHigh = false
		end
	end

	-- Enfermedad
	if state.values.Cleanliness < (Needs.Bars.Cleanliness.DamageBelow :: number) then
		state.dirtyTime += dt
		if state.dirtyTime >= Needs.Sickness.DirtySeconds then
			setSick(player, state, true, "SICK_DIRTY")
		end
	else
		state.dirtyTime = 0
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and isInWater(root) then
		state.swimTime += dt
		if state.swimTime >= Needs.Sickness.SwimSeconds then
			state.swimTime = 0
			setSick(player, state, true, "SICK_LAKE")
		end
	else
		state.swimTime = math.max(0, state.swimTime - dt * 0.5)
	end

	-- Vida
	local health = humanoid.Health
	if red > 0 then
		state.damageTimer += dt
		if state.damageTimer >= Needs.Health.DamageEvery then
			state.damageTimer = 0
			health -= Needs.Health.DamagePerBar * red
		end
	else
		state.damageTimer = 0
	end
	if state.sick then
		state.sickTimer += dt
		if state.sickTimer >= Needs.Sickness.DamageEvery then
			state.sickTimer = 0
			health -= Needs.Sickness.DamageAmount
		end
	end
	if red == 0 and allHigh and not state.sick and health < humanoid.MaxHealth then
		state.regenTimer += dt
		if state.regenTimer >= Needs.Health.RegenEvery then
			state.regenTimer = 0
			health += Needs.Health.RegenAmount
		end
	else
		state.regenTimer = 0
	end
	if health ~= humanoid.Health then
		humanoid.Health = math.clamp(health, 0, humanoid.MaxHealth)
	end
end

-- Cumpleaños: cada año del calendario todos cumplen uno.
local function onNewYear()
	for player, state in states do
		local humanoid = getHumanoid(player)
		if humanoid and not state.pendingNewLife then
			adoptExternal(player, state)
			state.age += 1
			player:SetAttribute("Age", state.age)
			add(player, state, "Wisdom", Needs.Bars.Wisdom.Amount)
			if state.age >= state.deathAge then
				notify(player, "DEATH_OLD_AGE", { age = state.age })
				humanoid.Health = 0
			elseif state.age >= Needs.Age.ElderWarning and not state.elderWarned then
				state.elderWarned = true
				notify(player, "AGE_ELDER")
			end
		end
	end
end

-- Muebles de Max (SistemaMuebles) --------------------------------------------

local function onFurnitureUsed(player: Player, point: Instance)
	local state = states[player]
	if not state or not getHumanoid(player) then
		return
	end
	-- Muebles de una casa con dueño: solo el dueño, sus llaves o si está
	-- "abierta para todos" (HouseService).
	if not canUseInHouse(player, point) then
		return
	end
	local kind = point:GetAttribute("Tipo")
	if kind == "pose" then
		state.posePoint = point
		return
	end
	local model = point:FindFirstAncestorOfClass("Model")
	local effects = (model and Needs.Furniture.ByModel[model.Name])
		or (type(kind) == "string" and Needs.Furniture.ByType[kind])
		or nil
	if not effects then
		return
	end
	local food = effects :: { [string]: number }
	if (food.Hunger or food.Thirst) and not canEatInHouse(player, point) then
		notify(player, "HOUSE_NO_EAT")
		return
	end
	local now = os.clock()
	local last = state.cooldowns[point]
	if last and now - last < Needs.Furniture.Cooldown then
		return
	end
	state.cooldowns[point] = now
	for name, amount in effects :: { [string]: number } do
		add(player, state, name, amount)
	end
end

local hooked: { [Instance]: RBXScriptConnection } = {}

local function hookFurniture(point: Instance)
	if hooked[point] or not point:IsDescendantOf(Workspace) then
		return
	end
	local prompt = point:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end
	hooked[point] = (prompt :: ProximityPrompt).Triggered:Connect(function(player)
		onFurnitureUsed(player, point)
	end)
end

-- Baño público (etiqueta Bath) ------------------------------------------------

local function hookBath(instance: Instance)
	if not instance:IsDescendantOf(Workspace) then
		return
	end
	local part: BasePart? = nil
	if instance:IsA("BasePart") then
		part = instance
	elseif instance:IsA("Model") then
		part = instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true)
	end
	if not part or part:FindFirstChild("BathPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BathPrompt"
	prompt.ActionText = Strings.Get("BATH_ACTION")
	prompt.ObjectText = Strings.Get("BATH_OBJECT")
	prompt.HoldDuration = Needs.Bath.Seconds
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		local state = states[player]
		if state and getHumanoid(player) then
			add(player, state, "Cleanliness", MAX)
			state.dirtyTime = 0
			notify(player, "BATH_DONE")
		end
	end)
end

-- API ------------------------------------------------------------------------

function LifeService.AddNeed(player: Player, name: string, amount: number)
	local state = states[player]
	if state and type(amount) == "number" and amount == amount then
		add(player, state, name, amount)
	end
end

function LifeService.SetSick(player: Player, sick: boolean, noticeKey: string?)
	local state = states[player]
	if state then
		setSick(player, state, sick, noticeKey)
	end
end

function LifeService.Cure(player: Player)
	LifeService.SetSick(player, false, "SICK_CURED")
end

function LifeService.IsSick(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.sick
end

function LifeService.GetAge(player: Player): number
	local state = states[player]
	return if state then state.age else Needs.Age.Start
end

-- Ciclo de vida -------------------------------------------------------------

function LifeService.Init()
	-- Un script vacío llamado "Health" evita que Roblox meta su regeneración.
	local characterScripts = StarterPlayer:FindFirstChildOfClass("StarterCharacterScripts")
	if characterScripts and not characterScripts:FindFirstChild("Health") then
		local placeholder = Instance.new("Script")
		placeholder.Name = "Health"
		placeholder.Parent = characterScripts
	end
end

function LifeService.Start()
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	TimeService.NewYear:Connect(onNewYear)

	for _, point in CollectionService:GetTagged(FURNITURE_TAG) do
		hookFurniture(point)
	end
	CollectionService:GetInstanceAddedSignal(FURNITURE_TAG):Connect(hookFurniture)
	-- Muebles copiados desde ServerStorage ya traen la etiqueta: se enganchan al entrar al mundo.
	Workspace.DescendantAdded:Connect(function(instance)
		if CollectionService:HasTag(instance, FURNITURE_TAG) then
			hookFurniture(instance)
		elseif CollectionService:HasTag(instance, Tags.Bath) then
			hookBath(instance)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(FURNITURE_TAG):Connect(function(point)
		local connection = hooked[point]
		if connection then
			connection:Disconnect()
			hooked[point] = nil
		end
	end)

	for _, bath in CollectionService:GetTagged(Tags.Bath) do
		hookBath(bath)
	end
	CollectionService:GetInstanceAddedSignal(Tags.Bath):Connect(hookBath)

	local last = os.clock()
	while true do
		task.wait(TICK)
		local now = os.clock()
		local dt = math.min(now - last, 5)
		last = now
		for player, state in states do
			local ok, err = pcall(tickPlayer, player, state, dt)
			if not ok then
				warn(`[LifeService] Error con {player.Name}: {err}`)
			end
		end
	end
end

return LifeService
