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
--   DataService.GetBank(player)                          --> cacao en la Tesorería
--   DataService.Deposit(player, 50) / Withdraw(player, 50) --> cuánto se movió (0 si no se pudo)
--   DataService.IncrementStat(player, "Deaths", 1)
--   DataService.GetSaved(player, "Wisdom") / SetSaved(player, "Wisdom", 30)
-- Señales: ProfileLoaded(player), CacaoChanged(player, nuevo, cambio, motivo)
--
-- El cacao también se muestra como atributo "Cacao" del Player y en el
-- leaderboard. Nadie más debe escribir esos valores.
--
-- Tesorería (Maxi, 17-dic): el depósito vive en el campo Bank del perfil y se
-- trata igual que el cacao: sobrevive a la muerte y a salir del juego (decisión
-- de Maxi en la tarjeta del 17-dic). Mover cacao entre el bolsillo y el banco
-- es una sola operación sin pausas (no hay forma de perder ni de duplicar).
--
-- LO QUE NUNCA SE PIERDE (Max, 2026-12-14): el cacao y lo comprado con
-- Robux. Reglas para cualquier actualización futura:
--   1. NUNCA cambiar Config.Data.StoreName ni la clave "Player_<UserId>".
--      Cambiarlas = todos los jugadores empiezan de cero.
--   2. NUNCA borrar ni renombrar un campo del TEMPLATE de PROTECTED_KEYS.
--      Si algo guardado debe cambiar de forma, se hace con una migración
--      (Util/DataMigrations) y se sube TEMPLATE.Version.
--   3. Agregar campos nuevos sí se puede: Reconcile los pone solo.
--   4. Las compras con Robux pasan por PurchaseService; nadie más usa
--      MarketplaceService.ProcessReceipt.
-- Un perfil se protege así: bloqueo de sesión de ProfileStore (un solo
-- servidor a la vez), guardado cada 5 min y al cerrar el servidor
-- (BindToClose), y recibos de compra que se confirman guardados antes de
-- decirle a Roblox que la compra quedó.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Signal = require(Shared.Util.Signal)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)
local DataMigrations = require(script.Parent.Parent.Util.DataMigrations)

local DataService = {
	Priority = 1, -- carga antes que los demás servicios
	ProfileLoaded = Signal.new(),
	CacaoChanged = Signal.new(),
}

local TEMPLATE = {
	Cacao = Config.Economy.StartingCacao,
	Bank = 0, -- cacao depositado en la Tesorería (se conserva siempre, como Cacao)
	Wisdom = Config.Needs.Bars.Wisdom.Start,
	-- Gender, CrownStyle, SkinTone, Face y Wisdom YA NO SE USAN (Max, 19-dic: solo el
	-- cacao se guarda; cada entrada crea un personaje nuevo). Siguen aquí porque los
	-- campos del perfil no se borran; nadie los lee ni los escribe.
	Gender = 0, -- 0 = no ha elegido, 1 = hombre, 2 = mujer (Config.Outfits)
	CrownStyle = 1, -- tocado del Emperador: 1 = diadema, 2 = penacho
	SkinTone = 0, -- 0 = no ha elegido; 1..n = Config.Outfits.SkinTones
	Face = 0, -- 0 = no ha elegido; 1..n = Config.Outfits.Faces
	IntroSeen = 0, -- 1 = ya vio la intro completa (IntroService; Config/Intro)
	Subjects = {} :: { [string]: number }, -- materias del Calmécac: puntos 0 a 100 (Config.Codices; se pierden al morir)
	Passes = {} :: { [string]: boolean },
	Stats = {
		Playtime = 0, -- segundos jugados en total
		Deaths = 0,
		RobuxSpent = 0, -- Robux gastados en productos (no incluye gamepasses)
	},
	-- Últimos PurchaseId de productos con Robux ya entregados. Evita dar
	-- dos veces la misma compra (Roblox puede repetir un recibo).
	Receipts = {} :: { string },
	-- Veces que se compró cada producto (para soporte: "¿sí me llegó?").
	Purchases = {} :: { [string]: number },
	Version = 1, -- versión del perfil; ver Util/DataMigrations
}

type Data = typeof(TEMPLATE)

