--!strict
-- Locales v3 del mercado (Max 17-dic): Herbolaria y Minerales en el pórtico poniente, Tesorería y
-- Pescadería (+ Corral) en el pórtico oriente, al estilo de los de la nave sur (tienda al frente,
-- taller atrás con 2 arcos, puerta trasera para el encargado). Los generó Blender
-- (Documents/Recinto_Sagrado_Roblox/locales_v3/locales_v3.py -> modelos/Locales_v3.glb) y el GLB se
-- importó en Studio dentro de Workspace.
--
-- Al iniciar el servidor, este servicio:
--   1. busca el modelo importado (el que trae los cubitos REF y los modelos Local_*), lo alinea con
--      los REF y le quita los cubitos;
--   2. quita los 4 locales viejos de Workspace.Mercado_Nuevos (los puestos Puesto_* se quedan);
--   3. pone las colisiones invisibles y las piezas que usan los demás servicios
--      (Mostrador, Vendedor, Letrero_*), con sus etiquetas.
-- Los datos de colisiones/puntos salen de Util/LocalesV3Data.luau (lo genera gen_luau.py).
-- Si no se importó el modelo nuevo no hace nada y quedan los locales viejos.
-- Para apagarlo: Enabled = false.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mining = require(Shared.Config.Mining)
local Data: any = require(script.Parent.Parent.Util.LocalesV3Data)

local LocalesV3Service = {
	Priority = 45, -- después de MarketCleanupService (40), que usa la huella de los locales viejos
}

local Enabled = false -- apagado 19-dic: los locales y el edificio ya están puestos en MALLAS (no se arman por script)
local CX, CZ = 845.6, 890
local FL = Data.FL

-- qué servicio atiende a cada local (por etiqueta) y quién pone a su vendedor
local TAGS: { [string]: { string } } = {
	Local_Herbolaria = { Config.Herbolaria.Tag },
	Local_Minerales = { Mining.Shop.Tag },
	Local_Tesoreria = {},
	-- primero Pescaderia y luego Corral: LivestockService mira si ya trae la etiqueta de la Pescadería
	Local_Pescaderia = { Config.Fishing.Market.Tag, Config.Livestock.Tag },
}
-- Minerales, Pescadería y Corral ponen su propio vendedor; Herbolaria y Tesorería usan LocalesService
local VENDOR_TAG: { [string]: boolean } = { Local_Herbolaria = true, Local_Tesoreria = true }
local SIGN_TEXT: { [string]: string } = { Letrero_Herbolaria = "HERB_TITLE", Letrero_Tesoreria = "TREASURY_TITLE" }

-- El importador de Studio deja las mallas de color liso en gris Plastic: se pintan por el nombre del
-- material de Blender (Pintura_Roja, Madera...). "Pintado" ya trae su textura (atlas), va en blanco.
local PAINT: { [string]: { color: Color3, material: Enum.Material } } = {
	Pintura_Roja = { color = Color3.fromRGB(150, 40, 30), material = Enum.Material.Plaster },
	Pintura_Negra = { color = Color3.fromRGB(26, 24, 22), material = Enum.Material.Plaster },
	Pintura_Blanca = { color = Color3.fromRGB(232, 226, 212), material = Enum.Material.Plaster },
	Pintura_Amarilla = { color = Color3.fromRGB(176, 166, 74), material = Enum.Material.Plaster },
	Pintura_Verde_Jade = { color = Color3.fromRGB(35, 124, 96), material = Enum.Material.Plaster },
	Pintura_Azul = { color = Color3.fromRGB(40, 70, 140), material = Enum.Material.Plaster },
	Pintura_Ocre = { color = Color3.fromRGB(190, 140, 50), material = Enum.Material.Plaster },
	Estuco_Caliza = { color = Color3.fromRGB(214, 206, 190), material = Enum.Material.Limestone },
	Madera = { color = Color3.fromRGB(118, 80, 48), material = Enum.Material.Wood },
	Madera_Oscura = { color = Color3.fromRGB(80, 54, 34), material = Enum.Material.Wood },
	Adobe = { color = Color3.fromRGB(172, 124, 88), material = Enum.Material.Mud },
	Paja = { color = Color3.fromRGB(196, 164, 96), material = Enum.Material.Fabric },
	Barro = { color = Color3.fromRGB(164, 92, 56), material = Enum.Material.Sandstone },
	Obsidiana = { color = Color3.fromRGB(22, 22, 28), material = Enum.Material.Glass },
	Piedra = { color = Color3.fromRGB(110, 106, 100), material = Enum.Material.Basalt },
	Cuerda = { color = Color3.fromRGB(176, 150, 104), material = Enum.Material.Fabric },
	Hierba = { color = Color3.fromRGB(96, 130, 60), material = Enum.Material.LeafyGrass },
	Cacao = { color = Color3.fromRGB(96, 56, 34), material = Enum.Material.Fabric },
	Pescado = { color = Color3.fromRGB(150, 160, 170), material = Enum.Material.SmoothPlastic },
	Agua = { color = Color3.fromRGB(60, 110, 130), material = Enum.Material.SmoothPlastic },
}

