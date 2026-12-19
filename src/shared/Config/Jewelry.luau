--!strict
-- Taller de joyería del Local Minerales (Maxi, 17-dic; plan "Economía v2").
--
--   * El jugador lleva minerales al taller (mesa del Local Minerales, etiqueta
--     TallerJoyeria), fabrica joyas (espera corta con animación) y las vende
--     en el mismo mostrador.
--   * 5 joyas, una por mineral. Se venden a precio fijo (con la inflación y el
--     tributo) al taller, que tiene existencias con tope. Los NPC compradores
--     (MarketNpcService) y el consumo por minuto de la ciudad (escalado con los
--     jugadores, Config.Economy.DemandScale) las bajan sin pasar de Floor.
--   * Distintivo de Noble (Maxi eligió el accesorio visible, 17-dic): un Noble con
--     una joya en la mano da clic (o usa el botón del taller) y la luce: la pieza
--     queda puesta en su personaje (Wear de cada joya) hasta que muere o deja de
--     ser Noble. La joya se consume. Si el modelo aún no está en ServerStorage,
--     se muestra un título sobre la cabeza en su lugar.
--   * Ofrenda al Templo: un Sumo Sacerdote con una joya en la mano que ofrenda
--     en un altar la entrega y suma OfferJoy a la Alegría de los Dioses.
--   * Pesos y precios a índice 1 (se multiplican por la inflación). Todo
--     ajustable aquí sin tocar el código.
--
-- Si Enabled = false el taller muestra "Coming soon" y no hace nada (el resto
-- del juego no se entera).

export type Jewel = {
	Id: string, -- Id del objeto en Config.Agriculture.Items
	Name: string, -- clave de Strings (nombre completo)
	Much: string, -- clave de Strings: "mucha joyería de cobre"
	Mineral: string, -- Id del mineral que gasta
	Needs: number, -- cuántos minerales gasta 1 joya
	Seconds: number, -- cuánto tarda en hacerse 1
	Pays: number, -- lo que paga el taller por 1 (a índice 1, antes del tributo)
	Cap: number, -- tope de existencias del taller
	UsePerMinute: number, -- lo que usa la ciudad por minuto (con 10 jugadores o menos)
	OfferJoy: number, -- Alegría de los Dioses extra al ofrendarla en un altar
	Model: string, -- pieza en ServerStorage.Agricultura.Objetos (un MeshPart)
	Wear: WearInfo, -- dónde se luce en el personaje
}

-- Dónde se pone la joya al lucirla: una o varias piezas (las orejeras son dos
-- piezas sueltas). Parts: partes del personaje en orden de preferencia (R15 y
-- R6). Pos / Rot (grados): CFrame de la pieza respecto a esa parte =
-- CFrame.new(Pos) * CFrame.Angles(Rot) (medidas de /mnt/project-files/joyas/
-- Joyas_datos.json, R15 estándar; afinar en Studio). Model: pieza de
-- ServerStorage.Agricultura.Objetos (por omisión, el Model de la joya).
export type WearPiece = {
	Model: string?,
	Parts: { string },
	Pos: Vector3,
	Rot: Vector3,
	Scale: number?,
}
export type WearInfo = { WearPiece }

