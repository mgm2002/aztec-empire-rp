--!strict
-- Reglas del crimen según las leyes, en servidor y cliente (el cliente solo
-- las usa para mostrar botones; el servidor vuelve a revisar todo).
-- Números en Config.Crime. Todo responde "no" mientras Config.Features.Crime
-- esté apagado.
--
--   CrimeRules.Enabled()                   --> ¿ya salió el crimen?
--   CrimeRules.IsCrime(kind, ctx)          --> ¿esto es delito con las leyes de hoy?
--   CrimeRules.IsImmune(roleId)            --> ¿la ley lo protege de prisión?
--   CrimeRules.CanArrest(roleId)
--   CrimeRules.CanJudge(roleId)            --> perdonar y condenar
--   CrimeRules.IsMilitary(roleId)          --> porta armas por su oficio
--   CrimeRules.SentenceSeconds(level)      --> segundos de prisión con LongPrison

local Config = require(script.Parent.Config)
local LawState = require(script.Parent.LawState)

local Crime = Config.Crime

local CrimeRules = {}

local military: { [string]: boolean } = {}
for _, id in Crime.MilitaryRoles do
	military[id] = true
end

function CrimeRules.Enabled(): boolean
	return Config.Features.IsOn("Crime")
end

function CrimeRules.IsMilitary(roleId: string): boolean
	return military[roleId] == true
end

-- El Emperador siempre es inmune (Max 14-dic: impunidad). Los demás, según su ley.
function CrimeRules.IsImmune(roleId: string): boolean
	if roleId == "Emperor" then
		return true
	elseif roleId == "Noble" then
		return LawState.IsOn("ImmuneNobles")
	elseif roleId == "HighPriest" then
		return LawState.IsOn("ImmunePriests")
	elseif military[roleId] then
		return LawState.IsOn("ImmuneWarriors")
	end
	return false
end

-- Quién arresta: el General siempre; los Guerreros Águila si lo permite la ley.
function CrimeRules.CanArrest(roleId: string): boolean
	if not CrimeRules.Enabled() then
		return false
	end
	if roleId == "General" then
		return true
	end
	return roleId == "Eagle" and LawState.IsOn("EagleArrests")
end

-- Quién perdona y condena: el Emperador siempre; los demás según su ley.
function CrimeRules.CanJudge(roleId: string): boolean
	if not CrimeRules.Enabled() then
		return false
	end
	if roleId == "Emperor" then
		return true
	elseif roleId == "General" then
		return LawState.IsOn("GeneralJustice")
	elseif roleId == "Noble" then
		return LawState.IsOn("NoblesJustice")
	elseif roleId == "HighPriest" then
		return LawState.IsOn("PriestsJustice")
	end
	return false
end

export type CrimeContext = {
	selfDefense: boolean?, -- el otro le pegó primero hace poco
	roleId: string?, -- rol de quien lo hace
}

-- ¿Este acto es delito con las leyes de hoy? kind = clave de Config.Crime.Crimes.
function CrimeRules.IsCrime(kind: string, ctx: CrimeContext?): boolean
	if not CrimeRules.Enabled() then
		return false
	end
	local context: CrimeContext = ctx or {}
	if kind == "Assault" or kind == "Murder" then
		if LawState.IsOn("LegalViolence") then
			return false
		end
		if context.selfDefense and LawState.IsOn("LegalSelfDefense") then
			return false
		end
		return true
	elseif kind == "Weapons" then
		if context.roleId and military[context.roleId] then
			return false
		end
		return not LawState.IsOn("LegalWeapons")
	elseif kind == "Protest" then
		return not LawState.IsOn("LegalProtest")
	elseif kind == "Curfew" then
		return LawState.IsOn("Curfew")
	elseif kind == "Sentenced" then
		return true
	end
	return false
end

function CrimeRules.SentenceSeconds(level: string): number
	local base = (Crime.Sentence :: any)[level] or Crime.Sentence.Short
	if LawState.IsOn("LongPrison") then
		return base * Crime.LongMultiplier
	end
	return base
end

return CrimeRules
