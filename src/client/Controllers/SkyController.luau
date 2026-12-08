--!strict
-- SkyController: mueve la hora y la luz del cielo en cada cliente.
--
--   * La hora sale de Shared.Clock (la misma para todos, sin saltos) y se
--     pone en Lighting.ClockTime. El HUD lee ClockTime para el reloj.
--   * La luz de cada momento del día sale de Config.Lighting (la define el
--     trabajo de iluminación). Mientras ese módulo no exista se usan los
--     10 momentos que tenía el script CicloDia del lugar.
--   * El clima (GameState.Weather, Config.Weather.Looks) se suma encima:
--     nubes, bruma, brillo, saturación y viento, con transición suave.
--
-- Formato de Config.Lighting:
--   return { Moments = {
--     { Hour = 6.4, Lighting = { Brightness = 1.8, Ambient = Color3... },
--       Atmosphere = { Density = 0.5, ... }, ColorCorrection = { ... },
--       Bloom = { ... }, SunRays = { ... } },
--     ... } }   (ordenados por Hour; números y Color3 se mezclan entre momentos)
--
-- Otros controladores usan:
--   SkyController.GetWeatherWeights()  --> { Lluvia = 0.7, Nublado = 0.3 }
--   SkyController.Flash()              --> relámpago

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Clock = require(Shared.Clock)

local Weather = Config.Weather

local SkyController = {}

type Values = { [string]: { [string]: any } }
type Moment = { Hour: number, [string]: any }

local UPDATE_EVERY = 1 / 20
local WIND_DIRECTION = Vector3.new(1, 0, 0.35).Unit
local FLASH_SECONDS = 0.12

local GROUP_CLASSES: { [string]: string } = {
	Atmosphere = "Atmosphere",
	ColorCorrection = "ColorCorrectionEffect",
	Bloom = "BloomEffect",
	SunRays = "SunRaysEffect",
}

-- Respaldo: los momentos del script CicloDia del lugar (luz dorada de Kole).
local C = Color3.fromRGB
local function moment(
	h: number,
	brightness: number,
	exposure: number,
	ambient: Color3,
	outdoor: Color3,
	top: Color3,
	bottom: Color3,
	atmColor: Color3,
	atmDecay: Color3,
	density: number,
	offset: number,
	glare: number,
	haze: number,
	saturation: number,
	tint: Color3
): Moment
	return {
		Hour = h,
		Lighting = {
			Brightness = brightness,
			ExposureCompensation = exposure,
			Ambient = ambient,
			OutdoorAmbient = outdoor,
			ColorShift_Top = top,
			ColorShift_Bottom = bottom,
		},
		Atmosphere = { Color = atmColor, Decay = atmDecay, Density = density, Offset = offset, Glare = glare, Haze = haze },
		ColorCorrection = { Saturation = saturation, TintColor = tint },
	}
end

local NIGHT = { 0.4, 0.0, C(16, 18, 28), C(58, 66, 96), C(110, 125, 170), C(10, 10, 16), C(26, 30, 44), C(10, 12, 20), 0.34, 0.1, 0, 0.5, -0.3, C(205, 215, 255) }
local DEFAULT_MOMENTS: { Moment } = {
	moment(0.0, table.unpack(NIGHT)),
	moment(4.8, table.unpack(NIGHT)),
	moment(5.6, 0.6, 0.0, C(24, 24, 34), C(72, 72, 98), C(150, 140, 180), C(20, 20, 28), C(70, 66, 84), C(26, 24, 34), 0.42, 0.2, 0, 1.4, -0.15, C(235, 230, 255)),
	moment(6.4, 1.8, 0.05, C(62, 50, 40), C(122, 98, 78), C(255, 188, 116), C(60, 48, 40), C(228, 188, 128), C(150, 110, 78), 0.5, 0.3, 1.0, 2.6, -0.04, C(255, 236, 220)),
	moment(8.5, 2.6, 0.05, C(64, 56, 48), C(124, 112, 98), C(255, 226, 184), C(66, 58, 50), C(206, 184, 150), C(128, 120, 106), 0.36, 0.22, 0.5, 1.6, -0.04, C(255, 236, 220)),
	moment(12.5, 3.0, 0.0, C(68, 64, 60), C(128, 124, 118), C(255, 244, 228), C(70, 66, 60), C(192, 190, 180), C(108, 118, 126), 0.28, 0.18, 0.2, 1.0, -0.04, C(255, 240, 228)),
	moment(16.9, 2.7, 0.08, C(64, 54, 46), C(132, 112, 98), C(255, 212, 158), C(72, 56, 46), C(222, 190, 142), C(156, 132, 112), 0.32, 0.2, 0.75, 2.0, -0.04, C(255, 236, 220)),
	moment(18.4, 1.6, 0.1, C(52, 40, 36), C(110, 84, 72), C(255, 158, 90), C(50, 38, 34), C(214, 146, 92), C(90, 64, 62), 0.4, 0.24, 1.2, 2.2, -0.04, C(255, 232, 214)),
	moment(19.6, 0.8, 0.0, C(32, 28, 36), C(72, 62, 82), C(170, 120, 130), C(26, 22, 28), C(86, 70, 80), C(34, 28, 38), 0.38, 0.16, 0.3, 1.2, -0.1, C(245, 230, 240)),
	moment(20.6, table.unpack(NIGHT)),
}