local function log(msg: string)
	print("[LocalesV3] " .. msg)
end

local function findRef(root: Instance, prefix: string): BasePart?
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, "^" .. prefix) then
			return d
		end
	end
	return nil
end

local function frame(p0: Vector3, p1: Vector3, p2: Vector3): CFrame
	local x = (p1 - p0).Unit
	local up = x:Cross((p2 - p0).Unit).Unit
	return CFrame.fromMatrix(p0, x, up)
end

-- el modelo importado: tiene REF_A y un Local_Herbolaria (no es el edificio _EXP_SC)
-- Puede haber más de una importación en el lugar (la vieja "LV3" y una más nueva): se usa la más
-- nueva (cualquiera que no se llame "LV3") y las demás se destruyen.
local function findImported(): Instance?
	local found: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child.Name ~= "_EXP_SC" and child.Name ~= "Mercado_Nuevos" and not child:IsA("Terrain") then
			if findRef(child, "REF_A") then
				for _, d in child:GetDescendants() do
					if string.sub(d.Name, 1, 16) == "Local_Herbolaria" then
						table.insert(found, child)
						break
					end
				end
			end
		end
	end
	if #found == 0 then
		return nil
	end
	-- la importación más nueva gana: primero la de texturas, luego cualquiera que no sea la primera
	-- ("LV3"); a igual rango, la última hija de Workspace (la que se importó después)
	local function rank(c: Instance): number
		if string.find(c.Name, "Textura") then
			return 3
		elseif c.Name == "LV3" then
			return 1
		end
		return 2
	end
	local pick = found[1]
	for _, c in found do
		if rank(c) >= rank(pick) then
			pick = c
		end
	end
	for _, c in found do
		if c ~= pick then
			c:Destroy()
		end
	end
	return pick
end

