-- PescaStudio: coloca en MALLAS los modelos de Blender de la pesca (15-dic).
--   * Pescaderia.glb             -> Workspace.Pescaderia, ala oriente de la plaza del
--                                   mercado, con el comedor mirando al centro (poniente).
--   * PescaMineria_Objetos.glb   -> sus 14 piezas a ServerStorage.Agricultura.Objetos
--                                   (red, batea y pico con su punto de agarre).
--   * Exhibidor_Herramientas.glb -> recargado en la pared del local de Herramientas,
--                                   detrás del vendedor (solo adorno).
--
-- Pasos (Studio en modo edición, no en Play):
--   1. Importar 3D los 3 glb de Descargas\PescaMineria (escala 1, tal cual). Quedan en
--      Workspace con el nombre del archivo. Falta uno = esa parte se salta.
--   2. En la barra de comandos:
--        loadstring(game:GetService("HttpService"):GetAsync("https://raw.githubusercontent.com/mgm2002/aztec-empire-rp/claude/project-thread-bljyj2/tools/pesca/PescaStudio.luau"))()
--      (o pegar este archivo entero y Ejecutar).
--   3. _G.PESCA("ensayo")  -> revisa y pone cajas verdes donde quedaría (no mueve nada).
--      _G.PESCA("aplicar") -> lo coloca. Ctrl+Z lo deshace. No guarda el lugar.
--      _G.PESCA("limpiar") -> quita las cajas del ensayo.
-- Informe en ServerStorage._Informe_Pesca (se abre solo) y en Salida.
--
-- Medidas: Tanda2_datos.json y PescaMineria_Objetos.json del hilo de Blender
-- (coordenadas de Studio desde el centro de la malla Origen; frente = -Z).
-- Plaza: piso y 60, x 705-987, z 815-967, eje x 845.6. Ala oriente libre x 938-987.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

---------------------------------------------------------------- datos

-- Origen de la Pescadería en el mundo. Giro 90 = el comedor (frente -Z) mira
-- al poniente. Con x 969 la caja queda en x 948-976 y z 877-905.
local PESCADERIA: any = {
	X = 969.0,
	Z = 891.0,
	Giro = 90,
	Tam = Vector3.new(28.535, 15.666, 27.755), -- malla Estructura
	Centro = Vector3.new(0.617, 7.832, -6.987),
	PuntoE = Vector3.new(0, 4.615, -3.77),
	Mallas = {
		"Estructura",
		"Mostrador",
		"Fogon",
		"Loza",
		"Mesas",
		"Pescados",
		"Letrero_Pintado",
		"Letrero_Pescaderia",
		"Vendedor",
		"Origen",
	},
	Colisiones = {
		{ "Colision_Poste", 12.74, 4.475, -6.76, 0.65, 8.949, 0.65 },
		{ "Colision_Poste", 12.74, 4.502, -20.41, 0.65, 9.002, 0.65 },
		{ "Colision_Poste", -12.74, 4.475, -6.76, 0.65, 8.949, 0.65 },
		{ "Colision_Poste", -12.74, 4.502, -20.41, 0.65, 9.002, 0.65 },
		{ "Colision_Poste", 12.74, 5.915, -13.65, 0.65, 11.83, 0.65 },
		{ "Colision_Poste", -12.74, 5.915, -13.65, 0.65, 11.83, 0.65 },
		{ "Colision_Mesa", 6.24, 1.625, -14.3, 2.6, 3.25, 11.18 },
		{ "Colision_Banca", 8.58, 0.943, -14.3, 1.17, 1.885, 10.66 },
		{ "Colision_Banca", 3.9, 0.943, -14.3, 1.17, 1.885, 10.66 },
		{ "Colision_Mesa", -6.24, 1.625, -14.3, 2.6, 3.25, 11.18 },
		{ "Colision_Banca", -3.9, 0.943, -14.3, 1.17, 1.885, 10.66 },
		{ "Colision_Banca", -8.58, 0.943, -14.3, 1.17, 1.885, 10.66 },
	},
	-- { x, y, z, mira x } (todos miran a la mesa, en x)
	Asientos = {},
}
for _, x in { 8.58, -3.9 } do
	for _, z in { -18.297, -15.633, -12.967, -10.303 } do
		table.insert(PESCADERIA.Asientos, { x, 1.885, z, -1 })
	end
end
for _, x in { 3.9, -8.58 } do
	for _, z in { -18.297, -15.633, -12.967, -10.303 } do
		table.insert(PESCADERIA.Asientos, { x, 1.885, z, 1 })
	end
