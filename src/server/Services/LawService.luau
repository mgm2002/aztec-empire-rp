--!strict
-- LawService: las leyes del Imperio (Max, 14-dic).
--
-- * Las leyes están en Config.Laws; todas son interruptores y su valor
--   vive en GameState ("Law_<Id>"). Se leen con Shared.LawState.
-- * Solo el Emperador las cambia (RequestAction "Ley": { id, value }), una
--   cada Config.Laws.ChangeCooldown segundos. La espera cuenta por servidor:
--   si cambia el Emperador, sigue corriendo.
-- * Las leyes con candado (Live = false) no se pueden cambiar todavía.
-- * No se guardan: cada servidor empieza con los valores de Default y las
--   leyes se quedan cuando cambia el Emperador.
-- * Fase 2 (Consejo): LawService.Apply es el punto por donde pasará toda
--   votación aprobada; el modo de gobierno decidirá si el pedido del Emperador
--   se aplica al instante o pasa a votación.
--
-- * El tributo de las ventas (10 a 30 %, Config.Economy.Tax.Steps) también es una
--   ley (Maxi, 17-dic): RequestAction "Tributo" { percent = 20 }. Comparte la
--   espera de las demás leyes.
--
-- API para otros sistemas:
--   LawService.IsOn("TributeNobles")    --> true / false
--   LawService.SecondsLeft()            --> segundos para el próximo cambio
--   LawService.Apply(id, value)         (sin revisar quién lo pide; votaciones y pruebas)

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local LawState = require(Shared.LawState)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local EconomyService = require(script.Parent.EconomyService)

local Laws = Config.Laws

local LawService = {
	Priority = 96,
}

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function formatTime(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

function LawService.IsOn(id: string): boolean
	return LawState.IsOn(id)
end

function LawService.SecondsLeft(): number
	local nextAt = GameState.Get("LawsNextChange")
	local at = if type(nextAt) == "number" then nextAt else 0
	return math.max(0, at - Workspace:GetServerTimeNow())
end

-- Cambia una ley y arranca la espera para el siguiente cambio.
function LawService.Apply(id: string, value: boolean): boolean
	local law = Laws.ById[id]
	if not law then
		return false
	end
	GameState.Set(Laws.Attribute(id), value)
	GameState.Set("LawsNextChange", Workspace:GetServerTimeNow() + Laws.ChangeCooldown)
	Net.FireAll("Notify", if value then "LAW_CHANGED_ON" else "LAW_CHANGED_OFF", { law = Strings.Ref(law.Key) })
	return true
end

-- Cambia el tributo de las ventas y arranca la espera para el siguiente cambio.
function LawService.ApplyTax(rate: number): boolean
	if type(rate) ~= "number" or rate ~= rate then
		return false
	end
	EconomyService.SetTax(rate)
	GameState.Set("LawsNextChange", Workspace:GetServerTimeNow() + Laws.ChangeCooldown)
	return true
end

-- Porcentaje pedido -> tasa (0.10 a 0.30) si es uno de los valores permitidos.
local function allowedRate(percent: any): number?
	if type(percent) ~= "number" or percent ~= percent then
		return nil
	end
	for _, step in Config.Economy.Tax.Steps do
		if math.abs(step * 100 - percent) < 0.01 then
			return step
		end
	end
	return nil
end

local function onTax(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	if EconomyService.GetEmperor() ~= player then
		notify(player, "LAW_NOT_EMPEROR")
		return
	end
	EconomyService.EmperorActive:Fire(player)
	local rate = allowedRate(data.percent)
	if not rate or math.abs(GameState.Get("Tax") - rate) < 0.001 then
		return
	end
	local left = LawService.SecondsLeft()
	if left > 0 then
		notify(player, "LAW_WAIT", { time = formatTime(left) })
		return
	end
	LawService.ApplyTax(rate)
end

local function onLaw(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	if EconomyService.GetEmperor() ~= player then
		notify(player, "LAW_NOT_EMPEROR")
		return
	end
	EconomyService.EmperorActive:Fire(player)
	local id, value = data.id, data.value
	if type(id) ~= "string" or type(value) ~= "boolean" then
		return
	end
	local law = Laws.ById[id]
	if not law then
		return
	end
	if not law.Live then
		notify(player, "LAW_LOCKED_NOTE")
		return
	end
	if LawState.IsOn(id) == value then
		return
	end
	local left = LawService.SecondsLeft()
	if left > 0 then
		notify(player, "LAW_WAIT", { time = formatTime(left) })
		return
	end
	LawService.Apply(id, value)
end

function LawService.Start()
	Net.OnAction("Ley", onLaw)
	Net.OnAction("Tributo", onTax)
end

return LawService
