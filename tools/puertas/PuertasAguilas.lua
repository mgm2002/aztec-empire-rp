-- PuertasAguilas.lua: pone las puertas de 2 hojas en las 2 entradas públicas de la Casa de Águilas
-- (A: pórtico poniente -> Gran Salón, X~1346 Z~273; B: Pórtico de los Pregones -> Patio de Ceremonias,
-- X~1565 Z~310). Mismo estilo que las de la barda, al tamaño exacto de cada vano.
-- Solo el Emperador las abre y cierra (Config.Doors.OnlyRoleByName; también las 2 de la barda).
--
-- Uso (Studio, MALLAS):
--   1. Importa Puertas_Aguilas.glb (Archivo > Importar 3D). Déjalo en Workspace.
--   2. Barra de comandos: pega este archivo con SOLO_LISTAR = true, Ctrl+Enter. Lee el informe
--      (ServerStorage._Informe_PuertasAguilas_N, se abre solo): medidas del vano, piso, dintel.
--   3. Si todo cuadra, cambia SOLO_LISTAR = false y córrelo otra vez. Se deshace con Ctrl+Z.
--      Se puede volver a correr: reemplaza las puertas que ya puso.
--
-- Estructura que crea (la misma de las casas y la barda):
--   Workspace.Casa_Aguila.Puertas_Entrada (Folder)
--     Puerta_Aguilas_Oeste / Puerta_Aguilas_Sur (Model, etiqueta HouseDoor; atributos Abierta, Interior)
--       Hoja_I, Hoja_D (Model con mallas + "Colision"; atributos PivotCerrada, PivotAbierta) abren hacia ADENTRO
--       Aviso (Part con ProximityPrompt "Prompt"), Vano (Part invisible)
-- Las plantillas importadas quedan en ServerStorage.PlantillasPuertas.Aguilas.

local SOLO_LISTAR = true

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- centro aproximado del vano y hacia dónde queda AFUERA del recinto
-- (anchoEsperado/altoEsperado: medidos en el plano; se elige el vano medido más parecido)
local PORTADAS = {
	{ nombre = "Puerta_Aguilas_Oeste", tipo = "AGUILA_A", centro = Vector3.new(1346.3, 66, 273.5), afuera = Vector3.new(-1, 0, 0), anchoEsperado = 15.68, altoEsperado = 15.70 },
	{ nombre = "Puerta_Aguilas_Sur", tipo = "AGUILA_B", centro = Vector3.new(1565.3, 66, 309.85), afuera = Vector3.new(0, 0, 1), anchoEsperado = 8.37, altoEsperado = 12.55 },
}
-- hoja modelada en metros (ancho, alto) por tipo
local MEDIDAS = { AGUILA_A = { 2.1616, 4.3680 }, AGUILA_B = { 1.1382, 3.4860 } }
local GROSOR_M = 0.22
local HOLGURA = 0.08
local BUSCAR = 25 -- studs a cada lado para buscar jambas
local TOLERANCIA = 2.5 -- studs de diferencia máxima con el ancho esperado

local informe = {}
local function log(s)
	table.insert(informe, s)
	print("[PuertasAguilas] " .. s)
end