local moments: { Moment } = DEFAULT_MOMENTS
local weights: { [string]: number } = {}
local flashUntil = 0
local warnedProps: { [string]: boolean } = {}
local clouds: Clouds? = nil

-- Mezcla ---------------------------------------------------------------------

local function mix(a: any, b: any, t: number): any
	if typeof(a) == "Color3" and typeof(b) == "Color3" then
		return (a :: Color3):Lerp(b, t)
	elseif type(a) == "number" and type(b) == "number" then
		return a + (b - a) * t
	end
	return if t < 0.5 then a else b
end

local function valuesAt(hour: number): Values
	local count = #moments
	local a, b = moments[count], moments[1]
	local fromHour, toHour = a.Hour - 24, b.Hour
	for index = 1, count do
		local current = moments[index]
		local nextMoment = moments[index % count + 1]
		local nextHour = if index == count then nextMoment.Hour + 24 else nextMoment.Hour
		if hour >= current.Hour and hour < nextHour then
			a, b, fromHour, toHour = current, nextMoment, current.Hour, nextHour
			break
		end
	end
	local t = math.clamp((hour - fromHour) / math.max(0.001, toHour - fromHour), 0, 1)
	t = t * t * (3 - 2 * t)

	local result: Values = {}
	for group, props in a do
		if type(props) == "table" then
			local other = b[group]
			local out = {}
			for prop, value in props :: { [string]: any } do
				local target = if type(other) == "table" then other[prop] else nil
				out[prop] = if target ~= nil then mix(value, target, t) else value
			end
			result[group] = out
		end
	end
	return result
end

