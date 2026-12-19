--!strict
-- Herbolaria del mercado (Maxi, 17-dic; plan "Economía v2"): local del pórtico
-- oeste que compra HIERBAS de chinampa y vende REMEDIOS.
--
--   * Las hierbas son un cultivo más de los sembríos (misma siembra y cosecha que
--     el maíz; AgricultureService las busca en Agriculture.PlantsById). Las
--     semillas se compran aquí (no en el Granero) y el costal de hierbas solo
--     lo compra la Herbolaria: el Granero y el Capataz no lo ven.
--   * Un costal de hierba se prepara solo en el local en Yield remedios (cada
--     BrewEvery segundos, si hay hierba y cabe el remedio). Existencias con tope:
--     lleno, ya no compra esa hierba y avisa.
--   * Remedio (se bebe con clic en la mano o con el botón del menú): sube la vida,
--     el de epazote quita la enfermedad, y todos suben un poco la Alegría de los
--     Dioses (se cura al enfermo y el Imperio lo agradece). Si estás sano y con la
--     vida llena no se gasta.
--   * La ciudad gasta remedios cada minuto (UsePerMinute x Config.Economy.DemandScale)
--     y los NPC compradores se llevan algunos (MarketNpcService).
--   * Precios a índice 1 (se multiplican por la inflación). Los costales pagan
--     lo mismo por segundo que los demás cultivos (~0.25 cacao/s del ciclo).
--
-- Si Enabled = false el local dice "Coming soon" y no hace nada.

export type Remedy = {
	Id: string, -- Id del objeto en Config.Agriculture.Items
	Name: string, -- clave de Strings
	Short: string, -- clave de Strings (barra)
	Model: string, -- pieza en ServerStorage.Agricultura.Objetos
	Heal: number, -- vida que sube
	Cure: boolean, -- quita la enfermedad
	Joy: number, -- Alegría de los Dioses que suma al beberlo
	Price: number, -- lo que cuesta en el local (índice 1)
	Cap: number, -- tope de existencias
	UsePerMinute: number, -- lo que gasta la ciudad por minuto (con 10 jugadores o menos)
	Effect: string, -- clave de Strings con lo que hace (menú)
}

export type Herb = {
	Id: string, -- "Pericon" (atributo Cultivo del sembrío)
	Name: string,
	Much: string, -- clave de Strings: "mucho pericón"
	GrowSeconds: number,
	SeedPrice: number, -- lo que cuesta la bolsita aquí
	SackPrice: number, -- lo que paga el local por el costal (antes del tributo)
	CapSacks: number, -- tope de costales en el local
	Seed: string,
	Sack: string,
	Plant: string, -- modelo en ServerStorage.Plantas_Parcela (si falta, se arma uno provisional)
	Tint: Color3, -- color de la planta provisional
	Herb: boolean, -- marca: no es un cultivo del Granero
	Yield: number, -- remedios que salen de 1 costal
	Remedy: Remedy,
}

local Herbs: { Herb } = {
	{
		Id = "Pericon", Name = "HERB_PERICON", Much = "HERB_PERICON_MUCH", GrowSeconds = 100, SeedPrice = 10, SackPrice = 41,
		CapSacks = 20, Seed = "Semilla_Pericon", Sack = "Costal_Pericon", Plant = "Parcela_Pericon",
		Tint = Color3.fromRGB(96, 150, 70), Herb = true, Yield = 5,
		Remedy = {
			Id = "Remedio_Pericon", Name = "REMEDY_PERICON", Short = "REMEDY_PERICON_SHORT", Model = "Remedio_Pericon",
			Heal = 25, Cure = false, Joy = 1, Price = 12, Cap = 25, UsePerMinute = 0.6, Effect = "REMEDY_PERICON_EFFECT",
		},
	},
	{
		Id = "Epazote", Name = "HERB_EPAZOTE", Much = "HERB_EPAZOTE_MUCH", GrowSeconds = 140, SeedPrice = 12, SackPrice = 53,
		CapSacks = 20, Seed = "Semilla_Epazote", Sack = "Costal_Epazote", Plant = "Parcela_Epazote",
		Tint = Color3.fromRGB(70, 128, 60), Herb = true, Yield = 4,
		Remedy = {
			Id = "Remedio_Epazote", Name = "REMEDY_EPAZOTE", Short = "REMEDY_EPAZOTE_SHORT", Model = "Remedio_Epazote",
			Heal = 10, Cure = true, Joy = 1, Price = 18, Cap = 20, UsePerMinute = 0.4, Effect = "REMEDY_EPAZOTE_EFFECT",
		},
	},
	{
		Id = "Arnica", Name = "HERB_ARNICA", Much = "HERB_ARNICA_MUCH", GrowSeconds = 180, SeedPrice = 14, SackPrice = 65,
		CapSacks = 20, Seed = "Semilla_Arnica", Sack = "Costal_Arnica", Plant = "Parcela_Arnica",
		Tint = Color3.fromRGB(200, 160, 40), Herb = true, Yield = 3,
		Remedy = {
			Id = "Remedio_Arnica", Name = "REMEDY_ARNICA", Short = "REMEDY_ARNICA_SHORT", Model = "Remedio_Arnica",
			Heal = 60, Cure = false, Joy = 2, Price = 34, Cap = 15, UsePerMinute = 0.3, Effect = "REMEDY_ARNICA_EFFECT",
		},
	},
}

