--!strict
-- EconomyService: salario, tributo e índice de precios (ver Config.Economy).
--
-- Reglas de Max:
--   * Cada 30 s el Emperador paga el salario (0 a 100 cacao) de su bolsillo
--     a todos, menos a sí mismo y a los presos (Criminals).
--   * Si no le alcanza, paga a quien pueda; los demás reciben un aviso.
--   * Sin Emperador (no debería pasar), el tesoro del imperio paga el
--     salario normal y el salario y el tributo vuelven a sus valores normales.
--   * Solo el Emperador cambia el salario (remote EmperorCommand: "SetWage",
--     número). El servidor revisa el número antes de aceptarlo.
--   * El tributo de las ventas es una LEY (Maxi, 17-dic): de 10 a 30 %, lo
--     cambia el Emperador en la pestaña Leyes con la misma espera de las demás
--     leyes (LawService, acción "Tributo"). EmperorCommand "SetTax" ya no existe.
--
-- API para otros sistemas:
--   EconomyService.ApplyTax(vendedor, 100)  --> 90, 10 (lo que recibe y el tributo,
--                                               que ya se le dio al Emperador).
--                                               Las leyes de tributo (Config.Laws)
--                                               pueden exentar al rol del vendedor:
--                                               entonces devuelve 100, 0.
--   EconomyService.Price(150)               --> precio con la inflación actual
--   EconomyService.GetEmperor()             --> Player o nil
--   EconomyService.SetWage(5) / SetTax(0.2) (sin revisar quién lo pide; pruebas)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local LawState = require(Shared.LawState)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)

local Economy = Config.Economy
local Signal = require(Shared.Util.Signal)

local EconomyService = {
	Priority = 40,
	-- Se dispara cuando el Emperador usa su panel (cuenta como actividad).
	EmperorActive = Signal.new(),
}

-- Tributo cobrado por el Emperador: { tiempo, cantidad } de los últimos minutos.
local tributeLog: { { at: number, amount: number } } = {}

local EMPEROR_TEAM = Config.Roles.ById.Emperor.Team
local CRIMINAL_TEAM = Config.Roles.ById.Criminal.Team

-- Leyes de tributo (Config.Laws): Team -> ley que decide si ese rol paga el
-- tributo de sus ventas. Los Ciudadanos y los Élite comparten TributeCitizens
-- (Max, 15-dic). El Emperador no tiene ley: nunca se cobra a sí mismo.
local TRIBUTE_LAW_BY_TEAM: { [string]: string } = {
	[Config.Roles.ById.Citizen.Team] = "TributeCitizens",
	[Config.Roles.ById.Elite.Team] = "TributeCitizens",
	[Config.Roles.ById.Peasant.Team] = "TributePeasants",
	[Config.Roles.ById.HighPriest.Team] = "TributePriests",
	[Config.Roles.ById.Warrior.Team] = "TributeWarriors",
	[Config.Roles.ById.Noble.Team] = "TributeNobles",
}

local function teamName(player: Player): string?
	return if player.Team then player.Team.Name else nil
end

local function isValidNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- API ------------------------------------------------------------------------

function EconomyService.GetEmperor(except: Player?): Player?
	for _, player in Players:GetPlayers() do
		if player ~= except and teamName(player) == EMPEROR_TEAM then
			return player
		end
	end
	return nil
end

function EconomyService.SetWage(value: number)
	local wage = math.clamp(math.floor(value), Economy.Wage.Min, Economy.Wage.Max)
	if wage ~= GameState.Get("Wage") then
		GameState.Set("Wage", wage)
		Net.FireAll("Notify", "WAGE_CHANGED", { amount = wage })
	end
end

function EconomyService.SetTax(value: number)
	local tax = math.clamp(math.floor(value * 100 + 0.5) / 100, Economy.Tax.Min, Economy.Tax.Max)
	if tax ~= GameState.Get("Tax") then
		GameState.Set("Tax", tax)
		Net.FireAll("Notify", "TAX_CHANGED", { percent = math.floor(tax * 100 + 0.5) })
	end
end

-- Cobra el tributo de una venta. Devuelve lo que le toca al vendedor y el
-- tributo (que ya se le sumó al Emperador). El que llama le da al vendedor
-- lo que le toca.
function EconomyService.ApplyTax(seller: Player, gross: number): (number, number)
	if not isValidNumber(gross) or gross <= 0 then
		return 0, 0
	end
	local whole = math.floor(gross)
	-- Max, 17-dic: el tributo se cobra SIEMPRE, en toda venta de cualquier rol
	-- (ya no hay exenciones por ley; las leyes de Tributo de Config.Laws quedan
	-- sin efecto). Solo el Emperador no se cobra a sí mismo (abajo).
	local tax = math.floor(whole * GameState.Get("Tax"))
	local emperor = EconomyService.GetEmperor()
	if tax <= 0 or not emperor or emperor == seller then
		return whole, 0
	end
	DataService.AddCacao(emperor, tax, "Tributo")
	table.insert(tributeLog, { at = os.clock(), amount = tax })
	return whole - tax, tax
