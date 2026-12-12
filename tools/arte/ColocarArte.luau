-- ColocarArte.luau: murales, tapices y altares de los dioses (ilustraciones de Max).
--
-- Cómo usarlo (Studio, lugar MALLAS):
--   1. Importa Arte_Dioses.glb con el Importador 3D (Archivo > Importar 3D). Déjalo en Workspace.
--   2. Abre la barra de comandos (Vista > Barra de comandos), pega TODO este archivo y pulsa Ejecutar.
--      Con SOLO_LISTAR = true solo imprime lo que haría. Cámbialo a false para colocar.
--   3. Se puede deshacer con Ctrl+Z. Se puede volver a correr: reemplaza las piezas que ya puso
--      (mismo nombre) y deja las demás.
--
-- Qué hace:
--   * Guarda las 21 plantillas importadas en ServerStorage > Recinto > Arte_Dioses.
--   * Pone las copias en Workspace > Arte_de_los_Dioses > Murales / Tapices / Altares.
--   * Murales y tapices sin colisión. Tapices con DoubleSided (los flecos tienen transparencia).
--   * Cada altar es un Model con la etiqueta "Altar" y el atributo Dios, la Part invisible "Aviso"
--     sobre el petate (AltarService le pone los avisos [E] Ofrendar / Rezar), el Attachment "Brasero"
--     con fuego, humo de copal y luz, y fuego en los 2 sahumadores. El fuego sagrado no se apaga.
--   * Los murales de los templos llevan la etiqueta "Idolo", el atributo Dios y una Attachment
--     "Aviso": IdolService les pone el aviso [E] Rezar (ver Config.Idols).
--
-- Medidas tomadas de las cajas de Colisiones de MALLAS.rbxl (8 dic 2026). Lo que cambió después
-- (calmécac, Sala de Guerra) va en POR_RAYO: el script encuentra el muro solo.

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SOLO_LISTAR = true
local CARPETA = "Arte_de_los_Dioses" -- en Workspace (el modelo importado se llama Arte_Dioses)
local GIRO = 180 -- el importador deja el frente de las mallas hacia -Z (comprobado en MALLAS el 11 dic)
local ALTAR_SOBRE_PISO = 0.12 -- el piso de malla queda un poco arriba de las cajas; así se ve el petate

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- Hacia dónde MIRA el frente de la pieza (hacia el cuarto).
local MIRA_N, MIRA_S, MIRA_E, MIRA_O = V(0, 0, -1), V(0, 0, 1), V(1, 0, 0), V(-1, 0, 0)
local function mirarHacia(grados: number): Vector3
	local r = math.rad(grados)
	return V(math.cos(r), 0, math.sin(r))
end

-- Ehécatl es redondo (32 caras): centro (1113.46, 544.32), radio interior 20.72, puerta al oriente.
local EHC = V(1113.46, 0, 544.32)
local function muroEhecatl(grados: number, distancia: number, y: number): Vector3
	local r = math.rad(grados)
	return V(EHC.X + math.cos(r) * distancia, y, EHC.Z + math.sin(r) * distancia)
end

