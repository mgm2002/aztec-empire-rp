--!strict
-- Etiquetas (CollectionService) que se ponen a las piezas del mapa en Studio.
-- El código encuentra cada lugar por su etiqueta, nunca por su nombre.
-- En Studio: selecciona la pieza > Propiedades > Etiquetas (Tags) > +.

return {
	PeasantSpawn = "PeasantSpawn", -- SpawnLocations fuera de la ciudad
	CitySpawn = "CitySpawn", -- SpawnLocations dentro de la ciudad
	ThroneSpawn = "ThroneSpawn", -- donde aparece el Emperador, en el palacio
	Npc = "Npc", -- modelo R15 de un NPC de ambiente (atributo NpcType: Campesino, Cargador, Comerciante, Guardia, Sacerdote)
	PrisonSpawn = "PrisonSpawn", -- celda de la prisión
	CityZone = "CityZone", -- bloques invisibles que cubren Tenochtitlan
	CitizenGate = "CitizenGate", -- puesto de la calzada donde se compra la ciudadanía
	WarriorSign = "WarriorSign", -- letrero del cuartel donde un Ciudadano se alista como Guerrero
	JobBoard = "JobBoard", -- tablero de trabajos (atributo Zone = "Outside" o "City")
	JobSpot = "JobSpot", -- lugar de una tarea (atributo Job)
	ShopStall = "ShopStall", -- puesto del tianguis (atributo Stall)
	House = "House", -- modelo de casa (atributo Tier = 1, 2 o 3) con Door, Sign y Petate
	HouseDoor = "HouseDoor", -- Model "Puerta_Principal" dentro de una casa (lo pone tools/puertas/ColocarPuertas.luau)
	Bath = "Bath", -- baño público abierto
	Altar = "Altar", -- Model de altar de ofrenda (atributo Dios) con Part Aviso (lo pone tools/arte/ColocarArte.luau)
	Idol = "Idolo", -- ídolo o figura de un dios en un templo (atributo Dios, ver Config.Idols)
}
