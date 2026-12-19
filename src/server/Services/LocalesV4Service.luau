--!strict
-- Locales v4 del mercado (Max 17-dic): pabellones integrados al edificio. Herbolaria y Minerales en el
-- pórtico poniente; Tesorería y Corral + Pescadería (comparten local) en el pórtico oriente. Cada uno con
-- tienda y mostrador al frente, taller amplio, trastienda y puerta trasera a la calle para el encargado;
-- el techo sube a la altura de la nave sur. Los generó Blender
-- (Documents/Recinto_Sagrado_Roblox/locales_v4/locales_v4.py -> modelos/Locales_v4.glb); el techo del
-- pórtico sobre ellos se recortó en modelos/Mercado_pabellones.glb (va en lugar de _EXP_SC).
--
-- Al iniciar el servidor, si encuentra el modelo importado (cubitos REF + Local_Corral):
--   1. lo alinea con los REF y le quita los cubitos;
--   2. quita las importaciones de los locales v3 (así LocalesV3Service ya no hace nada), los locales
--      viejos de Workspace.Mercado_Nuevos, y las columnas/colisiones viejas que caen dentro de cada pabellón;
--   3. pinta las mallas, pone las colisiones invisibles y las piezas que usan los demás servicios
--      (Mostrador*, Vendedor*, Letrero_*), con sus etiquetas, y la lumbre de fogones y hornos.
-- Datos: Util/LocalesV4Data.luau (lo genera gen_luau_v4.py). Sin el modelo importado no hace nada.
-- Para apagarlo: Enabled = false.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mining = require(Shared.Config.Mining)
local Data: any = require(script.Parent.Parent.Util.LocalesV4Data)

local LocalesV4Service = {
	Priority = 44, -- antes de LocalesV3Service (45) y después de MarketCleanupService (40)
}

local Enabled = false -- apagado 19-dic: los locales y el edificio ya están puestos en MALLAS (no se arman por script)
local CX, CZ = 845.6, 890
local FL = Data.FL
local MARGIN = 0.8 -- holgura alrededor de la huella de cada pabellón al quitar lo viejo
local CAMERA_TAG = "BloqueaCamara" -- la misma que usa client/Controllers/CameraBlockController

-- qué servicio atiende cada local (por etiqueta)
local TAGS: { [string]: { string } } = {
	Local_Herbolaria = { Config.Herbolaria.Tag },
	Local_Minerales = { Mining.Shop.Tag },
	Local_Tesoreria = {},
	-- primero Pescadería y luego Corral: LivestockService ve la etiqueta de la Pescadería y usa las piezas _Corral
	Local_Corral = { Config.Fishing.Market.Tag, Config.Livestock.Tag },
}
-- Minerales, Pescadería y Corral ponen su propio vendedor; Herbolaria y Tesorería usan LocalesService
local VENDOR_TAG: { [string]: boolean } = { Local_Herbolaria = true, Local_Tesoreria = true }
local SIGN_TEXT: { [string]: string } = { Letrero_Herbolaria = "HERB_TITLE", Letrero_Tesoreria = "TREASURY_TITLE" }

-- El importador deja las mallas lisas en gris: se pintan por el nombre del material de Blender.
-- "Pintado" (atlas de pintura) y "Piezas" (atlas de piezas: cestería, costal, granos...) traen su textura: van en blanco.
local PAINT: { [string]: { color: Color3, material: Enum.Material } } = {
	Pintura_Roja = { color = Color3.fromRGB(150, 40, 30), material = Enum.Material.Plaster },
	Pintura_Negra = { color = Color3.fromRGB(26, 24, 22), material = Enum.Material.Plaster },
	Pintura_Blanca = { color = Color3.fromRGB(232, 226, 212), material = Enum.Material.Plaster },
	Pintura_Amarilla = { color = Color3.fromRGB(176, 166, 74), material = Enum.Material.Plaster },
	Pintura_Verde_Jade = { color = Color3.fromRGB(35, 124, 96), material = Enum.Material.Plaster },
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
}

local function log(msg: string)
	print("[LocalesV4] " .. msg)
end