-- MURALES: pos = centro del mural, sobre la cara del muro. lado = studs (son cuadrados).
local MURALES = {
	{ nombre = "Mural_TM_Tlaloc", pieza = "Mural_Tlaloc", pos = V(1626.55, 189.0, 497.89), mira = MIRA_O, lado = 12 },
	{ nombre = "Mural_TM_Huitzilopochtli", pieza = "Mural_Huitzilopochtli", pos = V(1626.55, 189.0, 590.75), mira = MIRA_O, lado = 12 },
	{ nombre = "Mural_Casita_Tlaloc", pieza = "Mural_Tlaloc", pos = V(1446.25, 78.6, 417.54), mira = MIRA_O, lado = 10 },
	{ nombre = "Mural_Casita_Huitzilopochtli", pieza = "Mural_Huitzilopochtli", pos = V(1446.25, 78.6, 671.11), mira = MIRA_O, lado = 10 },
	-- Ehécatl: el muro es curvo; el mural va un poco separado al centro para que las orillas toquen el muro.
	{ nombre = "Mural_Ehecatl_Fondo", pieza = "Mural_Quetzalcoatl", pos = muroEhecatl(180, 19.8, 131.0), mira = MIRA_E, lado = 12 },
	{ nombre = "Mural_Ehecatl_Norte", pieza = "Mural_Serpiente_Emplumada", pos = muroEhecatl(240, 20.1, 125.5), mira = mirarHacia(60), lado = 10 },
	{ nombre = "Mural_Ehecatl_Sur", pieza = "Mural_Serpiente_Emplumada", pos = muroEhecatl(120, 20.1, 125.5), mira = mirarHacia(-60), lado = 10 },
	-- Templos de la calzada: el dios va con el color del templo.
	{ nombre = "Mural_Calzada_Rojo", pieza = "Mural_Serpiente_Emplumada", pos = V(1126.35, 95.9, 151.46), mira = MIRA_E, lado = 9 },
	{ nombre = "Mural_Calzada_Azul", pieza = "Mural_Tlaloc", pos = V(1126.35, 95.9, 322.89), mira = MIRA_E, lado = 9 },
	{ nombre = "Mural_Calzada_Turquesa", pieza = "Mural_Quetzalcoatl", pos = V(1126.35, 95.9, 765.75), mira = MIRA_E, lado = 9 },
	{ nombre = "Mural_Calzada_Guinda", pieza = "Mural_Lucero_B", pos = V(1126.35, 95.9, 937.18), mira = MIRA_E, lado = 9 },
	-- Calzada: arriba de la repisa de vasijas (Y 92.4)
	-- Calmécac, Amoxcalli: el muro poniente tiene los nichos de códices; van en el muro oriente (X 795.2)
	{ nombre = "Mural_Amoxcalli_1", pieza = "Mural_Serpiente_Emplumada", pos = V(795.2, 68.4, 295), mira = MIRA_O, lado = 8 },
	{ nombre = "Mural_Amoxcalli_2", pieza = "Mural_Quetzalcoatl", pos = V(795.2, 68.9, 317.5), mira = MIRA_O, lado = 9 },
	{ nombre = "Mural_Amoxcalli_3", pieza = "Mural_Lucero_A", pos = V(795.2, 68.9, 344), mira = MIRA_O, lado = 9 },
	{ nombre = "Mural_Templo_Aguilas", pieza = "Mural_Huitzilopochtli", pos = V(1639.8, 137.5, 44.85), mira = MIRA_S, lado = 16 },
	{ nombre = "Mural_Templo_Jaguar", pieza = "Mural_Guerrero_Rojo", pos = V(1639.8, 137.5, 1043.75), mira = MIRA_N, lado = 16 },
}

-- ALTARES: pos = centro de la orilla trasera, al nivel del piso. escala 1 = 21 x 12.5 studs.
-- En los adoratorios del Templo Mayor el centro está ocupado (gradas del ídolo y el bloque de
-- piedra a X 1600), así que cada altar va contra la banca del lado de afuera, mirando al centro.
local ALTARES = {
	{ nombre = "Altar_TM_Tlaloc", dios = "Tlaloc", pieza = "Altar_Tlaloc", pos = V(1598.3, 176.44, 469.4), mira = MIRA_S, escala = 1 },
	{ nombre = "Altar_TM_Huitzilopochtli", dios = "Huitzilopochtli", pieza = "Altar_Huitzilopochtli", pos = V(1598.3, 176.44, 619.25), mira = MIRA_N, escala = 1 },
	{ nombre = "Altar_Ehecatl", dios = "Quetzalcoatl", pieza = "Altar_Quetzalcoatl", pos = V(1105.5, 116.44, 544.32), mira = MIRA_E, escala = 1 },
}

