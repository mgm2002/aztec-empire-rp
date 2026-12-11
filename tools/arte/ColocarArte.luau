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
--
-- Medidas tomadas de las cajas de Colisiones de MALLAS.rbxl (8 dic 2026). Lo que cambió después
-- (calmécac, Casa de Águilas, palacios, Casa de Jaguar) va en PENDIENTES y se mide en vivo.

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SOLO_LISTAR = true
local CARPETA = "Arte_de_los_Dioses" -- en Workspace (el modelo importado se llama Arte_Dioses)
local GIRO = 0 -- 180 si las piezas quedan de espaldas al cuarto (frente contra el muro)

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
	{ nombre = "Mural_Calzada_Rojo", pieza = "Mural_Serpiente_Emplumada", pos = V(1126.35, 94.3, 151.46), mira = MIRA_E, lado = 10 },
	{ nombre = "Mural_Calzada_Azul", pieza = "Mural_Tlaloc", pos = V(1126.35, 94.3, 322.89), mira = MIRA_E, lado = 10 },
	{ nombre = "Mural_Calzada_Turquesa", pieza = "Mural_Quetzalcoatl", pos = V(1126.35, 94.3, 765.75), mira = MIRA_E, lado = 10 },
	{ nombre = "Mural_Calzada_Guinda", pieza = "Mural_Lucero_B", pos = V(1126.35, 94.3, 937.18), mira = MIRA_E, lado = 10 },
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
local TAPICES: { { nombre: string, pieza: string, pos: Vector3, mira: Vector3, escala: number } } = {}

local PENDIENTES = {
	"Calmécac, pasillo del Amoxcalli: 3 murales (Serpiente_Emplumada, Quetzalcoatl, Lucero_A)",
	"Calmécac, Sala de los Sabios: 2 murales (Lucero_A y Lucero_B) y el altar de Lucero",
	"Calmécac, Gran Patio: 2 tapices tejidos (Quetzalcoatl, Serpiente)",
	"Casa de Águilas: Gran Salón 4 tapices, Sala de Guerra 2, Salones de Estado 3",
	"Palacio privado: 2 tapices; 4 palacios nobles: 1 cada uno",
	"Casa de Jaguar: 1 tapiz tejido (Guerrero_Rojo)",
}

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
	local plantillas: { [string]: MeshPart } = {}
	local colocadas = Workspace:FindFirstChild(CARPETA) or Instance.new("Folder")
	for _, raiz in { guardadas, Workspace } do
		for _, d in raiz:GetDescendants() do
			local tipo = d:IsA("MeshPart") and tipoDe(d.Name)
			if tipo and ANCHO[tipo] and not plantillas[d.Name] and not d:IsDescendantOf(colocadas) then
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
				if antes and antes:IsA("Model") and #antes:GetChildren() == 0 then
					table.insert(modelosVacios, antes)
				end
			end
		end
		for _, m in modelosVacios do
			m:Destroy()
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
for _, lista in { MURALES, ALTARES, TAPICES } do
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
				local centro = base * CFrame.new(0, t.Y / 2, t.Z / 2 + SEPARACION)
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