local function findRef(root: Instance, prefix: string): BasePart?
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, "^" .. prefix) then
			return d
		end
	end
	return nil
end

local function hasDescendant(root: Instance, prefix: string): boolean
	for _, d in root:GetDescendants() do
		if string.sub(d.Name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function frame(p0: Vector3, p1: Vector3, p2: Vector3): CFrame
	local x = (p1 - p0).Unit
	local up = x:Cross((p2 - p0).Unit).Unit
	return CFrame.fromMatrix(p0, x, up)
end

-- La importación v4 trae REF_A y Local_Corral (la v3 traía Local_Pescaderia). Si hay varias v4, gana
-- la última hija de Workspace; las demás (y todas las v3) se destruyen.
local function findImported(): Instance?
	local pick: Instance? = nil
	local sobran: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child.Name == "_EXP_SC" or child.Name == "Mercado_Nuevos" or child:IsA("Terrain") then
			continue
		end
		if not findRef(child, "REF_A") then
			continue
		end
		if hasDescendant(child, "Local_Corral") then
			if pick then
				table.insert(sobran, pick)
			end
			pick = child
		elseif hasDescendant(child, "Local_Pescaderia") then
			table.insert(sobran, child) -- importación de los locales v3
		end
	end
	if not pick then
		return nil
	end
	for _, c in sobran do
		c:Destroy()
	end
	if #sobran > 0 then
		log(`quité {#sobran} importaciones viejas de locales`)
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
	p.CanQuery = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- ¿cae el centro de la pieza dentro de la huella de algún pabellón (y cabe en ella)?
local function insidePavilion(p: BasePart): boolean
	local pos = p.Position
	if pos.Y < FL + 0.5 then
		return false -- pisos y banquetas se quedan
	end
	for _, info in Data.Locales do
		local c = info.Caja
		if
			pos.X >= c[1] - MARGIN
			and pos.X <= c[3] + MARGIN
			and pos.Z >= c[2] - MARGIN
			and pos.Z <= c[4] + MARGIN
			and p.Size.X <= (c[3] - c[1]) + 2
			and p.Size.Z <= (c[4] - c[2]) + 2
		then
			return true
		end
	end
	return false
end

local function clearOld(): (number, number)
	local retirados = 0
	local nuevos = Workspace:FindFirstChild("Mercado_Nuevos")
	if nuevos then
		for _, m in nuevos:GetChildren() do
			if string.match(m.Name, "^Local_") then
				m:Destroy()
				retirados += 1
			end
		end
	end
	local v3 = Workspace:FindFirstChild("Locales_V3")
	if v3 then
		v3:Destroy()
	end
	-- columnas sueltas y colisiones del mercado viejo que quedan dentro de los pabellones
	local quitadas = 0
	local mercado = Workspace:FindFirstChild("Model") and Workspace.Model:FindFirstChild("Mercado")
	if mercado then
		for _, nombre in { "Columnas_Nuevas", "Colisiones" } do
			local carpeta = mercado:FindFirstChild(nombre)
			if carpeta then
				for _, p in carpeta:GetDescendants() do
					if p:IsA("BasePart") and insidePavilion(p) then
						p:Destroy()
						quitadas += 1
					end
				end
			end
		end
	end
	return retirados, quitadas
end

local function addFire(at: Vector3, tam: number, parent: Instance)
	local p = makePart("Lumbre", Vector3.new(tam, 0.4, tam), CFrame.new(at), parent)
	p.CanQuery = false
	local fire = Instance.new("Fire")
	fire.Size = math.max(2, tam * 1.6)
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 150, 60)
	fire.SecondaryColor = Color3.fromRGB(200, 60, 20)
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 100)
	light.Brightness = 1.4
	light.Range = 14
	light.Shadows = false
	light.Parent = p
end

