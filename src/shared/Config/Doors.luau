--!strict
-- Puertas de 2 hojas de las casas (DoorService y DoorController).
-- Los sonidos van vacíos hasta elegirlos: en Studio, Caja de herramientas >
-- Audio, busca por ejemplo "wood door close" o "door knock", copia el ID y
-- pégalo aquí como "rbxassetid://123456". Vacío = sin sonido.

return {
	MaxDistance = 8, -- studs desde el aviso [E]
	Cooldown = 0.4, -- segundos entre abrir y cerrar la misma puerta
	KnockCooldown = 2, -- segundos entre toquidos

	-- Sin dueño (todavía no existe el sistema de casas) la puerta queda
	-- abierta y cualquiera la usa. Al asignar dueño se cierra.
	OpenWithoutOwner = true,

	OpenSoundId = "",
	CloseSoundId = "",
	KnockSoundId = "",
	SoundVolume = 0.8,
	SoundMaxDistance = 60,
}
