--!strict
-- IntroService: la parte del servidor de la intro cinemática (Config/Intro).
--
--   * Al cargar el perfil decide la versión y la pone en el atributo
--     IntroVersion del Player: "Full" si nunca la ha visto (IntroSeen = 0 en
--     el perfil), "Short" si ya la vio, "Off" si la intro está apagada.
--     En Studio, Config.Intro.StudioVersion puede forzar una.
--   * Precarga para ese jugador las zonas por donde pasa la cámara (con
--     StreamingEnabled el cliente solo tiene lo que está cerca de su
--     personaje). Pone focos de streaming (AddReplicationFocus) en
--     Config.Intro.Full.Prefetch (o Short.Prefetch), espera el primero con
--     RequestStreamAroundAsync y avisa con el atributo IntroStreamed.
--     Los focos del vuelo se quitan al llegar al menú, al salir o a los 2
--     minutos; en el menú queda uno solo frente al Templo Mayor (Menu.Focus).
--   * RequestAction "Intro" del cliente:
--       { Step = "Funnel", Index = n }   pasó el paso n de la Full (métricas)
--       { Step = "Menu", Skipped, Slow, Seconds }  llegó al menú: IntroSeen = 1
--                   (Slow = el cliente cortó la intro solo por ir a pocos FPS)
--       { Step = "Done" }  entró al juego (Jugar): se quitan los focos
--   * Métricas (solo en el juego publicado; AnalyticsService no manda nada
--     desde Studio): embudo "Intro" con Loaded, los pasos de
--     Config.Intro.Full.FunnelSteps y Finished, y el evento IntroSkipFull / IntroSkipShort
--     con los segundos que se vieron antes de saltar.
--
-- IntroSeen es un campo nuevo del perfil (DataService lo agrega solo con
-- Reconcile). No cambia StoreName ni la clave, y nunca toca el cacao.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Settings = require(Shared.Config:WaitForChild("Intro"))
local DataService = require(script.Parent.DataService)
local Net = require(script.Parent.Parent.Util.Net)

local IntroService = {
	Priority = 95,
}

local FOCI_FOLDER = "_IntroFocos"
local FOCI_MAX_SECONDS = 120
local FIRST_STREAM_TIMEOUT = 8
local FUNNEL = "Intro"

type State = {
	Version: string,
	Session: string,
	Step: number, -- último paso del embudo que se contó
	Foci: { BasePart },
	Menu: boolean, -- ya llegó al menú (IntroSeen anotado)
	Done: boolean,
}

local states: { [Player]: State } = {}
local isStudio = RunService:IsStudio()

-- Métricas -----------------------------------------------------------------

local function funnel(player: Player, state: State, step: number, name: string)
	if isStudio or step <= state.Step then
		return
	end
	state.Step = step
	pcall(function()
		(AnalyticsService :: any):LogFunnelStepEvent(player, FUNNEL, state.Session, step, name)
	end)
end

local function customEvent(player: Player, name: string, value: number)
	if isStudio then
		return
	end
	pcall(function()
		(AnalyticsService :: any):LogCustomEvent(player, name, value)
	end)
end

-- Streaming ----------------------------------------------------------------

local function fociFolder(): Folder
	local folder = Workspace:FindFirstChild(FOCI_FOLDER)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = FOCI_FOLDER
	newFolder.Archivable = false
	newFolder.Parent = Workspace
	return newFolder
end

local function removeFoci(player: Player, state: State)
	for _, part in state.Foci do
		pcall(function()
			(player :: any):RemoveReplicationFocus(part)
		end)
		part:Destroy()
	end
	table.clear(state.Foci)
end

local function addFocus(player: Player, state: State, position: Vector3, name: string)
	local part = Instance.new("Part")
	part.Name = `Foco_{player.UserId}_{name}`
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	part.Parent = fociFolder()
	table.insert(state.Foci, part)
	pcall(function()
		(player :: any):AddReplicationFocus(part)
	end)
end

