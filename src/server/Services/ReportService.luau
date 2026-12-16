--!strict
-- ReportService: recibe los reportes de fallas del botón "Reportar" del HUD
-- (ventana ReportController) y los guarda en un DataStore APARTE:
--   * juego publicado: "BugReports_v1"
--   * Studio:          "BugReports_Studio_v1"
-- NO toca la tienda de los jugadores (PlayerData_v1 / Player_<UserId>).
--
-- Cómo leer los reportes:
--   * Creator Hub > el juego > Data Stores > BugReports_v1 (una llave por reporte).
--   * En Studio, con el chat: /reportes (los de pruebas) o /reportes real (los
--     reales; hace falta que Studio tenga acceso a los servicios de API).
--
-- El texto solo lo lee el dueño del juego: nunca se muestra a otros jugadores.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(script.Parent.Parent.Util.Net)

local ReportService = {}

local LIVE_STORE = "BugReports_v1"
local STUDIO_STORE = "BugReports_Studio_v1"
local MIN_CHARS = 5
local MAX_CHARS = 600
local COOLDOWN = 20 -- segundos entre un reporte y otro del mismo jugador
local MAX_PER_SESSION = 10 -- reportes por jugador en cada visita
local SAVE_TRIES = 3

local lastSent: { [Player]: number } = {}
local sentCount: { [Player]: number } = {}
local store: DataStore? = nil

local function storeName(real: boolean?): string
	if RunService:IsStudio() and not real then
		return STUDIO_STORE
	end
	return LIVE_STORE
end

-- Texto limpio (sin caracteres de control, sin espacios de sobra) o nil si no sirve.
local function cleanText(raw: any): string?
	if type(raw) ~= "string" then
		return nil
	end
	local text = string.gsub(raw, "[%z\1-\8\11\12\14-\31\127]", "")
	text = string.match(text, "^%s*(.-)%s*$") or ""
	local length = utf8.len(text)
	if not length then
		return nil -- UTF-8 inválido
	end
	if length < MIN_CHARS then
		return nil
	end
	if length > MAX_CHARS then
		local cut = utf8.offset(text, MAX_CHARS + 1)
		if cut then
			text = string.sub(text, 1, cut - 1)
		end
	end
	return text
end

local function save(key: string, entry: { [string]: any })
	local target = store
	if not target then
		-- Pasa en Studio si el lugar no está publicado: el reporte solo queda en el Output.
		warn("[Reporte] Sin DataStore: el reporte NO se guardó (solo se imprimió arriba)")
		return
	end
	for attempt = 1, SAVE_TRIES do
		local ok, err = pcall(function()
			target:SetAsync(key, entry)
		end)
		if ok then
			return
		end
		warn(`[Reporte] No se pudo guardar el reporte (intento {attempt}/{SAVE_TRIES}): {err}`)
		if attempt < SAVE_TRIES then
			task.wait(4)
		end
	end
end

local function onReport(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	local text = cleanText((data :: any).text)
	if not text then
		Net.Fire(player, "Notify", "REPORT_TOO_SHORT")
		return
	end

	local now = os.clock()
	local last = lastSent[player]
	if last and now - last < COOLDOWN then
		Net.Fire(player, "Notify", "REPORT_WAIT", { seconds = math.ceil(COOLDOWN - (now - last)) })
		return
	end
	local count = sentCount[player] or 0
	if count >= MAX_PER_SESSION then
		Net.Fire(player, "Notify", "REPORT_LIMIT")
		return
	end
	lastSent[player] = now
	sentCount[player] = count + 1

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position: { [string]: number }? = nil
	if root and root:IsA("BasePart") then
		position = {
			x = math.floor(root.Position.X),
			y = math.floor(root.Position.Y),
			z = math.floor(root.Position.Z),
		}
	end

	local time = os.time()
	local entry = {
		time = time,
		date = os.date("!%Y-%m-%d %H:%M:%S", time) .. " UTC",
		userId = player.UserId,
		name = player.Name,
		role = if player.Team then player.Team.Name else "?",
		version = Config.Version,
		placeVersion = game.PlaceVersion,
		server = game.JobId,
		studio = RunService:IsStudio(),
		position = position,
		text = text,
	}
	-- La llave empieza con la hora para que salgan en orden.
	local key = string.format("%d_%d_%s", time, player.UserId, string.sub(HttpService:GenerateGUID(false), 1, 6))

	print(`[Reporte] {player.Name} ({entry.role}): {text}`)
	Net.Fire(player, "Notify", "REPORT_SENT")
	task.spawn(save, key, entry)
end

-- Studio: /reportes imprime los últimos 20 (de pruebas; "real" = los del juego publicado).
local function printReports(real: boolean)
	local name = storeName(real)
	local ok, err = pcall(function()
		local reports = DataStoreService:GetDataStore(name)
		local pages = reports:ListKeysAsync()
		local names: { string } = {}
		while true do
			for _, item in pages:GetCurrentPage() do
				table.insert(names, (item :: DataStoreKey).KeyName)
			end
			if pages.IsFinished or #names >= 400 then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
		table.sort(names)
		print(`[Reporte] {name}: {#names} reportes (se muestran los últimos 20)`)
		for index = math.max(1, #names - 19), #names do
			local value = reports:GetAsync(names[index])
			if type(value) == "table" then
				print(`[Reporte] {value.date} | {value.name} ({value.role}) | v{value.version} | {value.text}`)
			end
		end
	end)
	if not ok then
		warn(`[Reporte] No pude leer {name}: {err}`)
	end
end

function ReportService.Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(storeName())
	end)
	if ok then
		store = result
	else
		warn(`[Reporte] DataStore no disponible: {result}`)
	end
	Net.OnAction("Reporte", onReport)
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player] = nil
		sentCount[player] = nil
	end)
end

function ReportService.Start()
	if not RunService:IsStudio() then
		return
	end
	local function hook(player: Player)
		player.Chatted:Connect(function(message)
			local text = string.lower(message)
			if text == "/reportes" then
				task.spawn(printReports, false)
			elseif text == "/reportes real" then
				task.spawn(printReports, true)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return ReportService