-- Clima encima de la luz de la hora.
local function applyWeather(values: Values, dt: number)
	local target = GameState.Get("Weather")
	if type(target) ~= "string" or not Weather.Looks[target] then
		target = "Despejado"
	end
	weights[target] = weights[target] or 0
	local step = dt / math.max(0.1, Weather.BlendSeconds)
	for state, weight in weights do
		local goal = if state == target then 1 else 0
		weight = if weight < goal then math.min(goal, weight + step) else math.max(goal, weight - step)
		weights[state] = if weight <= 0.001 and state ~= target then nil else weight
	end

	local brightness, density, haze, saturation, wind = 1, 0, 0, 0, 0
	local cover, cloudDensity = 0, 0
	local lightingValues = values.Lighting or {}
	local atmosphereValues = values.Atmosphere or {}
	local atmosphereColor: Color3? = atmosphereValues.Color
	local atmosphereDecay: Color3? = atmosphereValues.Decay

	for state, weight in weights do
		local look = Weather.Looks[state]
		if look then
			brightness += ((look.Brightness or 1) - 1) * weight
			density += (look.AtmosphereDensity or 0) * weight
			haze += (look.AtmosphereHaze or 0) * weight
			saturation += (look.Saturation or 0) * weight
			wind += (look.Wind or 0) * weight
			if look.Clouds then
				cover += look.Clouds.Cover * weight
				cloudDensity += look.Clouds.Density * weight
			end
			if look.AtmosphereTint then
				if atmosphereColor then
					atmosphereColor = atmosphereColor:Lerp(look.AtmosphereTint, weight * 0.7)
				end
				if atmosphereDecay then
					atmosphereDecay = atmosphereDecay:Lerp(look.AtmosphereTint, weight * 0.4)
				end
			end
		end
	end

	-- Relámpago: un destello corto.
	local flash = if os.clock() < flashUntil then 1 else 0

	if type(lightingValues.Brightness) == "number" then
		lightingValues.Brightness = lightingValues.Brightness * brightness + flash * 3
	end
	local ambientFactor = 1 + (brightness - 1) * 0.6 + flash * 0.8
	for _, prop in { "Ambient", "OutdoorAmbient" } do
		local color = lightingValues[prop]
		if typeof(color) == "Color3" then
			local c = color :: Color3
			lightingValues[prop] = Color3.new(
				math.clamp(c.R * ambientFactor, 0, 1),
				math.clamp(c.G * ambientFactor, 0, 1),
				math.clamp(c.B * ambientFactor, 0, 1)
			)
		end
	end
	values.Lighting = lightingValues

	if type(atmosphereValues.Density) == "number" then
		atmosphereValues.Density = math.clamp(atmosphereValues.Density + density, 0, 1)
	end
	if type(atmosphereValues.Haze) == "number" then
		atmosphereValues.Haze = math.clamp(atmosphereValues.Haze + haze, 0, 10)
	end
	atmosphereValues.Color = atmosphereColor
	atmosphereValues.Decay = atmosphereDecay
	values.Atmosphere = atmosphereValues

	local cc = values.ColorCorrection
	if cc and type(cc.Saturation) == "number" then
		cc.Saturation = math.clamp(cc.Saturation + saturation, -1, 1)
	end

	if clouds then
		clouds.Cover = math.clamp(cover, 0, 1)
		clouds.Density = math.clamp(cloudDensity, 0, 1)
	end
	Workspace.GlobalWind = WIND_DIRECTION * wind
end

local function setProp(instance: Instance, prop: string, value: any)
	local ok, err = pcall(function()
		(instance :: any)[prop] = value
	end)
	if not ok then
		local key = `{instance.ClassName}.{prop}`
		if not warnedProps[key] then
			warnedProps[key] = true
			warn(`[SkyController] No se pudo poner {key}: {err}`)
		end
	end
end

local function apply(values: Values)
	for group, props in values do
		local target: Instance? = nil
		if group == "Lighting" then
			target = Lighting
		elseif GROUP_CLASSES[group] then
			target = Lighting:FindFirstChildOfClass(GROUP_CLASSES[group])
		end
		if target then
			for prop, value in props do
				if value ~= nil then
					setProp(target, prop, value)
				end
			end
		end
	end
end

-- API ------------------------------------------------------------------------

function SkyController.GetWeatherWeights(): { [string]: number }
	return weights
end

function SkyController.Flash()
	flashUntil = os.clock() + FLASH_SECONDS
end

-- Ciclo de vida -------------------------------------------------------------

function SkyController.Init()
	local lightingModule = Shared.Config:FindFirstChild("Lighting")
	if lightingModule and lightingModule:IsA("ModuleScript") then
		local ok, result = pcall(require, lightingModule)
		if ok and type(result) == "table" and type((result :: any).Moments) == "table" and #(result :: any).Moments > 0 then
			moments = (result :: any).Moments
		else
			warn("[SkyController] Config.Lighting no tiene Moments; uso los momentos de respaldo")
		end
	end

	-- El script viejo del lugar movía la hora por su cuenta: se apaga aquí.
	local playerScripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	local old = playerScripts and playerScripts:FindFirstChild("CicloDiaCliente")
	if old and old:IsA("LocalScript") then
		old.Enabled = false
	end

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		Instance.new("Atmosphere").Parent = Lighting
	end
	local existing = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if existing then
		clouds = existing
	else
		local newClouds = Instance.new("Clouds")
		newClouds.Cover = 0.25
		newClouds.Density = 0.3
		newClouds.Parent = Workspace.Terrain
		clouds = newClouds
	end
end

function SkyController.Start()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < UPDATE_EVERY then
			return
		end
		local step = elapsed
		elapsed = 0
		local hours = Clock.GetHours()
		Lighting.ClockTime = hours
		local values = valuesAt(hours)
		applyWeather(values, step)
		apply(values)
	end)
end

return SkyController
