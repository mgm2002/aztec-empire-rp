--[[
	CasaClaseBaja
	Construye la casa de clase baja de Aztec Empire RP con Parts.
	Se corre en Studio (no en el juego) y deja un Model "CasaClaseBaja"
	listo para clonarse: PrimaryPart = la plataforma de piedra, etiqueta
	de CollectionService "House" y atributo Clase = "Baja".

	ESTE ARCHIVO SE GENERA con tools/casas/generate.py. Para cambiar la casa,
	cambia generate.py y vuelve a correrlo; no edites la lista de piezas a mano.

	Uso (barra "Ejecutar un comando" de Studio):
	    require(game.ServerStorage.CasaClaseBaja)()

	Sin opciones, la casa aparece en Workspace sobre el suelo, en el punto
	que estás mirando con la cámara. Opciones:
	    require(game.ServerStorage.CasaClaseBaja)({
	        Posicion = CFrame.new(100, 52, 300),  -- dónde va el centro de la base (suelo)
	        Girar = 90,          -- grados alrededor de Y (el frente mira a -Z sin girar)
	        Detalle = "Alto",    -- "Bajo" quita adornos pequeños (para muchas copias)
	        Fuego = true,        -- fuego en el fogón del patio
	        Luz = true,          -- luz del fogón (sin sombras)
	        Etiquetas = true,    -- etiqueta "House" y atributo Clase
	        Parent = workspace,  -- o game.ServerStorage para guardarla como plantilla
	    })

	Partes: 432 con Detalle "Alto", 262 con Detalle "Bajo". Todas ancladas.
	Los cuartos no tienen puertas que cierren (solo cortinas recogidas):
	la familia duerme en petates en el patio abierto.
	Piezas con nombre útil para el código del juego: "Entrada" (invisible,
	frente a la puerta), "Petate", "Fogon".
]]

local CollectionService = game:GetService("CollectionService")

local DEFAULTS = {
	Posicion = nil,
	Girar = 0,
	Detalle = "Alto",
	Fuego = true,
	Luz = true,
	Etiquetas = true,
	Parent = nil,
	Nombre = "CasaClaseBaja",
}

local function mat(name, fallback)
	local ok, m = pcall(function()
		return Enum.Material[name]
	end)
	if ok and m then
		return m
	end
	return Enum.Material[fallback]
end

local COLORS = {
	Cal = Color3.fromRGB(240, 236, 226),
	Zocalo = Color3.fromRGB(178, 74, 46),
	Cenefa = Color3.fromRGB(170, 70, 48),
	Greca = Color3.fromRGB(238, 226, 200),
	Piedra = Color3.fromRGB(176, 170, 158),
	PiedraClara = Color3.fromRGB(196, 190, 178),
	PiedraOscura = Color3.fromRGB(120, 114, 104),
	Tierra = Color3.fromRGB(178, 148, 106),
	PisoCuarto = Color3.fromRGB(214, 200, 172),
	Madera = Color3.fromRGB(112, 74, 44),
	MaderaClara = Color3.fromRGB(150, 108, 66),
	Paja = Color3.fromRGB(198, 166, 100),
	Barro = Color3.fromRGB(164, 84, 50),
	BarroOscuro = Color3.fromRGB(122, 62, 40),
	Ceniza = Color3.fromRGB(56, 50, 46),
	Petate = Color3.fromRGB(210, 180, 116),
	TelaAmarilla = Color3.fromRGB(226, 182, 46),
	TelaVerde = Color3.fromRGB(54, 132, 92),
	TelaRoja = Color3.fromRGB(178, 48, 52),
	TelaRosa = Color3.fromRGB(204, 92, 128),
	TelaAzul = Color3.fromRGB(52, 108, 160),
	Maiz = Color3.fromRGB(232, 196, 70),
}

local MATERIALS = {
	Plaster = mat("Plaster", "Limestone"),
	Brick = mat("Brick", "Brick"),
	Slate = mat("Slate", "Slate"),
	Cobblestone = mat("Cobblestone", "Cobblestone"),
	Ground = mat("Ground", "Sand"),
	Wood = mat("Wood", "Wood"),
	WoodPlanks = mat("WoodPlanks", "WoodPlanks"),
	Fabric = mat("Fabric", "Fabric"),
	Grass = mat("Grass", "Fabric"),
	Smooth = mat("SmoothPlastic", "SmoothPlastic"),
	Basalt = mat("Basalt", "Slate"),
	Invisible = mat("SmoothPlastic", "SmoothPlastic"),
}

