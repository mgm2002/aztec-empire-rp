--!strict
-- WeatherService: clima del Valle de México (ver Config.Weather).
--
-- Cada amanecer arma el plan del día por horas. En un día normal el clima es
-- variable (Config.Weather.Variable): cambia cada 1.5 a 4 horas al azar, de
-- despejado a medio nublado, a nublado, a llovizna... y sigue desde donde se
-- quedó el día anterior, así nunca da un salto. Con los dioses enojados el
-- día puede ser un castigo. El clima de cada momento queda en
-- GameState.Weather y los clientes lo dibujan (WeatherController).
--
--   WeatherService.GetWeather()          --> "Lluvia"
--   WeatherService.GetNeedRate("Thirst") --> 1.6 en sequía (lo usa LifeService)
--   WeatherService.ForceDay("Lluvia")    --> ese clima ya, luego sigue variable (pruebas)
--   WeatherService.ForceDay("Sequia")    --> castigo de todo el día (pruebas)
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

-- Castigos de los dioses (Terremoto usa el clima variable y suma sacudidas).
local function makeOmenPlan(kind: string): { Segment }
	if kind == "Sequia" then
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
	return { { From = 0, State = "Despejado" } }
end

local function clockBetween(clock: number, range: { number }): boolean
	return clock >= range[1] and clock < range[2]
end

-- Siguiente clima al azar según el de ahora, la hora y la humedad del día.
local function nextState(from: string, hour: number, wetness: number): string
	local variable = Weather.Variable
	local options = variable.Next[from] or variable.Next.Despejado
	local clock = (hour + DAY_START) % 24
	local afternoon = clockBetween(clock, variable.Afternoon)
	local weights: { [string]: number } = {}
	local any = false
	for name, weight in options do
		if variable.Wet[name] then
			weight *= wetness
			if afternoon then
				weight *= variable.Afternoon[3]
			end
		end
		local only = variable.OnlyBetween[name]
		if only and not clockBetween(clock, only) then
			weight = 0
		end
		if weight > 0 then
			weights[name] = weight
			any = true
		end
	end
	return if any then pickWeighted(weights) else "Despejado"
end

-- Plan variable desde la hora `from` (desde el amanecer) hasta el siguiente
-- amanecer, empezando con `first`.
local function makeVariablePlan(first: string, from: number): { Segment }
	local variable = Weather.Variable
	local wetness = between(variable.Wetness[1], variable.Wetness[2])
	local segments: { Segment } = {}
	if from > 0 then
		table.insert(segments, { From = 0, State = first })
	end
	local state, hour = first, from
	while hour < 24 do
		table.insert(segments, { From = hour, State = state })
		local range = if variable.Short[state] then variable.ShortHours else variable.Hours
		hour += between(range[1], range[2])
		state = nextState(state, hour, wetness)
	end
	return segments
end

local function chooseDay(): string
	local joy = GameState.Get("GodsJoy")
	if type(joy) == "number" and joy < Weather.OmenBelow and random:NextNumber() < Weather.OmenChance then
		return pickWeighted(Weather.Omens)
	end
	return "Variable"
end

local function sinceDawn(): number
	return (Clock.GetHours() - DAY_START) % 24
end

-- kind: "Variable", un castigo de Weather.Omens o un clima de Weather.Looks
-- (ese clima primero y luego variable). Con startNow el plan arranca ya.
local function setPlan(kind: string, startNow: boolean?)
	local now = sinceDawn()
	if Weather.Omens[kind] and kind ~= "Terremoto" then
		plan = makeOmenPlan(kind)
	else
		-- Sigue desde el clima de ahora (si venía de un castigo, despejado).
		local first = if Weather.Looks[kind] then kind
			elseif Weather.Variable.Next[current] then current
			else "Despejado"
		plan = makeVariablePlan(first, if startNow then now else 0)
	end
	quakes = {}
	if kind == "Terremoto" then
		local count = random:NextInteger(Weather.Quake.Count[1], Weather.Quake.Count[2])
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
	if kind ~= "Variable" and not Weather.Omens[kind] and not Weather.Looks[kind] then
		return false
	end
	planDay = Clock.GetDay()
	setPlan(kind, true)
	-- Para probar: que el castigo empiece ya, sin esperar su hora.
	if Weather.Omens[kind] and kind ~= "Terremoto" then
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
	-- Un servidor nuevo empieza despejado y de ahí el clima varía.
	planDay = Clock.GetDay()
	setPlan("Despejado", true)
	TimeService.NewDay:Connect(function()
		update()
	end)
	while true do
		update()
		task.wait(1)
	end
end

return WeatherService
