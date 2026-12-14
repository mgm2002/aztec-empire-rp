--!strict
-- TimeService: reloj del mundo y calendario azteca (ver Config.Time).
--
-- Al arrancar guarda en GameState.CycleOrigin el momento en que empezó el
-- reloj; con eso el servidor y cada cliente calculan la misma hora
-- (Shared.Clock). Los clientes mueven Lighting.ClockTime cada cuadro
-- (SkyController); aquí se mueve una vez por segundo para los
-- scripts del servidor.
--
-- Señales del servidor (Shared.Util.Signal):
--   TimeService.LightsChanged(on: boolean)  antorchas: true al oscurecer, false al amanecer
--   TimeService.NightChanged(isNight: boolean)
--   TimeService.NewDay(day: number)         cada amanecer
--   TimeService.NewYear(year: number)       cada Config.Time.SecondsPerYear (todos cumplen años)
--
-- Reemplaza a los scripts CicloDia y CicloDiaCliente del lugar: si siguen
-- ahí se apagan solos al arrancar (y se avisa en la consola para borrarlos).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Clock = require(Shared.Clock)
local Calendar = require(Shared.Calendar)
local Signal = require(Shared.Util.Signal)
local Net = require(script.Parent.Parent.Util.Net)

local Time = Config.Time

local TimeService = {
	Priority = 5,
	LightsChanged = Signal.new(),
	NightChanged = Signal.new(),
	NewDay = Signal.new(),
	NewYear = Signal.new(),
}

local lastLights: boolean? = nil
local lastNight: boolean? = nil
local lastDay = -1
local lastYear = -1

-- Vuelve a leer día y año sin disparar señales (después de mover el reloj a mano).
local function resync()
	lastDay = Clock.GetDay()
	lastYear = Clock.GetYear()
end

local function setOrigin(origin: number)
	GameState.Set("CycleOrigin", origin)
end

local function disableOldCycleScript()
	local old = ServerScriptService:FindFirstChild("CicloDia")
	if old and old:IsA("Script") and old.Enabled then
		old.Enabled = false
		warn("[TimeService] Apagué el script CicloDia del lugar: ahora el reloj es TimeService. Puedes borrarlo en Studio.")
	end
	-- El script viejo dejaba el reloj fijo con este atributo.
	if Lighting:GetAttribute("CicloActivo") ~= nil then
		Lighting:SetAttribute("CicloActivo", false)
	end
end

local function tick()
	local hours = Clock.GetHours()
	-- Igual que en los clientes (SkyController): el sol va por pasos.
	Lighting.ClockTime = Clock.GetSunHours()

	local lights = Clock.AreLightsOnAt(hours)
	if lights ~= lastLights then
		lastLights = lights
		TimeService.LightsChanged:Fire(lights)
	end

	local night = Clock.IsNightAt(hours)
	if night ~= lastNight then
		lastNight = night
		TimeService.NightChanged:Fire(night)
	end

	local day = Clock.GetDay()
	if day > lastDay then
		lastDay = day
		TimeService.NewDay:Fire(day)
	end

	local year = Clock.GetYear()
	while year > lastYear do
		lastYear += 1
		TimeService.NewYear:Fire(lastYear)
		if Calendar.IsNewFireYear(lastYear) then
			Net.FireAll("Notify", "NEW_FIRE")
		end
	end
end

-- API ------------------------------------------------------------------------

TimeService.GetHours = Clock.GetHours
TimeService.IsNight = Clock.IsNight
TimeService.AreLightsOn = Clock.AreLightsOn

-- Mueve el reloj a cierta hora del mismo día (para probar). No hace cumplir
-- años ni cambia de día.
function TimeService.SetHour(hours: number)
	local now = Workspace:GetServerTimeNow()
	local day = Clock.GetDay()
	setOrigin(now - (day * Clock.CycleSeconds + Clock.SecondsForHour(hours)))
	resync()
	tick()
end

-- Adelanta el reloj al siguiente año: todos cumplen un año (para probar).
function TimeService.AdvanceYear()
	local elapsed = Clock.GetElapsed()
	local remaining = Time.SecondsPerYear - (elapsed % Time.SecondsPerYear)
	setOrigin(GameState.Get("CycleOrigin") - remaining - 0.05)
	tick()
end

-- Ciclo de vida -------------------------------------------------------------

function TimeService.Init()
	-- El servidor arranca a media mañana (Config.Time.ServerStartHour).
	setOrigin(Workspace:GetServerTimeNow() - Clock.SecondsForHour(Time.ServerStartHour))
	resync()
end

function TimeService.Start()
	disableOldCycleScript()
	lastLights = Clock.AreLightsOn()
	lastNight = Clock.IsNight()
	while true do
		tick()
		task.wait(1)
	end
end

return TimeService
