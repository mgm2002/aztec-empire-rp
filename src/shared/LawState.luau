--!strict
-- Lee el valor de una ley del Imperio (Config.Laws), en servidor y cliente.
-- Solo LawService (servidor) las cambia.
--
--   LawState.IsOn("TributeNobles")  --> true / false
--   LawState.Changed("TributeNobles"):Connect(fn)

local Config = require(script.Parent.Config)
local GameState = require(script.Parent.GameState)

local LawState = {}

function LawState.IsOn(id: string): boolean
	assert(Config.Laws.ById[id], `Ley desconocida: {id}`)
	return GameState.Get(Config.Laws.Attribute(id)) == true
end

function LawState.Changed(id: string): RBXScriptSignal
	assert(Config.Laws.ById[id], `Ley desconocida: {id}`)
	return GameState.Changed(Config.Laws.Attribute(id))
end

return LawState