local function prefetch(player: Player, state: State)
	local points = if state.Version == "Full" then Settings.Full.Prefetch else Settings.Short.Prefetch
	for index, position in points do
		addFocus(player, state, position, tostring(index))
	end
	task.delay(FOCI_MAX_SECONDS, function()
		if states[player] == state and not state.Menu then
			removeFoci(player, state)
		end
	end)

	-- El primer punto (lo primero que ve la cámara) se espera completo; los
	-- demás se piden sin esperar (los focos siguen cargando alrededor).
	for index = 2, #points do
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(points[index], FIRST_STREAM_TIMEOUT)
			end)
		end)
	end
	if points[1] then
		pcall(function()
			player:RequestStreamAroundAsync(points[1], FIRST_STREAM_TIMEOUT)
		end)
	end
	if player.Parent == Players then
		player:SetAttribute("IntroStreamed", true)
	end
end

-- Jugadores ------------------------------------------------------------------

local function chooseVersion(seen: number): string
	if not Settings.Enabled then
		return "Off"
	end
	local forced = Settings.StudioVersion
	if isStudio and (forced == "Full" or forced == "Short" or forced == "Off") then
		return forced
	end
	return if seen >= 1 or not Settings.FullEnabled then "Short" else "Full"
end

local function onProfileLoaded(player: Player)
	local seen = DataService.GetSaved(player, "IntroSeen") or 0
	player:SetAttribute("IntroSeen", seen)
	local version = chooseVersion(seen)
	local state: State = {
		Version = version,
		Session = HttpService:GenerateGUID(false),
		Step = 0,
		Foci = {},
		Menu = false,
		Done = false,
	}
	states[player] = state
	player:SetAttribute("IntroVersion", version)
	if version == "Full" then
		funnel(player, state, 1, "Loaded")
	end
	if version == "Full" or version == "Short" then
		task.spawn(prefetch, player, state)
	end
end

local function onIntro(player: Player, data: any)
	local state = states[player]
	if not state or state.Done or type(data) ~= "table" then
		return
	end
	if data.Step == "Funnel" and state.Version == "Full" then
		local index = data.Index
		local steps = Settings.Full.FunnelSteps
		if type(index) == "number" and index % 1 == 0 and index >= 1 and index <= #steps then
			funnel(player, state, index + 1, steps[index].Name)
		end
	elseif data.Step == "Menu" and not state.Menu then
		state.Menu = true
		-- Los focos del vuelo ya no hacen falta; queda uno frente al templo
		-- mientras está el menú (que no se descargue el fondo).
		removeFoci(player, state)
		local menu = Settings.Menu
		addFocus(player, state, menu.Focus, "Menu")
		task.delay(menu.FocusSeconds, function()
			if states[player] == state then
				removeFoci(player, state)
			end
		end)
		local seconds = if type(data.Seconds) == "number" and data.Seconds == data.Seconds
			then math.clamp(data.Seconds, 0, 600)
			else 0
		if data.Skipped == true and data.Slow == true then
			-- Equipo muy lento: el cliente cortó la intro solo (Config.Intro.SlowFps).
			customEvent(player, "IntroSlowDevice", seconds)
		elseif data.Skipped == true then
			customEvent(player, `IntroSkip{state.Version}`, seconds)
		elseif state.Version == "Full" then
			funnel(player, state, #Settings.Full.FunnelSteps + 2, "Finished")
		end
		if (DataService.GetSaved(player, "IntroSeen") or 0) < 1 then
			DataService.SetSaved(player, "IntroSeen", 1)
			player:SetAttribute("IntroSeen", 1)
		end
	elseif data.Step == "Done" then
		state.Done = true
		removeFoci(player, state)
	end
end

-- Ciclo de vida -------------------------------------------------------------

function IntroService.Init()
	Net.OnAction("Intro", onIntro)
end

function IntroService.Start()
	DataService.ProfileLoaded:Connect(onProfileLoaded)
	-- Por si algún perfil cargó antes de conectar.
	for _, player in Players:GetPlayers() do
		if DataService.IsLoaded(player) and not states[player] then
			task.spawn(onProfileLoaded, player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		if state then
			removeFoci(player, state)
			states[player] = nil
		end
	end)
end

return IntroService
