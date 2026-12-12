--!strict
-- WeatherService: clima del Valle de México (ver Config.Weather).
--
-- Cada amanecer elige el tipo de día y arma un plan por horas, por ejemplo
-- un día de lluvia: despejado en la mañana, nubes al mediodía, aguacero en
-- la tarde y cielo limpio en la noche. El clima de cada momento queda en
-- GameState.Weather y los clientes lo dibujan (WeatherController).
--
--   WeatherService.GetWeather()          --> "Lluvia"
--   WeatherService.GetNeedRate("Thirst") --> 1.6 en sequía (lo usa LifeService)
--   WeatherService.ForceDay("Sequia")    --> cambia el plan del día (pruebas)
--   WeatherService.Quake()               --> una sacudida ahora (pruebas)
--
-- Con la Felicidad de los Dioses (GameState.GodsJoy) baja llegan los
-- castigos: sequía, inundación, terremoto o eclipse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Clock = require(Shared.Clock)
local Signal = require(Shared.Util.Signal)
local Net = require(script.Parent.Parent.Util.Net)
local TimeService = require(script.Parent.TimeService)

local Weather = Config.Weather
local DAY_START = Config.Time.Segments[1].FromHour -- el día del juego empieza a las 5:00

local WeatherService = {
	Priority = 20,
	WeatherChanged = Signal.new(), -- (nuevo: string, anterior: string)
}

-- Un tramo del plan: desde cierta hora (contada desde el amanecer, 0 a 24)
-- rige un clima.
type Segment = { From: number, State: string }

-- Aviso que sale al empezar cada clima especial (los normales no avisan).
local NOTICES: { [string]: string } = {
	Tormenta = "WEATHER_TORMENTA",
	Neblina = "WEATHER_NEBLINA",
	Tolvanera = "WEATHER_TOLVANERA",
	Granizo = "WEATHER_GRANIZO",
	Nieve = "WEATHER_NIEVE",
	Sequia = "WEATHER_SEQUIA",
	Inundacion = "WEATHER_INUNDACION",
	Eclipse = "WEATHER_ECLIPSE",
}

local plan: { Segment } = { { From = 0, State = "Despejado" } }
local quakes: { number } = {} -- horas (desde el amanecer) de cada sacudida pendiente
local planDay = -1
local current = "Despejado"
local random = Random.new()

local function between(a: number, b: number): number
	return a + random:NextNumber() * (b - a)
end

local function pickWeighted(weights: { [string]: number }): string
	local total = 0
	for _, weight in weights do
		total += weight
	end
	local roll = random:NextNumber() * total
	local last = ""
	for name, weight in weights do
		last = name
		roll -= weight
		if roll <= 0 then
			return name
		end
	end
	return last
end

-- Horas del plan: 0 = inicio del día (5:00), 7 = mediodía, 13 = anochecer (18:00).
local function makePlan(kind: string): { Segment }
	if kind == "Lluvia" or kind == "Tormenta" then
		local start = between(7, 9.5) -- aguacero entre las 12:00 y las 14:30
		local finish = start + between(2, 3.5)
		return {
			{ From = 0, State = "Despejado" },
			{ From = start - 1.5, State = "Nublado" },
			{ From = start, State = kind },
			{ From = finish, State = "Nublado" },
			{ From = math.max(finish + 1.5, 15), State = "Despejado" },
		}
	elseif kind == "Neblina" then
		return {
			{ From = 0, State = "Neblina" },
			{ From = between(3, 4.5), State = "Despejado" },
		}
	elseif kind == "Granizo" then
		local start = between(7, 9)
		return {
			{ From = 0, State = "Despejado" },
			{ From = start - 1.5, State = "Nublado" },
			{ From = start, State = "Granizo" },
			{ From = start + between(0.6, 1), State = "Lluvia" },
			{ From = start + 2.2, State = "Nublado" },
			{ From = 15, State = "Despejado" },
		}
	elseif kind == "Nieve" then
		return {
			{ From = 0, State = "Nublado" },
			{ From = 0.5, State = "Nieve" },
			{ From = between(3, 4.5), State = "Nublado" },
			{ From = 8, State = "Despejado" },
		}
	elseif kind == "Tolvanera" then
		local start = between(6, 8)
		return {
			{ From = 0, State = "Despejado" },
			{ From = start, State = "Tolvanera" },
			{ From = start + between(1.5, 2.5), State = "Despejado" },
		}
	elseif kind == "Sequia" then
		return { { From = 0, State = "Sequia" } }
	elseif kind == "Inundacion" then
		return {
			{ From = 0, State = "Nublado" },
			{ From = 1, State = "Inundacion" },
		}
	elseif kind == "Eclipse" then
		return {
			{ From = 0, State = "Despejado" },
			{ From = 7, State = "Eclipse" }, -- a mediodía
			{ From = 8.2, State = "Despejado" },
		}
	end
	return { { From = 0, State = "Despejado" } } -- "Despejado" y "Terremoto"
