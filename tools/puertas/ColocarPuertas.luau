-- ColocarPuertas.luau: pone la puerta de 2 hojas en la entrada exterior de las 14 casas.
--
-- Cómo usarlo (Studio, lugar MALLAS):
--   1. Importa Puertas.fbx con el Importador 3D (Archivo > Importar 3D). Déjalo en Workspace.
--   2. Abre la barra de comandos (Vista > Barra de comandos), pega TODO este archivo y pulsa Ejecutar.
--   3. Se puede deshacer con Ctrl+Z. Se puede volver a correr: reemplaza las puertas que ya puso.
--
-- Qué hace:
--   * Encuentra cada casa por su atributo NombreOriginal (casas ya renombradas a CASA_A..N)
--     o, si no lo tiene, por la POSICIÓN de su entrada.
--   * Dentro de cada casa crea el Model "Puerta_Principal" (etiqueta HouseDoor) con:
--       Hoja_I y Hoja_D  mallas de la puerta + caja invisible "Colision"; atributos PivotCerrada y PivotAbierta
--       Aviso            pieza invisible con el ProximityPrompt "Prompt" ([E])
--       Vano             pieza invisible del tamaño de la puerta cerrada (para no encerrar a nadie)
--   * Madera con tu MaterialVariant Madera_Vigas; Pintura con el material y color de la Pintura_* de la casa.
--   * Las cortinas se quedan (decisión de Max). Para no atravesarlas, las hojas van del lado de
--     la calle y abren HACIA AFUERA (ABRIR_HACIA_AFUERA). Con false abren hacia adentro.
--   * Guarda las plantillas importadas en ServerStorage > PlantillasPuertas.
-- La lógica de abrir/cerrar está en el juego (DoorService y DoorController, repositorio).

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- Medidas tomadas de las cajas de Colisiones de MALLAS.rbxl (8 dic 2026).
-- eje: eje del grosor del muro. muro: rango del grosor. vano: rango del ancho (en el otro eje).
-- piso/techo: Y del vano. interior: +1 o -1, hacia dónde queda el interior sobre "eje".
local PUERTAS = {
	{ casa = "Casa_Baja_1", eje = "X", muro = { 1964.9, 1967.6 }, vano = { -145.7, -137.1 }, piso = 57.1, techo = 65.2, interior = -1, tipo = "R_425x80" },
	{ casa = "Casa_Baja_2", eje = "X", muro = { 1964.9, 1967.6 }, vano = { 12.2, 20.7 }, piso = 57.1, techo = 65.2, interior = -1, tipo = "R_425x80" },
	{ casa = "Casa_Baja_3", eje = "X", muro = { 1964.9, 1967.6 }, vano = { 1082.9, 1091.5 }, piso = 57.1, techo = 65.2, interior = -1, tipo = "R_425x80" },
	{ casa = "Casa_Baja_4", eje = "X", muro = { 1964.9, 1967.6 }, vano = { 1239.3, 1246.5 }, piso = 57.1, techo = 65.2, interior = -1, tipo = "R_355x80" },
	{ casa = "Casa_Clase_Baja", eje = "X", muro = { 1951.1, 1955.1 }, vano = { 227.6, 231.9 }, piso = 59.6, techo = 67.7, interior = -1, tipo = "R_210x80" },
	{ casa = "Casa_Clase_Alta", eje = "X", muro = { 1975.7, 1979.0 }, vano = { 950.3, 959.9 }, piso = 60.0, techo = 68.1, interior = -1, tipo = "T_475x80" },
	{ casa = "Casa_MediaAlta_1", eje = "Z", muro = { -177.1, -175.0 }, vano = { 1037.7, 1046.3 }, piso = 60.3, techo = 69.6, interior = 1, tipo = "T_425x92" },
	{ casa = "Casa_MediaAlta_2", eje = "Z", muro = { -177.7, -174.9 }, vano = { 819.2, 825.6 }, piso = 60.3, techo = 68.4, interior = 1, tipo = "T_315x80" },
	{ casa = "Casa_MediaAlta_3", eje = "X", muro = { 502.8, 504.9 }, vano = { 343.6, 352.2 }, piso = 60.7, techo = 70.0, interior = 1, tipo = "T_425x92" },
	{ casa = "Casa_MediaAlta_4", eje = "X", muro = { 502.8, 504.9 }, vano = { 105.0, 112.2 }, piso = 60.3, techo = 69.6, interior = 1, tipo = "T_355x92" },
	{ casa = "Palacio_Norte", eje = "Z", muro = { 550.3, 552.5 }, vano = { 1917.0, 1931.3 }, piso = 61.4, techo = 72.1, interior = -1, tipo = "P_710x106" },
	{ casa = "Palacio_Poniente", eje = "X", muro = { 1306.3, 1308.5 }, vano = { -139.2, -125.7 }, piso = 60.7, techo = 71.4, interior = 1, tipo = "P_670x106" },
	{ casa = "Palacio_Sur", eje = "Z", muro = { 644.3, 646.5 }, vano = { 533.1, 547.4 }, piso = 62.1, techo = 72.8, interior = 1, tipo = "P_710x106" },
	{ casa = "Palacio_Oriente", eje = "X", muro = { 1097.3, 1100.1 }, vano = { 1235.4, 1249.7 }, piso = 62.4, techo = 70.5, interior = 1, tipo = "P_710x80" },
}