-- Campos que guardan cacao o compras con Robux. Si alguien los quita del
-- TEMPLATE, el servidor se niega a arrancar el guardado (mejor que borrar).
local PROTECTED_KEYS = { "Cacao", "Bank", "Passes", "Receipts", "Purchases", "Stats", "Version" }

-- Cuántos PurchaseId se recuerdan (los recibos repetidos llegan pronto).
local RECEIPT_MEMORY = 100

-- Segundos que se espera al salir un jugador antes de cerrar su perfil,
-- para que otros servicios alcancen a pagarle (p. ej. reembolso de casa).
local LEAVE_SAVE_DELAY = 1

local store: any
local profiles: { [Player]: any } = {}
local joinTimes: { [Player]: number } = {}
local storeReady = false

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

-- Arregla valores dañados sin perder nada que se pueda rescatar.
local function sanitize(player: Player, data: any)
	local cacao = tonumber(data.Cacao)
	if cacao == nil or cacao ~= cacao or cacao == math.huge or cacao == -math.huge then
		warn(`[DataService] Cacao inválido en el perfil de {player.UserId}: {data.Cacao}; se deja en 0`)
		cacao = 0
	end
	data.Cacao = math.max(0, math.floor(cacao :: number))

	local bank = tonumber(data.Bank)
	if bank == nil or bank ~= bank or bank == math.huge or bank == -math.huge then
		if data.Bank ~= nil then
			warn(`[DataService] Bank inválido en el perfil de {player.UserId}: {data.Bank}; se deja en 0`)
		end
		bank = 0
	end
	data.Bank = math.max(0, math.floor(bank :: number))

	if type(data.Passes) ~= "table" then
		data.Passes = {}
	end
	if type(data.Receipts) ~= "table" then
		data.Receipts = {}
	end
	if type(data.Purchases) ~= "table" then
		data.Purchases = {}
	end
end

local function onPlayerAdded(player: Player)
	if not storeReady then
		-- El guardado no arrancó (ver el error de DataService.Init en la
		-- consola). Sin perfil no se puede ganar ni gastar cacao.
		player:Kick(Strings.Get("DATA_LOAD_FAILED", nil, player))
		return
	end
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		player:Kick(Strings.Get("DATA_LOAD_FAILED", nil, player))
		return
	end

	-- Migraciones ANTES de Reconcile: un paso puede necesitar ver los
	-- campos viejos tal como estaban.
	local status, migrated, detail = DataMigrations.Run(profile.Data)
	if status ~= "ok" then
		-- "future": lo guardó un servidor con código más nuevo; este
		-- servidor viejo no lo debe tocar. "error": una migración falló.
		-- En los dos casos se cierra la sesión SIN cambiar los datos.
		warn(`[DataService] Perfil de {player.UserId} no se usa ({status}): {detail}`)
		profile:EndSession()
		player:Kick(Strings.Get(if status == "future" then "DATA_OLD_SERVER" else "DATA_LOAD_FAILED", nil, player))
		return
	end
	profile.Data = migrated

	profile:AddUserId(player.UserId) -- requisito de privacidad (GDPR)
	profile:Reconcile() -- agrega campos nuevos del TEMPLATE a perfiles viejos
	sanitize(player, profile.Data)
	-- Max (19-dic): lo ÚNICO que se guarda para siempre es el cacao (y su depósito
	-- en la Tesorería y las compras con Robux). Las materias del Calmécac ya no se
	-- conservan entre sesiones: cada entrada empieza en 0, como un personaje nuevo.
	profile.Data.Subjects = {}

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		joinTimes[player] = nil
		if player.Parent == Players then
			player:Kick(Strings.Get("DATA_SESSION_ENDED", nil, player))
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
	player:SetAttribute("Bank", profile.Data.Bank)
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
		joinTimes[player] = nil
	end
	-- Se espera un momento para que los demás servicios que escuchan
	-- PlayerRemoving (reembolsos, etc.) alcancen a sumar su cacao antes
	-- del último guardado. Si el servidor se cierra en ese momento,
	-- ProfileStore guarda todo en BindToClose de todas formas.
	task.delay(LEAVE_SAVE_DELAY, function()
		profile:EndSession()
	end)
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

-- Tesorería ------------------------------------------------------------------

