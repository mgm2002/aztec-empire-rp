--!strict
-- Cambia el edificio viejo del mercado (Model.Mercado.Mercado) por el nuevo, exportado de Blender sin
-- columnas, muros chicos ni puestos viejos dentro de las 4 bahías de los locales
-- (modelos/Mercado_sin_estorbos.glb). El GLB se importó en Studio como "_EXP_SC" dentro de Workspace.
-- Al iniciar el servidor: lo alinea al viejo (orientación por los cubitos REF, posición por la caja
-- que ocupan las mallas), le copia material/color/texturas por nombre de pieza y borra el viejo.
-- Para volver al edificio viejo: Enabled = false (o borrar el modelo importado).

local Workspace = game:GetService("Workspace")

local MarketBuildingSwapService = {
	Priority = 39,
}

local Enabled = false -- apagado 19-dic: los locales y el edificio ya están puestos en MALLAS (no se arman por script)
local STUDS_PER_M = 1 / 0.28

local function log(msg: string)
	print("[MarketSwap] " .. msg)
end

local function meshParts(root: Instance): { MeshPart }
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") and not string.match(d.Name, "^REF_") then
			table.insert(out, d)
		end
	end
	return out
end

local function aabb(parts: { BasePart }): (Vector3, Vector3)
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, p in parts do
		local h = p.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local c = (p.CFrame * CFrame.new(h.X * sx, h.Y * sy, h.Z * sz)).Position
					mn = Vector3.new(math.min(mn.X, c.X), math.min(mn.Y, c.Y), math.min(mn.Z, c.Z))
					mx = Vector3.new(math.max(mx.X, c.X), math.max(mx.Y, c.Y), math.max(mx.Z, c.Z))
				end
			end
		end
	end
	return mn, mx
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

-- Mercado_pabellones.glb (techo del pórtico recortado sobre los locales v4): trae los cubitos REF y
-- ningún Local_*. Si está importado, gana sobre _EXP_SC (que se borra) sin importar cómo se llame.
local function buscarPabellones(): Instance?
	for _, c in Workspace:GetChildren() do
		if c:IsA("Model") and c.Name ~= "_EXP_SC" and findRef(c, "REF_A") and c:FindFirstChild("Mercado_sin_estorbos", true) then
			local tieneLocal = false
			for _, d in c:GetDescendants() do
				if string.match(d.Name, "^Local_") then
					tieneLocal = true
					break
				end
			end
			if not tieneLocal then
				return c
			end
		end
	end
	return nil
end