-- TAPICES: pos = punto del muro donde se cuelga (la estaca del cordón).
local TAPICES: { { nombre: string, pieza: string, pos: Vector3, mira: Vector3, escala: number } } = {
	-- Casa de Águilas, Gran Salón del Trono: muros norte (Z 236.1) y sur (Z 310.9), entre los escudos
	-- (los rayos desde el centro pegan en las columnas, por eso van fijos). Piso 63.3.
	{ nombre = "Tapiz_GranSalon_N1", pieza = "Tapiz_Plumario_Huitzilopochtli_Rojo", pos = V(1395, 78.6, 236.1), mira = MIRA_S, escala = 1 },
	{ nombre = "Tapiz_GranSalon_N2", pieza = "Tapiz_Plumario_Tlaloc_Rojo", pos = V(1465, 78.6, 236.1), mira = MIRA_S, escala = 1 },
	{ nombre = "Tapiz_GranSalon_S1", pieza = "Tapiz_Plumario_Tlaloc_Rojo", pos = V(1395, 78.6, 310.9), mira = MIRA_N, escala = 1 },
	{ nombre = "Tapiz_GranSalon_S2", pieza = "Tapiz_Plumario_Huitzilopochtli_Rojo", pos = V(1465, 78.6, 310.9), mira = MIRA_N, escala = 1 },
	-- Salones de Estado (crujía X 1412..1452): muro sur, tramo oriente, sobre el pedestal de ofrenda
	-- (el tramo poniente tiene un lienzo y el salón de en medio tiene el penacho enfrente). Piso 63.3.
	{ nombre = "Tapiz_Estado1_E", pieza = "Tapiz_Plumario_Quetzalcoatl_Turquesa", pos = V(1444.5, 75.0, 180.1), mira = MIRA_N, escala = 0.806 },
	{ nombre = "Tapiz_Estado3_E", pieza = "Tapiz_Plumario_Tlaloc_Azul", pos = V(1444.5, 75.0, 235.1), mira = MIRA_N, escala = 0.806 },
	-- Palacio de descanso, Salón de Banquetes: muro norte, frente a los 2 tapices rojos (piso 60.8)
	{ nombre = "Tapiz_Banquetes_O", pieza = "Tapiz_Plumario_Serpiente_Verde", pos = V(1906, 72.5, 132.1), mira = MIRA_S, escala = 0.806 },
	{ nombre = "Tapiz_Banquetes_E", pieza = "Tapiz_Plumario_Tlaloc_Azul", pos = V(1949, 72.5, 132.1), mira = MIRA_S, escala = 0.806 },
	-- Palacios nobles: detrás del icpalli del señor
	-- Norte: arriba de la puerta con cortinas (la puerta llega a Y 74.2)
	{ nombre = "Tapiz_Noble_Norte", pieza = "Tapiz_Plumario_Huitzilopochtli_Rojo", pos = V(1933.6, 81.2, 491.7), mira = MIRA_N, escala = 0.52 },
	{ nombre = "Tapiz_Noble_Oriente", pieza = "Tapiz_Plumario_Tlaloc_Azul", pos = V(1607.8, 83.2, -191.3), mira = MIRA_E, escala = 0.774 },
	{ nombre = "Tapiz_Noble_Poniente", pieza = "Tapiz_Plumario_Quetzalcoatl_Turquesa", pos = V(1937.2, 82.1, -182.2), mira = MIRA_S, escala = 0.8 },
	{ nombre = "Tapiz_Noble_Sur", pieza = "Tapiz_Plumario_Serpiente_Verde", pos = V(1406.8, 72.1, -110.0), mira = MIRA_E, escala = 0.663 },
	-- Casa de Jaguar, Sala de Guerra: muro sur, sobre la tribuna del General, bajo la greca
	{ nombre = "Tapiz_Jaguar_Guerra", pieza = "Tapiz_Tejido_Guerrero_Rojo", pos = V(1537.9, 79.0, 934.4), mira = MIRA_N, escala = 1.05 },
}

