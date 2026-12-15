--!strict
-- Necesidades, edad y enfermedad (ver "Sistemas ya definidos por Max").
-- Todo lo calcula el servidor (LifeService); el HUD solo lee los atributos.
--
-- Every = cada cuántos segundos cambia Amount puntos.
-- DamageBelow = por debajo de este valor (0-100) la barra quita vida.
-- Max pidió (2026-12-08) que bajen un poco más lento que en su script
-- viejo (Hambre 16 s, Sed 15, Energía 17, Limpieza 20).

return {
	Max = 100,
	-- Por debajo de este valor el HUD pinta la barra de rojo.
	WarnBelow = 25,
	Bars = {
		Hunger = { Every = 22, Amount = -1, DamageBelow = 5 }, -- lleno a vacío en ~37 min
		Thirst = { Every = 20, Amount = -1, DamageBelow = 10 }, -- ~33 min
		Energy = { Every = 24, Amount = -1, DamageBelow = 10 }, -- ~40 min
		Cleanliness = { Every = 28, Amount = -1, DamageBelow = 10 }, -- ~47 min
		-- La sabiduría sube Amount cada año del calendario (Config.Time.SecondsPerYear)
		-- y se guarda al salir del juego; al morir vuelve a Start.
		Wisdom = { Every = 60, Amount = 1, Start = 0, DamageBelow = nil }, -- 1 por minuto desde 0 (Max, 2026-12-10)
	},

	-- Vida: cada barra en rojo quita DamagePerBar cada DamageEvery segundos.
	-- Si todas las barras están arriba de RegenAbove y no estás enfermo,
	-- la vida se recupera sola (la regeneración normal de Roblox se apaga).
	Health = {
		DamagePerBar = 1,
		DamageEvery = 2,
		RegenAbove = 50,
		RegenAmount = 1,
		RegenEvery = 2,
	},

	-- Descanso en los muebles del lugar (SistemaMuebles pone el atributo
	-- PoseMueble al personaje): acostado recupera energía, sentado la gasta
	-- más lento.
	Rest = {
		SleepEnergyPerSecond = 1,
		SitDrainMultiplier = 0.5,
	},

	-- Estudiar en la mesa del tlacuilo (pintar códices) da sabiduría.
	Study = { Every = 15, Amount = 1 },

	-- Enfermedad: limpieza en rojo durante DirtySeconds. Quita vida hasta que
	-- un Sumo Sacerdote te cura. Nadar en el lago enfermaba tras SwimSeconds;
	-- Max (15-dic): "que el agua no enferme" -> Lake = false.
	Sickness = {
		DirtySeconds = 60,
		Lake = false,
		SwimSeconds = 15,
		DamageAmount = 1,
		DamageEvery = 3,
	},

	Age = {
		Start = 13,
		-- Cada año del calendario (Config.Time.SecondsPerYear) todos cumplen años.
		DeathMin = 80,
		DeathMax = 100,
		ElderWarning = 75, -- aviso "ya eres anciano"
	},

	-- Lo que da cada mueble de Max al usarlo con [E] (carpeta Interaccion,
	-- etiqueta MuebleInteractivo). Se busca primero por el nombre del
	-- modelo y, si no está, por su atributo Tipo. Los muebles de "pose"
	-- (petates, cojines) no dan puntos al usarlos: cuentan mientras estás
	-- acostado o sentado (ver Rest y Study).
	Furniture = {
		ByModel = {
			Mueble_Mesita_Tule = { Thirst = 20, Hunger = 10 }, -- atole tibio
			Mueble_Apaxtli = { Cleanliness = 35 }, -- lavarse manos y cara
			Mueble_Charola_Frutas = { Hunger = 15, Thirst = 5 },
			Mueble_Mesa_Piedra = { Hunger = 25, Thirst = 5 }, -- fruta
			Mueble_Mesa_Redonda = { Hunger = 15, Energy = 15 }, -- xocolatl
			Mueble_Estera_Comida = { Hunger = 45 },
			Mueble_Mesa_Baja_Troncos = { Hunger = 45 },
			Mueble_Mesa_Rectangular = { Hunger = 50 },
			Mueble_Mesa_Comedor = { Hunger = 50 },
		},
		ByType = {
			beber = { Thirst = 30 },
			comer = { Hunger = 35 },
		},
		-- Segundos antes de que el mismo mueble vuelva a dar puntos al mismo jugador.
		Cooldown = 5,
		-- Modelos donde estar sentado cuenta como estudiar.
		StudyModels = { Mueble_Mesa_Tlacuilo = true },
	},

	-- Baño público (etiqueta Bath): [E] Bañarse deja la limpieza llena.
	Bath = { Seconds = 4 },
}