end

-- Piezas sueltas: tamaño esperado y, en las herramientas, agarre desde el centro.
local OBJETOS: { [string]: any } = {
	Herramienta_Red = { Tam = Vector3.new(1.776, 5.641, 1.607), Agarre = Vector3.new(0.004, -2.15, 0.646) },
	Red_Lanzada = { Tam = Vector3.new(7.56, 3.866, 7.614) },
	Herramienta_Batea = { Tam = Vector3.new(3.16, 0.59, 2.86), Agarre = Vector3.new(0.0, -0.295, -0.0) },
	Herramienta_Pico = { Tam = Vector3.new(2.211, 4.296, 0.541), Agarre = Vector3.new(-0.004, -1.612, -0.0) },
	Pez_Charales = { Tam = Vector3.new(2.561, 1.427, 0.23) },
	Pez_Acocil = { Tam = Vector3.new(1.91, 0.325, 1.441) },
	Pez_Blanco = { Tam = Vector3.new(2.046, 0.758, 0.57) },
	Pez_Ajolote = { Tam = Vector3.new(1.765, 0.525, 0.791) },
	Mineral_Obsidiana = { Tam = Vector3.new(2.0, 0.375, 1.354) },
	Mineral_Cobre = { Tam = Vector3.new(1.018, 0.475, 0.774) },
	Mineral_Turquesa = { Tam = Vector3.new(1.076, 0.477, 0.812) },
	Mineral_Oro = { Tam = Vector3.new(1.162, 0.266, 1.228) },
	Mineral_Jade = { Tam = Vector3.new(1.696, 0.375, 0.904) },
	Acociles_Asados = { Tam = Vector3.new(1.56, 0.458, 1.536) },
}

-- Exhibidor: contra el muro interior del local de Herramientas (cara z 986.4,
-- tramo macizo x 775.4-790.0), detrás del vendedor (782.77, 61.1, 981), mirando
-- al norte (al mostrador y la plaza).
local EXHIBIDOR: any = {
	X = 782.7,
	ZMuro = 986.4,
	Giro = 0,
	Fondo = 0.8, -- lo que sale hacia atrás (+Z) desde su origen
	Mallas = {
		Exhibidor_Madera = { Tam = Vector3.new(9.6, 6.5, 2.64), Centro = Vector3.new(0, 3.25, -1.08) },
		Exhibidor_Herramientas = { Tam = Vector3.new(8.121, 6.193, 3.148), Centro = Vector3.new(-0.0, 3.286, -0.774) },
	},
}

---------------------------------------------------------------- utilidades

local LOG = {}
local function informe(): ModuleScript
	local old = ServerStorage:FindFirstChild("_Informe_Pesca")
	if old and old:IsA("ModuleScript") then
		return old
	end
	local m = Instance.new("ModuleScript")
	m.Name = "_Informe_Pesca"
	m.Parent = ServerStorage
	return m
end
local function log(text: string)
	print("[PescaStudio] " .. text)
	table.insert(LOG, text)
	informe().Source = "--[[\n" .. table.concat(LOG, "\n") .. "\n]]"
end
local function abrir()
	pcall(function()
		game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(informe())
	end)
end

