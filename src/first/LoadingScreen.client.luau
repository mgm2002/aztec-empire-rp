--!strict
-- Pantalla de carga propia (ReplicatedFirst > LoadingScreen).
--
-- Corre antes que todo lo demás: quita la pantalla de carga de Roblox y deja
-- la pantalla en negro solo hasta que arranca la cinemática (IntroController
-- pone el atributo Release = true en este ScreenGui con la cámara ya en el
-- primer cuadro). Abajo al centro hay una barra discreta de carga que se
-- queda encima de la cinemática mientras el juego sigue bajando cosas, y se
-- va sola cuando termina. Si algo falla, el negro se quita solo después de
-- SAFETY_SECONDS.
--
-- Nada de aquí recibe clics (no estorba al botón Saltar ni al menú).
--
-- Aquí todavía no existe ReplicatedStorage.Shared (ni Strings ni Theme):
-- por eso los textos y colores van escritos en este archivo. Idioma base:
-- inglés. TEXT_ES se usa cuando el jugador tiene idioma español y
-- SPANISH_ENABLED es true (mantener en el mismo valor que
-- Strings.SpanishEnabled en Shared/Strings.luau).

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SPANISH_ENABLED = false

local TEXT_EN = {
	Loading = "Loading the city",
}

local TEXT_ES = {
	Loading = "Cargando la ciudad",
}

local GOLD = Color3.fromRGB(232, 178, 62)
local TRACK = Color3.fromRGB(70, 62, 50)
local TEXT_DIM = Color3.fromRGB(206, 194, 168)
local BODY_FONT = Font.fromEnum(Enum.Font.GothamMedium)

local SAFETY_SECONDS = 45 -- si la intro nunca suelta el negro, se quita solo
local BAR_MAX_SECONDS = 90 -- la barra no se queda más que esto después de soltar
local FADE_SECONDS = 0.6

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TEXT = if SPANISH_ENABLED and string.lower(string.sub(player.LocaleId, 1, 2)) == "es" then TEXT_ES else TEXT_EN

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(className) :: any
	for name, value in props do
		instance[name] = value
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	return instance
end

-- Que nada de esta pantalla tape clics.
local function passThrough(object: GuiObject)
	object.Active = false
	pcall(function()
		(object :: any).Interactable = false
	end)
end

local fill = make("Frame", {
	Name = "Relleno",
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(0, 1),
}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })

local track = make("Frame", {
	Name = "Pista",
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = TRACK,
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	Position = UDim2.fromScale(0.5, 1),
	Size = UDim2.fromOffset(200, 3),
}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), fill })

local label = make("TextLabel", {
	Name = "Texto",
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	FontFace = BODY_FONT,
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.new(1, 0, 0, 18),
	Text = TEXT.Loading,
	TextColor3 = TEXT_DIM,
	TextSize = 13,
	TextStrokeTransparency = 0.6,
})

local bar = make("CanvasGroup", {
	Name = "Barra",
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.fromOffset(260, 30),
}, { label, track })

local background = make("Frame", {
	Name = "Fondo",
	BackgroundColor3 = Color3.new(0, 0, 0),
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
})

for _, object in { fill, track, label, bar, background } do
	passThrough(object)
end

local gui = make("ScreenGui", {
	Name = "IntroLoading",
	DisplayOrder = 100,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
}, { background, bar }) :: ScreenGui
pcall(function()
	(gui :: any).ScreenInsets = Enum.ScreenInsets.None
end)
gui.Parent = playerGui

ReplicatedFirst:RemoveDefaultLoadingScreen()

-- La barra aparece después de un momento (si todo carga al instante, ni se ve).
task.delay(0.4, function()
	if bar.Parent then
		TweenService:Create(bar, TweenInfo.new(0.5), { GroupTransparency = 0 }):Play()
	end
end)

-- Progreso -------------------------------------------------------------------

local released = false
local releasedAt = 0
local finished = false
local shown = 0
local maxQueue = 1
local completeSince: number? = nil

-- El servidor ya decidió la versión de la intro y terminó la precarga del mundo.
local function streamReady(): boolean
	local version = player:GetAttribute("IntroVersion")
	if version == nil then
		return false
	end
	return player:GetAttribute("IntroStreamed") == true or (version ~= "Full" and version ~= "Short")
end

local function finishBar()
	if finished then
		return
	end
	finished = true
	local tween = TweenService:Create(bar, TweenInfo.new(FADE_SECONDS), { GroupTransparency = 1 })
	tween:Play()
	task.delay(FADE_SECONDS + 0.1, function()
		bar.Visible = false
		if released then
			gui:Destroy()
		end
	end)
end

local barConnection: RBXScriptConnection
barConnection = RunService.RenderStepped:Connect(function(dt)
	if not gui.Parent then
		barConnection:Disconnect()
		return
	end
	local queue = ContentProvider.RequestQueueSize
	maxQueue = math.max(maxQueue, queue)
	local loaded = game:IsLoaded()
	local ready = streamReady()
	local goal = (if loaded then 0.25 else 0) + 0.5 * (1 - math.min(queue / maxQueue, 1)) + (if ready then 0.2 else 0)
	-- Todo cargado y la cola vacía un rato: la barra se llena.
	if loaded and ready and queue == 0 then
		completeSince = completeSince or os.clock()
	else
		completeSince = nil
	end
	local complete = completeSince ~= nil and os.clock() - (completeSince :: number) > 1.5
	if released and os.clock() - releasedAt > BAR_MAX_SECONDS then
		complete = true
	end
	goal = if complete then 1 else math.min(goal, 0.97)
	-- Nunca regresa; se acerca suave a la meta.
	shown = math.max(shown, shown + (goal - shown) * math.min(1, dt * 2.5))
	if complete and goal - shown < 0.01 then
		shown = 1
	end
	fill.Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1)
	if shown >= 1 and released and not finished then
		finishBar()
	end
end)

-- Soltar el negro ----------------------------------------------------------------

local function release()
	if released then
		return
	end
	released = true
	releasedAt = os.clock()
	TweenService:Create(background, TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
		BackgroundTransparency = 1,
	}):Play()
	task.delay(FADE_SECONDS + 0.05, function()
		background.Visible = false
		if finished and gui.Parent then
			gui:Destroy()
		end
	end)
end

gui:GetAttributeChangedSignal("Release"):Connect(function()
	if gui:GetAttribute("Release") == true then
		release()
	end
end)
if gui:GetAttribute("Release") == true then
	release()
end

task.delay(SAFETY_SECONDS, release)