local function place()
	local root = findImported()
	if not root then
		return -- no se importó Locales_v4.glb: queda lo que hubiera (v3)
	end
	local A, B, C = findRef(root, "REF_A"), findRef(root, "REF_B"), findRef(root, "REF_C")
	if not (A and B and C) then
		warn("[LocalesV4] Faltan los cubitos REF en el modelo importado")
		return
	end
	if not root:IsA("Model") then
		warn("[LocalesV4] El modelo importado no es un Model: " .. root.ClassName)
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

	-- 2. fuera lo viejo
	local retirados, quitadas = clearOld()

	-- 3. cada local
	local carpeta = Instance.new("Folder")
	carpeta.Name = "Locales_V4"
	local hechos = 0
	for localName, info in Data.Locales do
		-- Blender deja sufijos en los nombres (Local_Corral.001): se busca por prefijo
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
			warn(`[LocalesV4] No encontré {localName} en el modelo importado`)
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
				local key = string.match(d.Name, "^LV4_Local_%a+_(.+)$") or d.Name
				key = string.gsub(key, "%.%d+$", "")
				local paint = PAINT[key]
				if paint then
					d.Color = paint.color
					d.Material = paint.material
				elseif (key == "Pintado" or key == "Piezas") and d:IsA("MeshPart") then
					d.Color = Color3.new(1, 1, 1)
				end
			end
		end

		local colisiones = Instance.new("Folder")
		colisiones.Name = "Colisiones"
		for _, box in info.Colisiones do
			local caja = makePart(
				box[1] :: string,
				Vector3.new(box[5] :: number, box[6] :: number, box[7] :: number),
				CFrame.new(box[2] :: number, box[3] :: number, box[4] :: number),
				colisiones
			)
			caja.CanCollide = true
			-- la cámara de Roblox no choca con piezas invisibles: CameraBlockController la detiene con estas
			if caja.Size.Y >= 2 then
				CollectionService:AddTag(caja, CAMERA_TAG)
			end
		end
		colisiones.Parent = model

		-- el frente del local da a la plaza
		local alPoniente = localName == "Local_Herbolaria" or localName == "Local_Minerales"
		local haciaPlaza = Vector3.new(if alPoniente then 1 else -1, 0, 0)

		local piezas = Instance.new("Folder")
		piezas.Name = "Piezas"
		local pts = info.Puntos
		for _, p in (pts.mostrador or {}) do
			local at = Vector3.new(p.x, p.y, p.z)
			makePart((p.nombre :: string?) or "Mostrador", Vector3.new(2.4, 0.4, 2.4), CFrame.lookAt(at, at + haciaPlaza), piezas)
		end
		for _, p in (pts.vendedor or {}) do
			local at = Vector3.new(p.x, p.y + 0.1, p.z)
			local spot = makePart((p.nombre :: string?) or "Vendedor", Vector3.new(0.6, 0.2, 0.6), CFrame.lookAt(at, at + haciaPlaza), piezas)
			spot:SetAttribute("NpcType", (p.tipo :: string?) or "Comerciante")
			if VENDOR_TAG[localName] then
				CollectionService:AddTag(spot, "VendedorLocal")
			end
		end
		for _, p in (pts.letrero or {}) do
			local name = p.nombre :: string
			local at = Vector3.new(p.x, p.y, p.z)
			local sign = makePart(name, Vector3.new(p.ancho :: number, p.alto :: number, 0.1), CFrame.lookAt(at, at + haciaPlaza), piezas)
			local textKey = SIGN_TEXT[name]
			if textKey then
				sign:SetAttribute("Texto", textKey)
				sign:SetAttribute("Cara", "Front")
				CollectionService:AddTag(sign, "LetreroLocal")
			end
		end
		for _, p in (pts.trabajo or {}) do
			if p.nombre then
				local at = Vector3.new(p.x, p.y + 0.1, p.z)
				makePart(p.nombre :: string, Vector3.new(1, 0.2, 1), CFrame.new(at), piezas)
			end
		end
		for _, p in (pts.fuego or {}) do
			addFire(Vector3.new(p.x, p.y, p.z), (p.tam :: number?) or 1.6, piezas)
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
	log(`{hechos} locales colocados; {retirados} locales viejos y {quitadas} piezas viejas retiradas`)
end

function LocalesV4Service.Start()
	if not Enabled then
		return
	end
	local ok, err = pcall(place)
	if not ok then
		warn("[LocalesV4] Error: " .. tostring(err))
	end
end

return LocalesV4Service