-- { grupo, nombre, tamaño x, y, z, posición x, y, z, color, material, [rot], [cls], [shape], [f] }
-- f: c = sin colisión, s = sin sombra, d = solo Detalle "Alto", i = invisible,
--    p = PrimaryPart, f = fuego y luz
local PARTS = {
	{ "Plataforma", "Plataforma", 59, 1.7, 44, -3.5, 0.85, 0, "Piedra", "Brick", f = "p" },
	{ "Plataforma", "Cornisa", 59.5, 0.3, 44.5, -3.5, 1.85, 0, "PiedraClara", "Slate" },
	{ "Plataforma", "Escalon", 6, 2, 1.2, 7.5, 1, -22.85, "PiedraClara", "Slate" },
	{ "Plataforma", "Escalon", 6, 1.333, 1.2, 7.5, 0.667, -24.05, "PiedraClara", "Slate" },
	{ "Plataforma", "Escalon", 6, 0.667, 1.2, 7.5, 0.333, -25.25, "PiedraClara", "Slate" },
	{ "Plataforma", "Alfarda", 0.8, 2.6, 3.9, 10.9, 1.3, -24.2, "Piedra", "Brick", cls = "WedgePart" },
	{ "Plataforma", "Alfarda", 0.8, 2.6, 3.9, 4.1, 1.3, -24.2, "Piedra", "Brick", cls = "WedgePart" },
	{ "Pisos", "Patio", 33, 0.15, 10, -5.5, 2.075, -13, "Tierra", "Ground" },
	{ "Pisos", "Patio", 22, 0.15, 14, 0, 2.075, -1, "Tierra", "Ground" },
	{ "Pisos", "PisoCuarto", 10, 0.4, 24, 17, 2.2, -6, "PisoCuarto", "Plaster" },
	{ "Pisos", "PisoCuarto", 44, 0.4, 12, 0, 2.2, 12, "PisoCuarto", "Plaster" },
	{ "Pisos", "PisoCuarto", 10, 0.4, 13, -17, 2.2, -0.5, "PisoCuarto", "Plaster" },
	{ "Pisos", "Banqueta", 22, 0.4, 1.4, 0, 2.2, 5.3, "PisoCuarto", "Plaster" },
	{ "Muros", "Zocalo", 6.75, 2.4, 1, 19.625, 3.2, 18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 6.75, 8.6, 1, 19.625, 8.7, 18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 2.5, 2.4, 1, 15, 3.2, 18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 2.5, 2.6, 1, 15, 5.7, 18.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 2.5, 3.5, 1, 15, 11.25, 18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 27.5, 2.4, 1, 0, 3.2, 18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 27.5, 8.6, 1, 0, 8.7, 18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 2.5, 2.4, 1, -15, 3.2, 18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 2.5, 2.6, 1, -15, 5.7, 18.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 2.5, 3.5, 1, -15, 11.25, 18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 6.75, 2.4, 1, -19.625, 3.2, 18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 6.75, 8.6, 1, -19.625, 8.7, 18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 11.75, 22.5, 3.2, -13.125, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 11.75, 22.5, 8.7, -13.125, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 2.5, 22.5, 3.2, -6, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 2.6, 2.5, 22.5, 5.7, -6, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 2.5, 22.5, 11.25, -6, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 15.5, 22.5, 3.2, 3, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 15.5, 22.5, 8.7, 3, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 2.5, 22.5, 3.2, 12, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 2.6, 2.5, 22.5, 5.7, 12, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 2.5, 22.5, 11.25, 12, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 4.75, 22.5, 3.2, 15.625, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 4.75, 22.5, 8.7, 15.625, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 6.75, -22.5, 3.2, -4.625, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 6.75, -22.5, 8.7, -4.625, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 2.5, -22.5, 3.2, 0, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 2.6, 2.5, -22.5, 5.7, 0, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 2.5, -22.5, 11.25, 0, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 9.5, -22.5, 3.2, 6, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 9.5, -22.5, 8.7, 6, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 2.5, -22.5, 3.2, 12, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 2.6, 2.5, -22.5, 5.7, 12, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 2.5, -22.5, 11.25, 12, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 4.75, -22.5, 3.2, 15.625, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 4.75, -22.5, 8.7, 15.625, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 3.5, 2.4, 1, 20.25, 3.2, -18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 3.5, 8.6, 1, 20.25, 8.7, -18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 3, 2.4, 1, 17, 3.2, -18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 3, 2.6, 1, 17, 5.7, -18.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 3, 3.5, 1, 17, 11.25, -18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 4.5, 2.4, 1, 13.25, 3.2, -18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 4.5, 8.6, 1, 13.25, 8.7, -18.5, "Cal", "Plaster" },
	{ "Muros", "Dintel", 3.3, 0.5, 0.3, 15, 9.75, 19.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 2.9, 0.3, 0.3, 15, 6.85, 19.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Dintel", 3.3, 0.5, 0.3, -15, 9.75, 19.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 2.9, 0.3, 0.3, -15, 6.85, 19.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Dintel", 0.3, 0.5, 3.3, 23.15, 9.75, -6, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 0.3, 0.3, 2.9, 23.15, 6.85, -6, "Madera", "Wood", f = "s" },
	{ "Muros", "Dintel", 0.3, 0.5, 3.3, 23.15, 9.75, 12, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 0.3, 0.3, 2.9, 23.15, 6.85, 12, "Madera", "Wood", f = "s" },
	{ "Muros", "Dintel", 0.3, 0.5, 3.3, -23.15, 9.75, 0, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 0.3, 0.3, 2.9, -23.15, 6.85, 0, "Madera", "Wood", f = "s" },
	{ "Muros", "Dintel", 0.3, 0.5, 3.3, -23.15, 9.75, 12, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 0.3, 0.3, 2.9, -23.15, 6.85, 12, "Madera", "Wood", f = "s" },
	{ "Muros", "Dintel", 3.8, 0.5, 0.3, 17, 9.75, -19.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 3.4, 0.3, 0.3, 17, 6.85, -19.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Zocalo", 1, 2.4, 12, 11.5, 3.2, -12, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 12, 11.5, 8.7, -12, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 4, 11.5, 11.25, -4, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 8, 11.5, 3.2, 2, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 8, 11.5, 8.7, 2, "Cal", "Plaster" },
	{ "Muros", "Dintel", 0.3, 0.5, 4.8, 10.85, 9.75, -4, "Madera", "Wood", f = "s" },
	{ "Muros", "Cortina", 0.15, 7.1, 0.88, 10.875, 5.95, -5.56, "TelaVerde", "Fabric", f = "cs" },
	{ "Muros", "Cortina", 0.15, 7.1, 0.88, 10.875, 5.95, -2.44, "TelaVerde", "Fabric", f = "cs" },
	{ "Muros", "Zocalo", 4, 2.4, 1, 10, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 4, 8.6, 1, 10, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 4, 3.5, 1, 6, 11.25, 6.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 5, 2.4, 1, 1.5, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 5, 8.6, 1, 1.5, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 9, 3, 1, -5.5, 11.5, 6.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 2, 2.4, 1, -11, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 2, 8.6, 1, -11, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Dintel", 4.8, 0.5, 0.3, 6, 9.75, 5.85, "Madera", "Wood", f = "s" },
	{ "Muros", "Cortina", 0.88, 7.1, 0.15, 7.56, 5.95, 5.875, "TelaAmarilla", "Fabric", f = "cs" },
	{ "Muros", "Cortina", 0.88, 7.1, 0.15, 4.44, 5.95, 5.875, "TelaVerde", "Fabric", f = "cs" },
	{ "Muros", "Viga", 9.8, 0.8, 0.6, -5.5, 9.9, 6, "Madera", "Wood" },
	{ "Muros", "Basa", 1.5, 0.5, 1.5, -3.5, 2.65, 6.25, "PiedraClara", "Slate" },
	{ "Muros", "Columna", 1, 6.6, 1, -3.5, 6.2, 6.25, "Madera", "Wood" },
	{ "Muros", "Basa", 1.5, 0.5, 1.5, -7.5, 2.65, 6.25, "PiedraClara", "Slate" },
	{ "Muros", "Columna", 1, 6.6, 1, -7.5, 6.2, 6.25, "Madera", "Wood" },
	{ "Muros", "Cortina", 1.98, 7.1, 0.15, -1.99, 5.95, 5.875, "TelaRoja", "Fabric", f = "cs" },
	{ "Muros", "Cortina", 1.98, 7.1, 0.15, -9.01, 5.95, 5.875, "TelaRoja", "Fabric", f = "cs" },
	{ "Muros", "Zocalo", 1, 2.4, 4.75, -11.5, 3.2, -4.625, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 4.75, -11.5, 8.7, -4.625, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 2.5, -11.5, 3.2, -1, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 2.6, 2.5, -11.5, 5.7, -1, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 2.5, -11.5, 11.25, -1, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 5.75, -11.5, 3.2, 3.125, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 5.75, -11.5, 8.7, 3.125, "Cal", "Plaster" },
	{ "Muros", "Dintel", 0.3, 0.5, 3.3, -10.85, 9.75, -1, "Madera", "Wood", f = "s" },
	{ "Muros", "Repisa", 0.3, 0.3, 2.9, -10.85, 6.85, -1, "Madera", "Wood", f = "s" },
	{ "Muros", "Zocalo", 4, 2.4, 1, -13, 3.2, -7.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 4, 8.6, 1, -13, 8.7, -7.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 4, 3.5, 1, -17, 11.25, -7.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 4, 2.4, 1, -21, 3.2, -7.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 4, 8.6, 1, -21, 8.7, -7.5, "Cal", "Plaster" },
	{ "Muros", "Dintel", 4.8, 0.5, 0.3, -17, 9.75, -8.15, "Madera", "Wood", f = "s" },
	{ "Muros", "Cortina", 0.88, 7.1, 0.15, -15.44, 5.95, -8.125, "TelaRosa", "Fabric", f = "cs" },
	{ "Muros", "Cortina", 0.88, 7.1, 0.15, -18.56, 5.95, -8.125, "TelaAzul", "Fabric", f = "cs" },
	{ "Muros", "Zocalo", 3, 2.4, 1, 20.5, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 3, 8.6, 1, 20.5, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 4, 3.5, 1, 17, 11.25, 6.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 3, 2.4, 1, 13.5, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 3, 8.6, 1, 13.5, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 3, 2.4, 1, -13.5, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 3, 8.6, 1, -13.5, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 4, 3.5, 1, -17, 11.25, 6.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 3, 2.4, 1, -20.5, 3.2, 6.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 3, 8.6, 1, -20.5, 8.7, 6.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 3, 0, 3.2, 8.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 3, 0, 8.7, 8.5, "Cal", "Plaster" },
	{ "Muros", "Muro", 1, 3.5, 4, 0, 11.25, 12, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 4, 0, 3.2, 16, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 8.6, 4, 0, 8.7, 16, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 26.5, 2.4, 1, -9.75, 3.2, -18.5, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 26.5, 1.6, 1, -9.75, 5.2, -18.5, "Cal", "Plaster" },
	{ "Muros", "Zocalo", 1, 2.4, 10, -22.5, 3.2, -13, "Zocalo", "Plaster" },
	{ "Muros", "Muro", 1, 1.6, 10, -22.5, 5.2, -13, "Cal", "Plaster" },
	{ "Muros", "Remate", 26.6, 0.3, 1.2, -9.8, 6.15, -18.5, "Cal", "Plaster" },
	{ "Muros", "Remate", 1.2, 0.3, 9.9, -22.5, 6.15, -12.95, "Cal", "Plaster" },
	{ "Entrada", "Zocalo", 2, 2.4, 3, 10.5, 3.2, -18.5, "Zocalo", "Plaster" },
	{ "Entrada", "Muro", 2, 5.1, 3, 10.5, 6.95, -18.5, "Cal", "Plaster" },
	{ "Entrada", "Zocalo", 2, 2.4, 3, 4.5, 3.2, -18.5, "Zocalo", "Plaster" },
	{ "Entrada", "Muro", 2, 5.1, 3, 4.5, 6.95, -18.5, "Cal", "Plaster" },
	{ "Entrada", "Muro", 8, 1.5, 3, 7.5, 10.25, -18.5, "Cal", "Plaster" },
	{ "Entrada", "Dintel", 4.8, 0.5, 0.3, 7.5, 9.25, -20.15, "Madera", "Wood", f = "s" },
	{ "Entrada", "Cenefa", 8.2, 0.9, 3.3, 7.5, 10.15, -18.5, "Cenefa", "Plaster" },
	{ "Entrada", "Remate", 8.6, 0.5, 3.6, 7.5, 11.25, -18.5, "Cal", "Plaster" },
	{ "Entrada", "Cortina", 0.88, 7, 0.15, 9.06, 5.5, -20.125, "TelaRoja", "Fabric", f = "cs" },
	{ "Entrada", "Cortina", 0.88, 7, 0.15, 5.94, 5.5, -20.125, "TelaAmarilla", "Fabric", f = "cs" },
	{ "Entrada", "Greca", 0.6, 0.6, 0.12, 10.3, 10.15, -20.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Entrada", "Greca", 0.6, 0.6, 0.12, 6.9, 10.15, -20.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Entrada", "Greca", 0.6, 0.6, 0.12, 3.5, 10.15, -20.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Entrada", "Entrada", 4, 6, 1.3, 7.5, 5, -20.85, "Cal", "Invisible", f = "ci" },
	{ "Azotea", "Azotea", 46, 0.6, 13, 0, 13.3, 12.5, "Cal", "Plaster" },
	{ "Azotea", "Azotea", 12, 0.6, 25, 17, 13.3, -6.5, "Cal", "Plaster" },
	{ "Azotea", "Azotea", 12, 0.6, 14, -17, 13.3, -1, "Cal", "Plaster" },
	{ "Azotea", "Pretil", 12, 0.8, 0.8, 17, 14, -18.6, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 12.3, 1.3, 0.15, 17, 12.05, -19.075, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 21.5, 14.8, -18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 21.5, 15.5, -18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 18.5, 14.8, -18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 18.5, 15.5, -18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 15.5, 14.8, -18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 15.5, 15.5, -18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 12.5, 14.8, -18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 12.5, 15.5, -18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 21.5, 12.05, -19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 18.5, 12.05, -19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 15.5, 12.05, -19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 12.5, 12.05, -19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Filete", 12, 0.25, 0.2, 17, 11.275, -19.1, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 0.8, 0.8, 25, 11.4, 14, -6.5, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 0.15, 1.3, 25.3, 10.925, 12.05, -6.5, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, -17.438, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, -17.438, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, -14.312, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, -14.312, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, -11.188, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, -11.188, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, -8.062, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, -8.062, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, -4.938, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, -4.938, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, -1.812, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, -1.812, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, 1.312, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, 1.312, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 11.4, 14.8, 4.438, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 11.4, 15.5, 4.438, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -17.75, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -15.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -12.75, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -10.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -7.75, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -5.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -2.75, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, -0.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, 2.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 10.8, 12.05, 4.75, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Filete", 0.2, 0.25, 25, 10.9, 11.275, -6.5, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 22, 0.8, 0.8, 0, 14, 6.4, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 22.3, 1.3, 0.15, 0, 12.05, 5.925, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 9.429, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 9.429, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 6.286, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 6.286, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 3.143, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 3.143, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 0, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 0, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -3.143, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -3.143, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -6.286, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -6.286, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -9.429, 14.8, 6.4, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -9.429, 15.5, 6.4, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 9.625, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 6.875, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 4.125, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 1.375, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -1.375, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -4.125, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -6.875, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -9.625, 12.05, 5.8, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Filete", 22, 0.25, 0.2, 0, 11.275, 5.9, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 0.8, 0.8, 14, -11.4, 14, -1, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 0.15, 1.3, 14.3, -10.925, 12.05, -1, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -11.4, 14.8, 4.25, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -11.4, 15.5, 4.25, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -11.4, 14.8, 0.75, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -11.4, 15.5, 0.75, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -11.4, 14.8, -2.75, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -11.4, 15.5, -2.75, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -11.4, 14.8, -6.25, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -11.4, 15.5, -6.25, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -10.8, 12.05, 4.6, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -10.8, 12.05, 1.8, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -10.8, 12.05, -1, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -10.8, 12.05, -3.8, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -10.8, 12.05, -6.6, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Filete", 0.2, 0.25, 14, -10.9, 11.275, -1, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 12, 0.8, 0.8, -17, 14, -7.6, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 12.3, 1.3, 0.15, -17, 12.05, -8.075, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -12.5, 14.8, -7.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -12.5, 15.5, -7.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -15.5, 14.8, -7.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -15.5, 15.5, -7.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -18.5, 14.8, -7.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -18.5, 15.5, -7.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -21.5, 14.8, -7.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -21.5, 15.5, -7.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -12.5, 12.05, -8.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -15.5, 12.05, -8.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -18.5, 12.05, -8.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -21.5, 12.05, -8.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Filete", 12, 0.25, 0.2, -17, 11.275, -8.1, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 0.8, 0.8, 27, -22.6, 14, 5.5, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 0.15, 1.3, 27.3, -23.075, 12.05, 5.5, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, -6.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, -6.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, -3.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, -3.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, -0.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, -0.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, 2.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, 2.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, 5.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, 5.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, 8.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, 8.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, 11.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, 11.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, 14.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, 14.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, -22.6, 14.8, 17.5, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, -22.6, 15.5, 17.5, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, -6.65, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, -3.95, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, -1.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 1.45, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 4.15, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 6.85, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 9.55, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 12.25, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 14.95, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, -23.2, 12.05, 17.65, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Filete", 0.2, 0.25, 27, -23.1, 11.275, 5.5, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 46, 0.8, 0.8, 0, 14, 18.6, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 46.3, 1.3, 0.15, 0, 12.05, 19.075, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -21.467, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -21.467, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -18.4, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -18.4, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -15.333, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -15.333, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -12.267, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -12.267, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -9.2, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -9.2, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -6.133, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -6.133, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, -3.067, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, -3.067, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 0, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 0, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 3.067, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 3.067, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 6.133, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 6.133, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 9.2, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 9.2, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 12.267, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 12.267, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 15.333, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 15.333, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 18.4, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 18.4, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 1.5, 0.8, 0.8, 21.467, 14.8, 18.6, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.75, 0.6, 0.8, 21.467, 15.5, 18.6, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -21.722, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -19.167, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -16.611, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -14.056, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -11.5, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -8.944, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -6.389, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -3.833, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, -1.278, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 1.278, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 3.833, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 6.389, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 8.944, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 11.5, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 14.056, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 16.611, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 19.167, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Greca", 0.75, 0.75, 0.1, 21.722, 12.05, 19.2, "Greca", "Smooth", rot = {0.00000, 0.00000, -0.78540}, f = "csd" },
	{ "Azotea", "Filete", 46, 0.25, 0.2, 0, 11.275, 19.1, "Greca", "Plaster", f = "csd" },
	{ "Azotea", "Pretil", 0.8, 0.8, 38, 22.6, 14, 0, "Cal", "Plaster" },
	{ "Azotea", "Cenefa", 0.15, 1.3, 38.3, 23.075, 12.05, 0, "Cenefa", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, 17.417, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, 17.417, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, 14.25, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, 14.25, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, 11.083, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, 11.083, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, 7.917, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, 7.917, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, 4.75, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, 4.75, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, 1.583, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, 1.583, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, -1.583, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, -1.583, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, -4.75, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, -4.75, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, -7.917, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, -7.917, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, -11.083, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, -11.083, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, -14.25, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, -14.25, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Almena", 0.8, 0.8, 1.5, 22.6, 14.8, -17.417, "Cal", "Plaster", f = "s" },
	{ "Azotea", "Almena", 0.8, 0.6, 0.75, 22.6, 15.5, -17.417, "Cal", "Plaster", f = "sd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 17.733, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 15.2, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 12.667, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 10.133, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 7.6, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 5.067, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 2.533, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, 0, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -2.533, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -5.067, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -7.6, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -10.133, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -12.667, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -15.2, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Greca", 0.1, 0.75, 0.75, 23.2, 12.05, -17.733, "Greca", "Smooth", rot = {0.78540, 0.00000, 0.00000}, f = "csd" },
	{ "Azotea", "Filete", 0.2, 0.25, 38, 23.1, 11.275, 0, "Greca", "Plaster", f = "csd" },
	{ "Patio", "BaseFogon", 3.2, 0.75, 3.2, 0, 2.525, -6, "PiedraClara", "Slate" },
	{ "Patio", "Ceniza", 2.2, 0.1, 2.2, 0, 2.95, -6, "Ceniza", "Basalt", f = "f" },
	{ "Patio", "Tenamaztli", 0.5, 0.6, 0.5, -0.75, 3.3, -6, "PiedraOscura", "Basalt", f = "s" },
	{ "Patio", "Tenamaztli", 0.5, 0.6, 0.5, 0.375, 3.3, -5.35, "PiedraOscura", "Basalt", f = "s" },
	{ "Patio", "Tenamaztli", 0.5, 0.6, 0.5, 0.375, 3.3, -6.65, "PiedraOscura", "Basalt", f = "s" },
	{ "Patio", "Comal", 0.12, 2, 2, 0, 3.66, -6, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Patio", "Petate", 3.2, 0.12, 6.5, 8, 2.21, -0.75, "Petate", "Fabric" },
	{ "Patio", "Petate", 3.2, 0.12, 6.5, 4, 2.21, -0.75, "Petate", "Fabric", f = "d" },
	{ "Patio", "PetateEnrollado", 3, 0.9, 0.9, 10.2, 3.65, -15.5, "Petate", "Fabric", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 1.2, 1.4, 1.4, 3, 2.75, 4, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Patio", "Vasija", 0.4, 0.91, 0.91, 3, 3.55, 4, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.9, 1.1, 1.1, 1.4, 2.6, 4.1, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Patio", "Vasija", 0.3, 0.715, 0.715, 1.4, 3.2, 4.1, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 1.35, 1.6, 1.6, -9.6, 2.825, 3.8, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Patio", "Vasija", 0.45, 1.04, 1.04, -9.6, 3.725, 3.8, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.975, 1.1, 1.1, -8, 2.638, 4, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.325, 0.715, 0.715, -8, 3.288, 4, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 1.35, 1.6, 1.6, -20.6, 2.825, -16.6, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Patio", "Vasija", 0.45, 1.04, 1.04, -20.6, 3.725, -16.6, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.975, 1.2, 1.2, -19, 2.638, -16.8, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.325, 0.78, 0.78, -19, 3.288, -16.8, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.75, 1, 1, -2.2, 2.525, -5, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Vasija", 0.25, 0.65, 0.65, -2.2, 3.025, -5, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Patio", "Metate", 1.2, 0.6, 2, -3.6, 2.45, -7.5, "PiedraOscura", "Basalt", cls = "WedgePart", f = "s" },
	{ "Cuartos", "Banca", 19.8, 1.2, 2.2, 11.9, 3, 16.7, "PiedraClara", "Plaster" },
	{ "Cuartos", "Banca", 19.8, 1.2, 2.2, -11.9, 3, 16.7, "PiedraClara", "Plaster" },
	{ "Cuartos", "Repisa", 2, 2.5, 8, 20.8, 3.65, -12, "Madera", "WoodPlanks", f = "s" },
	{ "Cuartos", "Vasija", 1.05, 1.2, 1.2, 20.8, 2.925, -6, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Cuartos", "Vasija", 0.35, 0.78, 0.78, 20.8, 3.625, -6, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Cuartos", "Vasija", 1.2, 1.4, 1.4, -20.6, 3, 4.2, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Cuartos", "Vasija", 0.4, 0.91, 0.91, -20.6, 3.8, 4.2, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Cuartos", "Vasija", 0.825, 1, 1, -20.8, 2.812, 2.4, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Cuartos", "Vasija", 0.275, 0.65, 0.65, -20.8, 3.363, 2.4, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Cuartos", "Canasta", 1.6, 1, 1.7, -13.8, 2.9, 4.35, "Paja", "Fabric", f = "sd" },
	{ "Granero", "Base", 6.6, 0.6, 6.6, -28.5, 2.3, -13, "PiedraOscura", "Cobblestone" },
	{ "Granero", "Tablas", 6, 4.6, 0.5, -28.5, 4.9, -10.25, "MaderaClara", "WoodPlanks" },
	{ "Granero", "Tablas", 0.5, 4.6, 5.5, -25.75, 4.9, -13.25, "MaderaClara", "WoodPlanks" },
	{ "Granero", "Tablas", 0.5, 4.6, 5.5, -31.25, 4.9, -13.25, "MaderaClara", "WoodPlanks" },
	{ "Granero", "Tablas", 1.4, 4.6, 0.5, -26.7, 4.9, -15.75, "MaderaClara", "WoodPlanks" },
	{ "Granero", "Tablas", 1.4, 4.6, 0.5, -30.3, 4.9, -15.75, "MaderaClara", "WoodPlanks" },
	{ "Granero", "Tablas", 2.2, 1, 0.5, -28.5, 6.7, -15.75, "MaderaClara", "WoodPlanks" },
	{ "Granero", "Poste", 0.5, 4.8, 0.4, -25.7, 5, -15.9, "Madera", "Wood", f = "s" },
	{ "Granero", "Poste", 0.5, 4.8, 0.4, -25.7, 5, -10.1, "Madera", "Wood", f = "s" },
	{ "Granero", "Poste", 0.5, 4.8, 0.4, -31.3, 5, -15.9, "Madera", "Wood", f = "s" },
	{ "Granero", "Poste", 0.5, 4.8, 0.4, -31.3, 5, -10.1, "Madera", "Wood", f = "s" },
	{ "Granero", "Techo", 7.8, 2.6, 3.9, -28.5, 8.5, -14.95, "Paja", "Grass", cls = "WedgePart" },
	{ "Granero", "Techo", 7.8, 2.6, 3.9, -28.5, 8.5, -11.05, "Paja", "Grass", rot = {0.00000, -3.14159, 0.00000}, cls = "WedgePart" },
	{ "Granero", "Hastial", 0.5, 2.3, 3, -25.75, 8.35, -14.5, "MaderaClara", "WoodPlanks", cls = "WedgePart", f = "s" },
	{ "Granero", "Hastial", 0.5, 2.3, 3, -25.75, 8.35, -11.5, "MaderaClara", "WoodPlanks", rot = {0.00000, -3.14159, 0.00000}, cls = "WedgePart", f = "s" },
	{ "Granero", "Hastial", 0.5, 2.3, 3, -31.25, 8.35, -14.5, "MaderaClara", "WoodPlanks", cls = "WedgePart", f = "s" },
	{ "Granero", "Hastial", 0.5, 2.3, 3, -31.25, 8.35, -11.5, "MaderaClara", "WoodPlanks", rot = {0.00000, -3.14159, 0.00000}, cls = "WedgePart", f = "s" },
	{ "Granero", "Maiz", 4.8, 1.6, 3.8, -28.5, 3.4, -12.5, "Maiz", "Cobblestone", f = "s" },
	{ "Granero", "Vasija", 1.2, 1.4, 1.4, -25, 2.75, -7.5, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "s" },
	{ "Granero", "Vasija", 0.4, 0.91, 0.91, -25, 3.55, -7.5, "Barro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Granero", "Vasija", 0.9, 1.1, 1.1, -26.6, 2.6, -7, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Granero", "Vasija", 0.3, 0.715, 0.715, -26.6, 3.2, -7, "BarroOscuro", "Smooth", rot = {0.00000, 0.00000, -1.57080}, shape = "Cylinder", f = "sd" },
	{ "Granero", "Canasta", 1.6, 1, 1.6, -29.8, 2.5, -7.6, "Paja", "Fabric", f = "sd" },
}

local function hasFlag(e, ch)
	return e.f ~= nil and string.find(e.f, ch, 1, true) ~= nil
end

-- Busca el suelo bajo el punto que mira la cámara de Studio
local function defaultPosition(model)
	local cam = workspace.CurrentCamera
	local focus = cam and cam.Focus.Position or Vector3.new(0, 0, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(focus + Vector3.new(0, 500, 0), Vector3.new(0, -2000, 0), params)
	if hit then
		return CFrame.new(hit.Position)
	end
	return CFrame.new(focus)
end

return function(options)
	local cfg = {}
	for k, v in pairs(DEFAULTS) do
		cfg[k] = v
	end
	for k, v in pairs(options or {}) do
		cfg[k] = v
	end
	local bajo = cfg.Detalle == "Bajo"

	local model = Instance.new("Model")
	model.Name = cfg.Nombre

	local origin = cfg.Posicion or defaultPosition(model)
	origin = origin * CFrame.Angles(0, math.rad(cfg.Girar or 0), 0)

	local groups = {}
	local primary
	local count = 0
	for _, e in ipairs(PARTS) do
		if bajo and hasFlag(e, "d") then
			continue
		end
		local groupName = e[1]
		local g = groups[groupName]
		if not g then
			g = Instance.new("Model")
			g.Name = groupName
			g.Parent = model
			groups[groupName] = g
		end
		local p = Instance.new(e.cls or "Part")
		p.Name = e[2]
		if e.shape then
			p.Shape = Enum.PartType[e.shape]
		end
		p.Size = Vector3.new(e[3], e[4], e[5])
		local cf = CFrame.new(e[6], e[7], e[8])
		if e.rot then
			cf = cf * CFrame.Angles(e.rot[1], e.rot[2], e.rot[3])
		end
		p.CFrame = origin * cf
		p.Color = COLORS[e[9]]
		p.Material = MATERIALS[e[10]]
		p.Anchored = true
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if hasFlag(e, "c") then
			p.CanCollide = false
			p.CanQuery = false
		end
		if hasFlag(e, "s") then
			p.CastShadow = false
		end
		if hasFlag(e, "i") then
			p.Transparency = 1
			p.CastShadow = false
			p.CanQuery = true -- para que el juego la encuentre con raycasts si hace falta
		end
		if hasFlag(e, "p") then
			primary = p
		end
		if hasFlag(e, "f") then
			p.Name = "Fogon"
			if cfg.Fuego then
				local fire = Instance.new("Fire")
				fire.Size = 3
				fire.Heat = 6
				fire.Color = Color3.fromRGB(255, 150, 50)
				fire.SecondaryColor = Color3.fromRGB(255, 70, 20)
				fire.Parent = p
			end
			if cfg.Luz then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 170, 90)
				light.Range = 16
				light.Brightness = 1.5
				light.Shadows = false
				light.Parent = p
			end
		end
		p.Parent = g
		count += 1
	end

	model.PrimaryPart = primary
	-- el pivote queda en el suelo, en el centro de la casa (el punto de Posicion)
	primary.PivotOffset = primary.CFrame:ToObjectSpace(origin)

	if cfg.Etiquetas then
		CollectionService:AddTag(model, "House")
		model:SetAttribute("Clase", "Baja")
	end

	model.Parent = cfg.Parent or workspace
	print(string.format("[CasaClaseBaja] Lista: %d partes en %s", count, model:GetFullName()))
	return model
end