function DataService.GetBank(player: Player): number
	local profile = profiles[player]
	return if profile then profile.Data.Bank else 0
end

-- Pasa cacao del bolsillo al banco. Devuelve cuánto se movió (0 si no se pudo).
-- Todo en un solo paso, sin esperas: o se mueve completo o no se mueve nada.
function DataService.Deposit(player: Player, amount: number): number
	local profile = profiles[player]
	local value = toAmount(amount)
	if not profile or not value then
		return 0
	end
	local room = Config.Economy.Bank.MaxBalance - profile.Data.Bank
	value = math.min(value, profile.Data.Cacao, room)
	if value <= 0 then
		return 0
	end
	profile.Data.Bank += value
	player:SetAttribute("Bank", profile.Data.Bank)
	setCacao(player, profile, profile.Data.Cacao - value, -value, "Tesoreria")
	return value
end

-- Pasa cacao del banco al bolsillo. Devuelve cuánto se movió (0 si no se pudo).
function DataService.Withdraw(player: Player, amount: number): number
	local profile = profiles[player]
	local value = toAmount(amount)
	if not profile or not value then
		return 0
	end
	value = math.min(value, profile.Data.Bank)
	if value <= 0 then
		return 0
	end
	profile.Data.Bank -= value
	player:SetAttribute("Bank", profile.Data.Bank)
	setCacao(player, profile, profile.Data.Cacao + value, value, "Tesoreria")
	return value
end

-- Gamepasses: quien decide es Roblox (UserOwnsGamePassAsync) a través de
-- PurchaseService. Esto queda para no romper código viejo.
function DataService.HasPass(player: Player, passName: string): boolean
	local PurchaseService = (require :: any)(script.Parent.PurchaseService)
	return PurchaseService.HasPass(player, passName)
end

-- Respaldo de gamepasses en el perfil. Solo lo usa PurchaseService
-- cuando Roblox no contesta (para no quitarle un pase a quien pagó).
function DataService.GetPassRecord(player: Player, passName: string): boolean?
	local profile = profiles[player]
	if not profile then
		return nil
	end
	return profile.Data.Passes[passName] == true
end

function DataService.SetPassRecord(player: Player, passName: string, owned: boolean)
	local profile = profiles[player]
	if profile then
		profile.Data.Passes[passName] = if owned then true else nil
	end
end

-- Espera el siguiente guardado, el fin de la sesión o SAVE_WAIT_TIMEOUT
-- segundos (lo que pase primero). Así una compra no se queda colgada si
-- DataStore falla y el jugador se va.
local SAVE_WAIT_TIMEOUT = 30
local function waitForSave(profile: any)
	local thread = coroutine.running()
	local woke = false
	local connections = {}
	local function wake()
		if woke then
			return
		end
		woke = true
		for _, connection in connections do
			connection:Disconnect()
		end
		task.spawn(thread)
	end
	table.insert(connections, profile.OnAfterSave:Connect(wake))
	table.insert(connections, profile.OnSessionEnd:Connect(wake))
	task.delay(SAVE_WAIT_TIMEOUT, wake)
	coroutine.yield()
end

