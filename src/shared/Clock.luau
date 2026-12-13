--!strict
-- Reloj del mundo, igual en el servidor y en todos los clientes.
--
-- El servidor guarda una sola vez en GameState.CycleOrigin la hora del
-- servidor en que empezó el reloj; cada quien calcula la hora a partir de
-- workspace:GetServerTimeNow(), así nadie ve saltos y no hay que mandar
-- la hora por la red.
--
--   Clock.GetHours()     --> 0 a 24 con decimales (14.5 = 2:30 de la tarde)
--   Clock.GetSunHours()  --> hora para Lighting.ClockTime: avanza por pasos
--                            (Config.Time.SunStepSeconds) para que las
--                            sombras no parpadeen; el reloj usa GetHours
--   Clock.IsNight()      --> true de 18:00 a 6:00
--   Clock.AreLightsOn()  --> true cuando las antorchas deben estar prendidas
--   Clock.GetDay()       --> número de día desde que abrió el servidor (cambia a las 5:00)
--   Clock.GetYear()      --> número de año del calendario (0, 1, 2...)
--   Clock.Format()       --> "14:30"
-- Los nombres aztecas del día y del año están en Shared.Calendar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)

local Time = Config.Time

local Clock = {}

-- Tramos del reloj (Config.Time.Segments): cada uno con su hora de inicio,
-- cuántas horas del juego cubre y cuántos segundos reales dura.
type Segment = { from: number, hours: number, seconds: number, start: number }

local segments: { Segment } = {}
local CYCLE = 0
for _, info in Time.Segments do
	local hours = (info.ToHour - info.FromHour) % 24
	if hours == 0 then
		hours = 24
	end
	table.insert(segments, { from = info.FromHour, hours = hours, seconds = info.Seconds, start = CYCLE })
	CYCLE += info.Seconds
end
local FIRST_HOUR = segments[1].from

-- Segundos que pasaron desde que empezó el reloj.
function Clock.GetElapsed(): number
	local origin = GameState.Get("CycleOrigin")
	if type(origin) ~= "number" or origin <= 0 then
		return 0
	end
	return math.max(0, Workspace:GetServerTimeNow() - origin)
end

-- Hora del día (0-24) para cierta cantidad de segundos desde el inicio.
-- El segundo 0 de cada día es el inicio del primer tramo.
function Clock.HoursAt(elapsed: number): number
	local t = elapsed % CYCLE
	for _, segment in segments do
		if t < segment.start + segment.seconds then
			return (segment.from + segment.hours * (t - segment.start) / segment.seconds) % 24
		end
	end
	return FIRST_HOUR
end

-- Segundos (desde el inicio de ese día del juego) en que el reloj marca
-- la hora dada. Sirve para mover el reloj (comando /hora de Studio).
function Clock.SecondsForHour(hours: number): number
	local sinceStart = (hours - FIRST_HOUR) % 24
	local covered = 0
	for _, segment in segments do
		if sinceStart < covered + segment.hours then
			return segment.start + (sinceStart - covered) / segment.hours * segment.seconds
		end
		covered += segment.hours
	end
	return 0
end

function Clock.GetHours(): number
	return Clock.HoursAt(Clock.GetElapsed())
end

-- Hora del sol (Lighting.ClockTime) para cierta cantidad de segundos.
-- El sol se queda en la hora del inicio de cada paso y, en los últimos
-- SunGlideSeconds del paso, se desliza suave hasta la hora del siguiente.
-- Todos calculan lo mismo porque sale del mismo CycleOrigin.
local SUN_STEP = math.max(Time.SunStepSeconds or 0, 0)
local SUN_GLIDE = math.clamp(Time.SunGlideSeconds or 0, 0, SUN_STEP)

function Clock.SunHoursAt(elapsed: number): number
	if SUN_STEP <= 0 then
		return Clock.HoursAt(elapsed)
	end
	local stepStart = math.floor(elapsed / SUN_STEP) * SUN_STEP
	local from = Clock.HoursAt(stepStart)
	local intoStep = elapsed - stepStart
	local glideStart = SUN_STEP - SUN_GLIDE
	if SUN_GLIDE <= 0 or intoStep < glideStart then
		return from
	end
	local to = Clock.HoursAt(stepStart + SUN_STEP)
	local t = (intoStep - glideStart) / SUN_GLIDE
	t = t * t * (3 - 2 * t) -- arranca y frena suave
	local delta = (to - from) % 24
	return (from + delta * t) % 24
end

function Clock.GetSunHours(): number
	return Clock.SunHoursAt(Clock.GetElapsed())
end

function Clock.IsNightAt(hours: number): boolean
	return hours >= Time.NightStartHour or hours < Time.DayStartHour
end

function Clock.IsNight(): boolean
	return Clock.IsNightAt(Clock.GetHours())
end

function Clock.AreLightsOnAt(hours: number): boolean
	return hours >= Time.LightsOnHour or hours < Time.LightsOffHour
end

function Clock.AreLightsOn(): boolean
	return Clock.AreLightsOnAt(Clock.GetHours())
end

-- Día número N desde que abrió el servidor (cambia al amanecer).
function Clock.GetDay(): number
	return math.floor(Clock.GetElapsed() / CYCLE)
end

-- Año número N del calendario (cambia cada Config.Time.SecondsPerYear).
function Clock.GetYear(): number
	return math.floor(Clock.GetElapsed() / Time.SecondsPerYear)
end

function Clock.Format(hours: number?): string
	local h = hours or Clock.GetHours()
	local whole = math.floor(h)
	local minutes = math.floor((h - whole) * 60)
	return string.format("%d:%02d", whole, minutes)
end

Clock.CycleSeconds = CYCLE

return Clock
