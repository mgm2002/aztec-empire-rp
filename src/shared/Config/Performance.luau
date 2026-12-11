--!strict
-- Rendimiento (ReplicatedStorage > Shared > Config > Performance).
--
-- Medido en el Studio de Max el 2026-12-11 (modo Probar, laptop ThinkPad):
--   * Sombras: 7-14 millones de triángulos de sombra a nivel de suelo y 10 M de
--     noche (la luna también proyecta). En el tzompantli quitar sombras sube de
--     27 a 47 FPS.
--   * Muebles: los de las casas y palacios suman millones de triángulos aunque
--     estés afuera.
-- Ver tools/rendimiento/README.md.

local Performance = {
	-- Sombras de noche (SkyController). De noche casi no se notan por la
	-- bruma y cuestan lo mismo que de día. Horas de Lighting.ClockTime.
	NightShadows = {
		Enabled = true, -- false = no tocar GlobalShadows
		OffFrom = 19.0, -- se apagan al anochecer
		OnAt = 5.5, -- y se prenden con la hora azul, antes del alba
	},

	-- Interiores (InteriorCullController): los muebles se esconden en ESTE
	-- cliente cuando la cámara está lejos. No se borran ni se mueven: solo se
	-- vuelven invisibles para este jugador (LocalTransparencyModifier).
	Interiors = {
		Enabled = true,
		CullDistance = 140, -- studs entre la cámara y el mueble
		Margin = 20, -- histéresis para que no parpadeen en el borde
		CheckEvery = 0.5, -- segundos
		-- Carpetas cuyos hijos son muebles (cada hijo se esconde completo).
		-- Por nombre, en cualquier parte de Workspace:
		ContainerNames = { "Mobiliario", "Muebles" },
		-- Y estas rutas desde Workspace (sus hijos son carpetas por edificio,
		-- y los hijos de esas carpetas son los muebles):
		NestedContainers = { "Muebles_Imperiales" },
	},
}

return Performance