local HerbsById: { [string]: Herb } = {}
local RemediesById: { [string]: Remedy } = {}
local HerbByRemedy: { [string]: Herb } = {}
for _, herb in Herbs do
	HerbsById[herb.Id] = herb
	RemediesById[herb.Remedy.Id] = herb.Remedy
	HerbByRemedy[herb.Remedy.Id] = herb
end

-- Objetos del inventario (Config.Agriculture los suma a Items). Los modelos
-- provisionales los arma HerbolariaService si no hay MeshPart en
-- ServerStorage.Agricultura.Objetos.
local Items: { any } = {}
for _, herb in Herbs do
	local upper = string.upper(herb.Id)
	table.insert(Items, {
		Id = herb.Seed, Name = "ITEM_SEED_" .. upper, Short = herb.Name, Model = "Semillas_" .. herb.Id,
		Stack = 20, Kind = "Seed", Crop = herb.Id,
	})
	table.insert(Items, {
		Id = herb.Sack, Name = "ITEM_SACK_" .. upper, Short = herb.Name, Model = "Costal_" .. herb.Id,
		Stack = 20, Kind = "Sack", Crop = herb.Id,
	})
	table.insert(Items, {
		Id = herb.Remedy.Id, Name = herb.Remedy.Name, Short = herb.Remedy.Short, Model = herb.Remedy.Model,
		Stack = 10, Kind = "Remedy",
	})
end

return {
	Enabled = true, -- false = el local dice "Coming soon"
	Herbs = Herbs,
	HerbsById = HerbsById,
	RemediesById = RemediesById,
	HerbByRemedy = HerbByRemedy,
	Items = Items,

	Tag = "Herbolaria", -- Model o pieza del local; el [E] va en "Punto_E" o "Mostrador" (o la pieza más grande)
	CounterNames = { "Punto_E", "Mostrador" },
	PromptDistance = 12,
	MaxDistance = 18, -- para comprar y vender hay que estar junto al mostrador
	Folder = "Herbolaria", -- ReplicatedStorage.Herbolaria: atributos Hierba_<Id> (costales) y Remedio_<Id>
	StartFraction = 0.1, -- abre con 10 % de remedios
	WarnFraction = 0.9, -- desde aquí avisa "hay mucho..."
	BrewEverySeconds = 15, -- cada cuánto el local prepara remedios con la hierba que tiene
	SeedAmounts = { 1, 5 }, -- botones de compra de semillas
	RemedyAmounts = { 1, 3 }, -- botones de compra de remedios
	SellForbiddenRoles = { Criminal = true },
	UseHealthFull = 0.999, -- con la vida llena (y sin enfermedad) el remedio no se gasta

	-- Mostrador provisional si el mapa no tiene el local (etiqueta Herbolaria):
	-- en el borde de la plaza, frente al pórtico oeste (el acomodo v4).
	Placeholder = { Enabled = true, At = Vector3.new(703, 0, 850.5), Facing = Vector3.new(1, 0, 0) },
}
