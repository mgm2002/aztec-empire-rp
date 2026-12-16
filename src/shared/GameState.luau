--!strict
-- Estado global del servidor, compartido con todos los clientes como
-- atributos de ReplicatedStorage > GameState. Solo el servidor escribe.
--
-- Servidor: GameState.Set("Wage", 5)
-- Ambos:    GameState.Get("Wage")  /  GameState.Changed("Wage"):Connect(fn)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)

local GameState = {}

local defaults: { [string]: any } = {
	Wage = Config.Economy.Wage.Default, -- salario cada 30 s
	Tax = Config.Economy.Tax.Default, -- tributo de 0 a 1
	TributeRecent = 0, -- tributo que cobró el Emperador en los últimos 10 min
	PriceIndex = 1, -- índice de precios (inflación)
	EmperorUserId = 0, -- 0 = nadie en el trono
	GodsJoy = 80, -- Felicidad de los Dioses, de 0 a 100
	GodWanting = "", -- dios que pide ofrenda ahora (Config.Altars.Gods), lo escribe AltarService
	Reputation = 80, -- Reputación del Imperio, de 0 a 100
	Approval = 50, -- aprobación del Emperador: promedio de los votos, de 0 a 100
	ApprovalVoters = 0, -- cuántos jugadores han votado
	CycleOrigin = 0, -- hora del servidor (GetServerTimeNow) en que empezó el reloj; ver Shared.Clock
	Weather = "Despejado", -- clima actual (Config.Weather.Looks)
	WeatherDay = "Despejado", -- tipo de día que eligió el servidor al amanecer
	Quake = false, -- true mientras tiembla
	-- Existencias del Granero en porciones procesadas (las escribe GraneroService).
	GraneroMaiz = 0,
	GraneroFrijol = 0,
	GraneroCalabaza = 0,
	GraneroChile = 0,
	GraneroChia = 0,
	-- Costales que el Granero compró y aún no se muelen.
	GraneroCrudoMaiz = 0,
	GraneroCrudoFrijol = 0,
	GraneroCrudoCalabaza = 0,
	GraneroCrudoChile = 0,
	GraneroCrudoChia = 0,
	GraneroEncargado = "", -- nombre del Encargado del Granero ("" = nadie)
	-- Hora del servidor (GetServerTimeNow) a partir de la cual el Emperador puede
	-- cambiar otra ley (la escribe LawService).
	LawsNextChange = 0,
	-- true mientras rige el toque de queda (ley Curfew, de 22:00 a 5:00; la escribe CurfewService).
	CurfewActive = false,
}
-- Leyes del Imperio (Config.Laws): un atributo true/false por ley, "Law_<Id>".
for _, law in Config.Laws.List do
	defaults[Config.Laws.Attribute(law.Id)] = law.Default
end
GameState.Defaults = defaults

local FOLDER_NAME = "GameState"

local function getFolder(): Instance
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			local newFolder = Instance.new("Folder")
			newFolder.Name = FOLDER_NAME
			for name, value in GameState.Defaults do
				newFolder:SetAttribute(name, value)
			end
			newFolder.Parent = ReplicatedStorage
			folder = newFolder
		end
		return folder :: Instance
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function GameState.Get(name: string): any
	assert(GameState.Defaults[name] ~= nil, `GameState desconocido: {name}`)
	return getFolder():GetAttribute(name)
end

function GameState.Set(name: string, value: any)
	assert(RunService:IsServer(), "GameState.Set solo se llama en el servidor")
	assert(GameState.Defaults[name] ~= nil, `GameState desconocido: {name}`)
	getFolder():SetAttribute(name, value)
end

function GameState.Changed(name: string): RBXScriptSignal
	return getFolder():GetAttributeChangedSignal(name)
end

-- Solo servidor: crea la carpeta con los valores iniciales.
function GameState.Setup()
	getFolder()
end

return GameState