local function makePart(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function place()
	local root = findImported()
	if not root then
		return -- no se importó Locales_v3.glb: quedan los locales viejos
	end
	local A, B, C = findRef(root, "REF_A"), findRef(root, "REF_B"), findRef(root, "REF_C")
	if not (A and B and C) then
		warn("[LocalesV3] Faltan los cubitos REF en el modelo importado")
		return
	end
	if not root:IsA("Model") then
		warn("[LocalesV3] El modelo importado no es un Model: " .. root.ClassName)
		return
	end

	-- 1. alinear: Blender (0,0,0) -> (CX, FL, CZ); +X de Blender -> -X de Roblox; +Y de Blender -> +Z de Roblox
	local NA = Vector3.new(CX, FL, CZ)
	local NB = Vector3.new(CX - 10, FL, CZ)
	local NC = Vector3.new(CX, FL, CZ + 10)
	local esc = 10 / (B.Position - A.Position).Magnitude
	if math.abs(esc - 1) > 0.002 then
		root:ScaleTo(root:GetScale() * esc)
	end
	root:PivotTo(frame(NA, NB, NC) * frame(A.Position, B.Position, C.Position):Inverse() * root:GetPivot())
	local err = (A.Position - NA).Magnitude + (B.Position - NB).Magnitude + (C.Position - NC).Magnitude
	log(`REF alineados (error {string.format("%.3f", err)}), escala x{string.format("%.4f", esc)}`)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, "^REF_") then
			d:Destroy()
		end
	end

	-- 2. fuera los locales viejos
	local nuevos = Workspace:FindFirstChild("Mercado_Nuevos")
	local retirados = 0
	if nuevos then
		for _, m in nuevos:GetChildren() do
			if string.match(m.Name, "^Local_") and m ~= root then
				m:Destroy()
				retirados += 1
			end
		end
	end

	-- 3. cada local: decorado sin colisión + colisiones + piezas para los servicios
	local carpeta = Instance.new("Folder")
	carpeta.Name = "Locales_V3"
	local hechos = 0
	for localName, info in Data.Locales do
		-- Blender dejó sufijos en los nombres (Local_Herbolaria.002): se busca por prefijo
		local model: Instance? = root:FindFirstChild(localName, true)
		if not model then
			for _, d in root:GetDescendants() do
				if (d:IsA("Model") or d:IsA("Folder")) and string.sub(d.Name, 1, #localName) == localName then
					model = d
					break
				end
			end
		end
		if not model then
			warn(`[LocalesV3] No encontré {localName} en el modelo importado`)
			continue
		end
		model.Name = localName
		if not model:IsA("Model") then
			local wrap = Instance.new("Model")
			wrap.Name = localName
			for _, c in model:GetChildren() do
				c.Parent = wrap
			end
			model:Destroy()
			model = wrap
			wrap.Parent = root
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				local key = string.match(d.Name, "^LV3_Local_%a+_(.+)$") or d.Name
				key = string.gsub(key, "%.%d+$", "")
				local paint = PAINT[key]
				if paint then
					d.Color = paint.color
					d.Material = paint.material
				elseif key == "Pintado" and d:IsA("MeshPart") then
					d.Color = Color3.new(1, 1, 1)
				end
			end
		end

		local colisiones = Instance.new("Folder")
		colisiones.Name = "Colisiones"
		for _, box in info.Colisiones do
			local name = box[1] :: string
			makePart(
				name,
				Vector3.new(box[5] :: number, box[6] :: number, box[7] :: number),
				CFrame.new(box[2] :: number, box[3] :: number, box[4] :: number),
				colisiones
			).CanCollide = true
		end
		colisiones.Parent = model

		-- hacia dónde mira la gente: el frente del local da a la plaza
		local alPoniente = localName == "Local_Herbolaria" or localName == "Local_Minerales"
		local haciaPlaza = Vector3.new(if alPoniente then 1 else -1, 0, 0)

		local piezas = Instance.new("Folder")
		piezas.Name = "Piezas"
		local pts = info.Puntos
		for _, p in (pts.mostrador or {}) do
			local name = (p.nombre :: string?) or "Mostrador"
			local at = Vector3.new(p.x, p.y, p.z)
			makePart(name, Vector3.new(2.4, 0.4, 2.4), CFrame.lookAt(at, at + haciaPlaza), piezas)
		end
		for _, p in (pts.vendedor or {}) do
			local name = (p.nombre :: string?) or "Vendedor"
			local at = Vector3.new(p.x, p.y + 0.1, p.z)
			local spot = makePart(name, Vector3.new(0.6, 0.2, 0.6), CFrame.lookAt(at, at + haciaPlaza), piezas)
			spot:SetAttribute("NpcType", (p.tipo :: string?) or "Comerciante")
			if VENDOR_TAG[localName] then
				CollectionService:AddTag(spot, "VendedorLocal")
			end
		end
		for _, p in (pts.letrero or {}) do
			local name = p.nombre :: string
			local w, h = p.ancho :: number, p.alto :: number
			local at = Vector3.new(p.x, p.y, p.z)
			local sign = makePart(name, Vector3.new(w, h, 0.1), CFrame.lookAt(at, at + haciaPlaza), piezas)
			local textKey = SIGN_TEXT[name]
			if textKey then
				sign:SetAttribute("Texto", textKey)
				sign:SetAttribute("Cara", "Front")
				CollectionService:AddTag(sign, "LetreroLocal")
			end
		end
		piezas.Parent = model

		for _, tag in TAGS[localName] or {} do
			CollectionService:AddTag(model, tag)
		end
		model.Parent = carpeta
		hechos += 1
	end
	carpeta.Parent = Workspace
	root:Destroy()
	log(`{hechos} locales colocados; {retirados} locales viejos retirados`)
end

function LocalesV3Service.Start()
	if not Enabled then
		return
	end
	local ok, err = pcall(place)
	if not ok then
		warn("[LocalesV3] Error: " .. tostring(err))
	end
end

return LocalesV3Service
