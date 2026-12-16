--!strict
-- Intro cinemática al entrar al juego (IntroController + IntroService).
-- Plan de Max (15-dic, v5): el juego empieza directo con la cinemática (solo
-- una barra discreta de carga abajo), UNA sola toma de 30 s: calzada muy
-- rápida → puerta de columnas por abajo → mercado a nivel de piso → puerto →
-- Casa de los Jaguares → centro palaciego → vistazo al Calmécac → por encima
-- del templo de Quetzalcóatl aparece el Templo Mayor. Ahí se queda la cámara
-- (moviéndose despacio) de fondo del menú de inicio: logo + Jugar, Opciones,
-- Tienda (Cinematic/MainMenu). Con Jugar baja hasta el personaje.
--
--   Primera vez (IntroSeen = 0 en el perfil): Full (30 s) y menú.
--   Quien ya la vio: Short (el final de la Full, unos 6 s) y menú.
--   Saltar (desde el segundo 0) lleva directo al menú.
--
-- Para mover un punto: en Studio se pone la cámara donde se quiere, se copia
-- workspace.CurrentCamera.CFrame y se pega en CFrame = CFrame.new(...).
--
-- Cada punto (Keys) lleva:
--   T        segundo en que la cámara pasa por ahí (de menor a mayor)
--   CFrame   posición y dirección de la cámara
--            (o Position + LookAt: la cámara en Position mirando a LookAt)
--   Fov      campo de visión (opcional; si falta, sigue el del punto anterior)
--   Fog      niebla: 0 = la normal de esa hora, 1 = espesa, -0.5 = aire más
--            limpio para ver lejos (opcional)
--   Roll     inclinación lateral en grados, como dron que gira (opcional)
--   Cut      true = corte: fundido a negro y la cámara salta a este punto
--            (la ruta se parte en tramos; dentro de un tramo no hay cortes)
-- La cámara pasa suave por todos los puntos (curva Catmull-Rom por tiempo),
-- con frenado suave al final.

export type Key = {
	T: number,
	CFrame: CFrame?,
	Position: Vector3?,
	LookAt: Vector3?,
	Fov: number?,
	Fog: number?,
	Roll: number?,
	Cut: boolean?,
}

local V = Vector3.new

