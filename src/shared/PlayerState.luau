--!strict
-- Estado de cada jugador que el cliente puede leer, guardado como
-- atributos del Player. Solo el servidor escribe (SetAttribute); el HUD
-- y los demás controladores leen con PlayerState.Get.
--
-- Si un servicio todavía no existe (o aún no puso el atributo), Get
-- devuelve el valor inicial de esta lista, así la interfaz siempre
-- tiene algo que mostrar.
--
-- El rol NO va aquí: es el Team del jugador (player.Team).
-- La vida tampoco: es Humanoid.Health.

local Config = require(script.Parent.Config)

local PlayerState = {}

PlayerState.Defaults = {
	Cacao = Config.Economy.StartingCacao, -- lo escribe DataService
	Bank = 0, -- cacao depositado en la Tesorería (lo escribe DataService)
	Age = Config.Needs.Age.Start, -- años
	Hunger = Config.Needs.Max, -- las necesidades van de 0 a Config.Needs.Max
	Thirst = Config.Needs.Max,
	Energy = Config.Needs.Max,
	Cleanliness = Config.Needs.Max,
	Wisdom = Config.Needs.Bars.Wisdom.Start, -- sube cada año y al estudiar
	Sick = 0, -- 1 = enfermo (lo cura un Sumo Sacerdote)
	ApprovalVote = 50, -- mi aprobación del Emperador (0-100), la escribe ApprovalService
}

function PlayerState.Get(player: Player, name: string): number
	local default = (PlayerState.Defaults :: { [string]: number })[name]
	assert(default ~= nil, `PlayerState desconocido: {name}`)
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else default
end

function PlayerState.Changed(player: Player, name: string): RBXScriptSignal
	assert((PlayerState.Defaults :: { [string]: number })[name] ~= nil, `PlayerState desconocido: {name}`)
	return player:GetAttributeChangedSignal(name)
end

return PlayerState