end

function EconomyService.Price(base: number): number
	-- Redondeo normal (Max, 19-dic): antes era ceil y con el índice apenas sobre 1 todo subía +1.
	local price = math.floor(base * GameState.Get("PriceIndex") + 0.5)
	if base > 0 and price < 1 then
		price = 1
	end
	return price
end

-- Paga el salario a todos (lo llama el bucle cada 30 s).
function EconomyService.PayWages()
	local emperor = EconomyService.GetEmperor()
	local wage = if emperor then GameState.Get("Wage") else Economy.Wage.Default
	if type(wage) ~= "number" or wage <= 0 then
		return
	end

	local recipients: { Player } = {}
	for _, player in Players:GetPlayers() do
		local team = teamName(player)
		-- Quien todavía crea su personaje (OnboardingService) no cobra: aún no entra.
		if
			player ~= emperor
			and team ~= CRIMINAL_TEAM
			and player:GetAttribute("Onboarding") ~= true
			and DataService.IsLoaded(player)
		then
			table.insert(recipients, player)
		end
	end
	-- Orden al azar: si el cacao no alcanza, no siempre se quedan sin pago los mismos.
	for index = #recipients, 2, -1 do
		local other = math.random(index)
		recipients[index], recipients[other] = recipients[other], recipients[index]
	end

	if not emperor then
		for _, player in recipients do
			DataService.AddCacao(player, wage, "Salario")
		end
		return
	end

	local short = false
	for _, player in recipients do
		if not DataService.TransferCacao(emperor, player, wage, "Salario") then
			short = true
			Net.Fire(player, "Notify", "WAGE_UNPAID")
		end
	end
	if short then
		Net.Fire(emperor, "Notify", "TREASURY_EMPTY")
	end
end

-- Publica quién es el Emperador (GameState.EmperorUserId: ApprovalService
-- borra los votos cuando cambia). Sin Emperador, salario y tributo vuelven
-- a sus valores normales. El tributo cobrado se cuenta de nuevo para cada
-- Emperador. Quién sube al trono lo decide SuccessionService.
local function checkEmperor(leaving: Player?)
	local emperor = EconomyService.GetEmperor(leaving)
	local userId = if emperor then emperor.UserId else 0
	if userId ~= GameState.Get("EmperorUserId") then
		table.clear(tributeLog)
		GameState.Set("TributeRecent", 0)
	end
	GameState.Set("EmperorUserId", userId)
	if not emperor then
		GameState.Set("Wage", Economy.Wage.Default)
		GameState.Set("Tax", Economy.Tax.Default)
	end
end

local function onEmperorCommand(player: Player, command: any, value: any)
	if teamName(player) ~= EMPEROR_TEAM then
		return
	end
	if command == "SetWage" and isValidNumber(value) then
		EconomyService.SetWage(value)
		EconomyService.EmperorActive:Fire(player)
	end
	-- El tributo se cambia por ley (LawService); los demás comandos del Emperador (nombrar, decretos) los atiende su propio servicio.
end

-- Ciclo de vida -------------------------------------------------------------

function EconomyService.Start()
	Net.On("EmperorCommand", onEmperorCommand)

	local function watch(player: Player)
		player:GetPropertyChangedSignal("Team"):Connect(function()
			task.defer(checkEmperor)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checkEmperor(player)
	end)

	-- Tributo de los últimos minutos (lo lee el panel del Emperador).
	task.spawn(function()
		while true do
			task.wait(5)
			local since = os.clock() - Economy.TributeWindowSeconds
			local total = 0
			for index = #tributeLog, 1, -1 do
				local entry = tributeLog[index]
				if entry.at < since then
					table.remove(tributeLog, index)
				else
					total += entry.amount
				end
			end
			GameState.Set("TributeRecent", total)
		end
	end)

	-- Índice de precios: se acerca poco a poco al objetivo del salario y el tributo.
	task.spawn(function()
		while true do
			task.wait(Economy.Inflation.IntervalSeconds)
			local target = Economy.InflationTarget(GameState.Get("Wage"), GameState.Get("Tax"))
			local index = GameState.Get("PriceIndex")
			index += (target - index) * Economy.Inflation.Smoothing
			GameState.Set("PriceIndex", math.floor(index * 1000 + 0.5) / 1000)
		end
	end)

	while true do
		task.wait(Economy.Wage.IntervalSeconds)
		EconomyService.PayWages()
	end
end

return EconomyService
