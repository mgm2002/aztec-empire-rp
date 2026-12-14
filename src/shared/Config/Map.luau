--!strict
-- Mapa a pantalla completa (MapController + MapService), pedido de Max
-- el 14-dic: se abre con el botón Mapa (o la tecla M) y muestra todo el
-- Terreno, el punto del jugador, su casa y los demás jugadores.
--
-- La imagen es una vista cenital con el norte (-Z) arriba y X creciendo a
-- la derecha. Roblox baja toda imagen subida a 1024 x 1024, así que cada
-- capa va partida en Cols x Rows piezas (de izquierda a derecha y de arriba
-- abajo). La capa "Ciudad" va encima de "Cuenca" con más detalle.
-- Imágenes base y script de piezas: /mnt/project-files/mapa/gta/ (proyecto).
-- Si una capa no tiene sus ids, no se dibuja (el mapa queda con el agua de
-- fondo y los puntos).

export type Layer = {
	Name: string,
	X0: number, -- esquina superior izquierda (studs, X y Z)
	Z0: number,
	Size: number, -- studs por lado (las capas son cuadradas)
	Cols: number,
	Rows: number,
	Images: { string }, -- rbxassetid://..., Cols * Rows piezas
}

return {
	Key = Enum.KeyCode.M, -- abre y cierra el mapa en computadora

	-- Medidas del Terreno (Config.World.MapSizeStuds, centrado en 0, 0).
	WorldX0 = -5376,
	WorldZ0 = -5376,
	WorldSize = 10752,

	Layers = {
		{
			Name = "Cuenca",
			X0 = -5376,
			Z0 = -5376,
			Size = 10752,
			Cols = 2,
			Rows = 2,
			Images = { "", "", "", "" },
		},
		{
			Name = "Ciudad",
			X0 = -1450,
			Z0 = -2000,
			Size = 5000,
			Cols = 3,
			Rows = 3,
			Images = { "", "", "", "", "", "", "", "", "" },
		},
	} :: { Layer },

	-- Color de fondo (agua del lago) donde no hay imagen.
	Water = Color3.fromRGB(34, 84, 98),

	-- Acercamiento: studs que caben en el lado corto de la pantalla.
	OpenSpan = 2600, -- al abrir, centrado en el jugador
	MaxSpan = 11800, -- lo más lejos (se ve toda la cuenca)
	MinSpan = 500, -- lo más cerca
	-- Por debajo de este acercamiento se ven nombres de jugadores y lugares.
	NamesSpan = 3400,

	-- El servidor publica la posición de cada jugador en el atributo
	-- MapaPos cada PositionSeconds (con StreamingEnabled el cliente no
	-- tiene los personajes lejanos). Solo si se movió más de MinMove studs.
	PositionSeconds = 1,
	MinMove = 4,
	ShowOtherPlayers = true,

	-- Lugares con nombre (clave de Strings y posición X, Z).
	Places = {
		{ Key = "MAP_PLACE_TEMPLO_MAYOR", X = 1580, Z = 544 },
		{ Key = "MAP_PLACE_EAGLES", X = 1531, Z = 185 },
		{ Key = "MAP_PLACE_JAGUARS", X = 1531, Z = 904 },
		{ Key = "MAP_PLACE_CALMECAC", X = 858, Z = 258 },
		{ Key = "MAP_PLACE_BALLGAME", X = 847, Z = 544 },
		{ Key = "MAP_PLACE_MARKET", X = 846, Z = 1001 },
		{ Key = "MAP_PLACE_CAUSEWAY_N", X = 1218, Z = -3100 },
		{ Key = "MAP_PLACE_CAUSEWAY_W", X = -2400, Z = 558 },
		{ Key = "MAP_PLACE_CAUSEWAY_S", X = 1218, Z = 3000 },
	},
}
