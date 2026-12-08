--!strict
-- FireService: todos los fuegos del mapa (antorchas, braseros, fogones, pebeteros).
--
-- Un fuego = un punto de interacción (Part con atributo Tipo = "fuego" y un
-- ProximityPrompt, etiqueta MuebleInteractivo) dentro del modelo del mueble.
-- Al arrancar, este servicio cambia Tipo a "fuego_auto" para que el script
-- SistemaMuebles del lugar ya no lo maneje, y se encarga de:
--   * [E] para encender o apagar; el aviso dice "Encender fuego" / "Apagar fuego".
--   * Ciclo automático: se prenden solos al oscurecer y se apagan al amanecer.
--   * Si un jugador apaga uno, se queda apagado (ignora el ciclo) hasta que
--     alguien lo vuelva a prender; entonces regresa al ciclo automático.
--   * Un mueble con atributo SiempreEncendido = true nunca se apaga solo.
--
-- La hora sale de Shared.Clock (ciclo día-noche) si existe; si no, de Lighting.ClockTime.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FireConfig = require(Shared.Config.Lighting).Fires

local TAG = "MuebleInteractivo"
local TYPE_OLD = "fuego"
local TYPE_NEW = "fuego_auto"
local SMOKE_LINGER = 6 -- segundos que sigue saliendo humo al apagar

type Unit = {
	point: BasePart,
	prompt: ProximityPrompt,
	root: Instance,
	connection: RBXScriptConnection,
}

local FireService = {}

local units: { [BasePart]: Unit } = {}
local lightsOn: boolean? = nil

local function getHours(): number
	local clock = Shared:FindFirstChild("Clock")
	if clock and clock:IsA("ModuleScript") then
		local ok, module = pcall(require, clock)
		if ok and type(module) == "table" and type((module :: any).GetHours) == "function" then
			local okHours, hours = pcall((module :: any).GetHours)
			if okHours and type(hours) == "number" then
				return hours % 24
			end
		end
	end
	return Lighting.ClockTime
end

local function isNightHour(hours: number): boolean
	return hours >= FireConfig.LightsOnHour or hours < FireConfig.LightsOffHour
end

local function promptOf(point: BasePart): ProximityPrompt?
	return point:FindFirstChildWhichIsA("ProximityPrompt", true)
end

-- Modelo que contiene las piezas del fuego (llama, brasa, luz, partículas).
local function rootOf(point: BasePart): Instance?
	if point:FindFirstChildOfClass("Fire") then
		return point
	end
	return point:FindFirstAncestorOfClass("Model")
end

local function isLit(unit: Unit): boolean
	return unit.point:GetAttribute("Apagado") ~= true
end

local function setLit(unit: Unit, lit: boolean)
	local point = unit.point
	for _, d in unit.root:GetDescendants() do
		if d:IsA("Fire") or d:IsA("Light") then
			(d :: any).Enabled = lit
		elseif d:IsA("ParticleEmitter") then
			if d.Name == "Humo" and not lit then
				task.delay(SMOKE_LINGER, function()
					if point:GetAttribute("Apagado") then
						d.Enabled = false
					end
				end)
			else
				d.Enabled = lit
			end
		elseif d:IsA("Smoke") then
			if lit then
				d.Enabled = true
			else
				task.delay(SMOKE_LINGER, function()
					if point:GetAttribute("Apagado") then
						d.Enabled = false
					end
				end)
			end
		elseif d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Fuego" then
			if d:GetAttribute("TranspOrig") == nil then
				d:SetAttribute("TranspOrig", d.Transparency)
			end
			d.Transparency = if lit then (d:GetAttribute("TranspOrig") :: number) else 1
		elseif d:IsA("BasePart") and d.Name == "Brasa" then
			-- encendida = brasa con brillo; apagada = carbón oscuro
			if d:GetAttribute("ColorOrig") == nil then
				d:SetAttribute("ColorOrig", d.Color)
				d:SetAttribute("MatOrig", d.Material.Name)
			end
			if lit then
				d.Material = (Enum.Material :: any)[d:GetAttribute("MatOrig") :: string]
				d.Color = d:GetAttribute("ColorOrig") :: Color3
			else
				d.Material = Enum.Material.Slate
				d.Color = Color3.fromRGB(40, 35, 32)
			end
		end
	end
	point:SetAttribute("Apagado", not lit)
	unit.prompt.ActionText = if lit then FireConfig.ActionOff else FireConfig.ActionOn
end

local function alwaysOn(unit: Unit): boolean
	local attr = FireConfig.AlwaysOnAttribute
	return unit.root:GetAttribute(attr) == true or unit.point:GetAttribute(attr) == true
end

local function onTriggered(unit: Unit)
	local lit = not isLit(unit)
	setLit(unit, lit)
	-- Apagado a mano: ignora el ciclo hasta que alguien lo prenda.
	unit.point:SetAttribute("ApagadoManual", if lit then nil else true)
end

local function register(instance: Instance)
	if not instance:IsA("BasePart") or units[instance] then
		return
	end
	local point = instance :: BasePart
	local kind = point:GetAttribute("Tipo")
	if kind ~= TYPE_OLD and kind ~= TYPE_NEW then
		return
	end
	if not point:IsDescendantOf(workspace) then
		return
	end
	local prompt = promptOf(point)
	local root = rootOf(point)
	if not prompt or not root then
		return
	end
	point:SetAttribute("Tipo", TYPE_NEW) -- SistemaMuebles ya no lo toca
	local unit: Unit = {
		point = point,
		prompt = prompt,
		root = root,
		connection = nil :: any,
	}
	unit.connection = prompt.Triggered:Connect(function()
		onTriggered(unit)
	end)
	units[point] = unit

	-- Estado inicial: el texto correcto y, si hay ciclo, según la hora.
	if FireConfig.AutoCycle and lightsOn ~= nil and not alwaysOn(unit) and point:GetAttribute("ApagadoManual") ~= true then
		setLit(unit, lightsOn)
	else
		setLit(unit, isLit(unit))
	end
end

local function unregister(instance: Instance)
	local unit = units[instance :: BasePart]
	if unit then
		unit.connection:Disconnect()
		units[instance :: BasePart] = nil
	end
end

local function applyCycle(on: boolean)
	lightsOn = on
	for _, unit in units do
		if alwaysOn(unit) then
			if not isLit(unit) and unit.point:GetAttribute("ApagadoManual") ~= true then
				setLit(unit, true)
			end
		elseif unit.point:GetAttribute("ApagadoManual") ~= true and isLit(unit) ~= on then
			setLit(unit, on)
		end
	end
end

-- Para otros servicios (p. ej. TimeService) y pruebas: FireService.SetNight(true)
function FireService.SetNight(on: boolean)
	applyCycle(on)
end

function FireService.Start()
	if FireConfig.AutoCycle then
		lightsOn = isNightHour(getHours())
	end
	for _, instance in CollectionService:GetTagged(TAG) do
		task.spawn(register, instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(register)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(unregister)

	if FireConfig.AutoCycle then
		applyCycle(lightsOn :: boolean)
		while true do
			task.wait(2)
			local night = isNightHour(getHours())
			if night ~= lightsOn then
				applyCycle(night)
			end
		end
	end
end

return FireService
