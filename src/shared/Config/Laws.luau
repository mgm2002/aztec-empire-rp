--!strict
-- Las leyes del Imperio (Max, 14-dic: 20 al inicio; el 15-dic se sumaron las de
-- votación, propuestas, inmunidad y justicia por rol, el tributo de los
-- Ciudadanos y las ideas de Ancient Egypt RP). Todas son interruptores (ON / OFF)
-- y siempre salen en la lista. Solo el Emperador las cambia, una cada
-- ChangeCooldown segundos (por servidor). No se guardan: cada servidor empieza
-- con los valores de Default.
--
-- Live = false: la ley sale en la lista con candado hasta que su sistema
-- exista; entonces se cambia a true. SoonKey = clave de Strings con lo que se
-- le dice al jugador mientras tanto.
--
-- Los textos (nombre y descripción) están en Strings: LAW_<KEY> y LAW_<KEY>_DESC.
-- El valor de cada ley vive en GameState como atributo "Law_<Id>" (ver
-- Shared.LawState para leerlo).
--
-- Qué hace cada ley (Maxi 15-dic: "que cada ley haga algo de verdad"):
--   TributeCitizens/Peasants/Priests/Warriors/Nobles  EconomyService.ApplyTax (los Ciudadanos
--                                            y los Élite comparten TributeCitizens)
--   EmperorTitles                            AppointmentService (nombrar y quitar títulos)
--   PeasantCitizenship                       CitizenshipService.Buy
--   WarriorEnlistment                        WarriorService.Enlist
--   OpenImperialGrounds                      DoorRules.CanUse y DoorService (puertas de la
--                                            barda: quién las usa y se abren o cierran solas)
--   Curfew                                   CurfewService (de 22:00 a 5:00, a casa; ver Curfew abajo)
--   LegalProtest                             ProtestService (botón Protestar; ver Protest abajo)
-- Crimen (CrimeService, Shared.CrimeRules, Config.Crime): se pueden decretar ya,
-- pero se aplican cuando Config.Features.Crime = true (vie 1 ene; Maxi 15-dic):
--   LegalViolence, LegalSelfDefense          golpear y matar = buscado, salvo ley o defensa propia
--   LegalWeapons                             arma en la mano sin ser militar = buscado
--   LongPrison                               condenas al doble
--   EagleArrests                             los Águila arrestan (el General siempre)
--   GeneralJustice/NoblesJustice/PriestsJustice  perdonar y condenar (ventana Justicia)
--   ImmuneNobles/ImmunePriests/ImmuneWarriors     no pueden ser buscados ni ir a prisión
--   PrisonerAppeal                           el preso pide revisión (candado hasta el 1 ene)
--   Con crimen, protestar con la protesta prohibida y romper el toque de queda
--   también dejan buscado.
-- Con candado:
-- Fase 2: PeopleVote y CouncilGovernment (Consejo y votaciones), y las leyes de
-- votación y propuestas por rol (VoteCitizens, VoteWarriors, VotePeasants,
-- ProposeNobles, ProposePriests, ProposeCitizens, ProposeWarriors), la
-- aprobación del Emperador (EmperorApproval), la elección periódica del
-- Emperador (ElectedEmperor) y EmperorTitles: llegan con el Consejo.
-- FreeCanoes: cuando haya canoas (debe leer LawState.IsOn).
-- FreeFishing (abierta 15-dic): apagada, para pescar hace falta el permiso de la
-- Pescadería (FishingService, PescaderiaService).

export type Law = {
	Id: string,
	Key: string, -- clave de Strings (nombre); la descripción es Key .. "_DESC"
	Group: string, -- clave de Strings del grupo
	Default: boolean,
	Live: boolean,
	-- Interruptor de Config.Features: mientras esté apagado la ley lleva candado
	-- (Live pasa a false aquí abajo) y se abre sola el día de su actualización.
	Feature: string?,
	SoonKey: string?,
}

local TRIBUTE = "LAW_GROUP_TRIBUTE"
local CITY = "LAW_GROUP_CITY"
local VOTING = "LAW_GROUP_VOTING"
local ORDER = "LAW_GROUP_ORDER"
local IMMUNITY = "LAW_GROUP_IMMUNITY"

