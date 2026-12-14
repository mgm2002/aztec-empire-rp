-- CompuertaCanal.lua: pone la compuerta levadiza del Canal Imperial (diseño del 10-dic, versión ligera ~3.4k triángulos)
-- entre las 2 orillas del canal, junto a la Boca_Canal. Solo el Emperador la sube y la baja con [E]
-- (DoorService: etiqueta HouseDoor + Config.Doors.OnlyRoleByName["Compuerta_Canal_Imperial"] = "Emperor").
--
-- Uso (Studio, MALLAS):
--   1. Importa Compuerta_Canal.glb (Archivo > Importar 3D). Déjalo en Workspace.
--   2. Barra de comandos: pega este archivo con SOLO_LISTAR = true, Ctrl+Enter. Lee el informe
--      (ServerStorage._Informe_Compuerta_N, se abre solo): piso de las orillas y qué estorba.
--   3. Si todo cuadra, SOLO_LISTAR = false y córrelo otra vez. Se deshace con Ctrl+Z. Se puede volver a correr.
--
-- Crea Workspace.Recinto_Imperial.Compuerta_Canal (Model):
--   Obra (mallas de torres, viga, malacates), Colisiones (cajas invisibles),
--   Compuerta_Canal_Imperial (Model, HouseDoor; atributos Abierta, Interior, Compuerta = true)
--     Hoja_I (panel de troncos + "Colision"; PivotCerrada = abajo, PivotAbierta = 4.4 m más arriba)
--     Aviso (Part con ProximityPrompt "Prompt", en la orilla del Palacio Privado (Z mayor) junto a la torre), Vano
-- Las plantillas importadas quedan en ServerStorage.PlantillasPuertas.Compuerta.

local SOLO_LISTAR = true

-- dónde: centro del agua entre Canal_Muro_Poniente y Canal_Muro_Oriente (caras Z 51.46 y 96.46), X libre
-- entre los ahuejotes del Palacio Privado (X 1961/1984) y la Boca_Canal (X 2006). Piso de la plaza Y 57.12.
local CENTRO = Vector3.new(1996, 57.12, 73.96)
local EJE = Vector3.new(1, 0, 0) -- eje del canal, hacia el canal público
local SUBIR = 15.714 -- studs que sube el panel al abrir (4.4 m)

-- cajas de colisión en studs, marco local (X = EJE, Y = arriba, Z = EJE x arriba): {x, y, z, sx, sy, sz}
local COL_OBRA = {
	{ 0.0, 0.714, -30.804, 13.214, 1.429, 11.25 },
	{ 0.0, 3.214, -30.804, 12.143, 3.571, 11.25 },
	{ 0.0, 15.714, -30.804, 12.143, 21.429, 11.25 },
	{ 0.0, 28.929, -30.804, 13.214, 0.714, 12.321 },
	{ -1.25, 2.143, -24.732, 0.714, 38.571, 0.893 },
	{ 1.25, 2.143, -24.732, 0.714, 38.571, 0.893 },
	{ 0.0, 0.714, 30.804, 13.214, 1.429, 11.25 },
	{ 0.0, 3.214, 30.804, 12.143, 3.571, 11.25 },
	{ 0.0, 15.714, 30.804, 12.143, 21.429, 11.25 },
	{ 0.0, 28.929, 30.804, 13.214, 0.714, 12.321 },
	{ -1.25, 2.143, 24.732, 0.714, 38.571, 0.893 },
	{ 1.25, 2.143, 24.732, 0.714, 38.571, 0.893 },
	{ 0.0, 22.054, -0.0, 8.571, 1.25, 51.786 },
	{ 0.0, 23.304, -0.0, 8.214, 1.25, 50.357 },
	{ 0.0, 25.982, -0.0, 9.286, 0.536, 51.071 },
}
local COL_PANEL = {
	{ 0.0, -4.286, -0.0, 2.857, 15.714, 50.0 },
}

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local informe = {}
local function log(s)
	table.insert(informe, s)
	print("[Compuerta] " .. s)
end

