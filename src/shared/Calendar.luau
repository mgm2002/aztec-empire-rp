--!strict
-- Calendario azteca del juego (idea de Max, 2026-12-08): en vez de fechas
-- normales, cada día y cada año tienen su nombre, como en el tonalpohualli
-- y la cuenta de 52 años. No es exacto al día real; es para darle misterio.
--
--   Día:  13 números x 20 signos. Avanza uno con cada ciclo de día y noche.
--         Ejemplo: "4 Ehécatl" (Viento).
--   Año:  13 números x 4 portadores (Tochtli, Ácatl, Técpatl, Calli).
--         Avanza cada Config.Time.SecondsPerYear y ese momento todos cumplen
--         años. El servidor empieza en 2 Ácatl, el año del Fuego Nuevo, y
--         cada 52 años se ata un nuevo ciclo.
--
--   Calendar.GetDayName()   --> "4 Ehécatl"
--   Calendar.GetDayMeaning()--> "Viento"
--   Calendar.GetYearName()  --> "2 Ácatl"
--   Calendar.Format()       --> "4 Ehécatl · Año 2 Ácatl"
--   Calendar.IsNewFireYear(year) --> true al empezar cada atadura de 52 años

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Clock = require(Shared.Clock)
local Strings = require(Shared.Strings)

local Calendar = {}

local DAY_SIGNS = 20
local YEAR_BEARERS = { 8, 13, 18, 3 } -- Tochtli, Ácatl, Técpatl, Calli (índices de los 20 signos)
local YEAR_OFFSET = 1 -- el año 0 del servidor es 2 Ácatl

local function signName(index: number): string
	return Strings.Get(string.format("CAL_SIGN_%02d", index))
end

local function signMeaning(index: number): string
	return Strings.Get(string.format("CAL_MEANING_%02d", index))
end

-- Número (1-13) y signo (1-20) del día N.
function Calendar.DayParts(day: number): (number, number)
	return day % 13 + 1, day % DAY_SIGNS + 1
end

-- Número (1-13) y signo (1-20) del año N.
function Calendar.YearParts(year: number): (number, number)
	local n = year + YEAR_OFFSET
	return n % 13 + 1, YEAR_BEARERS[n % 4 + 1]
end

function Calendar.GetDayName(day: number?): string
	local number, sign = Calendar.DayParts(day or Clock.GetDay())
	return Strings.Get("CAL_NAME", { number = number, sign = signName(sign) })
end

function Calendar.GetDayMeaning(day: number?): string
	local _, sign = Calendar.DayParts(day or Clock.GetDay())
	return signMeaning(sign)
end

function Calendar.GetYearName(year: number?): string
	local number, sign = Calendar.YearParts(year or Clock.GetYear())
	return Strings.Get("CAL_NAME", { number = number, sign = signName(sign) })
end

function Calendar.GetYearMeaning(year: number?): string
	local _, sign = Calendar.YearParts(year or Clock.GetYear())
	return signMeaning(sign)
end

function Calendar.Format(): string
	return Strings.Get("CAL_DATE", { day = Calendar.GetDayName(), year = Calendar.GetYearName() })
end

function Calendar.IsNewFireYear(year: number): boolean
	return year > 0 and year % Config.Time.YearsPerBundle == 0
end

return Calendar