-- Entrega UNA compra de producto con Robux (llamar solo desde
-- PurchaseService dentro de ProcessReceipt). Sigue la receta de
-- ProfileStore: si el PurchaseId ya está en Receipts no se entrega otra
-- vez; si no, se llama grant() y se anota el PurchaseId. Luego se espera
-- a que el guardado en DataStore confirme el PurchaseId; solo entonces se
-- devuelve PurchaseGranted. Si algo falla devuelve NotProcessedYet y
-- Roblox reintenta después (ni se pierde ni se cobra doble).
function DataService.ProcessPurchaseAsync(
	player: Player,
	purchaseId: string,
	productName: string,
	robux: number,
	grant: () -> boolean
): Enum.ProductPurchaseDecision
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = profile.Data

	if table.find(data.Receipts, purchaseId) == nil then
		local ok, result = pcall(grant)
		if not ok or result ~= true then
			warn(`[DataService] No se pudo entregar {productName} ({purchaseId}) a {player.UserId}: {result}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		while #data.Receipts >= RECEIPT_MEMORY do
			table.remove(data.Receipts, 1)
		end
		table.insert(data.Receipts, purchaseId)
		data.Purchases[productName] = (data.Purchases[productName] or 0) + 1
		if type(robux) == "number" and robux > 0 then
			data.Stats.RobuxSpent += robux
		end
	end

	local function isSaved(): boolean
		local saved = profile.LastSavedData
		local savedReceipts = saved and saved.Receipts
		return type(savedReceipts) == "table" and table.find(savedReceipts, purchaseId) ~= nil
	end

	if isSaved() then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	while profile:IsActive() do
		local before = profile.LastSavedData
		profile:Save()
		if profile.LastSavedData == before then
			waitForSave(profile)
		end
		if isSaved() then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	-- La sesión terminó sin confirmar el guardado. Si el último guardado
	-- sí incluyó el recibo, al reintentar Roblox lo encuentra en Receipts
	-- y no se entrega doble; si no, se entrega entonces.
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function DataService.IncrementStat(player: Player, statName: string, amount: number)
	local profile = profiles[player]
	if profile and type(profile.Data.Stats[statName]) == "number" then
		profile.Data.Stats[statName] += amount
	end
end

-- Valores simples del perfil que otros servicios guardan (no el cacao).
local SAVED_KEYS = { Wisdom = true, Gender = true, CrownStyle = true, SkinTone = true, Face = true, IntroSeen = true }

function DataService.GetSaved(player: Player, key: string): number?
	assert(SAVED_KEYS[key], `DataService: {key} no se puede leer con GetSaved`)
	local profile = profiles[player]
	local value = profile and profile.Data[key]
	return if type(value) == "number" then value else nil
end

-- Materias del Calmécac (CodicesService): puntos por materia, guardados con el perfil.
function DataService.GetSubject(player: Player, subjectId: string): number
	local profile = profiles[player]
	local subjects = profile and profile.Data.Subjects
	local value = if type(subjects) == "table" then subjects[subjectId] else nil
	return if type(value) == "number" then value else 0
end

function DataService.SetSubject(player: Player, subjectId: string, value: number)
	local profile = profiles[player]
	if profile and type(value) == "number" and value == value then
		if type(profile.Data.Subjects) ~= "table" then
			profile.Data.Subjects = {}
		end
		profile.Data.Subjects[subjectId] = value
	end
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
	-- Candados: si alguien rompe una regla de arriba, mejor no guardar
	-- nada (los jugadores no entran) que guardar encima de sus datos.
	for _, key in PROTECTED_KEYS do
		assert((TEMPLATE :: any)[key] ~= nil, `DataService: falta el campo protegido {key} en TEMPLATE (no se borra, se migra)`)
	end
	assert(
		TEMPLATE.Version == DataMigrations.CurrentVersion(),
		`DataService: TEMPLATE.Version ({TEMPLATE.Version}) debe ser {DataMigrations.CurrentVersion()} (1 + pasos de DataMigrations)`
	)
	local liveName = Config.Data.StoreName
	local studioName = Config.Data.StudioStoreName
	assert(type(liveName) == "string" and liveName ~= "", "DataService: falta Config.Data.StoreName")
	assert(studioName ~= liveName, "DataService: la tienda de Studio no puede ser la de los jugadores")

	-- Studio NUNCA usa la tienda de los jugadores reales. Si el lugar no
	-- tiene acceso a DataStores, ProfileStore usa una tienda de mentira
	-- en memoria (no se guarda nada).
	local storeName = if RunService:IsStudio() then studioName else liveName
	store = ProfileStore.New(storeName, TEMPLATE)
	storeReady = true

	ProfileStore.OnError:Connect(function(message, name, key)
		warn(`[DataService] Error de DataStore ({name}/{key}): {message}`)
	end)
	ProfileStore.OnOverwrite:Connect(function(name, key)
		warn(`[DataService] Datos inválidos sobrescritos en {name}/{key}`)
	end)
	ProfileStore.OnCriticalToggle:Connect(function(isCritical)
		if isCritical then
			warn("[DataService] Roblox DataStore está fallando seguido; los cambios se guardarán cuando se recupere")
		else
			print("[DataService] DataStore se recuperó")
		end
	end)
	print(`[DataService] Guardando en "{storeName}"{if RunService:IsStudio() then " (Studio, no son datos reales)" else ""}`)
end

function DataService.Start()
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
