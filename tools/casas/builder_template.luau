--[[
	CasaClaseBaja
	Construye la casa de clase baja de Aztec Empire RP con Parts.
	Se corre en Studio (no en el juego) y deja un Model "CasaClaseBaja"
	listo para clonarse: PrimaryPart = la plataforma de piedra, etiqueta
	de CollectionService "House" y atributo Clase = "Baja".

	ESTE ARCHIVO SE GENERA con tools/casas/generate.py. Para cambiar la casa,
	cambia generate.py y vuelve a correrlo; no edites la lista de piezas a mano.

	Uso (barra "Ejecutar un comando" de Studio):
	    require(game.ServerStorage.CasaClaseBaja)()

	Sin opciones, la casa aparece en Workspace sobre el suelo, en el punto
	que estás mirando con la cámara. Opciones:
	    require(game.ServerStorage.CasaClaseBaja)({
	        Posicion = CFrame.new(100, 52, 300),  -- dónde va el centro de la base (suelo)
	        Girar = 90,          -- grados alrededor de Y (el frente mira a -Z sin girar)
	        Detalle = "Alto",    -- "Bajo" quita adornos pequeños (para muchas copias)
	        Fuego = true,        -- fuego en el fogón del patio
	        Luz = true,          -- luz del fogón (sin sombras)
	        Etiquetas = true,    -- etiqueta "House" y atributo Clase
	        Parent = workspace,  -- o game.ServerStorage para guardarla como plantilla
	    })

	Partes: @@N_ALTO@@ con Detalle "Alto", @@N_BAJO@@ con Detalle "Bajo". Todas ancladas.
	Los cuartos no tienen puertas que cierren (solo cortinas recogidas):
	la familia duerme en petates en el patio abierto.
	Piezas con nombre útil para el código del juego: "Entrada" (invisible,
	frente a la puerta), "Petate", "Fogon".
]]

local CollectionService = game:GetService("CollectionService")

local DEFAULTS = {
	Posicion = nil,
	Girar = 0,
	Detalle = "Alto",
	Fuego = true,
	Luz = true,
	Etiquetas = true,
	Parent = nil,
	Nombre = "CasaClaseBaja",
}

local function mat(name, fallback)
	local ok, m = pcall(function()
		return Enum.Material[name]
	end)
	if ok and m then
		return m
	end
	return Enum.Material[fallback]
end

local COLORS = {
--@@COLORS@@
}

local MATERIALS = {
--@@MATERIALS@@
}

-- { grupo, nombre, tamaño x, y, z, posición x, y, z, color, material, [rot], [cls], [shape], [f] }
-- f: c = sin colisión, s = sin sombra, d = solo Detalle "Alto", i = invisible,
--    p = PrimaryPart, f = fuego y luz
local PARTS = {
--@@PARTS@@
}

local function hasFlag(e, ch)
	return e.f ~= nil and string.find(e.f, ch, 1, true) ~= nil
end

-- Busca el suelo bajo el punto que mira la cámara de Studio
local function defaultPosition(model)
	local cam = workspace.CurrentCamera
	local focus = cam and cam.Focus.Position or Vector3.new(0, 0, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(focus + Vector3.new(0, 500, 0), Vector3.new(0, -2000, 0), params)
	if hit then
		return CFrame.new(hit.Position)
	end
	return CFrame.new(focus)
end

return function(options)
	local cfg = {}
	for k, v in pairs(DEFAULTS) do
		cfg[k] = v
	end
	for k, v in pairs(options or {}) do
		cfg[k] = v
	end
	local bajo = cfg.Detalle == "Bajo"

	local model = Instance.new("Model")
	model.Name = cfg.Nombre

	local origin = cfg.Posicion or defaultPosition(model)
	origin = origin * CFrame.Angles(0, math.rad(cfg.Girar or 0), 0)

	local groups = {}
	local primary
	local count = 0
	for _, e in ipairs(PARTS) do
		if bajo and hasFlag(e, "d") then
			continue
		end
		local groupName = e[1]
		local g = groups[groupName]
		if not g then
			g = Instance.new("Model")
			g.Name = groupName
			g.Parent = model
			groups[groupName] = g
		end
		local p = Instance.new(e.cls or "Part")
		p.Name = e[2]
		if e.shape then
			p.Shape = Enum.PartType[e.shape]
		end
		p.Size = Vector3.new(e[3], e[4], e[5])
		local cf = CFrame.new(e[6], e[7], e[8])
		if e.rot then
			cf = cf * CFrame.Angles(e.rot[1], e.rot[2], e.rot[3])
		end
		p.CFrame = origin * cf
		p.Color = COLORS[e[9]]
		p.Material = MATERIALS[e[10]]
		p.Anchored = true
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if hasFlag(e, "c") then
			p.CanCollide = false
			p.CanQuery = false
		end
		if hasFlag(e, "s") then
			p.CastShadow = false
		end
		if hasFlag(e, "i") then
			p.Transparency = 1
			p.CastShadow = false
			p.CanQuery = true -- para que el juego la encuentre con raycasts si hace falta
		end
		if hasFlag(e, "p") then
			primary = p
		end
		if hasFlag(e, "f") then
			p.Name = "Fogon"
			if cfg.Fuego then
				local fire = Instance.new("Fire")
				fire.Size = 3
				fire.Heat = 6
				fire.Color = Color3.fromRGB(255, 150, 50)
				fire.SecondaryColor = Color3.fromRGB(255, 70, 20)
				fire.Parent = p
			end
			if cfg.Luz then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 170, 90)
				light.Range = 16
				light.Brightness = 1.5
				light.Shadows = false
				light.Parent = p
			end
		end
		p.Parent = g
		count += 1
	end

	model.PrimaryPart = primary
	-- el pivote queda en el suelo, en el centro de la casa (el punto de Posicion)
	primary.PivotOffset = primary.CFrame:ToObjectSpace(origin)

	if cfg.Etiquetas then
		CollectionService:AddTag(model, "House")
		model:SetAttribute("Clase", "Baja")
	end

	model.Parent = cfg.Parent or workspace
	print(string.format("[CasaClaseBaja] Lista: %d partes en %s", count, model:GetFullName()))
	return model
end
