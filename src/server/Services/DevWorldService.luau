--!strict
-- DevWorldService: comandos de prueba del reloj, el clima, la vida y el
-- salario. SOLO funcionan en Roblox Studio (igual que DevService).
--
--   /hora 18            mueve el reloj a las 18:00 (no cumple años)
--   /año                adelanta al siguiente año: todos cumplen uno
--   /fecha              imprime la hora, el día y el año aztecas
--   /clima Lluvia       ese clima empieza ya y luego sigue variable (Despejado, MedioNublado,
--                       Nublado, Llovizna, Lluvia, Tormenta, Neblina, Granizo, Nieve, Tolvanera,
--                       Variable) o castigo de todo el día (Sequia, Inundacion, Eclipse, Terremoto)
--   /temblor            una sacudida ahora
--   /enfermar  /curar   enferma o cura a quien lo escribe
--   /salario 5          fija el salario (0 a 25)
--   /tributo 20         fija el tributo en % (0 a 95)
--   /pagar              paga los salarios ahora
-- La edad y las barras se cambian con /set de DevService (/set Age 79).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clock = require(Shared.Clock)
local Calendar = require(Shared.Calendar)
local GameState = require(Shared.GameState)
local TimeService = require(script.Parent.TimeService)
local WeatherService = require(script.Parent.WeatherService)
local LifeService = require(script.Parent.LifeService)
local EconomyService = require(script.Parent.EconomyService)

local DevWorldService = {}

local function onChatted(player: Player, message: string)
	local hourText = string.match(message, "^/hora%s+(%d+%.?%d*)$")
	if hourText then
		TimeService.SetHour((tonumber(hourText) :: number) % 24)
		print(`[Dev] Hora: {Clock.Format()}`)
		return
	end

	if message == "/año" or message == "/ano" then
		TimeService.AdvanceYear()
		print(`[Dev] Año nuevo: {Calendar.GetYearName()}`)
		return
	end

	if message == "/fecha" then
		print(
			`[Dev] {Clock.Format()} | {Calendar.GetDayName()} ({Calendar.GetDayMeaning()})`
				.. ` | Año {Calendar.GetYearName()} ({Calendar.GetYearMeaning()})`
				.. ` | clima {GameState.Get("Weather")} (día {GameState.Get("WeatherDay")})`
		)
		return
	end

	local weather = string.match(message, "^/clima%s+(%a+)$")
	if weather then
		print(`[Dev] /clima {weather}: {if WeatherService.ForceDay(weather) then "ok" else "ese clima no existe"}`)
		return
	end

	if message == "/temblor" then
		WeatherService.Quake()
		return
	end

	if message == "/enfermar" then
		LifeService.SetSick(player, true, "SICK_DIRTY")
		return
	end

	if message == "/curar" then
		LifeService.Cure(player)
		return
	end

	local wage = string.match(message, "^/salario%s+(%d+)$")
	if wage then
		EconomyService.SetWage(tonumber(wage) :: number)
		print(`[Dev] Salario = {GameState.Get("Wage")}`)
		return
	end

	local tax = string.match(message, "^/tributo%s+(%d+)$")
	if tax then
		EconomyService.SetTax((tonumber(tax) :: number) / 100)
		print(`[Dev] Tributo = {GameState.Get("Tax")}`)
		return
	end

	if message == "/pagar" then
		EconomyService.PayWages()
		print("[Dev] Salarios pagados")
	end
end

function DevWorldService.Start()
	if not RunService:IsStudio() then
		return
	end
	local function hook(player: Player)
		player.Chatted:Connect(function(message)
			onChatted(player, message)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	print("[Dev] Comandos del mundo: /hora <h>, /año, /fecha, /clima <tipo>, /temblor, /enfermar, /curar, /salario <n>, /tributo <%>, /pagar")
end

return DevWorldService