-- Hojas modeladas en Blender (ancho y alto de una hoja en studs) y grosor total con relieve.
local TIPOS = {
	R_425x80 = { ancho = 4.25, alto = 8.0, grosor = 0.66 },
	R_355x80 = { ancho = 3.55, alto = 8.0, grosor = 0.66 },
	R_210x80 = { ancho = 2.10, alto = 8.0, grosor = 0.66 },
	T_475x80 = { ancho = 4.75, alto = 8.0, grosor = 0.50 },
	T_425x92 = { ancho = 4.25, alto = 9.2, grosor = 0.50 },
	T_355x92 = { ancho = 3.55, alto = 9.2, grosor = 0.50 },
	T_315x80 = { ancho = 3.15, alto = 8.0, grosor = 0.50 },
	P_710x106 = { ancho = 7.10, alto = 10.6, grosor = 0.70 },
	P_670x106 = { ancho = 6.70, alto = 10.6, grosor = 0.70 },
	P_710x80 = { ancho = 7.10, alto = 8.0, grosor = 0.70 },
}

local HOLGURA = 0.05 -- espacio entre las 2 hojas y contra los lados
local ABIERTA_AL_INICIO = true -- sin dueño la puerta arranca abierta (DoorService lo vuelve a aplicar)
local ABRIR_HACIA_AFUERA = true -- las cortinas cuelgan del lado de adentro
local QUITAR_CORTINAS = false -- true = guardar la cortina de la entrada en ServerStorage > CortinasRetiradas

local COBRE = Color3.fromRGB(176, 98, 58)
local CUERDA = Color3.fromRGB(150, 125, 88)

---------------------------------------------------------------------------------------------
-- Plantillas importadas: MeshParts "<Material>__<tipo>" y marcas "Marca_Bisagra__<tipo>",
-- "Marca_Esquina__<tipo>" (bisagra abajo y esquina libre de arriba de la hoja).

local function buscarPlantillas()
	local raices = { Workspace }
	local guardadas = ServerStorage:FindFirstChild("PlantillasPuertas")
	if guardadas then
		table.insert(raices, guardadas)
	end
	local tipos = {}
	for _, raiz in raices do
		for _, d in raiz:GetDescendants() do
			if d:IsA("BasePart") then
				local material, tipo = string.match(d.Name, "^([%a_]-)__([RTP]_%d+x%d+)")
				if material and TIPOS[tipo] and not d:FindFirstAncestor("Puerta_Principal") then
					local t = tipos[tipo]
					if not t then
						t = { partes = {} }
						tipos[tipo] = t
					end
					if material == "Marca_Bisagra" then
						t.bisagra = d
					elseif material == "Marca_Esquina" then
						t.esquina = d
					else
						table.insert(t.partes, { parte = d, material = material })
					end
				end
			end
		end
	end
	for tipo, t in tipos do
		assert(t.bisagra and t.esquina, `A la hoja {tipo} le faltan sus marcas; ¿se importó completo Puertas.fbx?`)
		local d = t.esquina.Position - t.bisagra.Position
		local info = TIPOS[tipo]
		assert(d.Y > 0.1, `La hoja {tipo} se importó acostada o de cabeza; reimporta sin girar el modelo`)
		local horizontal = Vector3.new(d.X, 0, d.Z)
		t.escala = d.Y / info.alto -- unidades importadas por stud
		t.marco = CFrame.fromMatrix(t.bisagra.Position, horizontal.Unit, Vector3.yAxis)
	end
	return tipos
