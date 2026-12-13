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
}

export type NpcOutfit = {
	Roles: { string }, -- se elige uno al azar
	Genders: { Gender },
	Replace: { [string]: string }?, -- accesorio del rol -> accesorio del NPC
	Extras: { { Name: string, Chance: number } }?, -- piezas opcionales al azar
}

-- Cuerpos gratuitos de Roblox (paquetes "Chico Roblox" 109 y "Chica Roblox" 108,
-- de dominio público). Cabeza 0 = cabeza normal de Roblox.
local BODIES = {
	H = {
		Torso = 376532000,
		LeftArm = 376530220,
		RightArm = 376531012,
		LeftLeg = 376531300,
		RightLeg = 376531703,
		Head = 0,
		HeightScale = 1,
		WidthScale = 1,
	},
	M = {
		Torso = 376547767,
		LeftArm = 376547633,
		RightArm = 376547341,
		LeftLeg = 376546668,
		RightLeg = 376547092,
		Head = 0,
		HeightScale = 0.96,
		WidthScale = 0.95,
	},
}

-- IDs de las imágenes subidas por Max (Administrador de recursos de Studio).
-- 0 = todavía no se sube. Los nombres son los archivos de tools/vestimenta/tanda1.
local IMAGES: { [string]: number } = {
	shirt_Emperor_H = 0, pants_Emperor_H = 0, shirt_Emperor_M = 0, pants_Emperor_M = 0,
	shirt_Noble_H = 0, pants_Noble_H = 0, shirt_Noble_M = 0, pants_Noble_M = 0,
	shirt_HighPriest_H = 0, pants_HighPriest_H = 0, shirt_HighPriest_M = 0, pants_HighPriest_M = 0,
	shirt_General_H = 0, pants_General_H = 0,
	shirt_Eagle_H = 0, pants_Eagle_H = 0,
	shirt_Jaguar_H = 0, pants_Jaguar_H = 0,
	shirt_Sage_H = 0, pants_Sage_H = 0, shirt_Sage_M = 0, pants_Sage_M = 0,
	shirt_Elite_H = 0, pants_Elite_H = 0, shirt_Elite_M = 0, pants_Elite_M = 0,
	shirt_Citizen_H = 0, pants_Citizen_H = 0, shirt_Citizen_M = 0, pants_Citizen_M = 0,
	shirt_Peasant_H = 0, pants_Peasant_H = 0, shirt_Peasant_M = 0, pants_Peasant_M = 0,
	shirt_Criminal_H = 0, pants_Criminal_H = 0, shirt_Criminal_M = 0, pants_Criminal_M = 0,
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

local ROLES: { [string]: RoleOutfit } = {
	Emperor = civil("Emperor", Color3.fromRGB(243, 239, 227),
		{ "Pelo_H", "Capa_Emperador", "Orejeras_Jade", "Collar_Jade" },
		{ "Pelo_M", "Capa_Emperador", "Orejeras_Jade", "Collar_Jade" }),
	Noble = civil("Noble", Color3.fromRGB(239, 230, 207),
		{ "Pelo_H", "Capa_Noble", "Tocado_Plumas", "Orejeras_Jade" },
		{ "Pelo_M", "Capa_Noble", "Tocado_Plumas", "Orejeras_Jade" }),
	HighPriest = civil("HighPriest", Color3.fromRGB(29, 27, 28),
		{ "Pelo_Sacerdote", "Bolsa_Copal", "Pintura_Sacerdote" },
		{ "Pelo_Sacerdote", "Bolsa_Copal", "Pintura_Sacerdote" }),
	General = warrior("General", Color3.fromRGB(179, 38, 42),
		{ "Pelo_Guerrero", "Bandera_General", "Tocado_Quetzal", "Escudo_General" }),
	Eagle = warrior("Eagle", Color3.fromRGB(107, 74, 46), { "Casco_Aguila", "Escudo_Guerrero" }),
	Jaguar = warrior("Jaguar", Color3.fromRGB(217, 154, 43), { "Casco_Jaguar", "Escudo_Guerrero" }),
	Sage = civil("Sage", Color3.fromRGB(242, 239, 230),
		{ "Pelo_H", "Capa_Sabio", "Codice" }, { "Pelo_M", "Capa_Sabio", "Codice" }),
	Elite = civil("Elite", Color3.fromRGB(237, 225, 196),
		{ "Pelo_H", "Capa_Elite", "Orejeras_Simples" }, { "Pelo_M", "Capa_Elite", "Orejeras_Simples" }),
	Citizen = civil("Citizen", WHITE, { "Pelo_H", "Capa_Corta_Blanca" }, { "Pelo_M" }),
	Peasant = civil("Peasant", Color3.fromRGB(201, 180, 140), { "Pelo_H" }, { "Pelo_M" }),
	Criminal = civil("Criminal", Color3.fromRGB(143, 138, 132), { "Pelo_H" }, { "Pelo_M" }),
}

-- El Emperador elige su tocado (atributo CrownStyle del Player: 1 o 2).
ROLES.Emperor.Choice = { Attribute = "CrownStyle", Options = { "Tocado_Diadema", "Tocado_Penacho" } }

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
		Extras = { { Name = "Baston", Chance = 0.6 }, { Name = "Abanico", Chance = 0.5 }, { Name = "Bulto", Chance = 0.4 } },
	},
	-- Versión sencilla: sin el casco grande, para que los guerreros jugadores luzcan más.
	Guardia = {
		Roles = { "Eagle", "Jaguar" },
		Genders = { "H", "M" },
		Replace = { Casco_Aguila = "Tocado_Guardia", Casco_Jaguar = "Tocado_Guardia" },
		Extras = { { Name = "Lanza", Chance = 1 } },
	},
	Sacerdote = {
		Roles = { "HighPriest" },
		Genders = { "H" },
		Replace = { Pintura_Sacerdote = "" },
		Extras = { { Name = "Sahumador", Chance = 0.7 } },
	},
}

return {
	Bodies = BODIES,
	-- Mismo tono de piel para todos los jugadores y NPC.
	SkinColor = Color3.fromRGB(150, 98, 66),
	Face = 0, -- 0 = cara normal de Roblox (después: caras propias H y M)
	Images = IMAGES,
	Roles = ROLES,
	Npcs = NPCS,
	DefaultGender = "H" :: Gender,
	AccessoryFolder = "Vestimenta", -- ServerStorage > Vestimenta
}