local Jewels: { Jewel } = {
	{
		Id = "Joya_Cobre", Name = "JEWEL_COBRE", Much = "JEWEL_COBRE_MUCH", Mineral = "Cobre", Needs = 3,
		Seconds = 6, Pays = 20, Cap = 20, UsePerMinute = 0.5, OfferJoy = 3, Model = "Joya_Cobre",
		Wear = { { Parts = { "RightLowerArm", "Right Arm" }, Pos = Vector3.new(0, -0.3, 0), Rot = Vector3.new(90, 0, 0) } },
	},
	{
		Id = "Joya_Obsidiana", Name = "JEWEL_OBSIDIANA", Much = "JEWEL_OBSIDIANA_MUCH", Mineral = "Obsidiana", Needs = 4,
		Seconds = 6, Pays = 14, Cap = 20, UsePerMinute = 0.5, OfferJoy = 4, Model = "Joya_Obsidiana",
		Wear = {
			{ Model = "Joya_Obsidiana_Oreja", Parts = { "Head" }, Pos = Vector3.new(1.139, -0.05, 0), Rot = Vector3.new(0, 90, 0) },
			{ Model = "Joya_Obsidiana_Oreja", Parts = { "Head" }, Pos = Vector3.new(-1.139, -0.05, 0), Rot = Vector3.new(0, -90, 0) },
		},
	},
	{
		Id = "Joya_Jade", Name = "JEWEL_JADE", Much = "JEWEL_JADE_MUCH", Mineral = "Jade", Needs = 2,
		Seconds = 8, Pays = 32, Cap = 12, UsePerMinute = 0.3, OfferJoy = 8, Model = "Joya_Jade",
		Wear = { { Parts = { "UpperTorso", "Torso" }, Pos = Vector3.new(0, -0.205, -0.617), Rot = Vector3.new(0, 180, 0) } },
	},
	{
		Id = "Joya_Turquesa", Name = "JEWEL_TURQUESA", Much = "JEWEL_TURQUESA_MUCH", Mineral = "Turquesa", Needs = 2,
		Seconds = 8, Pays = 34, Cap = 12, UsePerMinute = 0.3, OfferJoy = 8, Model = "Joya_Turquesa",
		Wear = { { Parts = { "UpperTorso", "Torso" }, Pos = Vector3.new(0, -0.085, -0.581), Rot = Vector3.new(0, 180, 0) } },
	},
	{
		Id = "Joya_Oro", Name = "JEWEL_ORO", Much = "JEWEL_ORO_MUCH", Mineral = "Oro", Needs = 4,
		Seconds = 10, Pays = 36, Cap = 15, UsePerMinute = 0.4, OfferJoy = 10, Model = "Joya_Oro",
		Wear = { { Parts = { "UpperTorso", "Torso" }, Pos = Vector3.new(0, -0.337, -0.637), Rot = Vector3.new(0, 180, 0) } },
	},
}

local JewelsById: { [string]: Jewel } = {}
for _, jewel in Jewels do
	JewelsById[jewel.Id] = jewel
end

return {
	Enabled = true, -- false = el taller dice "Coming soon"
	Jewels = Jewels,
	JewelsById = JewelsById,

	Tag = "TallerJoyeria", -- Model o pieza del taller; el [E] va en la pieza "Taller" (o la más grande)
	PromptDistance = 12,
	MaxDistance = 18, -- para fabricar y vender hay que estar junto al taller
	StartFraction = 0.1, -- abre con 10 % de existencias
	WarnFraction = 0.9, -- desde aquí avisa "Hay mucho..."
	Folder = "Joyeria", -- ReplicatedStorage.Joyeria: atributo por joya = existencias
	WorkingAttribute = "JoyeriaTrabajando", -- atributo del Player mientras fabrica (hora del servidor en que acaba)
	CraftBatch = 5, -- el menú fabrica de 1 en 1 o de CraftBatch en CraftBatch
	MoveCancel = 10, -- si te alejas más que esto mientras fabricas, se cancela y se devuelven los minerales
	SellForbiddenRoles = { Peasant = true, Criminal = true }, -- los campesinos venden minerales al Capataz

	-- Distintivo de Noble. Enabled = false lo apaga. Title = true pone además el
	-- título sobre la cabeza (sin modelo de la joya, el título sale siempre).
	NobleTitle = {
		Enabled = true,
		Role = "Noble",
		Title = false,
		Offset = Vector3.new(0, 3.6, 0), -- sobre la cabeza
		MaxDistance = 70,
		Color = Color3.fromRGB(240, 200, 90),
	},

	-- Ofrenda de un Sumo Sacerdote con una joya en la mano (AltarService).
	Offering = { Enabled = true },

	-- Pieza provisional (mientras no esté el Local Minerales): una mesa a un
	-- lado del Puesto de minerales, para poder probar.
	Placeholder = { Enabled = true, Offset = 12 },
}
