--!strict
-- Crimen, arrestos y prisión: los números (ver CrimeService y Shared.CrimeRules).
--
-- Todo esto está APAGADO hasta que Config.Features.Crime = true (viernes 1 ene,
-- Max 13-dic: "sin crimen ni arrestos en la v1"; Maxi 15-dic: programarlo ya y
-- prenderlo ese día). Con el interruptor apagado nadie puede golpear, no hay
-- buscados ni arrestos, y las leyes de Orden e Inmunidad quedan como decretos.
--
-- Qué ley cambia qué (Config.Laws):
--   LegalViolence      golpear y matar no son delito
--   LegalSelfDefense   devolver el golpe a quien te pegó hace poco no es delito
--   LegalWeapons       quien no es militar puede portar armas sin ser buscado
--   LegalProtest       (apagada) protestar es delito corto
--   Curfew             (prendida) andar en la calle de madrugada es delito corto
--   LongPrison         las condenas duran LongMultiplier veces más
--   EagleArrests       los Guerreros Águila pueden arrestar (el General siempre)
--   GeneralJustice / NoblesJustice / PriestsJustice
--                      además del Emperador, pueden perdonar y condenar
--   ImmuneNobles / ImmunePriests / ImmuneWarriors
--                      ese rol no puede ser buscado, arrestado ni condenado
--   PrisonerAppeal     el preso puede pedir que revisen su condena

return {
	-- Golpes (tecla F o botón Golpear). Sin animaciones todavía: el golpe se
	-- nota por el daño y el empujón.
	Hit = {
		Range = 7, -- studs entre los dos personajes
		Cooldown = 0.8, -- segundos entre golpes
		FistDamage = 8,
		WeaponDamage = 22, -- con un arma (Tool con atributo Arma = true) en la mano
		Knockback = 18, -- empujón del golpe
		-- Si te pegaron hace menos de esto, devolver el golpe es defensa propia.
		SelfDefenseSeconds = 20,
		-- Si mueres y alguien te pegó hace menos de esto, ese alguien te mató.
		KillCreditSeconds = 10,
	},

	-- Roles que portan armas por su oficio (la ley LegalWeapons no les aplica).
	MilitaryRoles = { "Warrior", "Eagle", "Jaguar", "General" },

	-- Delitos: nivel de la condena y clave de Strings con el nombre (Max, ronda 5:
	-- corta = golpear, robar, dormir en casa ajena, Campesino en la ciudad;
	-- larga = matar, escapar).
	Crimes = {
		Assault = { Level = "Short", Name = "CRIME_ASSAULT" },
		Murder = { Level = "Long", Name = "CRIME_MURDER" },
		Weapons = { Level = "Short", Name = "CRIME_WEAPONS" },
		Protest = { Level = "Short", Name = "CRIME_PROTEST" },
		Curfew = { Level = "Short", Name = "CRIME_CURFEW" },
		Sentenced = { Level = "Short", Name = "CRIME_SENTENCED" }, -- condenado por la justicia
	},

	-- Segundos de prisión por nivel (Max: prisión 1 min / 4 min). Con la ley
	-- LongPrison se multiplican por LongMultiplier.
	Sentence = { Short = 60, Long = 240 },
	LongMultiplier = 2,

	-- Un buscado que nadie arresta deja de serlo a los WantedSeconds.
	WantedSeconds = 600,

	-- Arresto: se mantiene la tecla del aviso "Arrestar" junto al buscado.
	Arrest = {
		Range = 10,
		HoldSeconds = 1.5,
		-- Cacao que gana quien arresta (Max: "los Águila cobran por arresto").
		Reward = { Short = 10, Long = 25 },
	},

	-- Si en el mapa no hay piezas con la etiqueta PrisonSpawn (celdas de la
	-- Casa de Jaguar), el preso aparece aquí: centro del cuartel, piso Y 63.3
	-- (plano 10_casa_jaguar v3). Poner las celdas en Studio antes del 1 ene.
	PrisonFallback = Vector3.new(1450, 66, 830),

	-- Al salir de prisión: Nobles y Sumos Sacerdotes pierden el puesto y
	-- regresan como Ciudadanos (como al perder el trono, Max 14-dic); los demás
	-- vuelven a su rol.
	LoseTitleOnPrison = { "Noble", "HighPriest" },

	-- Ventana Justicia (perdonar y condenar).
	Justice = {
		Cooldown = 5, -- segundos entre una orden y otra del mismo juez
	},
}
