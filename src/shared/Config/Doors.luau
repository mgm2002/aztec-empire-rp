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

	-- Puertas que solo abre y cierra un rol (Max 13-dic: solo el Emperador).
	-- Nombre del Model de la puerta -> Id del rol. Empiezan abiertas.
	OnlyRoleByName = {
		Puerta_Barda_Poniente = "Emperor",
		Puerta_Barda_Sur = "Emperor",
		Puerta_Aguilas_Oeste = "Emperor",
		Puerta_Aguilas_Sur = "Emperor",
		-- compuerta levadiza del Canal Imperial al canal público (Max 14-dic)
		Compuerta_Canal_Imperial = "Emperor",
	} :: { [string]: string },

	-- Puertas de un solo rol que además obedecen una ley (Max 14-dic, ley
	-- "Recinto imperial abierto al pueblo"): con la ley apagada las abren y cierran
	-- los roles de LawRoles; con la ley encendida, cualquiera. Siguen a la ley: se
	-- abren solas al decretarla y se cierran solas al derogarla (y arrancan como
	-- diga la ley, no abiertas). Nombre de la puerta -> Id de la ley (Config.Laws).
	LawByName = {
		Puerta_Barda_Poniente = "OpenImperialGrounds",
		Puerta_Barda_Sur = "OpenImperialGrounds",
	} :: { [string]: string },
	LawRoles = { "Emperor", "Noble", "HighPriest", "Warrior" } :: { string },

	OpenSoundId = "",
	CloseSoundId = "",
	KnockSoundId = "",
	SoundVolume = 0.8,
	SoundMaxDistance = 60,
}