end

local function aplicarMateriales(parte: BasePart, material: string, casa: Instance)
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	parte.CastShadow = material == "Madera"
	if material == "Madera" then
		local vigas = casa:FindFirstChild("Madera_Vigas", false)
		if not vigas then
			for _, c in casa:GetChildren() do
				if c:IsA("BasePart") and string.match(c.Name, "^Madera_Vigas") then
					vigas = c
					break
				end
			end
		end
		if vigas and vigas:IsA("BasePart") then
			parte.Material = vigas.Material
			parte.MaterialVariant = vigas.MaterialVariant
			parte.Color = vigas.Color
		else
			parte.Material = Enum.Material.Wood
			if MaterialService:FindFirstChild("Madera_Vigas") then
				parte.MaterialVariant = "Madera_Vigas"
			end
			parte.Color = Color3.new(1, 1, 1)
		end
	elseif material == "Pintura" then
		local elegida: BasePart? = nil
		for _, c in casa:GetChildren() do
			if c:IsA("BasePart") and string.match(c.Name, "^Pintura_") and not string.match(c.Name, "^Pintura_Hollin") then
				if not elegida or (string.match(elegida.Name, "^Pintura_Roja") and not string.match(c.Name, "^Pintura_Roja")) then
					elegida = c
				end
			end
		end
		if elegida then
			parte.Material = elegida.Material
			parte.MaterialVariant = elegida.MaterialVariant
			parte.Color = elegida.Color
		else
			parte.Material = Enum.Material.SmoothPlastic
			parte.Color = Color3.fromRGB(196, 69, 56)
		end
	elseif material == "Cobre" then
		parte.Material = Enum.Material.Metal
		parte.MaterialVariant = ""
		parte.Color = COBRE
	elseif material == "Cuerda" then
		parte.Material = Enum.Material.Fabric
		parte.MaterialVariant = ""
		parte.Color = CUERDA
	end
end

-- Arma una hoja a la medida (kx, ky = ajuste de ancho y alto) con su bisagra en `bisagra`.
local function construirHoja(t, tipo: string, nombre: string, kx: number, ky: number, casa: Instance, bisagra: CFrame): Model
	local info = TIPOS[tipo]
	local hoja = Instance.new("Model")
	hoja.Name = nombre
	for _, item in t.partes do
		local src: BasePart = item.parte
		local p = src:Clone()
		for _, h in p:GetChildren() do
			if h:IsA("JointInstance") or h:IsA("WeldConstraint") then
				h:Destroy()
			end
		end
		local rel = t.marco:ToObjectSpace(src.CFrame)
		local giro = rel - rel.Position
		local pos = rel.Position / t.escala
		pos = Vector3.new(pos.X * kx, pos.Y * ky, pos.Z)
		local function factor(eje: Vector3): number
			local a = giro:VectorToWorldSpace(eje)
			return math.sqrt((a.X * kx) ^ 2 + (a.Y * ky) ^ 2 + a.Z ^ 2)
		end
		local tam = src.Size / t.escala
		p.Size = Vector3.new(tam.X * factor(Vector3.xAxis), tam.Y * factor(Vector3.yAxis), tam.Z * factor(Vector3.zAxis))
		p.CFrame = bisagra * (CFrame.new(pos) * giro)
		p.Name = item.material
		aplicarMateriales(p, item.material, casa)
		p.Parent = hoja
	end
	local w, h = info.ancho * kx, info.alto * ky
	local col = Instance.new("Part")
	col.Name = "Colision"
	col.Anchored = true
	col.Transparency = 1
	col.CanCollide = true
	col.CanTouch = false
	col.CanQuery = true
	col.CastShadow = false
	col.Size = Vector3.new(w, h, info.grosor * 0.7)
	col.CFrame = bisagra * CFrame.new(w / 2, h / 2, 0)
	col.Parent = hoja
	hoja.WorldPivot = bisagra
	return hoja
end

local function encontrarCasa(centro: Vector3): Model?
	-- la casa más chica (Model con carpetas Colisiones y Cortinas) cuya caja contiene la entrada
	local mejor, mejorVol = nil, math.huge
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Model") and d:FindFirstChild("Colisiones") and d:FindFirstChild("Cortinas") then
			local cf, size = d:GetBoundingBox()
			local enCasa = cf:PointToObjectSpace(centro)
			local mitad = size / 2 + Vector3.new(2, 20, 2)
			if math.abs(enCasa.X) <= mitad.X and math.abs(enCasa.Y) <= mitad.Y and math.abs(enCasa.Z) <= mitad.Z then
				local vol = size.X * size.Y * size.Z
				if vol < mejorVol then
					mejor, mejorVol = d, vol
				end
			end
		end
	end
	return mejor