local RESPALDO = {
	Caliza_Sillares = { Enum.Material.Limestone, Color3.fromRGB(194, 178, 153) },
	Caliza_Cornisa = { Enum.Material.Limestone, Color3.fromRGB(214, 201, 179) },
	Estuco_Caliza = { Enum.Material.Plaster, Color3.fromRGB(224, 217, 199) },
	Piedra_Relieve = { Enum.Material.Slate, Color3.fromRGB(110, 104, 98) },
	Friso_Greca_Roja = { Enum.Material.SmoothPlastic, Color3.fromRGB(158, 36, 23) },
	Madera_Oscura = { Enum.Material.Wood, Color3.fromRGB(70, 45, 30) },
	Madera_Vigas = { Enum.Material.Wood, Color3.fromRGB(120, 85, 55) },
	Cuerda = { Enum.Material.Fabric, Color3.fromRGB(150, 125, 88) },
	Cobre = { Enum.Material.Metal, Color3.fromRGB(176, 98, 58) },
	Pintura_Roja = { Enum.Material.SmoothPlastic, Color3.fromRGB(160, 40, 30) },
	Pintura_Turquesa = { Enum.Material.SmoothPlastic, Color3.fromRGB(30, 130, 145) },
	Pintura_Blanca = { Enum.Material.SmoothPlastic, Color3.fromRGB(235, 228, 215) },
	Oro = { Enum.Material.Metal, Color3.fromRGB(214, 160, 60) },
	Plumas_Verde = { Enum.Material.SmoothPlastic, Color3.fromRGB(30, 120, 60) },
}
local fuenteMat = {}
local function material(p: BasePart, nombre: string)
	if fuenteMat[nombre] == nil then
		fuenteMat[nombre] = false
		for _, d in Workspace:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.5 and string.sub(d.Name, 1, #nombre + 2) == nombre .. "__"
				and not string.find(d.Name, "__OBRA") and not string.find(d.Name, "__PANEL") then
				fuenteMat[nombre] = d
				break
			end
		end
	end
	local f = fuenteMat[nombre]
	if f then
		p.Material, p.MaterialVariant, p.Color = f.Material, f.MaterialVariant, f.Color
	else
		local r = RESPALDO[nombre] or { Enum.Material.SmoothPlastic, Color3.new(0.6, 0.6, 0.6) }
		p.Material, p.MaterialVariant, p.Color = r[1], "", r[2]
	end
	if p:IsA("MeshPart") then
		p.TextureID = ""
	end
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		sa:Destroy()
	end
end

local function topDe(d: Instance, raiz: Instance): Instance
	while d.Parent and d.Parent ~= raiz do
		d = d.Parent
	end
	return d
end

-- plantillas: <Material>__OBRA, <Material>__PANEL y Marca_Origen/X/Arriba/Y__COMP del MISMO modelo importado
local function buscarPlantillas()
	local raices = { Workspace }
	local pp = ServerStorage:FindFirstChild("PlantillasPuertas")
	local g = pp and pp:FindFirstChild("Compuerta")
	if g then
		table.insert(raices, g)
	end
	for _, raiz in raices do
		local origen = nil
		for _, d in raiz:GetDescendants() do
			if d:IsA("BasePart") and string.match(d.Name, "^Marca_Origen__COMP") and not d:FindFirstAncestor("Compuerta_Canal") then
				origen = d
				break
			end
		end
		if origen then
			local top = if raiz == Workspace then topDe(origen, raiz) else raiz
			local t = { obra = {}, panel = {}, marcas = {} }
			local vistos = {}
			for _, d in top:GetDescendants() do
				if d:IsA("BasePart") then
					local m = string.match(d.Name, "^(Marca_%a+)__COMP")
					local mat, tag = string.match(d.Name, "^([%a_]-)__(%u+)")
					if m then
						t.marcas[m] = t.marcas[m] or d
					elseif (tag == "OBRA" or tag == "PANEL") and not vistos[tag .. mat] then
						vistos[tag .. mat] = true
						table.insert(if tag == "OBRA" then t.obra else t.panel, { parte = d, material = mat })
					end
				end
			end
			local o, mx, mu, my = t.marcas.Marca_Origen, t.marcas.Marca_X, t.marcas.Marca_Arriba, t.marcas.Marca_Y
			assert(mx and mu and my, "Faltan marcas de la compuerta: ¿se importó completo Compuerta_Canal.glb?")
			local ex, up = mx.Position - o.Position, mu.Position - o.Position
			t.escala = up.Magnitude / 3.5714 -- unidades importadas por stud (1 m del modelo = 3.5714)
			t.marco = CFrame.fromMatrix(o.Position, ex.Unit, up.Unit)
			-- la marca Y (Blender +y) debe quedar en -Z del marco; si no, la importación salió espejeada
			local zy = (my.Position - o.Position):Dot(t.marco.ZVector)
			log(`plantillas en {top:GetFullName()}: {#t.obra} mallas de obra, {#t.panel} del panel, escala {string.format("%.3f", t.escala)}, marca Y {if zy < 0 then "ok" else "AL REVÉS (espejo)"}`)
			assert(math.abs(up.Unit.Y) > 0.99, "La compuerta se importó girada: reimporta sin girar")
			return t
		end
	end
	error("No encontré la compuerta importada (Marca_Origen__COMP)")
end

local function colocar(t, item, destino: CFrame, padre: Instance): BasePart
	local src: BasePart = item.parte
	local p = src:Clone()
	for _, h in p:GetChildren() do
		if h:IsA("JointInstance") or h:IsA("WeldConstraint") then
			h:Destroy()
		end
	end
	local rel = t.marco:ToObjectSpace(src.CFrame)
	p.Size = src.Size / t.escala
	p.CFrame = destino * (CFrame.new(rel.Position / t.escala) * (rel - rel.Position))
	p.Name = item.material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = true
	material(p, item.material)
	p.Parent = padre
	return p
end

local function caja(nombre: string, c, marco: CFrame, padre: Instance): Part
	local b = Instance.new("Part")
	b.Name = nombre
	b.Anchored, b.Transparency, b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow = true, 1, true, false, true, false
	b.Size = Vector3.new(c[4], c[5], c[6])
	b.CFrame = marco * CFrame.new(c[1], c[2], c[3])
	b.Parent = padre
	return b
end

local grab = if SOLO_LISTAR then nil else ChangeHistoryService:TryBeginRecording("Compuerta del canal")
local ok, err = pcall(function()
	local t = buscarPlantillas()
	local up = Vector3.yAxis
	local marco = CFrame.fromMatrix(CENTRO, EJE, up)
	local recinto = Workspace:FindFirstChild("Recinto_Imperial") or Workspace
	local vieja = recinto:FindFirstChild("Compuerta_Canal")
	log(`destino {recinto:GetFullName()}.Compuerta_Canal ({if vieja then "ya existe: se reemplaza" else "nueva"}); centro {CENTRO}`)

	-- revisar: piso de las orillas donde van las torres y qué estorba en su lugar
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { Workspace.Terrain }
	for _, lado in { -1, 1 } do
		local p = marco * Vector3.new(0, 0, lado * 30.8)
		local r = Workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), rp)
		log(`orilla {if lado < 0 then "poniente (Z menor)" else "oriente (Z mayor)"}: terreno en Y {if r then string.format("%.2f", r.Position.Y) else "?"} ({if r then r.Material.Name else "sin terreno"})`)
	end
	local op = OverlapParams.new()
	local estorbos = {}
	for i, c in COL_OBRA do
		if c[5] > 3 then
			for _, x in Workspace:GetPartBoundsInBox(marco * CFrame.new(c[1], c[2], c[3]), Vector3.new(c[4], c[5], c[6]) * 0.95, op) do
				if not x:FindFirstAncestor("Compuerta_Canal") and not string.match(x.Name, "__COMP$") and not string.match(x.Name, "__OBRA") and not string.match(x.Name, "__PANEL")
					and not string.match(x.Name, "^Canal_Muro") then
					estorbos[x:GetFullName()] = true
				end
			end
		end
	end
	local n = 0
	for k in estorbos do
		n += 1
		if n <= 12 then
			log("estorba: " .. k)
		end
	end
	log(`{n} piezas estorban en las torres (los muros del canal no cuentan)`)
	if SOLO_LISTAR then
		log("SOLO_LISTAR: no cambié nada")
		return
	end

	if vieja then
		vieja:Destroy()
	end
	local raiz = Instance.new("Model")
	raiz.Name = "Compuerta_Canal"
	local obra = Instance.new("Model")
	obra.Name = "Obra"
	obra.Parent = raiz
	for _, it in t.obra do
		colocar(t, it, marco, obra)
	end
	local cols = Instance.new("Folder")
	cols.Name = "Colisiones"
	cols.Parent = raiz
	for _, c in COL_OBRA do
		caja("Colision", c, marco, cols)
	end

	local puerta = Instance.new("Model")
	puerta.Name = "Compuerta_Canal_Imperial"
	puerta:SetAttribute("Compuerta", true)
	puerta:SetAttribute("SoloRol", "Emperor")
	puerta:SetAttribute("Interior", -EJE)
	local hoja = Instance.new("Model")
	hoja.Name = "Hoja_I"
	for _, it in t.panel do
		local p = colocar(t, it, marco, hoja)
		p.CastShadow = it.material == "Madera_Oscura"
	end
	-- Colision del panel girada: su X a lo ancho del canal, Y arriba (convención de DoorService.followHouse)
	local c = COL_PANEL[1]
	local centroPanel = marco * Vector3.new(c[1], c[2], c[3])
	local ancho = marco.ZVector
	local col = Instance.new("Part")
	col.Name = "Colision"
	col.Anchored, col.Transparency, col.CanCollide, col.CanTouch, col.CanQuery, col.CastShadow = true, 1, true, false, true, false
	col.Size = Vector3.new(c[6], c[5], c[4])
	col.CFrame = CFrame.fromMatrix(centroPanel, ancho, up)
	col.Parent = hoja
	local cerrada = col.CFrame * CFrame.new(-col.Size.X / 2, -col.Size.Y / 2, 0)
	local abierta = cerrada + Vector3.new(0, SUBIR, 0)
	hoja.WorldPivot = cerrada
	hoja:SetAttribute("PivotCerrada", cerrada)
	hoja:SetAttribute("PivotAbierta", abierta)
	hoja.Parent = puerta

	local vano = Instance.new("Part")
	vano.Name = "Vano"
	vano.Anchored, vano.Transparency, vano.CanCollide, vano.CanTouch, vano.CanQuery, vano.CastShadow = true, 1, false, false, false, false
	vano.Size = col.Size + Vector3.new(0, 0, 1.2)
	vano.CFrame = col.CFrame
	vano.Parent = puerta
	local aviso = Instance.new("Part")
	aviso.Name = "Aviso"
	aviso.Anchored, aviso.Transparency, aviso.CanCollide, aviso.CanTouch, aviso.CanQuery, aviso.CastShadow = true, 1, false, false, false, false
	aviso.Size = Vector3.new(1, 1, 1)
	-- orilla del Palacio Privado (Z mayor), junto a la cara de la torre que da río arriba (hacia el Canal Imperial)
	aviso.CFrame = CFrame.new(marco * Vector3.new(-9.3, 3.2, 27.1))
	aviso.Parent = puerta
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = "Subir la compuerta"
	prompt.ObjectText = ""
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = aviso
	puerta.PrimaryPart = aviso
	puerta.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- empieza abierta (arriba), como las demás puertas de un solo rol
	puerta:SetAttribute("Abierta", true)
	hoja:PivotTo(abierta)
	CollectionService:AddTag(puerta, "HouseDoor")
	puerta.Parent = raiz
	raiz.Parent = recinto
	log(`COLOCADA: {#t.obra} mallas de obra, {#COL_OBRA} colisiones, panel de {string.format("%.1f x %.1f", col.Size.X, col.Size.Y)} studs que sube {SUBIR}; aviso [E] en {aviso.Position}`)

	-- plantillas fuera del mapa
	local pp = ServerStorage:FindFirstChild("PlantillasPuertas") or Instance.new("Folder")
	pp.Name = "PlantillasPuertas"
	pp.Parent = ServerStorage
	local g = pp:FindFirstChild("Compuerta") or Instance.new("Folder")
	g.Name = "Compuerta"
	g.Parent = pp
	local tops = {}
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and (string.match(d.Name, "__OBRA") or string.match(d.Name, "__PANEL") or string.match(d.Name, "__COMP"))
			and not d:FindFirstAncestor("Compuerta_Canal") then
			local top = topDe(d, Workspace)
			if top ~= d then
				tops[top] = true
			end
			d.Parent = g
		end
	end
	for top in tops do
		local quedan = false
		for _, x in top:GetDescendants() do
			if x:IsA("BasePart") then
				quedan = true
				break
			end
		end
		if not quedan then
			top:Destroy()
		end
	end
	log(`plantillas en {g:GetFullName()}: {#g:GetChildren()} piezas`)
end)
if grab then
	ChangeHistoryService:FinishRecording(grab, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	log("ERROR: " .. tostring(err))
end
local n = 1
while ServerStorage:FindFirstChild("_Informe_Compuerta_" .. n) do
	n += 1
end
local s = Instance.new("Script")
s.Name = "_Informe_Compuerta_" .. n
s.Disabled = true
s.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]"
s.Parent = ServerStorage
pcall(function()
	game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(s)
end)
