--!strict
-- DataService: guarda el cacao de cada jugador con ProfileStore.
--
-- Al morir solo se conserva el cacao (decisión de Max), así que el perfil
-- es pequeño. Al salir y volver se empieza una vida nueva, pero la
-- sabiduría se conserva (Max, 2026-12-08). Todo cambio de cacao del juego pasa por aquí:
--   DataService.GetCacao(player)                         --> número
--   DataService.AddCacao(player, 50, "Trabajo")          --> true/false
--   DataService.SpendCacao(player, 50, "Ciudadania")     --> true si alcanzó
--   DataService.TransferCacao(de, a, 3, "Salario")       --> true si alcanzó
--   DataService.IncrementStat(player, "Deaths", 1)
--   DataService.GetSaved(player, "Wisdom") / SetSaved(player, "Wisdom", 30)
-- Señales: ProfileLoaded(player), CacaoChanged(player, nuevo, cambio, motivo)
--
-- El cacao también se muestra como atributo "Cacao" del Player y en el
-- leaderboard. Nadie más debe escribir esos valores.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Signal = require(Shared.Util.Signal)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

local DataService = {
	Priority = 1, -- carga antes que los demás servicios
	ProfileLoaded = Signal.new(),
	CacaoChanged = Signal.new(),
}

local TEMPLATE = {
	Cacao = Config.Economy.StartingCacao,
	Wisdom = Config.Needs.Bars.Wisdom.Start, -- se conserva al salir (no al morir)
	Gender = 0, -- 0 = no ha elegido, 1 = hombre, 2 = mujer (Config.Outfits)
	CrownStyle = 1, -- tocado del Emperador: 1 = diadema, 2 = penacho
	Passes = {} :: { [string]: boolean },
	Stats = {
		Playtime = 0, -- segundos jugados en total
		Deaths = 0,
	},
	Version = 1,
}

type Data = typeof(TEMPLATE)

local store: any
local profiles: { [Player]: any } = {}
local joinTimes: { [Player]: number } = {}

local function toAmount(amount: number): number?
	if type(amount) ~= "number" or amount ~= amount or amount == math.huge then
		return nil
	end
	local whole = math.floor(amount)
	if whole <= 0 then
		return nil
	end
	return whole
end

local function syncCacao(player: Player, cacao: number)
	player:SetAttribute("Cacao", cacao)
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild(Strings.Get("CACAO"))
	if value and value:IsA("IntValue") then
		value.Value = cacao
	end
end

local function setupLeaderstats(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cacao = Instance.new("IntValue")
	cacao.Name = Strings.Get("CACAO")
	cacao.Parent = leaderstats
	leaderstats.Parent = player
end

local function setCacao(player: Player, profile: any, newValue: number, delta: number, reason: string)
	profile.Data.Cacao = newValue
	syncCacao(player, newValue)
	DataService.CacaoChanged:Fire(player, newValue, delta, reason)
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		player:Kick(Strings.Get("DATA_LOAD_FAILED"))
		return
	end

	profile:AddUserId(player.UserId) -- requisito de privacidad (GDPR)
	profile:Reconcile() -- agrega campos nuevos del TEMPLATE a perfiles viejos

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		joinTimes[player] = nil
		if player.Parent == Players then
			player:Kick(Strings.Get("DATA_SESSION_ENDED"))
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	joinTimes[player] = os.clock()
	setupLeaderstats(player)
	syncCacao(player, profile.Data.Cacao)
	DataService.ProfileLoaded:Fire(player)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local joined = joinTimes[player]
	if joined then
		profile.Data.Stats.Playtime += math.floor(os.clock() - joined)
	end
	profile:EndSession()
end

-- API --------------------------------------------------------------------

function DataService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- Espera hasta que el perfil cargue. Devuelve false si el jugador sale antes.
function DataService.WaitForProfile(player: Player, timeoutSeconds: number?): boolean
	local deadline = os.clock() + (timeoutSeconds or 30)
	while not profiles[player] do
		if player.Parent ~= Players or os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

function DataService.GetCacao(player: Player): number
	local profile = profiles[player]
	return if profile then profile.Data.Cacao else 0
end

function DataService.AddCacao(player: Player, amount: number, reason: string): boolean
	local profile = profiles[player]
	local value = toAmount(amount)
	if not profile or not value then
		return false
	end
	setCacao(player, profile, profile.Data.Cacao + value, value, reason)
	return true
end

function DataService.SpendCacao(player: Player, amount: number, reason: string): boolean
	local profile = profiles[player]
	local value = toAmount(amount)
	if not profile or not value or profile.Data.Cacao < value then
		return false
	end
	setCacao(player, profile, profile.Data.Cacao - value, -value, reason)
	return true
end

function DataService.TransferCacao(from: Player, to: Player, amount: number, reason: string): boolean
	local fromProfile = profiles[from]
	local toProfile = profiles[to]
	local value = toAmount(amount)
	if not fromProfile or not toProfile or not value or from == to then
		return false
	end
	if fromProfile.Data.Cacao < value then
		return false
	end
	setCacao(from, fromProfile, fromProfile.Data.Cacao - value, -value, reason)
	setCacao(to, toProfile, toProfile.Data.Cacao + value, value, reason)
	return true
end

function DataService.HasPass(player: Player, passName: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.Data.Passes[passName] == true
end

function DataService.IncrementStat(player: Player, statName: string, amount: number)
	local profile = profiles[player]
	if profile and type(profile.Data.Stats[statName]) == "number" then
		profile.Data.Stats[statName] += amount
	end
end

-- Valores simples del perfil que otros servicios guardan (no el cacao).
local SAVED_KEYS = { Wisdom = true, Gender = true, CrownStyle = true }

function DataService.GetSaved(player: Player, key: string): number?
	assert(SAVED_KEYS[key], `DataService: {key} no se puede leer con GetSaved`)
	local profile = profiles[player]
	local value = profile and profile.Data[key]
	return if type(value) == "number" then value else nil
end

function DataService.SetSaved(player: Player, key: string, value: number)
	assert(SAVED_KEYS[key], `DataService: {key} no se puede guardar con SetSaved`)
	local profile = profiles[player]
	if profile and type(value) == "number" and value == value then
		profile.Data[key] = value
	end
end

-- Ciclo de vida -------------------------------------------------------------

function DataService.Init()
	local storeName = if RunService:IsStudio() then Config.Data.StudioStoreName else Config.Data.StoreName
	store = ProfileStore.New(storeName, TEMPLATE)
end

function DataService.Start()
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