end

local function guardarEn(nombre: string): Folder
	local f = ServerStorage:FindFirstChild(nombre)
	if not f then
		f = Instance.new("Folder")
		f.Name = nombre
		f.Parent = ServerStorage
	end
	return f :: Folder
end

---------------------------------------------------------------------------------------------

local grabacion = ChangeHistoryService:TryBeginRecording("Colocar puertas")
local ok, err = pcall(function()
	local plantillas = buscarPlantillas()
	local colocadas, fallas = 0, {}

	for _, p in PUERTAS do
		local t = plantillas[p.tipo]
		if not t then
			table.insert(fallas, `{p.casa}: no encontré la hoja {p.tipo}`)
			continue
		end
		local info = TIPOS[p.tipo]
		-- ejes del muro
		local N = if p.eje == "X" then Vector3.xAxis else Vector3.zAxis -- grosor del muro
		local A = if p.eje == "X" then Vector3.zAxis else Vector3.xAxis -- ancho del vano
		local I = N * p.interior -- hacia el interior
		local ancho, alto = p.vano[2] - p.vano[1], p.techo - p.piso
		-- las hojas cerradas quedan dentro del vano, pegadas a la cara del lado hacia donde abren
		local sentido = if ABRIR_HACIA_AFUERA then -p.interior else p.interior
		local cara = if sentido > 0 then p.muro[2] else p.muro[1]
		local nCerrada = cara - sentido * (info.grosor / 2 + HOLGURA)
		local G = N * sentido -- hacia donde abren las hojas
		local mitad = (p.vano[1] + p.vano[2]) / 2
		local nCentro = (p.muro[1] + p.muro[2]) / 2
		local function punto(a: number, n: number, y: number): Vector3
			return A * a + N * n + Vector3.yAxis * y
		end
		local centro = punto(mitad, nCentro, p.piso + alto / 2)
		-- primero por el atributo NombreOriginal (casas renombradas a CASA_A..N), si no por posición
		local casa: Model? = nil
		for _, d in Workspace:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("NombreOriginal") == p.casa then
				casa = d
				break
			end
		end
		casa = casa or encontrarCasa(centro)
		if not casa then
			table.insert(fallas, `{p.casa}: no encontré la casa en esa posición`)
			continue
		end

		local vieja = casa:FindFirstChild("Puerta_Principal")
		if vieja then
			vieja:Destroy()
		end

		local hojaAncho = ancho / 2 - HOLGURA * 1.5
		local kx = hojaAncho / info.ancho
		local ky = (alto - 0.1) / info.alto
		local y0 = p.piso + 0.02

		local puerta = Instance.new("Model")
		puerta.Name = "Puerta_Principal"
		puerta:SetAttribute("Abierta", ABIERTA_AL_INICIO)
		puerta:SetAttribute("Interior", I)
		puerta:SetAttribute("Ancho", ancho)
		puerta:SetAttribute("Alto", alto)
		puerta:SetAttribute("Tipo", p.tipo)
		puerta:SetAttribute("CasaOriginal", p.casa)

		for _, lado in { { "Hoja_I", p.vano[1] + HOLGURA, A }, { "Hoja_D", p.vano[2] - HOLGURA, -A } } do
			local nombre, borde, haciaCentro = lado[1], lado[2], lado[3]
			local cerrada = CFrame.fromMatrix(punto(borde, nCerrada, y0), haciaCentro, Vector3.yAxis)
			local abierta = CFrame.fromMatrix(punto(borde, nCerrada, y0) + haciaCentro * (info.grosor / 2 + HOLGURA), G, Vector3.yAxis)
			local hoja = construirHoja(t, p.tipo, nombre, kx, ky, casa, cerrada)
			hoja:SetAttribute("PivotCerrada", cerrada)
			hoja:SetAttribute("PivotAbierta", abierta)
			if ABIERTA_AL_INICIO then
				hoja:PivotTo(abierta)
			end
			hoja.Parent = puerta
		end

		local vano = Instance.new("Part")
		vano.Name = "Vano"
		vano.Anchored = true
		vano.Transparency = 1
		vano.CanCollide = false
		vano.CanTouch = false
		vano.CanQuery = false
		vano.CastShadow = false
		vano.Size = Vector3.new(ancho, alto, info.grosor + 1.2)
		vano.CFrame = CFrame.fromMatrix(punto(mitad, nCerrada, p.piso + alto / 2), A, Vector3.yAxis)
		vano.Parent = puerta

		local aviso = Instance.new("Part")
		aviso.Name = "Aviso"
		aviso.Anchored = true
		aviso.Transparency = 1
		aviso.CanCollide = false
		aviso.CanTouch = false
		aviso.CanQuery = false
		aviso.CastShadow = false
		aviso.Size = Vector3.new(1, 1, 1)
		aviso.CFrame = CFrame.new(punto(mitad, nCentro, p.piso + 3.2))
		aviso.Parent = puerta
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Prompt"
		prompt.ActionText = "Abrir puerta"
		prompt.ObjectText = ""
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Parent = aviso

		puerta.PrimaryPart = aviso
		puerta.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- llega completa al cliente
		CollectionService:AddTag(puerta, "HouseDoor")
		puerta.Parent = casa

		-- cortina de esa entrada
		local cortinas = casa:FindFirstChild("Cortinas")
		if cortinas and QUITAR_CORTINAS then
			for _, m in cortinas:GetChildren() do
				if m:IsA("Model") and string.match(m.Name, "Cortina_Puerta") then
					local c = m:GetBoundingBox().Position
					local da = c:Dot(A)
					if math.abs(c:Dot(N) - nCentro) < 4 and da > p.vano[1] - 1 and da < p.vano[2] + 1 then
						m:SetAttribute("CasaOrigen", casa:GetFullName())
						m.Parent = guardarEn("CortinasRetiradas")
						print(`[Puertas] {casa.Name}: cortina de la entrada guardada en ServerStorage.CortinasRetiradas`)
					end
				end
			end
		end

		-- avisar si algo de la casa (muebles, cortinas, árboles, fuegos) estorba a las hojas abiertas
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local revisar = {}
		for _, nombre in { "Mobiliario", "Cortinas", "Arboles_y_Fuegos" } do
			local f = casa:FindFirstChild(nombre)
			if f then
				table.insert(revisar, f)
			end
		end
		params.FilterDescendantsInstances = revisar
		for _, nombre in { "Hoja_I", "Hoja_D" } do
			local hoja = puerta:FindFirstChild(nombre) :: Model
			local abierta = hoja:GetAttribute("PivotAbierta") :: CFrame
			local w, h = info.ancho * kx, info.alto * ky
			local estorbos = Workspace:GetPartBoundsInBox(abierta * CFrame.new(w / 2, h / 2, 0), Vector3.new(w, h, info.grosor), params)
			local nombres = {}
			for _, e in estorbos do
				local mueble = e:FindFirstAncestorWhichIsA("Model")
				table.insert(nombres, if mueble then mueble.Name else e.Name)
			end
			if #nombres > 0 then
				warn(`[Puertas] {casa.Name}: la {nombre} abierta choca con {table.concat(nombres, ", ")}`)
			end
		end

		colocadas += 1
		print(`[Puertas] {casa.Name} ({p.casa}): puerta {p.tipo} de {ancho} x {alto} studs`)
	end

	-- guardar las plantillas importadas fuera del mapa
	local destino = guardarEn("PlantillasPuertas")
	local raices = {}
	for _, t in plantillas do
		for _, x in { t.bisagra, t.esquina } do
			table.insert(t.partes, { parte = x })
		end
		for _, item in t.partes do
			local parte = item.parte
			if parte:IsDescendantOf(Workspace) then
				local hoja = parte.Parent
				local mover = if hoja and string.match(hoja.Name, "^Hoja_") then hoja else parte
				local raiz = mover.Parent
				if raiz and raiz ~= Workspace then
					raices[raiz] = true
				end
				mover.Parent = destino
			end
		end
	end
	for raiz in raices do
		if raiz.Parent and raiz:IsDescendantOf(Workspace) and #raiz:GetDescendants() == 0 then
			raiz:Destroy()
		end
	end

	print(`[Puertas] Listo: {colocadas} de {#PUERTAS} puertas colocadas.`)
	for _, f in fallas do
		warn(`[Puertas] {f}`)
	end
end)
if grabacion then
	ChangeHistoryService:FinishRecording(grabacion, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	warn(`[Puertas] Error: {err}`)
end