local function swap()
	local nuevoRaiz = buscarPabellones()
	if nuevoRaiz then
		local viejoExp = Workspace:FindFirstChild("_EXP_SC")
		if viejoExp then
			viejoExp:Destroy()
		end
		log(`uso el mercado con pabellones ("{nuevoRaiz.Name}")`)
	else
		nuevoRaiz = Workspace:FindFirstChild("_EXP_SC")
	end
	if not nuevoRaiz then
		return -- no se importó el edificio nuevo: queda el viejo
	end
	local contenedor = Workspace:FindFirstChild("Model") and Workspace.Model:FindFirstChild("Mercado")
	local viejo = contenedor and contenedor:FindFirstChild("Mercado")
	if not (contenedor and viejo) then
		warn("[MarketSwap] No encontré Model.Mercado.Mercado; no cambio nada")
		return
	end

	local A, B, C = findRef(nuevoRaiz, "REF_A"), findRef(nuevoRaiz, "REF_B"), findRef(nuevoRaiz, "REF_C")
	if not (A and B and C) then
		warn("[MarketSwap] Faltan los cubitos REF en el modelo nuevo")
		return
	end

	-- 1. orientación y escala con los cubitos REF (nominales: Blender x -> Roblox z, Blender y -> Roblox x)
	local function nominal(bx: number, by: number): Vector3
		return Vector3.new(676 + (by + 252.5) * STUDS_PER_M, 61, 789 + (bx - 68.5) * STUDS_PER_M)
	end
	local NA, NB, NC = nominal(94.53, -205), nominal(104.53, -205), nominal(94.53, -195)
	local esc = (NB - NA).Magnitude / (B.Position - A.Position).Magnitude
	if nuevoRaiz:IsA("Model") then
		if math.abs(esc - 1) > 0.002 then
			nuevoRaiz:ScaleTo(nuevoRaiz:GetScale() * esc)
		end
		nuevoRaiz:PivotTo(frame(NA, NB, NC) * frame(A.Position, B.Position, C.Position):Inverse() * nuevoRaiz:GetPivot())
	else
		warn("[MarketSwap] _EXP_SC no es un Model")
		return
	end

	-- 2. posición fina: que la caja de mallas coincida con la del edificio viejo
	local oldParts, newParts = meshParts(viejo), meshParts(nuevoRaiz)
	local omn, omx = aabb(oldParts :: { BasePart })
	local nmn, nmx = aabb(newParts :: { BasePart })
	local oc, nc = (omn + omx) / 2, (nmn + nmx) / 2
	local delta = Vector3.new(oc.X - nc.X, omn.Y - nmn.Y, oc.Z - nc.Z)
	log(
		`viejo {#oldParts} mallas tam {tostring(omx - omn)}; nuevo {#newParts} mallas tam {tostring(nmx - nmn)}; ajuste {tostring(delta)}`
	)
	nuevoRaiz:PivotTo(nuevoRaiz:GetPivot() + delta)

	-- 3. material / color / texturas copiados de las piezas viejas con el mismo nombre de material
	local plantillas: { [string]: MeshPart } = {}
	for _, p in oldParts do
		local key = string.match(p.Name, "^(.-)__") or p.Name
		if not plantillas[key] then
			plantillas[key] = p
		end
	end
	local sinPlantilla = 0
	for _, p in newParts do
		local key = string.match(p.Name, "^(.-)__") or p.Name
		local t = plantillas[key]
		p.Anchored = true
		if t then
			p.Material = t.Material
			p.MaterialVariant = t.MaterialVariant
			p.Color = t.Color
			p.Transparency = t.Transparency
			p.Reflectance = t.Reflectance
			p.CanCollide = t.CanCollide
			p.CanTouch = t.CanTouch
			p.CastShadow = t.CastShadow
			pcall(function()
				p.CollisionFidelity = t.CollisionFidelity
			end)
			for _, c in p:GetChildren() do
				if c:IsA("SurfaceAppearance") then
					c:Destroy()
				end
			end
			for _, c in t:GetChildren() do
				if c:IsA("SurfaceAppearance") then
					c:Clone().Parent = p
				end
			end
		else
			sinPlantilla += 1
			p.CanCollide = false
			p.CanTouch = false
		end
	end

	-- 4. entra el nuevo, sale el viejo
	for _, r in nuevoRaiz:GetDescendants() do
		if r:IsA("BasePart") and string.match(r.Name, "^REF_") then
			r:Destroy()
		end
	end
	local modelo = nuevoRaiz
	local interior = nuevoRaiz:FindFirstChild("Mercado_sin_estorbos")
	if interior and interior:IsA("Model") then
		interior.Parent = contenedor
		nuevoRaiz:Destroy()
		modelo = interior
	else
		nuevoRaiz.Parent = contenedor
	end
	viejo:Destroy()
	modelo.Name = "Mercado"
	log(`listo: {#newParts} mallas nuevas ({sinPlantilla} sin plantilla); edificio viejo retirado`)
end

function MarketBuildingSwapService.Start()
	if not Enabled then
		return
	end
	local ok, err = pcall(swap)
	if not ok then
		warn("[MarketSwap] Error: " .. tostring(err))
	end
end

return MarketBuildingSwapService