-- materiales: copia el de una pieza del mapa con ese nombre; si no hay, uno parecido
local RESPALDO = {
	Madera_Oscura = { Enum.Material.Wood, Color3.fromRGB(70, 45, 30) },
	Madera_Vigas = { Enum.Material.Wood, Color3.fromRGB(120, 85, 55) },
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
			if d:IsA("BasePart") and d.Transparency < 0.5 and string.sub(d.Name, 1, #nombre) == nombre
				and not string.find(d.Name, "AGUILA") and not d:FindFirstAncestor("Puertas_Entrada") then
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

-- plantillas importadas: "<Material>__AGUILA_A|B_I|D" y marcas. Si hay varias importaciones,
-- cada hoja se arma con las piezas del MISMO modelo importado que su Marca_Bisagra.
local function topDe(d: Instance, raiz: Instance): Instance
	while d.Parent and d.Parent ~= raiz do
		d = d.Parent
	end
	return d
end
local function buscarPlantillas()
	local raices = { Workspace }
	local pp = ServerStorage:FindFirstChild("PlantillasPuertas")
	local g = pp and pp:FindFirstChild("Aguilas")
	if g then
		table.insert(raices, g)
	end
	local tipos = {}
	for _, tipo in { "AGUILA_A_I", "AGUILA_A_D", "AGUILA_B_I", "AGUILA_B_D" } do
		local medida = MEDIDAS[string.sub(tipo, 1, 8)]
		for _, raiz in raices do
			local bis = nil
			for _, d in raiz:GetDescendants() do
				if d:IsA("BasePart") and string.match(d.Name, "^Marca_Bisagra__" .. tipo) ~= nil and not d:FindFirstAncestor("Puertas_Entrada") then
					bis = d
					break
				end
			end
			if bis then
				local top = if raiz == Workspace then topDe(bis, raiz) else raiz
				local t = { partes = {}, bisagra = bis, W_M = medida[1], H_M = medida[2] }
				local porMat = {}
				for _, d in top:GetDescendants() do
					if d:IsA("BasePart") then
						local mat, tp = string.match(d.Name, "^([%a_]-)__(AGUILA_[AB]_[ID])")
						if tp == tipo then
							if mat == "Marca_Esquina" then
								t.esquina = t.esquina or d
							elseif mat == "Marca_Frente" then
								t.frente = t.frente or d
							elseif mat ~= "Marca_Bisagra" and not porMat[mat] then
								porMat[mat] = true
								table.insert(t.partes, { parte = d, material = mat })
							end
						end
					end
				end
				tipos[tipo] = t
				break
			end
		end
		local t = tipos[tipo]
		assert(t and t.esquina and t.frente, `Falta la hoja {tipo} o sus marcas: ¿se importó Puertas_Aguilas.glb?`)
		local d = t.esquina.Position - t.bisagra.Position
		assert(d.Y > 0.1, `La hoja {tipo} se importó acostada o de cabeza`)
		local horiz = Vector3.new(d.X, 0, d.Z)
		t.escala = d.Y / t.H_M -- unidades importadas por metro
		t.marco = CFrame.fromMatrix(t.bisagra.Position, horiz.Unit, Vector3.yAxis)
		-- s = +1 si el frente (cara de afuera) queda hacia +Z del marco
		t.s = if (t.frente.Position - t.bisagra.Position):Dot(t.marco.ZVector) > 0 then 1 else -1
		log(`plantilla {tipo}: {#t.partes} mallas en {t.bisagra.Parent:GetFullName()}, escala {string.format("%.3f", t.escala)}/m, ancho {string.format("%.2f", horiz.Magnitude / t.escala)} m, frente {t.s}`)
	end
	for _, k in { "AGUILA_A", "AGUILA_B" } do
		assert(tipos[k .. "_I"].s ~= tipos[k .. "_D"].s, `{k}: las 2 hojas tienen el frente del mismo lado: revisa la importación`)
	end
	return tipos
end

local function rayo(origen: Vector3, dir: Vector3, params: RaycastParams)
	return Workspace:Raycast(origen, dir, params)
end

local function medir(p)
	local up = Vector3.yAxis
	local A = up:Cross(p.afuera) -- a lo largo del muro
	-- piezas de colisión cercanas (Parts, no mallas: las mallas tienen cajas enormes)
	local op = OverlapParams.new()
	local cerca = Workspace:GetPartBoundsInBox(CFrame.new(p.centro), Vector3.new(2 * BUSCAR, 60, 2 * BUSCAR), op)
	local incluir = { Workspace.Terrain }
	for _, x in cerca do
		if x.ClassName == "Part" and x.CanCollide and not x:FindFirstAncestor("Puertas_Entrada") and not x.Parent:IsA("Accessory") then
			table.insert(incluir, x)
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = incluir
	-- piso
	local r = rayo(p.centro + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), rp)
	local piso = if r then r.Position.Y else 57.12
	log(`{p.nombre}: piso Y {string.format("%.2f", piso)} ({if r then r.Instance:GetFullName() else "NO HALLADO, uso 57.12"})`)
	-- jambas: varias alturas y desfases chicos (el muro mide ~1 stud; las columnas del pórtico quedan
	-- más lejos). Se elige el vano medido más parecido al ancho esperado.
	local a0, a1, jamba, base = nil, nil, nil, nil
	local mejor = math.huge
	for _, dn in { 0, -0.4, 0.4, -0.8, 0.8, -1.5, 1.5 } do
		for _, hy in { 2, 5, 8 } do
			local o = Vector3.new(p.centro.X, piso + hy, p.centro.Z) + p.afuera * dn
			local ra = rayo(o, -A * BUSCAR, rp)
			local rb = rayo(o, A * BUSCAR, rp)
			if ra and rb then
				local x0, x1 = (ra.Position - o):Dot(A), (rb.Position - o):Dot(A)
				local dif = math.abs((x1 - x0) - p.anchoEsperado)
				if x1 - x0 > 5 and dif < mejor - 0.05 then
					a0, a1, jamba, base, mejor = x0, x1, ra.Instance, o, dif
				end
			end
		end
	end
	assert(a0, `{p.nombre}: no encontré las jambas a los lados (¿hay cajas de colisión en la portada?)`)
	assert(mejor <= TOLERANCIA, `{p.nombre}: el vano más parecido mide {string.format("%.2f", a1 - a0)} studs y esperaba {p.anchoEsperado}; revisa el centro`)
	local centro = Vector3.new(base.X, piso, base.Z) + A * ((a0 + a1) / 2)
	local ancho = a1 - a0
	-- centro del grosor: el de la caja de la jamba
	centro += p.afuera * (jamba.Position - centro):Dot(p.afuera)
	local v = jamba.CFrame:VectorToObjectSpace(p.afuera)
	local grosorJamba = math.abs(v.X) * jamba.Size.X + math.abs(v.Y) * jamba.Size.Y + math.abs(v.Z) * jamba.Size.Z
	-- dintel
	local ru = rayo(centro + Vector3.new(0, 1, 0), Vector3.new(0, 40, 0), rp)
	local alto = if ru and ru.Position.Y - piso > 6 and ru.Position.Y - piso < p.altoEsperado + 3 then ru.Position.Y - piso else p.altoEsperado
	log(`{p.nombre}: vano {string.format("%.2f", ancho)} studs de ancho (jamba {jamba:GetFullName()}), alto {string.format("%.2f", alto)} ({if ru then "dintel " .. ru.Instance.Name else "sin dintel: alto del plano"}), grosor jamba ~{string.format("%.1f", grosorJamba)}, centro {string.format("%.1f, %.1f, %.1f", centro.X, centro.Y, centro.Z)}`)
	return centro, A, ancho, alto
end

local function construirHoja(t, nombre: string, pivot: CFrame, kx: number, ky: number, kz: number): Model
	local hoja = Instance.new("Model")
	hoja.Name = nombre
	for _, it in t.partes do
		local src: BasePart = it.parte
		local p = src:Clone()
		for _, h in p:GetChildren() do
			if h:IsA("JointInstance") or h:IsA("WeldConstraint") then
				h:Destroy()
			end
		end
		local rel = t.marco:ToObjectSpace(src.CFrame)
		local giro = rel - rel.Position
		local pos = rel.Position / t.escala
		pos = Vector3.new(pos.X * kx, pos.Y * ky, pos.Z * kz)
		local function factor(eje: Vector3): number
			local a = giro:VectorToWorldSpace(eje)
			return math.sqrt((a.X * kx) ^ 2 + (a.Y * ky) ^ 2 + (a.Z * kz) ^ 2)
		end
		local tam = src.Size / t.escala
		p.Size = Vector3.new(tam.X * factor(Vector3.xAxis), tam.Y * factor(Vector3.yAxis), tam.Z * factor(Vector3.zAxis))
		p.CFrame = pivot * CFrame.new(pos) * giro
		p.Name = it.material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = it.material == "Madera_Oscura" or it.material == "Pintura_Roja"
		material(p, it.material)
		p.Parent = hoja
	end
	local w, h, g = t.W_M * kx, t.H_M * ky, GROSOR_M * kz
	local col = Instance.new("Part")
	col.Name = "Colision"
	col.Anchored = true
	col.Transparency = 1
	col.CanCollide = true
	col.CanTouch = false
	col.CanQuery = true
	col.CastShadow = false
	col.Size = Vector3.new(w, h, g)
	col.CFrame = pivot * CFrame.new(w / 2, h / 2, 0)
	col.Parent = hoja
	hoja.WorldPivot = pivot
	return hoja
end

local grab = if SOLO_LISTAR then nil else ChangeHistoryService:TryBeginRecording("Puertas de la Casa de Águilas")
local ok, err = pcall(function()
	local tipos = buscarPlantillas()
	-- dónde ponerlas
	local destinoPadre = Workspace:FindFirstChild("Casa_Aguila") or Workspace
	local carpeta = destinoPadre:FindFirstChild("Puertas_Entrada")
	log(`destino: {destinoPadre:GetFullName()}.Puertas_Entrada ({if carpeta then "ya existe: se reemplaza" else "nueva"})`)

	local planes = {}
	for _, p in PORTADAS do
		local centro, A, ancho, alto = medir(p)
		table.insert(planes, { p = p, centro = centro, A = A, ancho = ancho, alto = alto })
	end
	-- puertas que solo abre el Emperador (las 2 de aquí + las 2 de la barda): lo decide Config.Doors.OnlyRoleByName
	local barda = Workspace:FindFirstChild("Puertas_Barda", true)
	for _, nombre in { "Puerta_Barda_Poniente", "Puerta_Barda_Sur" } do
		log(`{nombre}: {if barda and barda:FindFirstChild(nombre) then "existe (solo Emperador por Config.Doors)" else "NO LA ENCUENTRO: revisa el nombre"}`)
	end
	if SOLO_LISTAR then
		log("SOLO_LISTAR: no cambié nada")
		return
	end

	if carpeta then
		carpeta:Destroy()
	end
	carpeta = Instance.new("Folder")
	carpeta.Name = "Puertas_Entrada"
	carpeta.Parent = destinoPadre

	for _, pl in planes do
		local p, up = pl.p, Vector3.yAxis
		local adentro = -p.afuera
		local med = MEDIDAS[p.tipo]
		local wHoja = pl.ancho / 2 - HOLGURA * 1.5
		local kx = wHoja / med[1]
		local ky = (pl.alto - 0.1) / med[2]
		local kz = (kx + ky) / 2
		local g = GROSOR_M * kz
		local puerta = Instance.new("Model")
		puerta.Name = p.nombre
		puerta:SetAttribute("Abierta", true)
		puerta:SetAttribute("Interior", adentro)
		puerta:SetAttribute("Ancho", pl.ancho)
		puerta:SetAttribute("Alto", pl.alto)
		for _, lado in { "I", "D" } do
			local tipo = p.tipo .. "_" .. lado
			local t = tipos[tipo]
			-- X del marco = de la bisagra hacia el centro, elegido para que el frente quede hacia afuera
			local X = up:Cross(p.afuera) * t.s
			local bisagraPos = pl.centro - X * (pl.ancho / 2 - HOLGURA) + Vector3.new(0, 0.03, 0)
			local cerrada = CFrame.fromMatrix(bisagraPos, X, up)
			local abierta = CFrame.fromMatrix(bisagraPos + X * (g / 2 + HOLGURA), adentro, up)
			local hoja = construirHoja(t, "Hoja_" .. lado, cerrada, kx, ky, kz)
			hoja:SetAttribute("PivotCerrada", cerrada)
			hoja:SetAttribute("PivotAbierta", abierta)
			hoja:PivotTo(abierta)
			hoja.Parent = puerta
		end
		local vano = Instance.new("Part")
		vano.Name = "Vano"
		vano.Anchored, vano.Transparency, vano.CanCollide, vano.CanTouch, vano.CanQuery, vano.CastShadow = true, 1, false, false, false, false
		vano.Size = Vector3.new(pl.ancho, pl.alto, g + 1.2)
		vano.CFrame = CFrame.fromMatrix(pl.centro + Vector3.new(0, pl.alto / 2, 0), pl.A, up)
		vano.Parent = puerta
		local aviso = Instance.new("Part")
		aviso.Name = "Aviso"
		aviso.Anchored, aviso.Transparency, aviso.CanCollide, aviso.CanTouch, aviso.CanQuery, aviso.CastShadow = true, 1, false, false, false, false
		aviso.Size = Vector3.new(1, 1, 1)
		aviso.CFrame = CFrame.new(pl.centro + Vector3.new(0, 3.2, 0))
		aviso.Parent = puerta
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Prompt"
		prompt.ActionText = "Abrir puerta"
		prompt.ObjectText = ""
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = if pl.ancho > 12 then 10 else 8
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Parent = aviso
		puerta.PrimaryPart = aviso
		puerta.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		CollectionService:AddTag(puerta, "HouseDoor")
		puerta.Parent = carpeta
		log(`{p.nombre}: COLOCADA, hojas de {string.format("%.2f x %.2f", wHoja, pl.alto - 0.1)} studs, abiertas hacia adentro`)
	end

	-- plantillas fuera del mapa
	local pp = ServerStorage:FindFirstChild("PlantillasPuertas") or Instance.new("Folder")
	pp.Name = "PlantillasPuertas"
	pp.Parent = ServerStorage
	local g = pp:FindFirstChild("Aguilas") or Instance.new("Folder")
	g.Name = "Aguilas"
	g.Parent = pp
	local tops = {}
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, "__AGUILA_[AB]_[ID]") and not d:FindFirstAncestor("Puertas_Entrada") then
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
-- informe legible
local n = 1
while ServerStorage:FindFirstChild("_Informe_PuertasAguilas_" .. n) do
	n += 1
end
local s = Instance.new("Script")
s.Name = "_Informe_PuertasAguilas_" .. n
s.Disabled = true
s.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]"
s.Parent = ServerStorage
pcall(function()
	game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(s)
end)
