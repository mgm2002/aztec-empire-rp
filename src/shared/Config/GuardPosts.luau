--!strict
-- Guardias fijos del recinto (Max, 15-dic): NPC quietos que montan guardia.
-- Los pone GuardPostService (servidor). Mismo traje que los guardias del
-- Séquito (Config.Outfits.Npcs.Guardia: águila o jaguar con lanza).
--
--   * 2 afuera de cada una de las 2 entradas de la Casa de Águilas
--     (Puerta_Aguilas_Oeste = pórtico oeste, Puerta_Aguilas_Sur = Pórtico de
--     los Pregones).
--   * 2 afuera de cada una de las 2 puertas de la barda del recinto
--     (Puerta_Barda_Poniente y Puerta_Barda_Sur), frente a los pilares, sin
--     tapar el paso (la barda se abre y se cierra con la ley).
--   * 4 en el Gran Salón del Trono, en espejo sobre el pasillo: 2 al pie del
--     estrado mirando a quien llega y 2 a media sala, frente a las columnas
--     del centro, mirando al pasillo (calle de honor).
--
-- Todo se mide desde el mapa al arrancar, así que si la puerta o el trono se
-- mueven, los guardias los siguen:
--   Puertas  desde la pieza "Vano" de la puerta y su atributo Interior.
--            Side = studs del centro del vano a cada guardia (a los 2 lados).
--            Out  = studs hacia afuera desde el centro del vano.
--   Trono    desde el asiento con la etiqueta ThroneSpawn (del Model con
--            atributo Trono = ThroneName). Forward = studs hacia donde mira el
--            trono (hacia la sala); Side = studs a su derecha (negativo =
--            izquierda). Face: "Front" mira hacia la entrada de la sala,
--            "Aisle" mira al pasillo central.
-- La altura sale de un rayo hacia el piso (solo piezas con colisión).
--
-- Guardias extra sin tocar código: en Studio pon una Part anclada (puede ser
-- invisible y sin colisión) donde quieras uno, con la etiqueta de Tag
-- ("GuardPost"). El guardia se para encima mirando hacia el frente de la Part.
--
-- En Studio (chat): /guardias imprime dónde quedó cada uno;
-- /guardias rehacer los vuelve a poner (tras mover una puerta o un GuardPost).

export type DoorPost = { Door: string, Side: number, Out: number }
export type ThronePost = { Name: string, Forward: number, Side: number, Face: string }

return {
	Enabled = true,

	Outfit = "Guardia", -- clave de Config.Outfits.Npcs
	Tag = "GuardPost", -- Parts que marcan un guardia extra

	-- Sólidos: los jugadores chocan con ellos como con una columna (no los
	-- atraviesan). false = se pueden atravesar.
	Solid = true,
	ShowName = false, -- sin letrero sobre la cabeza

	-- Medidas revisadas en MALLAS.rbxl (15-dic): cada guardia queda a un lado
	-- del vano, sin tapar la entrada ni chocar con muros, columnas o escalones.
	Doors = {
		{ Door = "Puerta_Aguilas_Oeste", Side = 10.2, Out = 3.0 }, -- en línea con las columnas del pórtico
		{ Door = "Puerta_Aguilas_Sur", Side = 5.6, Out = 4.6 }, -- muro del pórtico a 0.2 studs del de la derecha
		{ Door = "Puerta_Barda_Poniente", Side = 12.2, Out = 7.0 }, -- afuera hay un escalón del Coatepantli: no pasar de 12.2
		{ Door = "Puerta_Barda_Sur", Side = 13.8, Out = 7.0 }, -- frente a cada pilar de la portada
	} :: { DoorPost },

	ThroneName = "Casa_de_Aguilas",
	Throne = {
		{ Name = "Estrado_Izq", Forward = 10.2, Side = -8.5, Face = "Front" },
		{ Name = "Estrado_Der", Forward = 10.2, Side = 8.5, Face = "Front" },
		{ Name = "Sala_Izq", Forward = 82.55, Side = -9.5, Face = "Aisle" },
		{ Name = "Sala_Der", Forward = 82.55, Side = 9.5, Face = "Aisle" },
	} :: { ThronePost },

	-- Rayo al piso: empieza esto arriba de la altura de referencia y baja
	-- RayUp + RayDown. Sin piso, se queda a la altura de referencia.
	RayUp = 4,
	RayDown = 10,

	IdleAnimation = "rbxassetid://507766666", -- respirar (la de R15 de Roblox)
}
