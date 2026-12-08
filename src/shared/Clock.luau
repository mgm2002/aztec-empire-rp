--!strict
-- Reloj del mundo, igual en el servidor y en todos los clientes.
--
-- El servidor guarda una sola vez en GameState.CycleOrigin la hora del
-- servidor en que empezó el reloj; cada quien calcula la hora a partir de
-- workspace:GetServerTimeNow(), así nadie ve saltos y no hay que mandar
-- la hora por la red.
--
--   Clock.GetHours()     --> 0 a 24 con decimales (14.5 = 2:30 de la tarde)
--   Clock.IsNight()      --> true de 18:00 a 6:00
--   Clock.AreLightsOn()  --> true cuando las antorchas deben estar prendidas
--   Clock.GetDay()       --> número de día desde que abrió el servidor (0, 1, 2...)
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

local CYCLE = Time.DaySeconds + Time.NightSeconds
local DAY_HOURS = Time.NightStartHour - Time.DayStartHour -- 12
local NIGHT_HOURS = 24 - DAY_HOURS -- 12

-- Segundos que pasaron desde que empezó el reloj.
function Clock.GetElapsed(): number
	local origin = GameState.Get("CycleOrigin")
	if type(origin) ~= "number" or origin <= 0 then
		return 0
	end
	return math.max(0, Workspace:GetServerTimeNow() - origin)
end

-- Hora del día (0-24) para cierta cantidad de segundos desde el inicio.
-- El segundo 0 del ciclo es el amanecer (DayStartHour).
function Clock.HoursAt(elapsed: number): number
	local t = elapsed % CYCLE
	local hours
	if t < Time.DaySeconds then
		hours = Time.DayStartHour + DAY_HOURS * t / Time.DaySeconds
	else
		hours = Time.NightStartHour + NIGHT_HOURS * (t - Time.DaySeconds) / Time.NightSeconds
	end
	return hours % 24
end

-- Segundos (desde el inicio del ciclo de ese día) en que el reloj marca
-- la hora dada. Sirve para mover el reloj (comando /hora de Studio).
function Clock.SecondsForHour(hours: number): number
	local sinceDawn = (hours - Time.DayStartHour) % 24
	if sinceDawn < DAY_HOURS then
		return sinceDawn / DAY_HOURS * Time.DaySeconds
	end
	return Time.DaySeconds + (sinceDawn - DAY_HOURS) / NIGHT_HOURS * Time.NightSeconds
end

function Clock.GetHours(): number
	return Clock.HoursAt(Clock.GetElapsed())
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