-- Salas que cambiaron después del 8 dic: el script busca el muro solo. "desde" es un punto dentro
-- del cuarto y "hacia" la dirección del muro. Con rayos contra las cajas Colision encuentra el muro,
-- el piso y el techo, y avisa si a los lados del punto hay una puerta o un hueco.
-- (mural: lado en studs; tapiz: escala 1 = 9 x 12.7 studs)
local POR_RAYO = {
	-- Calmécac, Sala de los Sabios (X 921..939, Z 289..351): altar de Lucero contra el muro oriente
	-- y los 2 Luceros en espejo a sus lados, mirando hacia el altar.
	{ tipo = "Altar", nombre = "Altar_Calmecac_Lucero", pieza = "Altar_Lucero", dios = "Lucero", desde = V(930, 66, 320.4), hacia = MIRA_E },
	{ tipo = "Mural", nombre = "Mural_Sabios_Norte", pieza = "Mural_Lucero_A", desde = V(930, 66, 303.4), hacia = MIRA_E, lado = 10 },
	{ tipo = "Mural", nombre = "Mural_Sabios_Sur", pieza = "Mural_Lucero_B", desde = V(930, 66, 337.4), hacia = MIRA_E, lado = 10 },
	-- Calmécac, Gran Patio: en el fondo de las galerías oriente y poniente
	{ tipo = "Tapiz", nombre = "Tapiz_Patio_Oriente", pieza = "Tapiz_Tejido_Quetzalcoatl", desde = V(912, 66, 312), hacia = MIRA_E, escala = 1 },
	{ tipo = "Tapiz", nombre = "Tapiz_Patio_Poniente", pieza = "Tapiz_Tejido_Serpiente", desde = V(804, 66, 312), hacia = MIRA_O, escala = 1 },
	-- Casa de Águilas, Sala de Guerra (X 1576..1638, Z 292..329): a los lados de la mesa
	{ tipo = "Tapiz", nombre = "Tapiz_SalaGuerra_O", pieza = "Tapiz_Plumario_Guerrero_Rojo", desde = V(1607, 66, 310.5), hacia = MIRA_O, escala = 1 },
	{ tipo = "Tapiz", nombre = "Tapiz_SalaGuerra_E", pieza = "Tapiz_Plumario_Guerrero_Rojo", desde = V(1607, 66, 310.5), hacia = MIRA_E, escala = 1 },
}

local PENDIENTES: { string } = {}

-- Medidas de diseño (studs) de cada tipo de plantilla y puntos del altar medidos desde la orilla
-- trasera (atras) y desde el piso (arriba). Frente del modelo = +Z local.
local ANCHO = { Mural = 10, Tapiz = 9.12, Altar = 21.1 }
local ALTAR_BRASERO = { atras = 3.1, arriba = 7.12 }
local ALTAR_SAHUMADOR = { lado = 9.3, atras = 4.0, arriba = 4.93 }
local ALTAR_PETATE = { atras = 10.0, arriba = 1.6 }
local TAPIZ_ESTACA = 0.14 -- la estaca queda 0.14 studs abajo del borde de arriba
local SEPARACION = 0.04 -- del muro

local COLOR_FUEGO = Color3.fromRGB(255, 140, 50)
local COLOR_HUMO = Color3.fromRGB(225, 220, 210)
local COLOR_LUZ = Color3.fromRGB(255, 160, 90)

---------------------------------------------------------------------------------------------

local function tipoDe(nombre: string): string?
	return string.match(nombre, "^(%a+)_")
end

local function buscarPlantillas(): { [string]: MeshPart }
	local recinto = ServerStorage:FindFirstChild("Recinto") or Instance.new("Folder")
	recinto.Name = "Recinto"
	local guardadas = recinto:FindFirstChild("Arte_Dioses") or Instance.new("Folder")
	guardadas.Name = "Arte_Dioses"
	local usadas = {}
	for _, lista in { MURALES, ALTARES, TAPICES, POR_RAYO } do
		for _, e in lista do
			usadas[e.pieza] = true
		end
	end
	local plantillas: { [string]: MeshPart } = {}
	local colocadas = Workspace:FindFirstChild(CARPETA) or Instance.new("Folder")
	for _, raiz in { guardadas, Workspace } do
		for _, d in raiz:GetDescendants() do
			local tipo = d:IsA("MeshPart") and tipoDe(d.Name)
			if tipo and ANCHO[tipo] and usadas[d.Name] and not plantillas[d.Name] and not d:IsDescendantOf(colocadas) then
				plantillas[d.Name] = d :: MeshPart
			end
		end
	end
	if not SOLO_LISTAR then
		recinto.Parent = ServerStorage
		guardadas.Parent = recinto
		local modelosVacios = {}
		for _, p in plantillas do
			if p.Parent ~= guardadas then
				local antes = p.Parent
				p.Parent = guardadas
				if antes and antes:IsA("Model") and antes ~= Workspace then
					table.insert(modelosVacios, antes)
				end
			end
		end
		for _, m in modelosVacios do
			local arriba = m.Parent
			if m.Parent and #m:GetChildren() == 0 then
				m:Destroy()
				if arriba and arriba:IsA("Model") and #arriba:GetChildren() == 0 then
					arriba:Destroy()
				end
			end
		end
	end
	return plantillas