local List: { Law } = {
	-- Tributo: ¿quién paga el tributo sobre sus ventas?
	{ Id = "TributeCitizens", Key = "LAW_TRIBUTE_CITIZENS", Group = TRIBUTE, Default = true, Live = true },
	{ Id = "TributePeasants", Key = "LAW_TRIBUTE_PEASANTS", Group = TRIBUTE, Default = false, Live = true },
	{ Id = "TributePriests", Key = "LAW_TRIBUTE_PRIESTS", Group = TRIBUTE, Default = false, Live = true },
	{ Id = "TributeWarriors", Key = "LAW_TRIBUTE_WARRIORS", Group = TRIBUTE, Default = true, Live = true },
	{ Id = "TributeNobles", Key = "LAW_TRIBUTE_NOBLES", Group = TRIBUTE, Default = true, Live = true },

	-- Ciudad y gobierno
	{ Id = "PeasantCitizenship", Key = "LAW_PEASANT_CITIZENSHIP", Group = CITY, Default = true, Live = true },
	{ Id = "WarriorEnlistment", Key = "LAW_WARRIOR_ENLISTMENT", Group = CITY, Default = true, Live = true },
	{ Id = "OpenImperialGrounds", Key = "LAW_OPEN_GROUNDS", Group = CITY, Default = false, Live = true },
	{ Id = "PeopleVote", Key = "LAW_PEOPLE_VOTE", Group = CITY, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "CouncilGovernment", Key = "LAW_COUNCIL", Group = CITY, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "FreeCanoes", Key = "LAW_FREE_CANOES", Group = CITY, Default = true, Live = false, SoonKey = "LAW_SOON_CANOES" },
	-- Ideas de Ancient Egypt RP aprobadas por Max (15-dic). Con candado hasta el Consejo.
	-- ElectedEmperor: voto periódico en vez del trono por rango y edad (opcional, apagada).
	{ Id = "ElectedEmperor", Key = "LAW_ELECTED_EMPEROR", Group = CITY, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	-- EmperorTitles: hoy el Emperador siempre nombra y quita; el Consejo podrá quitárselo.
	{ Id = "EmperorTitles", Key = "LAW_EMPEROR_TITLES", Group = CITY, Default = true, Live = false, SoonKey = "LAW_SOON_COUNCIL" },

	-- Votación y propuestas por rol (Max, 14-dic: idea de Ancient Egypt RP). Con
	-- candado hasta que exista el Consejo; los valores iniciales son provisionales.
	{ Id = "VoteCitizens", Key = "LAW_VOTE_CITIZENS", Group = VOTING, Default = true, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "VoteWarriors", Key = "LAW_VOTE_WARRIORS", Group = VOTING, Default = true, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "VotePeasants", Key = "LAW_VOTE_PEASANTS", Group = VOTING, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "ProposeNobles", Key = "LAW_PROPOSE_NOBLES", Group = VOTING, Default = true, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "ProposePriests", Key = "LAW_PROPOSE_PRIESTS", Group = VOTING, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "ProposeCitizens", Key = "LAW_PROPOSE_CITIZENS", Group = VOTING, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	{ Id = "ProposeWarriors", Key = "LAW_PROPOSE_WARRIORS", Group = VOTING, Default = false, Live = false, SoonKey = "LAW_SOON_COUNCIL" },
	-- Aunque el Consejo vote, el Emperador tiene la última palabra (el veto que ya se aprobó).
	{ Id = "EmperorApproval", Key = "LAW_EMPEROR_APPROVAL", Group = VOTING, Default = true, Live = false, SoonKey = "LAW_SOON_COUNCIL" },

	-- Orden y justicia: casi todas son decretos de rol que ya se pueden cambiar
	-- (solo PrisonerAppeal lleva candado). Los valores iniciales
	-- son provisionales y se revisan con cada actualización.
	{ Id = "LegalViolence", Key = "LAW_LEGAL_VIOLENCE", Group = ORDER, Default = false, Live = true },
	{ Id = "LegalWeapons", Key = "LAW_LEGAL_WEAPONS", Group = ORDER, Default = false, Live = true },
	{ Id = "LegalSelfDefense", Key = "LAW_LEGAL_SELF_DEFENSE", Group = ORDER, Default = true, Live = true },
	{ Id = "LegalProtest", Key = "LAW_LEGAL_PROTEST", Group = ORDER, Default = false, Live = true },
	{ Id = "PrisonerAppeal", Key = "LAW_PRISONER_APPEAL", Group = ORDER, Default = false, Live = true, Feature = "Crime", SoonKey = "LAW_SOON_JAN1" },
	{ Id = "LongPrison", Key = "LAW_LONG_PRISON", Group = ORDER, Default = false, Live = true },
	{ Id = "Curfew", Key = "LAW_CURFEW", Group = ORDER, Default = false, Live = true },
	{ Id = "EagleArrests", Key = "LAW_EAGLE_ARRESTS", Group = ORDER, Default = true, Live = true },
	{ Id = "GeneralJustice", Key = "LAW_GENERAL_JUSTICE", Group = ORDER, Default = false, Live = true },
	{ Id = "NoblesJustice", Key = "LAW_NOBLES_JUSTICE", Group = ORDER, Default = false, Live = true },
	{ Id = "PriestsJustice", Key = "LAW_PRIESTS_JUSTICE", Group = ORDER, Default = false, Live = true },
	{ Id = "FreeFishing", Key = "LAW_FREE_FISHING", Group = ORDER, Default = true, Live = true }, -- FishingService y PescaderiaService (permiso)

	-- Inmunidad por rol (Max, 14-dic): decretos de rol; los hará cumplir la
	-- prisión cuando salga (1 ene).
	{ Id = "ImmuneNobles", Key = "LAW_IMMUNE_NOBLES", Group = IMMUNITY, Default = true, Live = true },
	{ Id = "ImmunePriests", Key = "LAW_IMMUNE_PRIESTS", Group = IMMUNITY, Default = true, Live = true },
	{ Id = "ImmuneWarriors", Key = "LAW_IMMUNE_WARRIORS", Group = IMMUNITY, Default = false, Live = true },
}

local Features = require(script.Parent.Features)

local byId: { [string]: Law } = {}
for _, law in List do
	if law.Feature and not Features.IsOn(law.Feature) then
		law.Live = false
	end
	assert(byId[law.Id] == nil, `Ley repetida: {law.Id}`)
	byId[law.Id] = law
end

-- Grupos en el orden en que salen en la ventana.
local Groups: { string } = { TRIBUTE, CITY, VOTING, ORDER, IMMUNITY }

return {
	List = List,
	ById = byId,
	Groups = Groups,
	-- Segundos que debe esperar el Emperador entre un cambio de ley y otro
	-- (Max, 14-dic: cada 4 minutos; cuenta por servidor, no por Emperador).
	ChangeCooldown = 240,
	-- Atributo de GameState donde vive el valor de la ley.
	Attribute = function(id: string): string
		return "Law_" .. id
	end,

	-- Toque de queda (ley Curfew; CurfewService). Solo de madrugada: de 22:00 a
	-- 5:00 del reloj del juego (unos 5 minutos reales). A quien siga afuera,
	-- sin techo encima y fuera de una casa, se le avisa; si no se mete en
	-- GraceSeconds, los guardias lo llevan a su casa (o a donde aparece su rol
	-- si no tiene casa) y ahí debe quedarse (StayRadius) hasta las 5:00.
	Curfew = {
		FromHour = 22,
		ToHour = 5,
		GraceSeconds = 20,
		CheckEvery = 2, -- segundos entre revisiones
		StayRadius = 60, -- studs que puede alejarse del lugar adonde lo llevaron
		RoofStuds = 45, -- un techo a menos de esto sobre la cabeza cuenta como "bajo techo"
		-- Roles que sí pueden andar de noche (Id de Config.Roles).
		Exempt = { "Emperor", "Noble", "HighPriest", "General", "Eagle", "Jaguar", "Warrior", "Criminal" },
	},

	-- Protesta (ley LegalProtest; ProtestService). Mientras alguien protesta
	-- lleva un letrero sobre la cabeza y su aprobación del Emperador cuenta
	-- como la mínima. Se acaba sola a los MaxSeconds (que no quede un letrero
	-- olvidado) y se puede volver a empezar tras Cooldown.
	Protest = {
		MaxSeconds = 180,
		Cooldown = 30,
		-- Cuando el número de manifestantes llega a uno de estos, se avisa a todos.
		CrowdNotices = { 3, 6, 10 },
	},
}
