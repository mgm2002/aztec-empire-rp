--!strict
-- Necesidades y edad (ver "Sistemas ya definidos por Max").
-- Every = cada cuántos segundos cambia 1 punto (Wisdom sube Amount).
-- DamageBelow = por debajo de este valor (0-100) la barra quita vida.

return {
	Max = 100,
	-- Por debajo de este valor el HUD pinta la barra de rojo.
	WarnBelow = 25,
	Bars = {
		Hunger = { Every = 10, Amount = -1, DamageBelow = 5 },
		Thirst = { Every = 8, Amount = -1, DamageBelow = 10 },
		Energy = { Every = 15, Amount = -1, DamageBelow = 10 },
		Cleanliness = { Every = 12, Amount = -1, DamageBelow = 10 },
		Wisdom = { Every = 120, Amount = 2, DamageBelow = nil },
	},

	Age = {
		Start = 13,
		SecondsPerYear = 120,
		DeathMin = 80,
		DeathMax = 100,
	},

	-- Vida que quita el agua del lago por segundo.
	LakeDamagePerSecond = 1,
}