end

-- Marco con el eje Z local mirando hacia "mira" y Y hacia arriba.
local function marco(pos: Vector3, mira: Vector3): CFrame
	local z = V(mira.X, 0, mira.Z).Unit
	local x = Vector3.yAxis:Cross(z)
	return CFrame.fromMatrix(pos, x, Vector3.yAxis, z)
end
local ROT = CFrame.Angles(0, math.rad(GIRO), 0)

local function copiar(plantilla: MeshPart, nombre: string, tamano: Vector3): MeshPart
	local c = plantilla:Clone()
	c.Name = nombre
	c.Anchored = true
	c.Size = tamano
	c.CastShadow = false
	return c
end

local function sinColision(p: BasePart)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
end

local function carpeta(padre: Instance, nombre: string): Instance
	local f = padre:FindFirstChild(nombre)
	if not f then
		f = Instance.new("Folder")
		f.Name = nombre
		f.Parent = padre
	end
	return f :: Instance
end

local function reemplazar(padre: Instance, nueva: Instance)
	local vieja = padre:FindFirstChild(nueva.Name)
	if vieja then
		vieja:Destroy()
	end
	nueva.Parent = padre
end

local function fuego(padre: Instance, nombre: string, posLocal: Vector3, tamano: number, conHumoYLuz: boolean)
	local a = Instance.new("Attachment")
	a.Name = nombre
	a.Position = posLocal
	local f = Instance.new("Fire")
	f.Size = tamano
	f.Heat = 6
	f.Color = COLOR_FUEGO
	f.SecondaryColor = Color3.fromRGB(255, 200, 90)
	f.Parent = a
	if conHumoYLuz then
		local h = Instance.new("Smoke")
		h.Color = COLOR_HUMO
		h.Opacity = 0.12
		h.RiseVelocity = 3
		h.Size = 2
		h.Enabled = false -- AltarService lo prende al ofrendar
		h.Parent = a
		local l = Instance.new("PointLight")
		l.Color = COLOR_LUZ
		l.Brightness = 0.5
		l.Range = 16
		l.Shadows = false
		l.Parent = a
	end
	a.Parent = padre
end

---------------------------------------------------------------------------------------------

local plantillas = buscarPlantillas()
local faltan = {}
for _, lista in { MURALES, ALTARES, TAPICES, POR_RAYO } do
	for _, e in lista do
		if not plantillas[e.pieza] and not table.find(faltan, e.pieza) then
			table.insert(faltan, e.pieza)
		end
	end
end
if #faltan > 0 then
	warn(`[Arte] Faltan plantillas: {table.concat(faltan, ", ")}. ¿Se importó Arte_Dioses.glb?`)
end

local function escalaDe(p: MeshPart): number
	local tipo = tipoDe(p.Name) :: string
	if p.Size.Z > p.Size.X and tipo ~= "Mural" then
		warn(`[Arte] {p.Name} se importó girada (más fondo que ancho); revisa GIRO`)
	end
	return ANCHO[tipo] / p.Size.X
end

-- Rayos contra las cajas Colision para las salas de POR_RAYO
local cajas = {}
for _, d in Workspace:GetDescendants() do
	if d:IsA("BasePart") and string.find(d.Name, "^Colision") then
		table.insert(cajas, d)
	end
end
local rayos = RaycastParams.new()
rayos.FilterType = Enum.RaycastFilterType.Include
rayos.FilterDescendantsInstances = cajas

local function rayo(origen: Vector3, dir: Vector3): RaycastResult?
	return Workspace:Raycast(origen, dir, rayos)
end