return {
	-- false = nadie ve la intro ni el menú (entra directo al juego).
	-- SUSPENDIDA (Maxi, 16-dic) hasta después del lanzamiento: alarga mucho las
	-- pruebas en Studio. El código sigue intacto: poner true para reactivarla.
	Enabled = false,

	-- Para probar en Studio: "Full", "Short" o "Off" fuerzan esa versión
	-- solo en Studio; nil = como en el juego publicado (según IntroSeen).
	StudioVersion = nil :: string?,

	-- Logo del menú de inicio ("Imperio Azteca RP", LogoMenu.png en la carpeta
	-- del proyecto). Se sube en Studio (Gestor de recursos → Importar) y aquí
	-- va su id: "rbxassetid://123...". Vacío = título en texto (MENU_TITLE).
	LogoImage = "124770866711009", -- logo-az-es.png, subido por Maxi 15-dic

	-- Música de fondo de la intro y del menú (musica/pista_intro.mp3 en la
	-- carpeta del proyecto, 75 s, se repite). Se sube en Studio (Gestor de
	-- recursos → Audio → Importar) con la misma cuenta o grupo dueño del
	-- juego y aquí va su id: "rbxassetid://123..." o solo el número. Vacío =
	-- sin música. La pista viene muy fuerte (-11 LUFS): Volume la baja.
	Music = {
		SoundId = "118760167993512", -- 325.mp3 (pista_intro.mp3), subida por Maxi 15-dic
		Volume = 0.35, -- 0 a 1; si se oye fuerte o baja, mover solo esto
		FadeInSeconds = 2.5, -- entra con fundido al empezar
		FadeOutSeconds = 3, -- sale con fundido al darle Jugar
		SeamSeconds = 0.6, -- baja y sube el volumen al repetirse la pista
	},

	-- Hora del día durante la intro y el menú (tarde: el sol del poniente
	-- ilumina la fachada del Templo Mayor, que mira al poniente).
	-- nil = la hora real del servidor.
	-- Al entrar al juego se regresa a la hora real; si la diferencia es grande
	-- hay un fundido corto para que no se note el salto de luz.
	Hour = 15.5 :: number?,

	-- Niebla extra con Fog = 1 (se suma a la Atmosphere de la hora).
	FogDensity = 0.32,
	FogHaze = 3,
	-- Saturación extra durante toda la intro (paleta fría y desaturada).
	Saturation = -0.12,

	-- Franjas negras de cine durante el vuelo: proporción de la imagen
	-- (2.39 = cinemascope). En pantallas más anchas que esto no hay franjas.
	-- Se quitan al llegar al menú.
	LetterboxAspect = 2.39,
	LetterboxSeconds = 0.8, -- cuánto tardan en entrar y salir

	-- Fundidos a negro (cortes, saltar y final).
	FadeOutSeconds = 0.35,
	FadeInSeconds = 0.6,
	-- Frenado suave al final del vuelo (llegada al menú).
	EaseSeconds = 2.4,

	-- Equipos lentos. Durante el vuelo se miden los FPS (mediana de los
	-- cuadros entre FpsWindow[1] y FpsWindow[2] segundos de vuelo):
	--   · menos de LowFps: gráficos Ligeros (sin sombras ni efectos) para toda
	--     la sesión; se pueden regresar en Opciones. (27 y no 30: un celular
	--     limitado a 30 FPS marca 29-31 y se prendería al azar.)
	--   · menos de SlowFps y es la Full (primera vez): además se corta al menú
	--     para que no vea 30 s a cuadros; "Ver la intro otra vez" la deja
	--     completa. AutoCutSlow = false lo apaga.
	-- Si el jugador fijó la calidad de Roblox a mano en LowQualityLevel (1-10)
	-- o menos, los Ligeros se ponen desde antes del vuelo. En Automático
	-- Roblox no deja saber la calidad real; ahí solo cuenta la medida de FPS.
	LowFps = 27,
	SlowFps = 16,
	FpsWindow = { 1, 3 },
	AutoCutSlow = true,
	LowQualityLevel = 3,
	-- Solo Studio: finge este FPS para probar (nil = los reales). En Studio
	-- el corte automático está apagado salvo que esto tenga valor, porque el
	-- Play de Studio corre a menos FPS que el juego publicado.
	StudioFakeFps = nil :: number?,

	-- Segundos máximos esperando la precarga del mundo antes de empezar de
	-- todos modos (mientras, la pantalla está en negro con la barra de carga).
	MaxPrefetchWait = 8,
	-- Segundos máximos esperando el perfil (IntroSeen) antes de usar la Short.
	MaxProfileWait = 15,

	------------------------------------------------------------- Full

	Full = {
		-- false = arranca ya rápido (sin acelerar desde cero); el final sí frena.
		EaseIn = false,

		-- Ruta del mapa que dibujó Max el 15-dic. Puntos GENERADOS (cada medio
		-- segundo) con tools/intro/ruta.py: curva suave, velocidad que cambia
		-- poco a poco y giros de cámara de máximo ~55°/s. Alturas sacadas de
		-- MALLAS.rbxl (colisiones reales) y revisadas en simulación: no
		-- atraviesa edificios. Para cambiar la ruta conviene editar ruta.py y
		-- volver a generar, no mover puntos sueltos.
		Keys = {
			-- 1. Calzada del poniente a toda velocidad, un poco en el aire (sale de la bruma).
			{ T = 0, Position = V(-3400, 140, 558), LookAt = V(-3100, 136, 558.1), Fov = 62, Fog = 0.55 },
			{ T = 0.164, Position = V(-3262.4, 138.9, 558), LookAt = V(-2962.4, 134.9, 558.1), Fov = 61.8, Fog = 0.52 },
			{ T = 0.328, Position = V(-3124.9, 137.9, 558), LookAt = V(-2824.9, 133.9, 558.1), Fov = 61.7, Fog = 0.5 },
			{ T = 0.492, Position = V(-2987.5, 137, 558), LookAt = V(-2687.6, 132.9, 558.1), Fov = 61.5, Fog = 0.47 },
			{ T = 0.655, Position = V(-2850.4, 136, 558), LookAt = V(-2550.4, 131.9, 558.1), Fov = 61.3, Fog = 0.45 },
			{ T = 0.819, Position = V(-2713.4, 135.1, 557.9), LookAt = V(-2413.4, 130.9, 558), Fov = 61.2, Fog = 0.42 },
			{ T = 0.983, Position = V(-2576.7, 134.1, 557.9), LookAt = V(-2276.7, 129.9, 558), Fov = 61, Fog = 0.39 },
			{ T = 1.147, Position = V(-2440.2, 133.2, 557.9), LookAt = V(-2140.2, 128.9, 558), Fov = 60.9, Fog = 0.37 },
			{ T = 1.311, Position = V(-2304.1, 132.2, 557.9), LookAt = V(-2004.1, 127.8, 558), Fov = 60.7, Fog = 0.34 },
			{ T = 1.475, Position = V(-2168.3, 131.2, 557.9), LookAt = V(-1868.3, 126.8, 558), Fov = 60.5, Fog = 0.32 },
			{ T = 1.638, Position = V(-2032.9, 130.1, 557.9), LookAt = V(-1733, 125.6, 558), Fov = 60.4, Fog = 0.29 },
			{ T = 1.802, Position = V(-1898.1, 128.9, 557.9), LookAt = V(-1598.2, 124.5, 558), Fov = 60.2, Fog = 0.26 },
			{ T = 1.966, Position = V(-1764, 127.7, 557.9), LookAt = V(-1464.1, 123.2, 558.1), Fov = 60, Fog = 0.24 },
			{ T = 2.13, Position = V(-1630.8, 126.4, 558), LookAt = V(-1330.8, 121.8, 558.1), Fov = 59.9, Fog = 0.21 },
			{ T = 2.294, Position = V(-1498.6, 125, 558), LookAt = V(-1198.6, 120.4, 558.2), Fov = 59.7, Fog = 0.18 },
			{ T = 2.458, Position = V(-1367.7, 123.5, 558.1), LookAt = V(-1067.8, 118.9, 558.2), Fov = 59.5, Fog = 0.15 },
			{ T = 2.621, Position = V(-1238.4, 122, 558.1), LookAt = V(-938.5, 117.4, 558.4), Fov = 59.4, Fog = 0.13 },
			{ T = 2.785, Position = V(-1111, 120.5, 558.2), LookAt = V(-811.1, 115.9, 558.5), Fov = 59.2, Fog = 0.1 },
			{ T = 2.949, Position = V(-985.8, 119, 558.3), LookAt = V(-685.8, 114.3, 558.8), Fov = 59.1, Fog = 0.07 },
			{ T = 3.113, Position = V(-863.1, 117.4, 558.4), LookAt = V(-563.1, 112.8, 559.2), Fov = 58.9, Fog = 0.04 },
			{ T = 3.277, Position = V(-743.1, 115.8, 558.5), LookAt = V(-443.1, 111.1, 559.7), Fov = 58.7, Fog = 0.01 },
			{ T = 3.441, Position = V(-626.1, 114.1, 558.7), LookAt = V(-326.2, 109.4, 560.5), Fov = 58.6, Fog = -0.02 },
			{ T = 3.604, Position = V(-512.6, 112.3, 558.8), LookAt = V(-212.6, 107.6, 561.4), Fov = 58.4, Fog = -0.05 },
			{ T = 3.809, Position = V(-375.9, 109.9, 558.9), LookAt = V(-76, 105.2, 563.2), Fov = 58.2, Fog = -0.08 },
			{ T = 4.014, Position = V(-245.8, 107.3, 559), LookAt = V(54, 102.5, 565.9), Fov = 58, Fog = -0.12 },
			{ T = 4.219, Position = V(-123.1, 104.3, 559), LookAt = V(176.6, 99.4, 569.3), Fov = 58, Fog = -0.15 },
			{ T = 4.424, Position = V(-8.6, 101.1, 559), LookAt = V(291, 96.1, 573.8), Fov = 58, Fog = -0.18 },
			{ T = 4.68, Position = V(122.3, 97, 559), LookAt = V(421.4, 91.6, 581.8), Fov = 58, Fog = -0.22 },
			{ T = 4.936, Position = V(238.8, 92.6, 559), LookAt = V(536.9, 86.8, 592.6), Fov = 58, Fog = -0.26 },
			{ T = 5.256, Position = V(364.5, 86.8, 559), LookAt = V(660.1, 80.3, 609.8), Fov = 58, Fog = -0.3 },
			-- 2. Puerta de columnas POR ABAJO (columnas en X 605 y 629; hueco del centro
			--    Z 556-562: aquí la cámara va en línea recta por Z 559).
			{ T = 5.656, Position = V(492.5, 77.8, 559), LookAt = V(782.2, 69.7, 636.8), Fov = 58.2, Fog = -0.27 },
			{ T = 5.911, Position = V(559.9, 73, 559), LookAt = V(843.6, 63.6, 656.2), Fov = 59, Fog = -0.26 },
			{ T = 6.083, Position = V(599.9, 73, 559), LookAt = V(879.2, 62.7, 668.2), Fov = 59.6, Fog = -0.25 },
			{ T = 6.254, Position = V(635.9, 73, 559), LookAt = V(909.6, 61.5, 681.2), Fov = 60.2, Fog = -0.24 },
			{ T = 6.399, Position = V(662.2, 74, 567.3), LookAt = V(931.5, 61.6, 699), Fov = 60.7, Fog = -0.23 },
			-- 3. Mercado a nivel de piso: pasa sobre el portal norte, baja al patio por el
			--    lado poniente viendo los puestos y sale sobre el portal sur.
			{ T = 6.712, Position = V(691.5, 79, 611.8), LookAt = V(950.9, 64, 761.7), Fov = 61.7, Fog = -0.22 },
			{ T = 7.212, Position = V(713.4, 86, 679.9), LookAt = V(962.4, 66.7, 846.1), Fov = 62, Fog = -0.2 },
			{ T = 7.712, Position = V(726.9, 91.5, 739.2), LookAt = V(976, 67.6, 904.6), Fov = 62, Fog = -0.19 },
			{ T = 8.212, Position = V(736.8, 93.4, 792.5), LookAt = V(994.4, 65, 943.6), Fov = 62, Fog = -0.19 },
			{ T = 8.712, Position = V(743.7, 85.5, 841.1), LookAt = V(1011, 53.3, 973.3), Fov = 62, Fog = -0.19 },
			{ T = 9.212, Position = V(748.3, 78, 887.5), LookAt = V(1020.5, 42.9, 1008.6), Fov = 62, Fog = -0.18 },
			{ T = 9.712, Position = V(752.3, 82.2, 934.2), LookAt = V(1022.3, 45.5, 1059.7), Fov = 62, Fog = -0.18 },
			{ T = 10.212, Position = V(752.2, 94.1, 982.1), LookAt = V(1012.9, 57.4, 1125.9), Fov = 62, Fog = -0.17 },
			-- 4. Puerto: pasa por el embarcadero viendo los muelles de reojo (breve).
			{ T = 10.712, Position = V(763.1, 88.9, 1033.7), LookAt = V(1010.9, 53.9, 1199.1), Fov = 61.6, Fog = -0.17 },
			{ T = 11.212, Position = V(794.4, 75.6, 1081.3), LookAt = V(1032.7, 43.9, 1260.8), Fov = 60.6, Fog = -0.16 },
			{ T = 11.712, Position = V(847.2, 69, 1117.9), LookAt = V(1085.4, 42.3, 1298.3), Fov = 59.6, Fog = -0.16 },
			{ T = 12.212, Position = V(916.9, 73.2, 1130.2), LookAt = V(1164.8, 52.8, 1297.9), Fov = 58.6, Fog = -0.16 },
			-- 5. Cruza el sur del recinto hacia la Casa de los Jaguares (su pirámide de
			--    reojo). Desde aquí la cámara gira como dron: órbita a ritmo parejo.
			{ T = 12.712, Position = V(993.3, 83.4, 1115.3), LookAt = V(1256.3, 70.3, 1259.2), Fov = 58.2, Fog = -0.15 },
			{ T = 13.212, Position = V(1073.5, 93, 1088.1), LookAt = V(1352.2, 87.9, 1199.1), Fov = 58.7, Fog = -0.15 },
			{ T = 13.712, Position = V(1158.5, 98.8, 1058.2), LookAt = V(1450.7, 101.5, 1125.9), Fov = 59.2, Fog = -0.15 },
			{ T = 14.212, Position = V(1244.9, 104.2, 1022.9), LookAt = V(1544.4, 113.8, 1037.3), Fov = 59.7, Fog = -0.16 },
			{ T = 14.712, Position = V(1330.3, 109.9, 981.8), LookAt = V(1626.2, 124.7, 934.6), Fov = 59.8, Fog = -0.16 },
			{ T = 15.112, Position = V(1399.9, 112, 951), LookAt = V(1683.4, 129.2, 854.4), Fov = 59.5, Fog = -0.16 },
			{ T = 15.512, Position = V(1470.8, 110.3, 924.1), LookAt = V(1733.9, 127.9, 781.1), Fov = 59.2, Fog = -0.17 },
			{ T = 15.912, Position = V(1541.7, 108.1, 898.7), LookAt = V(1776.9, 124.3, 713.2), Fov = 58.9, Fog = -0.17 },
			{ T = 16.312, Position = V(1612, 109.3, 873.6), LookAt = V(1812.6, 121.9, 650.9), Fov = 58.6, Fog = -0.17 },
			{ T = 16.712, Position = V(1681.3, 113, 847.8), LookAt = V(1841.5, 120.3, 594.3), Fov = 58.2, Fog = -0.17 },
			{ T = 17.112, Position = V(1748.7, 119.2, 818.9), LookAt = V(1863.9, 119.5, 541.8), Fov = 58, Fog = -0.18 },
			-- 6. Sube por el oriente sobre el centro palaciego, viendo el palacio al norte.
			{ T = 17.512, Position = V(1807.4, 127.4, 776.4), LookAt = V(1874, 119.6, 484), Fov = 58, Fog = -0.18 },
			{ T = 17.912, Position = V(1839.8, 135.8, 711.2), LookAt = V(1855.3, 119.3, 412), Fov = 58, Fog = -0.18 },
			{ T = 18.312, Position = V(1853, 142, 638.9), LookAt = V(1814.8, 117, 342.3), Fov = 58, Fog = -0.18 },
			{ T = 18.712, Position = V(1853.3, 146.5, 565), LookAt = V(1759.7, 113.9, 281.9), Fov = 58, Fog = -0.19 },
			{ T = 19.112, Position = V(1848.6, 150, 491.7), LookAt = V(1700.3, 111.7, 233.7), Fov = 58, Fog = -0.19 },
			{ T = 19.432, Position = V(1838.8, 151.9, 434.3), LookAt = V(1649.6, 110.6, 205.2), Fov = 58, Fog = -0.19 },
			{ T = 19.752, Position = V(1822.1, 152.5, 379.2), LookAt = V(1596.5, 110.2, 186.1), Fov = 58, Fog = -0.19 },
			{ T = 20.072, Position = V(1795.2, 151.8, 329.1), LookAt = V(1539.5, 110.4, 177.8), Fov = 58, Fog = -0.19 },
			{ T = 20.392, Position = V(1755.9, 149.6, 288.5), LookAt = V(1477.6, 111.1, 183.4), Fov = 58, Fog = -0.2 },
			{ T = 20.712, Position = V(1707.6, 146.6, 259.1), LookAt = V(1414.7, 112.8, 203.5), Fov = 58, Fog = -0.2 },
			-- 7. Al poniente sobre la Casa de las Águilas.
			{ T = 21.032, Position = V(1653.5, 143.2, 241.6), LookAt = V(1354.8, 115.6, 237.3), Fov = 58, Fog = -0.2 },
			{ T = 21.352, Position = V(1597.2, 140.7, 230.2), LookAt = V(1301.7, 120.2, 277.6), Fov = 58, Fog = -0.21 },
			{ T = 21.672, Position = V(1539.8, 138.9, 224), LookAt = V(1256.5, 126.1, 321.8), Fov = 58, Fog = -0.21 },
			{ T = 21.992, Position = V(1482.2, 137.8, 221.9), LookAt = V(1219.8, 132.8, 367.3), Fov = 58, Fog = -0.22 },
			{ T = 22.312, Position = V(1425.3, 137.6, 224.8), LookAt = V(1192, 139.8, 413.4), Fov = 58, Fog = -0.23 },
			{ T = 22.632, Position = V(1370.3, 139, 233), LookAt = V(1173, 147.5, 458.9), Fov = 58, Fog = -0.23 },
			{ T = 22.952, Position = V(1317.6, 141.4, 244.5), LookAt = V(1162.4, 155.1, 500.9), Fov = 58, Fog = -0.24 },
			{ T = 23.272, Position = V(1268.6, 144.7, 260.8), LookAt = V(1160, 162.1, 539.9), Fov = 58.3, Fog = -0.25 },
			-- 8. Gira hacia el templo de Quetzalcóatl, pasa por encima de su techo y aparece
			--    el Templo Mayor; se acerca despacio y se queda de fondo del menú.
			{ T = 23.592, Position = V(1224.7, 148.8, 283), LookAt = V(1165.9, 168.5, 576.5), Fov = 58.6, Fog = -0.25 },
			{ T = 23.912, Position = V(1186, 153.6, 308.9), LookAt = V(1178.8, 174.3, 608.1), Fov = 58.9, Fog = -0.26 },
			{ T = 24.232, Position = V(1152.7, 159.7, 337.1), LookAt = V(1197.2, 180.1, 633.1), Fov = 59.2, Fog = -0.26 },
			{ T = 24.552, Position = V(1124.7, 166.8, 366.8), LookAt = V(1219.6, 186, 650.7), Fov = 59.6, Fog = -0.27 },
			{ T = 24.872, Position = V(1102.6, 174.6, 397.4), LookAt = V(1245.1, 192, 660.8), Fov = 59.9, Fog = -0.28 },
			{ T = 25.192, Position = V(1087.3, 183.4, 428.7), LookAt = V(1273.3, 198.4, 663.6), Fov = 59.8, Fog = -0.28 },
			{ T = 25.512, Position = V(1079.5, 192.6, 459.6), LookAt = V(1303.3, 205.2, 659), Fov = 59.5, Fog = -0.29 },
			{ T = 25.832, Position = V(1080.3, 201.2, 489.1), LookAt = V(1335.2, 211.5, 646.9), Fov = 59.2, Fog = -0.3 },
			{ T = 26.232, Position = V(1092.6, 210.1, 520.6), LookAt = V(1374.7, 218, 622.4), Fov = 58.8, Fog = -0.3 },
			{ T = 26.732, Position = V(1123.9, 214, 543.2), LookAt = V(1420.9, 220.1, 585), Fov = 58.3, Fog = -0.3 },
			{ T = 27.232, Position = V(1158.1, 211.1, 551.3), LookAt = V(1457.9, 216.9, 557.4), Fov = 57.8, Fog = -0.3 },
			{ T = 27.732, Position = V(1188.8, 204.1, 554.7), LookAt = V(1488.7, 211.1, 549.2), Fov = 57.5, Fog = -0.3 },
			{ T = 28.232, Position = V(1216.3, 195.7, 555.8), LookAt = V(1516.1, 205.3, 549.2), Fov = 57.2, Fog = -0.3 },
			{ T = 28.732, Position = V(1240.6, 187.6, 556.3), LookAt = V(1540.3, 200.3, 548.6), Fov = 56.8, Fog = -0.3 },
			{ T = 29.232, Position = V(1261.2, 180, 556.2), LookAt = V(1560.6, 196.2, 548), Fov = 56.5, Fog = -0.3 },
			{ T = 29.732, Position = V(1276.5, 174.3, 556.1), LookAt = V(1575.7, 193.8, 547.5), Fov = 56.2, Fog = -0.3 },
			{ T = 30, Position = V(1282.2, 172.2, 556), LookAt = V(1581.3, 193.2, 547.4), Fov = 56, Fog = -0.3 },
		} :: { Key },

		-- Pasos del embudo de métricas (AnalyticsService, solo en el juego
		-- publicado). Segundo de la ruta en que se cuenta cada paso.
		FunnelSteps = {
			{ Name = "Started", At = 0 },
			{ Name = "Gate", At = 5.8 },
			{ Name = "Market", At = 8.4 },
			{ Name = "Jaguars", At = 15 },
			{ Name = "Temple", At = 26.5 },
		},

		-- Puntos que el servidor precarga para este jugador (streaming): uno
		-- por zona que ve la cámara. El primero se espera completo (en negro,
		-- máximo MaxPrefetchWait); los demás siguen cargando durante el vuelo.
		Prefetch = {
			V(-2200, 56, 558), -- calzada
			V(-300, 56, 558), -- entrada a la ciudad
			V(800, 56, 900), -- puerta, mercado y puerto
			V(1650, 56, 850), -- Casa de los Jaguares
			V(1800, 56, 320), -- centro palaciego y Casa de las Águilas
			V(1300, 56, 500), -- Calmécac, Quetzalcóatl y Templo Mayor
		},
	},

	------------------------------------------------------------ Short

	-- Para quien ya vio la Full: solo el final de la misma ruta (desde este
	-- segundo), por encima del templo de Quetzalcóatl hasta el Templo Mayor.
	Short = {
		FromT = 24,
		Prefetch = {
			V(1300, 56, 500),
		},
	},

	------------------------------------------------------------ Menú

	-- Fondo del menú: la cámara se queda en el último punto de la ruta y se
	-- mece despacio alrededor del Templo Mayor (nunca se queda quieta).
	Menu = {
		DriftDegrees = 7, -- cuánto gira alrededor del templo (ida y vuelta)
		DriftUp = 5, -- cuánto sube y baja (studs)
		DriftSeconds = 36, -- una ida y vuelta completa
		-- Foco de streaming mientras está el menú (que no se descargue el templo).
		Focus = V(1450, 56, 550),
		FocusSeconds = 900,
	},

	-- Con Jugar: la cámara baja desde el templo hasta el personaje.
	Landing = {
		Speed = 300, -- studs por segundo en promedio
		MinSeconds = 3,
		MaxSeconds = 5.5,
		ApproachBack = 70, -- el penúltimo punto: detrás y arriba del jugador
		ApproachUp = 38,
		CruiseHeight = 170, -- altura mínima del punto medio (sobre los techos)
	},

	-- Tarjeta de rol al entrar (Strings: INTRO_ROLE_LABEL, ROLE_*, ROLE_INFO_*).
	RoleCardSeconds = 6,
	-- A los nuevos les sale "Elige tu personaje" al entrar: la tarjeta espera
	-- a que elijan (máximo estos segundos; si tardan más, no sale).
	OutfitWaitSeconds = 180,

	-- Distancia de la cámara al personaje al final (la de Roblox es 12.5).
	EndDistance = 12.5,
	EndPitch = 14, -- grados hacia abajo
}
