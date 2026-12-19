--!strict
-- Vestimenta de roles y NPC (plan: https://claude.ai/artifact/3u3yKFvXZNZjPUa8oSqLcY).
--
-- Decisiones de Max (2026-12-13):
--   * Se quita TODO el avatar original: todos tienen el mismo cuerpo,
--     solo cambia si el jugador eligió hombre (H) o mujer (M).
--   * Ningún rol muestra el torso.
--   * El Emperador elige diadema o penacho.
--
-- Cada traje = base 2D (Shirt + Pants clásicos, imágenes de 585x559 hechas
-- con tools/vestimenta/texturas2d.py) + accesorios 3D que viven en
-- ServerStorage > Vestimenta (Accessory con el nombre de la lista).
-- Si falta una imagen (ID 0) o un accesorio, el código no falla: pinta el
-- torso del color de la tela para que nadie quede descubierto.

export type Gender = "H" | "M"

export type RoleOutfit = {
	Shirt: { H: string, M: string }, -- nombre de la imagen (clave de Images)
	Pants: { H: string, M: string },
	Cloth: Color3, -- color de respaldo del torso si aún no hay imagen
	Accessories: { H: { string }, M: { string } },
	-- Pieza que el jugador elige (solo Emperador): atributo del Player y opciones.
	Choice: { Attribute: string, Options: { string } }?,
	-- Pintura de cara (clave de Images): calcomanía en el frente de la cabeza,
	-- debajo de los ojos y la boca.
	FacePaint: string?,
}

export type NpcOutfit = {
	Roles: { string }, -- se elige uno al azar
	Genders: { Gender },
	Replace: { [string]: string }?, -- accesorio del rol -> accesorio del NPC
	Extras: { { Name: string, Chance: number } }?, -- piezas opcionales al azar
}

-- Cuerpo cuadrado clásico de Roblox (piezas 0 = bloques R15 por defecto) para todos,
-- elegido por Max el 13-dic 7:11 PM (probó también Chico/Chica y Man/Woman). La mujer se distingue por
-- el cuerpo del paquete ROBLOX Girl (torso con cintura y cadera), el pelo, la ropa y las joyas. Descartados: "Chico/Chica Roblox" (376532000.../376547767...)
-- y "Man/Woman" (86500008.../86499666...).
local BODIES = {
	H = {
		Torso = 0,
		LeftArm = 0,
		RightArm = 0,
		LeftLeg = 0,
		RightLeg = 0,
		Head = 0,
		HeightScale = 1,
		WidthScale = 1,
	},
	M = {
		Torso = 48474356, -- "ROBLOX Girl - Torso" (paquete 282, Max 13-dic 7:20 PM); el paquete trae brazos, piernas y cabeza normales
		LeftArm = 0,
		RightArm = 0,
		LeftLeg = 0,
		RightLeg = 0,
		Head = 0,
		HeightScale = 1,
		WidthScale = 1,
	},
}

-- IDs de las imágenes subidas por Max (Administrador de recursos de Studio).
-- Subidas el 13-dic-2026 (38 imágenes, tanda 1 v6). 0 = sin imagen (usa el color Cloth).
local IMAGES: { [string]: number } = {
	shirt_Emperor_H = 110006163447703, pants_Emperor_H = 139417646404986, shirt_Emperor_M = 80121480102721, pants_Emperor_M = 135047435719547,
	shirt_Noble_H = 135541175277256, pants_Noble_H = 135509470635099, shirt_Noble_M = 140365059651018, pants_Noble_M = 126512059109320,
	shirt_HighPriest_H = 119856401756358, pants_HighPriest_H = 104552454199299, shirt_HighPriest_M = 119777885170218, pants_HighPriest_M = 139168897579008,
	shirt_General_H = 136887327486099, pants_General_H = 70641535773493,
	shirt_Eagle_H = 137934676357783, pants_Eagle_H = 83792733159703,
	shirt_Jaguar_H = 122610367132549, pants_Jaguar_H = 77160801065984,
	shirt_Sage_H = 84394794946944, pants_Sage_H = 127917306029601, shirt_Sage_M = 116580690029147, pants_Sage_M = 106861989110798,
	shirt_Elite_H = 113959334178384, pants_Elite_H = 103534678225597, shirt_Elite_M = 119127136196691, pants_Elite_M = 85385457888061,
	shirt_Citizen_H = 135646492871917, pants_Citizen_H = 127064820520647, shirt_Citizen_M = 91232337197413, pants_Citizen_M = 139675723182825,
	shirt_Peasant_H = 128344473743347, pants_Peasant_H = 81716766807354, shirt_Peasant_M = 131746606205760, pants_Peasant_M = 139970535737877,
	shirt_Criminal_H = 95435275692323, pants_Criminal_H = 79414114803926, shirt_Criminal_M = 108067377660324, pants_Criminal_M = 79135806974507,
	-- Pintura de cara (0 = todavía sin subir: no se pone nada).
	face_HighPriest = 137310707471316, -- franja_sacerdote.png (subida por Max el 14-dic)
}

local function civil(id: string, cloth: Color3, accH: { string }, accM: { string }): RoleOutfit
	return {
		Shirt = { H = `shirt_{id}_H`, M = `shirt_{id}_M` },
		Pants = { H = `pants_{id}_H`, M = `pants_{id}_M` },
		Cloth = cloth,
		Accessories = { H = accH, M = accM },
	}
end

-- Los trajes de guerrero son de una pieza: el mismo para hombre y mujer.
local function warrior(id: string, cloth: Color3, acc: { string }): RoleOutfit
	return {
		Shirt = { H = `shirt_{id}_H`, M = `shirt_{id}_H` },
		Pants = { H = `pants_{id}_H`, M = `pants_{id}_H` },
		Cloth = cloth,
		Accessories = { H = acc, M = acc },
	}
end

local WHITE = Color3.fromRGB(241, 237, 226)

-- Aretes (orejeras) para hombres y mujeres, según el rango (Max, 13-dic):
-- Jade = Emperador y Nobles; Oro = Élite y General; Obsidiana = Sumos Sacerdotes;
-- Simples (concha) = demás roles de ciudad; Barro = Campesinos; Criminales sin aretes.
local ROLES: { [string]: RoleOutfit } = {
	-- Emperador y Emperatriz: siempre penacho (Max, 13-dic 5:46 PM).
	Emperor = civil("Emperor", Color3.fromRGB(243, 239, 227),
		{ "Tocado_Penacho", "Capa_Emperador", "Orejeras_Jade", "Collar_Jade" },
		{ "Tocado_Penacho", "Capa_Emperador", "Orejeras_Jade", "Collar_Jade" }),
	-- Nobles hombre y mujer: diadema.
	Noble = civil("Noble", Color3.fromRGB(239, 230, 207),
		{ "Tocado_Diadema", "Capa_Noble", "Orejeras_Jade" },
		{ "Tocado_Diadema", "Capa_Noble", "Orejeras_Jade" }),
	HighPriest = civil("HighPriest", Color3.fromRGB(29, 27, 28),
		{ "Bolsa_Copal", "Orejeras_Obsidiana" },
		{ "Bolsa_Copal", "Orejeras_Obsidiana" }),
	General = warrior("General", Color3.fromRGB(179, 38, 42),
		{ "Bandera_General", "Tocado_Quetzal", "Escudo_General", "Macuahuitl", "Orejeras_Oro" }),
	Eagle = warrior("Eagle", Color3.fromRGB(107, 74, 46), { "Casco_Aguila", "Escudo_Guerrero", "Macuahuitl", "Orejeras_Simples" }),
	-- Guerrero raso (Max, 13-dic): traje del Águila sin casco ni armas, diadema austera de una pluma.
	Warrior = warrior("Eagle", Color3.fromRGB(107, 74, 46), { "Tocado_Guerrero", "Orejeras_Simples" }),
	Jaguar = warrior("Jaguar", Color3.fromRGB(217, 154, 43), { "Casco_Jaguar", "Escudo_Guerrero", "Macuahuitl", "Orejeras_Simples" }),
	Sage = civil("Sage", Color3.fromRGB(242, 239, 230),
		{ "Capa_Sabio", "Codice", "Orejeras_Simples" }, { "Capa_Sabio", "Codice", "Orejeras_Simples" }),
	Elite = civil("Elite", Color3.fromRGB(230, 173, 76),
		{ "Capa_Elite", "Collar_Oro", "Orejeras_Oro" }, { "Capa_Elite", "Collar_Oro", "Orejeras_Oro" }),
	Citizen = civil("Citizen", WHITE, { "Capa_Corta_Blanca", "Orejeras_Simples" }, { "Orejeras_Simples" }),
	Peasant = civil("Peasant", Color3.fromRGB(201, 180, 140), { "Orejeras_Barro" }, { "Orejeras_Barro" }),
	Criminal = civil("Criminal", Color3.fromRGB(143, 138, 132), { "Cuerda_Izq", "Cuerda_Der" }, { "Cuerda_Izq", "Cuerda_Der" }),
}

-- Sumos Sacerdotes: franja roja-ocre en los ojos (Max, 13-dic: no cara negra).
-- Imagen: tools/vestimenta/sacerdote/franja_sacerdote.png (subir y poner su Id en IMAGES).
ROLES.HighPriest.FacePaint = "face_HighPriest"

-- Pelo: accesorios gratis del catálogo de Roblox (creador Roblox), por decisión de Max (13-dic).
-- Van en el HumanoidDescription (HairAccessory); no hace falta que el jugador los tenga.
local HAIR = {
	Fleco = 7193401217, -- "Short Fringe - Black": corte de jícara con fleco (hombres)
	Cola = 7193442167, -- "Pony Tail - Black": cabello largo recogido (mujeres)
	Chongo = 9174354743, -- "Top Knot - Black": chongo alto de guerrero
	Largo = 6993754725, -- "Straight Bangs - Black": largo suelto (sacerdotes)
}
local ROLE_HAIR: { [string]: { H: number, M: number } } = {
	HighPriest = { H = HAIR.Largo, M = HAIR.Largo },
	General = { H = HAIR.Chongo, M = HAIR.Chongo },
}
local DEFAULT_HAIR = { H = HAIR.Fleco, M = HAIR.Cola }

-- Si algún día el Emperador vuelve a elegir tocado: ROLES.Emperor.Choice =
-- { Attribute = "CrownStyle", Options = { "Tocado_Diadema", "Tocado_Penacho" } } (el botón aparece solo).

-- NPC de ambiente (etiqueta "Npc" + atributo NpcType en un modelo R15).
local NPCS: { [string]: NpcOutfit } = {
	Campesino = {
		Roles = { "Peasant" },
		Genders = { "H", "M" },
		Extras = { { Name = "Coa", Chance = 0.35 }, { Name = "Canasta_Maiz", Chance = 0.35 } },
	},
	Cargador = {
		Roles = { "Peasant" },
		Genders = { "H" },
		Extras = { { Name = "Cacaxtli_Mecapal", Chance = 1 } },
	},
	Comerciante = {
		Roles = { "Elite", "Citizen" },
		Genders = { "H", "M" },
		-- Sin tilma: el bulto va en la espalda y chocaría con ella.
		Replace = { Capa_Elite = "", Capa_Corta_Blanca = "" },
		Extras = { { Name = "Baston", Chance = 0.6 }, { Name = "Abanico", Chance = 0.5 }, { Name = "Bulto", Chance = 0.4 } },
	},
	-- Versión sencilla: sin el casco grande, para que los guerreros jugadores luzcan más.
	Guardia = {
		Roles = { "Eagle", "Jaguar" },
		Genders = { "H", "M" },
		Replace = { Casco_Aguila = "Tocado_Guardia", Casco_Jaguar = "Tocado_Guardia", Macuahuitl = "" },
		Extras = { { Name = "Lanza", Chance = 1 } },
	},
	Sacerdote = {
		Roles = { "HighPriest" },
		Genders = { "H" },
		Replace = {},
		Extras = { { Name = "Sahumador", Chance = 0.7 } },
	},
	-- Sirvientes del Séquito (SequitoService): manta blanca de ciudadano, sin capa.
	Sirviente = {
		Roles = { "Citizen" },
		Genders = { "H", "H", "H", "H", "M" }, -- 80% hombres (Max, 15-dic)
		Replace = { Capa_Corta_Blanca = "" },
	},
}

-- Caras serias de los NPC (Max, 16-dic): nunca la sonrisa de Roblox. Índices de
-- FACES (abajo); las de cicatriz pesan 1 y el resto 2. Si la cabeza del catálogo
-- no carga, una cara clásica seria (Stare, Hmmm..., :-/).
local FACES = {
	{ Id = 144075659 }, -- Smile
	{ Id = 7074764 }, -- Chill
	{ Id = 7074786 }, -- Check It
	{ Id = 7074864 }, -- Winky
	{ Id = 7074991 }, -- Fearless
	{ Id = 12145366 }, -- Freckles
	{ Id = 8560971 }, -- Stare
	{ Id = 7076076 }, -- Hmmm...
	{ Id = 7075469 }, -- :-/
	{ Head = 84057525262855 }, -- Serious Face (KelIn 44, paquete 7063489547906)
	{ Head = 77076161382706 }, -- Serious Scar Face (Zolovian, paquete 1038697)
	{ Head = 71492639976896 }, -- Serious Face, ojos abiertos (Dynamic Faces, paquete 78322382239336)
	{ Head = 102381767446808 }, -- Serious Blue eyes Face (KelIn 44, paquete 156853711491158)
	{ Head = 120890505355201 }, -- Intimidating Serious Man Face (brodtism, paquete 259997686535488)
	{ Head = 105339214046484 }, -- Serious Scar Face (Face Galaxy, paquete 45105450777861)
}
local NPC_FACE_WEIGHTS: { { number } } = { { 10, 2 }, { 11, 1 }, { 12, 2 }, { 13, 2 }, { 14, 2 }, { 15, 1 } } -- { índice, peso }
local NPC_FALLBACK_FACES: { number } = { 7, 8, 9 }

local function pickWeighted(rng: Random, weights: { { number } }): number
	local total = 0
	for _, entry in weights do
		total += entry[2]
	end
	local roll = rng:NextNumber() * total
	for _, entry in weights do
		roll -= entry[2]
		if roll <= 0 then
			return entry[1]
		end
	end
	return weights[#weights][1]
end

return {
	Bodies = BODIES,
	SkinColor = Color3.fromRGB(150, 98, 66), -- piel por defecto (antes de elegir)
	-- Tonos de piel que elige el jugador después del género (Max, 14-dic):
	-- de blanco pálido a piel negra.
	SkinTones = {
		Color3.fromRGB(241, 212, 190),
		Color3.fromRGB(222, 178, 142),
		Color3.fromRGB(194, 138, 98),
		Color3.fromRGB(150, 98, 66),
		Color3.fromRGB(110, 68, 42),
		Color3.fromRGB(70, 43, 28),
	},
	-- Rostros que elige el jugador (Max, 14-dic). Id = cara clásica (tipo Face,
	-- creador Roblox); Head = cabeza dinámica de un paquete del catálogo (las
	-- "caras serias" que escogió Max; traen la cara pintada y reemplazan la
	-- cabeza). El juego las puede poner aunque el jugador no las tenga.
	-- Ids leídos del catálogo el 14-dic. Los NPC usan las caras serias (PickNpcFace).
	Faces = FACES,
	Face = 0, -- 0 = cara normal de Roblox (después: caras propias H y M)
	-- Índice en Faces de una cara seria para un NPC (peso: cicatriz 1, resto 2).
	PickNpcFaceIndex = function(rng: Random): number
		return pickWeighted(rng, NPC_FACE_WEIGHTS)
	end,
	-- Lo que usa Npc.Spawn: la cara (con Head o Id) y la de respaldo clásica.
	PickNpcFace = function(rng: Random): { Id: number?, Head: number? }
		return FACES[pickWeighted(rng, NPC_FACE_WEIGHTS)]
	end,
	PickNpcFallbackFace = function(rng: Random): { Id: number?, Head: number? }
		return FACES[NPC_FALLBACK_FACES[rng:NextInteger(1, #NPC_FALLBACK_FACES)]]
	end,
	Images = IMAGES,
	Hair = HAIR,
	RoleHair = ROLE_HAIR,
	DefaultHair = DEFAULT_HAIR,
	Roles = ROLES,
	Npcs = NPCS,
	DefaultGender = "H" :: Gender,
	AccessoryFolder = "Vestimenta", -- ServerStorage > Vestimenta
}