for _, e in POR_RAYO do
	local abajo = rayo(e.desde, V(0, -30, 0))
	local arriba = rayo(e.desde, V(0, 40, 0))
	local piso = if abajo then abajo.Position.Y else nil
	if not piso then
		warn(`[Arte] {e.nombre}: no encontré el piso abajo de {e.desde}; se salta`)
		continue
	end
	local techo = if arriba then arriba.Position.Y else piso + 20
	local origen = V(e.desde.X, piso + 6, e.desde.Z)
	local hit = rayo(origen, e.hacia * 80)
	if not hit then
		warn(`[Arte] {e.nombre}: no encontré muro hacia {e.hacia}; se salta`)
		continue
	end
	local mira = V(hit.Normal.X, 0, hit.Normal.Z)
	if mira.Magnitude < 0.5 then
		warn(`[Arte] {e.nombre}: el muro no es vertical; se salta`)
		continue
	end
	mira = mira.Unit
	local ancho = if e.tipo == "Altar" then 21 elseif e.tipo == "Tapiz" then 9 * e.escala else e.lado
	local lateral = Vector3.yAxis:Cross(mira)
	local d0 = (hit.Position - origen).Magnitude
	for _, sx in { -1, 1 } do
		local o = origen + lateral * (sx * ancho / 2)
		local h = rayo(o, e.hacia * 80)
		if not h or math.abs((h.Position - o).Magnitude - d0) > 0.6 then
			warn(`[Arte] {e.nombre}: el muro no sigue parejo a {ancho / 2} studs del centro (puerta o hueco); revisar`)
		end
	end
	local p = V(hit.Position.X, piso, hit.Position.Z)
	if e.tipo == "Altar" then
		table.insert(ALTARES, { nombre = e.nombre, dios = e.dios, pieza = e.pieza, pos = p, mira = mira, escala = 1 })
	elseif e.tipo == "Mural" then
		local lado = math.min(e.lado, techo - piso - 3.5)
		table.insert(MURALES, { nombre = e.nombre, pieza = e.pieza, pos = p + V(0, 2.5 + lado / 2, 0), mira = mira, lado = lado })
	else
		local escala = math.min(e.escala, (techo - piso - 2) / 13)
		local estaca = math.min(techo - 1, piso + 2.5 + 12.8 * escala)
		table.insert(TAPICES, { nombre = e.nombre, pieza = e.pieza, pos = V(p.X, estaca, p.Z), mira = mira, escala = escala })
	end
	print(`[Arte] {e.nombre}: muro a {math.round(d0 * 10) / 10} studs; piso {math.round(piso * 10) / 10}, techo {math.round(techo * 10) / 10}`)
end

-- Murales de los templos = figuras a las que se reza (IdolService, Config.Idols):
-- etiqueta "Idolo", atributo Dios y una Attachment "Aviso" abajo, frente al mural.
-- Los del calmécac (Amoxcalli y Sala de los Sabios) no, porque no son templos.
local DIOS_DE_MURAL = {
	Mural_Tlaloc = "Tlaloc",
	Mural_Huitzilopochtli = "Huitzilopochtli",
	Mural_Quetzalcoatl = "Quetzalcoatl",
	Mural_Serpiente_Emplumada = "Serpiente",
	Mural_Lucero_A = "Lucero",
	Mural_Lucero_B = "Lucero",
	Mural_Guerrero_Rojo = "Guerrero",
}
local function hacerIdolo(c: BasePart, e: { nombre: string, pieza: string, pos: Vector3, mira: Vector3, lado: number })
	local dios = DIOS_DE_MURAL[e.pieza]
	if not dios or string.find(e.nombre, "Amoxcalli") or string.find(e.nombre, "Sabios") then
		return
	end
	c:SetAttribute("Dios", dios)
	CollectionService:AddTag(c, "Idolo")
	local aviso = Instance.new("Attachment")
	aviso.Name = "Aviso"
	aviso.Position = c.CFrame:PointToObjectSpace(e.pos + e.mira * 3 - V(0, e.lado / 2, 0))
	aviso.Parent = c
end