end

local function chooseDay(): string
	local joy = GameState.Get("GodsJoy")
	if type(joy) == "number" and joy < Weather.OmenBelow and random:NextNumber() < Weather.OmenChance then
		return pickWeighted(Weather.Omens)
	end
	if random:NextNumber() < Weather.RareChance then
		return pickWeighted(Weather.Rare)
	end
	return if random:NextNumber() < Weather.RainDayChance then "Lluvia" else "Despejado"
end

local function sinceDawn(): number
	return (Clock.GetHours() - DAY_START) % 24
end

local function setPlan(kind: string)
	plan = makePlan(kind)
	quakes = {}
	if kind == "Terremoto" then
		local count = random:NextInteger(Weather.Quake.Count[1], Weather.Quake.Count[2])
		local now = sinceDawn()
		for _ = 1, count do
			table.insert(quakes, between(math.min(now + 0.5, 12), 13)) -- de día
		end
	end
	GameState.Set("WeatherDay", kind)
end

local function stateAt(hour: number): string
	local state = plan[1].State
	for _, segment in plan do
		if hour >= segment.From then
			state = segment.State
		end
	end
	return state
end

local function setWeather(state: string)
	if state == current then
		return
	end
	local previous = current
	current = state
	GameState.Set("Weather", state)
	WeatherService.WeatherChanged:Fire(state, previous)
	local notice = NOTICES[state]
	if notice then
		Net.FireAll("Notify", notice)
	end
end

local function update()
	local day = Clock.GetDay()
	if day ~= planDay then
		planDay = day
		setPlan(chooseDay())
	end
	local hour = sinceDawn()
	setWeather(stateAt(hour))
	for index = #quakes, 1, -1 do
		if hour >= quakes[index] then
			table.remove(quakes, index)
			WeatherService.Quake()
		end
	end
end

-- API ------------------------------------------------------------------------

function WeatherService.GetWeather(): string
	return current
end

function WeatherService.GetNeedRate(stat: string): number
	local rates = Weather.NeedRates[current]
	return if rates and rates[stat] then rates[stat] else 1
end

function WeatherService.ForceDay(kind: string): boolean
	if kind ~= "Despejado" and kind ~= "Lluvia" and kind ~= "Terremoto" and not Weather.Looks[kind] then
		return false
	end
	planDay = Clock.GetDay()
	setPlan(kind)
	-- Para probar: que el clima empiece ya, sin esperar su hora.
	if kind ~= "Terremoto" and kind ~= "Despejado" then
		-- Se recorre el plan para que ese clima empiece ahora y dure lo mismo.
		local hour = sinceDawn()
		local first: number? = nil
		for index, segment in plan do
			if segment.State == kind then
				first = index
				break
			end
		end
		if first then
			local delta = hour - plan[first].From
			for index = first, #plan do
				plan[index].From += delta
			end
		else
			plan = { { From = 0, State = kind } }
		end
	end
	update()
	return true
end

function WeatherService.Quake()
	if GameState.Get("Quake") then
		return
	end
	GameState.Set("Quake", true)
	Net.FireAll("Notify", "WEATHER_TERREMOTO")
	task.delay(Weather.Quake.Seconds, function()
		GameState.Set("Quake", false)
	end)
end

-- Ciclo de vida -------------------------------------------------------------

function WeatherService.Start()
	-- El primer día de un servidor nuevo siempre es tranquilo.
	planDay = Clock.GetDay()
	setPlan("Despejado")
	TimeService.NewDay:Connect(function()
		update()
	end)
	while true do
		update()
		task.wait(1)
	end
end

return WeatherService