local function imported(name: string): Instance?
	local found = Workspace:FindFirstChild(name)
	if found then
		return found
	end
	-- A veces el importador lo deja dentro de otra carpeta o con " (1)".
	for _, child in Workspace:GetChildren() do
		if child.Name:sub(1, #name) == name and child:IsA("Model") then
			return child
		end
	end
	return nil
end

-- La malla con ese nombre (el importador a veces la mete en un Model del
-- mismo nombre).
local function mesh(root: Instance, name: string): BasePart?
	local holders: { Instance } = {}
	for _, d in root:GetDescendants() do
		if d.Name == name then
			if d:IsA("BasePart") then
				return d
			end
			table.insert(holders, d)
		end
	end
	local first = holders[1]
	return if first then first:FindFirstChildWhichIsA("BasePart", true) else nil
end

local function ground(x: number, z: number, from: number, exclude: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else nil
end

local function box(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function folder(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found then
		return found
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function ensayoFolder(): Instance
	return folder(Workspace, "_Ensayo_Pesca")
end

local function verde(name: string, cf: CFrame, size: Vector3)
	local p = box(name, cf, size, ensayoFolder())
	p.CanCollide = false
	p.Transparency = 0.6
	p.Color = Color3.fromRGB(60, 200, 90)
	p.Material = Enum.Material.Neon
end

-- Lo que estorba dentro de una caja (sin contar el piso ni lo importado).
local function estorbos(cf: CFrame, size: Vector3, exclude: { Instance }): { string }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local list = {}
	local seen = {}
	for _, part in Workspace:GetPartBoundsInBox(cf, size, params) do
		if not part:IsA("Terrain") and part.Transparency < 1 then
			local top = part:FindFirstAncestorOfClass("Model") or part
			if not seen[top] then
				seen[top] = true
				table.insert(list, top:GetFullName())
			end
		end
	end
	return list
end

-- Escala del importador: compara una malla con su tamaño de Blender.
local function scaleOf(part: BasePart, expected: Vector3): number
	local got = math.max(part.Size.X, part.Size.Y, part.Size.Z, 1e-3)
	return math.max(expected.X, expected.Y, expected.Z) / got
end

local function recording(): string?
	local ok, id = pcall(function()
		return ChangeHistoryService:TryBeginRecording("PescaStudio")
	end)
	return if ok then id else nil
end
local function finish(id: string?)
	if id then
		pcall(function()
			ChangeHistoryService:FinishRecording(id, Enum.FinishRecordingOperation.Commit)
		end)
	else
		pcall(function()
			ChangeHistoryService:SetWaypoint("PescaStudio")
		end)
	end
end

---------------------------------------------------------------- Pescadería

local function pescaderiaTarget(model: Instance): CFrame
	local y = ground(PESCADERIA.X, PESCADERIA.Z, 80, { model, ensayoFolder() }) or 60
	if y < 55 or y > 66 then
		log(("  Piso raro en (%.0f, %.0f): y %.2f; uso 60"):format(PESCADERIA.X, PESCADERIA.Z, y))
		y = 60
	end
	return CFrame.new(PESCADERIA.X, y, PESCADERIA.Z) * CFrame.Angles(0, math.rad(PESCADERIA.Giro), 0)
end

local function pescaderia(apply: boolean)
	local model = imported("Pescaderia")
	if not model or not model:IsA("Model") then
		local placed = Workspace:FindFirstChild("Pescaderia")
		if placed and CollectionService:HasTag(placed, "Pescaderia") then
			log("Pescadería: ya está colocada (Workspace.Pescaderia con etiqueta). Nada que hacer.")
		else
			log("Pescadería: no encontré Pescaderia importada en Workspace. Importa Pescaderia.glb.")
		end
		return
	end
	if CollectionService:HasTag(model, "Pescaderia") and model:GetAttribute("Colocada") then
		log(
			"Pescadería: ya está colocada ("
				.. tostring(model:GetAttribute("Colocada"))
				.. "). Para repetir, bórrala e impórtala otra vez."
		)
		return
	end
	local missing = {}
	for _, name in PESCADERIA.Mallas do
		if not mesh(model, name) then
			table.insert(missing, name)
		end
	end
	if #missing > 0 then
		log("Pescadería: faltan mallas: " .. table.concat(missing, ", "))
	end
	local origen = mesh(model, "Origen")
	local estructura = mesh(model, "Estructura")
	if not (origen and estructura) then
		log("Pescadería: sin Origen o Estructura no puedo colocarla.")
		return
	end
	local k = scaleOf(estructura, PESCADERIA.Tam)
	log(
		("Pescadería: Estructura mide %.2f x %.2f x %.2f (escala del importador x%.3f)"):format(
			estructura.Size.X,
			estructura.Size.Y,
			estructura.Size.Z,
			1 / k
		)
	)
	local target = pescaderiaTarget(model)
	local center = target * CFrame.new(PESCADERIA.Centro)
	local hits = estorbos(center, PESCADERIA.Tam - Vector3.new(0, 1.2, 0), { model, ensayoFolder() })
	-- La caja empieza 0.6 arriba del piso para no contar el piso.
	if #hits > 0 then
		log("  Estorba en el lugar: " .. table.concat(hits, "; "))
	else
		log("  El lugar está libre.")
	end
	log(
		("  Origen en (%.1f, %.2f, %.1f), giro %d: comedor y letrero miran al poniente."):format(
			target.X,
			target.Y,
			target.Z,
			PESCADERIA.Giro
		)
	)

	if not apply then
		verde("Pescaderia", center, PESCADERIA.Tam)
		verde("Pescaderia_PuntoE", target * CFrame.new(PESCADERIA.PuntoE), Vector3.new(2, 0.4, 2))
		return
	end

	-- Escala, pivote en Origen y a su lugar.
	model.WorldPivot = CFrame.new(origen.Position)
	if math.abs(k - 1) > 0.02 then
		model:ScaleTo(model:GetScale() * k)
		log(("  Reescalada x%.3f para que quede en studs."):format(k))
	end
	model.WorldPivot = CFrame.new(origen.Position)
	model:PivotTo(target)

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	for _, name in { "Vendedor", "Origen" } do
		local p = mesh(model, name)
		if p then
			p.Transparency = 1
			p.CanQuery = false
			p.CastShadow = false
		end
	end
	local vendedor = mesh(model, "Vendedor")
	if vendedor then
		-- LocalesService pone al NPC con los pies aquí, mirando al frente (-Z).
		vendedor.CFrame = CFrame.new(vendedor.Position) * target.Rotation
		vendedor:SetAttribute("NpcType", "Comerciante")
	end

	local colisiones = folder(model, "Colisiones")
	for _, c in PESCADERIA.Colisiones do
		box(c[1], target * CFrame.new(c[2], c[3], c[4]), Vector3.new(c[5], c[6], c[7]), colisiones)
	end
	local asientos = folder(model, "Asientos")
	for i, a in PESCADERIA.Asientos do
		local at = Vector3.new(a[1], a[2] + 0.1, a[3])
		local seat = Instance.new("Seat")
		seat.Name = "Asiento_" .. i
		seat.Anchored = true
		seat.CanCollide = false
		seat.Transparency = 1
		seat.CastShadow = false
		seat.Size = Vector3.new(1.6, 0.2, 1.6)
		seat.CFrame = target * CFrame.lookAt(at, at + Vector3.new(a[4], 0, 0))
		seat.Parent = asientos
	end
	local punto = box("Punto_E", target * CFrame.new(PESCADERIA.PuntoE), Vector3.new(2, 0.4, 2), model)
	punto.CanCollide = false

	model.Name = "Pescaderia"
	model.Parent = Workspace
	CollectionService:AddTag(model, "Pescaderia")
	model:SetAttribute("Colocada", os.date("%Y-%m-%d %H:%M"))
	log(
		("  Colocada: %d colisiones, %d asientos, Punto_E, etiqueta Pescaderia."):format(
			#PESCADERIA.Colisiones,
			#PESCADERIA.Asientos
		)
	)
end

---------------------------------------------------------------- objetos

local function objetos(apply: boolean)
	local model = imported("PescaMineria_Objetos")
	if not model then
		log("Objetos: no encontré PescaMineria_Objetos importado. Importa PescaMineria_Objetos.glb.")
		return
	end
	local agri = ServerStorage:FindFirstChild("Agricultura")
	local destino = agri and agri:FindFirstChild("Objetos")
	if not destino then
		log("Objetos: no existe ServerStorage.Agricultura.Objetos (¿es MALLAS?).")
		return
	end
	local respaldo = if apply then folder(ServerStorage, "_Respaldo_Pesca") else nil
	local n = 0
	for name, info in OBJETOS do
		local part = mesh(model, name)
		if not part then
			log("  Falta " .. name)
			continue
		end
		local k = scaleOf(part, info.Tam)
		local note = if math.abs(k - 1) > 0.02 then (" reescalada x%.3f"):format(k) else ""
		local old = destino:FindFirstChild(name)
		log(
			("  %s %.2f x %.2f x %.2f%s%s"):format(
				name,
				part.Size.X,
				part.Size.Y,
				part.Size.Z,
				note,
				if old then " (reemplaza la que había; va a _Respaldo_Pesca)" else ""
			)
		)
		if apply then
			if old and respaldo then
				old.Parent = respaldo
			end
			if math.abs(k - 1) > 0.02 then
				part.Size *= k
			end
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.CFrame = CFrame.new(0, 0, 0)
			if info.Agarre then
				-- InventoryService usa Grip si la pieza lo trae: la mano queda en
				-- ese punto y la herramienta parada como bastón.
				part:SetAttribute("Grip", CFrame.new(info.Agarre * (if math.abs(k - 1) > 0.02 then k else 1)))
			end
			part.Name = name
			part.Parent = destino
			n += 1
		end
	end
	if apply then
		log(("Objetos: %d piezas en ServerStorage.Agricultura.Objetos."):format(n))
		if #model:GetDescendants() == 0 or not model:FindFirstChildWhichIsA("BasePart", true) then
			model:Destroy()
		end
	end
end

---------------------------------------------------------------- exhibidor

local function exhibidor(apply: boolean)
	local model = imported("Exhibidor_Herramientas")
	if not model or not model:IsA("Model") then
		log("Exhibidor: no encontré Exhibidor_Herramientas importado (es solo adorno; se puede saltar).")
		return
	end
	if model:GetAttribute("Colocado") then
		log("Exhibidor: ya está colocado.")
		return
	end
	local madera = mesh(model, "Exhibidor_Madera")
	if not madera then
		log("Exhibidor: falta la malla Exhibidor_Madera.")
		return
	end
	local info = EXHIBIDOR.Mallas.Exhibidor_Madera
	local k = scaleOf(madera, info.Tam)
	-- Muro: se mide con un rayo desde el vendedor hacia el sur.
	local exclude = { model, ensayoFolder() }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local zMuro = EXHIBIDOR.ZMuro
	local hit = Workspace:Raycast(Vector3.new(EXHIBIDOR.X, 65, 981), Vector3.new(0, 0, 12), params)
	if hit and math.abs(hit.Position.Z - EXHIBIDOR.ZMuro) < 2.5 then
		zMuro = hit.Position.Z
	else
		log(("  No encontré el muro con el rayo; uso z %.1f de LocalesStudio."):format(EXHIBIDOR.ZMuro))
	end
	local z = zMuro - EXHIBIDOR.Fondo - 0.05
	local y = ground(EXHIBIDOR.X, z - 1, 70, exclude) or 61.1
	local target = CFrame.new(EXHIBIDOR.X, y, z) * CFrame.Angles(0, math.rad(EXHIBIDOR.Giro), 0)
	log(("Exhibidor: origen en (%.1f, %.2f, %.2f), muro en z %.2f, mira al norte."):format(target.X, y, z, zMuro))
	local hits = estorbos(
		target * CFrame.new(info.Centro + Vector3.new(0, 0.3, 0)),
		info.Tam - Vector3.new(0.4, 0.6, 0.4),
		exclude
	)
	if #hits > 0 then
		log("  Estorba: " .. table.concat(hits, "; "))
	end
	if not apply then
		verde("Exhibidor", target * CFrame.new(info.Centro), info.Tam)
		return
	end
	local origin = madera.Position - info.Centro * (1 / k)
	model.WorldPivot = CFrame.new(origin)
	if math.abs(k - 1) > 0.02 then
		model:ScaleTo(model:GetScale() * k)
	end
	model:PivotTo(target)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	box("Colision_Exhibidor", target * CFrame.new(info.Centro), info.Tam, model)
	-- Dentro del local, si está.
	local root = Workspace:FindFirstChild("Model")
	local mercado = root and root:FindFirstChild("Mercado")
	local locales = mercado and mercado:FindFirstChild("Locales_Mercado")
	local herramientas = locales and locales:FindFirstChild("Local_Herramientas")
	model.Parent = herramientas or Workspace
	model:SetAttribute("Colocado", os.date("%Y-%m-%d %H:%M"))
	log("  Colocado en " .. model:GetFullName())
end

---------------------------------------------------------------- entrada

_G.PESCA = function(mode: string?)
	mode = mode or "ensayo"
	table.clear(LOG)
	log("PescaStudio " .. mode .. " " .. os.date("%Y-%m-%d %H:%M"))
	local old = Workspace:FindFirstChild("_Ensayo_Pesca")
	if old then
		old:Destroy()
	end
	if mode == "limpiar" then
		log("Cajas del ensayo quitadas.")
		return
	end
	local apply = mode == "aplicar"
	if mode ~= "ensayo" and not apply then
		log('Modo desconocido. Usa _G.PESCA("ensayo"), _G.PESCA("aplicar") o _G.PESCA("limpiar").')
		return
	end
	local id = if apply then recording() else nil
	local steps: { (boolean) -> () } = { pescaderia, objetos, exhibidor }
	for _, step in steps do
		local ok, err = pcall(step, apply)
		if not ok then
			log("ERROR: " .. tostring(err))
		end
	end
	if apply then
		finish(id)
		log("Listo. Revisa, prueba en Play y guarda (Ctrl+S). Ctrl+Z lo deshace.")
	else
		log('Ensayo: cajas verdes en Workspace._Ensayo_Pesca. Si se ve bien: _G.PESCA("aplicar").')
	end
	abrir()
end

print('[PescaStudio] Cargado. Usa _G.PESCA("ensayo") y luego _G.PESCA("aplicar").')