local grabacion = if SOLO_LISTAR then nil else ChangeHistoryService:TryBeginRecording("Colocar arte de los dioses")
local ok, err = pcall(function()
	local raiz: Instance? = nil
	if not SOLO_LISTAR then
		raiz = Workspace:FindFirstChild(CARPETA)
		if not raiz then
			local f = Instance.new("Folder")
			f.Name = CARPETA
			f.Parent = Workspace
			raiz = f
		end
	end
	local cuenta = 0

	for _, e in MURALES do
		local p = plantillas[e.pieza]
		if p then
			local grosor = math.max(0.15, p.Size.Z * escalaDe(p))
			local cf = marco(e.pos, e.mira) * CFrame.new(0, 0, SEPARACION + grosor / 2)
			print(`[Arte] {e.nombre}: {e.pieza} {e.lado}x{e.lado} en {math.round(e.pos.X)}, {math.round(e.pos.Y)}, {math.round(e.pos.Z)}`)
			if raiz then
				local c = copiar(p, e.nombre, V(e.lado, e.lado, grosor))
				c.CFrame = cf * ROT
				sinColision(c)
				hacerIdolo(c, e)
				reemplazar(carpeta(raiz, "Murales"), c)
			end
			cuenta += 1
		end
	end

	for _, e in TAPICES do
		local p = plantillas[e.pieza]
		if p then
			local t = p.Size * escalaDe(p) * e.escala
			local cf = marco(e.pos, e.mira) * CFrame.new(0, -(t.Y / 2 - TAPIZ_ESTACA * e.escala), SEPARACION + t.Z / 2)
			print(`[Arte] {e.nombre}: {e.pieza} en {math.round(e.pos.X)}, {math.round(e.pos.Y)}, {math.round(e.pos.Z)}`)
			if raiz then
				local c = copiar(p, e.nombre, t)
				c.CFrame = cf * ROT
				c.DoubleSided = true
				sinColision(c)
				reemplazar(carpeta(raiz, "Tapices"), c)
			end
			cuenta += 1
		end
	end

	for _, e in ALTARES do
		local p = plantillas[e.pieza]
		if p then
			local s = e.escala
			local t = p.Size * escalaDe(p) * s
			local base = marco(e.pos, e.mira)
			print(`[Arte] {e.nombre}: altar de {e.dios} en {math.round(e.pos.X)}, {math.round(e.pos.Y)}, {math.round(e.pos.Z)}`)
			if raiz then
				local modelo = Instance.new("Model")
				modelo.Name = e.nombre
				local cuerpo = copiar(p, "Cuerpo", t)
				local centro = base * CFrame.new(0, t.Y / 2 + ALTAR_SOBRE_PISO, t.Z / 2 + SEPARACION)
				cuerpo.CFrame = centro * ROT
				cuerpo.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
				cuerpo.Parent = modelo
				modelo.PrimaryPart = cuerpo

				-- puntos medidos desde la orilla trasera y el piso, pasados al espacio del cuerpo
				-- (se pasan al espacio de la malla, que puede estar girada con GIRO)
				local function local_(lado: number, atras: number, arriba: number): Vector3
					return ROT:Inverse() * V(lado * s, arriba * s - t.Y / 2, atras * s - t.Z / 2)
				end
				fuego(cuerpo, "Brasero", local_(0, ALTAR_BRASERO.atras, ALTAR_BRASERO.arriba), 3.5 * s, true)
				fuego(cuerpo, "Sahumador_I", local_(-ALTAR_SAHUMADOR.lado, ALTAR_SAHUMADOR.atras, ALTAR_SAHUMADOR.arriba), 2.5 * s, false)
				fuego(cuerpo, "Sahumador_D", local_(ALTAR_SAHUMADOR.lado, ALTAR_SAHUMADOR.atras, ALTAR_SAHUMADOR.arriba), 2.5 * s, false)

				local aviso = Instance.new("Part")
				aviso.Name = "Aviso"
				aviso.Size = V(1, 1, 1)
				aviso.Transparency = 1
				aviso.Anchored = true
				sinColision(aviso)
				aviso.CFrame = centro * CFrame.new(0, ALTAR_PETATE.arriba * s - t.Y / 2, ALTAR_PETATE.atras * s - t.Z / 2)
				aviso.Parent = modelo

				modelo:SetAttribute("Dios", e.dios)
				CollectionService:AddTag(modelo, "Altar")
				reemplazar(carpeta(raiz, "Altares"), modelo)
			end
			cuenta += 1
		end
	end

	print(`[Arte] {if SOLO_LISTAR then "Se colocarían" else "Colocadas"} {cuenta} piezas.`)
	for _, pendiente in PENDIENTES do
		print(`[Arte] Pendiente (medir en vivo): {pendiente}`)
	end
end)

if grabacion then
	ChangeHistoryService:FinishRecording(grabacion, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	warn(`[Arte] Error: {err}`)
end
