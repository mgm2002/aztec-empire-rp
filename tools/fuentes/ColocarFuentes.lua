-- ColocarFuentes: borde ancho de piedra tallada para las 5 fuentes de los jardines del recinto imperial
-- (tapa la orilla dentada del agua de Terrain). Piezas de Fuentes_Borde.glb: tramo (se estira), esquina con
-- rana, pilar junto a los pasos (puentecito del kiosco y piedras de paso) y caño de serpiente con chorro.
-- 1) Importar Fuentes_Borde.glb (Inicio > Importar 3D). 2) Correr con SOLO_LISTAR = true y leer
-- ServerStorage._Informe_Claude (mide el pasto y el agua de cada fuente). 3) Correr con SOLO_LISTAR = false.
-- Re-ejecutable: rehace <Recinto_Imperial>.Fuentes_Borde. Deshacer: ACCION = "deshacer" (solo borra lo nuevo;
-- no se toca nada viejo). Si una fuente sale con "OJO", no se coloca hasta poner FORZAR = true.
local SOLO_LISTAR = true
local ACCION = "colocar"
local FORZAR = false
local DATOS = {
	FT_Canio_Jade = {tam = Vector3.new(1.43, 0.44, 0.139), centro = Vector3.new(-0.0, 3.4, -2.05)},
	FT_Canio_Losas = {tam = Vector3.new(3.6, 0.25, 3.4), centro = Vector3.new(-0.0, 3.775, 0.9)},
	FT_Canio_Piedra = {tam = Vector3.new(2.2, 2.25, 3.3), centro = Vector3.new(-0.0, 3.425, -2.05)},
	FT_Canio_Roja = {tam = Vector3.new(2.24, 0.65, 2.65), centro = Vector3.new(-0.0, 2.925, -1.925)},
	FT_Canio_Sillares = {tam = Vector3.new(3.2, 1.1, 3.0), centro = Vector3.new(-0.0, 3.1, 0.9)},
	FT_Esquina_Greca = {tam = Vector3.new(6.5, 2.0, 6.5), centro = Vector3.new(-0.5, 1.6, 0.5)},
	FT_Esquina_Jade = {tam = Vector3.new(4.859, 4.366, 4.841), centro = Vector3.new(-1.41, 3.307, 1.42)},
	FT_Esquina_Losas = {tam = Vector3.new(7.4, 0.45, 7.4), centro = Vector3.new(-0.5, 3.225, 0.5)},
	FT_Esquina_Sillares = {tam = Vector3.new(6.4, 5.5, 6.4), centro = Vector3.new(-0.5, 0.25, 0.5)},
	FT_Esquina_Talla = {tam = Vector3.new(3.685, 2.23, 3.685), centro = Vector3.new(-0.716, 4.505, 0.716)},
	FT_Pilar_Greca = {tam = Vector3.new(6.5, 2.0, 6.5), centro = Vector3.new(-0.0, 1.6, 0.5)},
	FT_Pilar_Jade = {tam = Vector3.new(0.906, 0.953, 0.16), centro = Vector3.new(-0.0, 1.6, 3.76)},
	FT_Pilar_Losas = {tam = Vector3.new(7.4, 0.45, 7.4), centro = Vector3.new(-0.0, 3.225, 0.5)},
	FT_Pilar_Piedra = {tam = Vector3.new(3.4, 1.1, 3.4), centro = Vector3.new(-0.0, 4.0, 0.5)},
	FT_Pilar_Roja = {tam = Vector3.new(2.44, 0.15, 2.44), centro = Vector3.new(-0.0, 4.275, 0.5)},
	FT_Pilar_Sillares = {tam = Vector3.new(6.4, 5.5, 6.4), centro = Vector3.new(-0.0, 0.25, 0.5)},
	FT_Pilar_Talla = {tam = Vector3.new(1.179, 1.1, 1.24), centro = Vector3.new(0.0, 5.05, 0.5)},
	FT_Tramo_Greca = {tam = Vector3.new(8.0, 4.4, 0.05), centro = Vector3.new(-0.0, -0.3, 2.775)},
	FT_Tramo_Losas = {tam = Vector3.new(8.0, 0.65, 5.6), centro = Vector3.new(-0.0, 2.225, 0.5)},
	FT_Tramo_Roja = {tam = Vector3.new(8.0, 0.1, 0.045), centro = Vector3.new(-0.0, 1.83, 2.793)},
	FT_Tramo_Sillares = {tam = Vector3.new(8.0, 4.4, 3.7), centro = Vector3.new(-0.0, -0.3, 1.25)},
}
-- medidas del modelo (Blender: x a lo largo, y hacia afuera del agua, z arriba; pasto z = 0)
local LEN, YI, YO, YCI, YCO, ZB, ZC0, ZC1 = 8, -2.3, 3.3, -0.6, 2.8, -2.5, 1.9, 2.55
local A0, A1, PH = YI - 0.4, YO + 0.4, 3.2      -- poste de esquina/pilar (y de A0 a A1), medio ancho del pilar

-- "linea" = rectángulo donde va y = 0 del borde (la cornisa vuela 2.3 hacia el agua desde ahí).
-- Jardín de las fuentes: cara interior del borde viejo (0.45). Jardín del Emperador: 1.7 afuera del hueco
-- visible (así la cornisa tapa 0.6 y el estanque angosto no se achica tanto).
-- pasos = huecos en un lado {lado, centro (X o Z del mundo), ancho}; canios = lados con caño (si no hay paso al centro)
local FUENTES = {
	{ nombre = "Estanque_Kiosco", linea = { 1352.45, 1423.55, 22.45, 104.55 },
		pasos = { { "z0", 1388, 8.4 } }, canios = { x0 = true, x1 = true, z0 = true, z1 = true } },
	{ nombre = "Estanque_Fuente", linea = { 1456.45, 1527.55, 22.45, 104.55 },
		pasos = {}, canios = { x0 = true, x1 = true, z0 = true, z1 = true } },
	{ nombre = "Emperador_Norte", linea = { 1814.3, 1830.7, 147.3, 196.7 },
		pasos = { { "x0", 172, 5 }, { "x1", 172, 5 } }, canios = { z0 = true, z1 = true } },
	{ nombre = "Emperador_Sur", linea = { 1814.3, 1830.7, 242.3, 291.7 },
		pasos = { { "x0", 267, 5 }, { "x1", 267, 5 } }, canios = { z0 = true, z1 = true } },
	{ nombre = "Emperador_Altar", linea = { 1813.33, 1831.67, 210.33, 228.67 },
		pasos = {}, canios = {} },   -- el altar ya echa agua
}
local PASTO_DEFECTO = 57.0

local SS = game:GetService("ServerStorage")
local UP = Vector3.new(0, 1, 0)
local informe = {}
local function log(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end informe[#informe + 1] = table.concat(t, " ") end
local function escribirInforme()
	local m = SS:FindFirstChild("_Informe_Claude") or Instance.new("ModuleScript")
	m.Name = "_Informe_Claude"; m.Parent = SS
	m.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]\nreturn nil"
end
local padre = workspace:FindFirstChild("Recinto_Imperial") or workspace
local viejo = padre:FindFirstChild("Fuentes_Borde")

if ACCION == "deshacer" then
	if SOLO_LISTAR then log("SOLO_LISTAR: se borraria", viejo and viejo:GetFullName() or "(no hay Fuentes_Borde)")
	elseif viejo then viejo:Destroy(); log("Deshecho: Fuentes_Borde borrado (lo viejo nunca se toco)")
	else log("No hay Fuentes_Borde: nada que deshacer") end
	escribirInforme(); return
end

local function fmt(n) return string.format("%.2f", n) end

-- 1) plantillas importadas (MeshPart con "FT_<Pieza>_<Material>" en su nombre o en el de un ancestro)
local pf = SS:FindFirstChild("Fuentes_Plantillas")
local plant, faltan, total = {}, 0, 0
for _ in pairs(DATOS) do total += 1 end
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("MeshPart") then
		local o = d
		while o and o ~= workspace do
			local clave = o.Name:match("^(FT_%a+_%a+)")
			if clave and DATOS[clave] then
				if not plant[clave] and not d:FindFirstAncestor("Fuentes_Borde") then plant[clave] = d end
				break
			end
			o = o.Parent
		end
	end
end
for nombre in pairs(DATOS) do
	if not plant[nombre] and pf then plant[nombre] = pf:FindFirstChild(nombre) end
	if not plant[nombre] then faltan += 1; log("FALTA plantilla", nombre) end
end
log("plantillas encontradas:", total - faltan, "de", total)

-- 2) medir cada fuente: pasto alrededor (rayos) y agua de Terrain (voxeles)
local excl = {}
if viejo then table.insert(excl, viejo) end
for _, p in ipairs(game:GetService("Players"):GetPlayers()) do if p.Character then table.insert(excl, p.Character) end end
local function suelo(x, z)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.IgnoreWater = true
	local lista = table.clone(excl)
	for _ = 1, 20 do
		rp.FilterDescendantsInstances = lista
		local r = workspace:Raycast(Vector3.new(x, 90, z), Vector3.new(0, -60, 0), rp)
		if not r then return nil end
		local h = r.Instance
		if h:IsA("Terrain") then return r.Position.Y, "terreno " .. r.Material.Name end
		local s = h.Size
		if h.Transparency >= 0.95 or math.max(s.X, s.Y, s.Z) > 300 or not h.CanCollide then
			table.insert(lista, h)
		else
			return r.Position.Y, h.Name
		end
	end
	return nil
end
local function medirAgua(l)
	local T = workspace.Terrain
	local reg = Region3.new(Vector3.new(l[1] - 8, 44, l[3] - 8), Vector3.new(l[2] + 8, 68, l[4] + 8)):ExpandToGrid(4)
	local mats, occ = T:ReadVoxels(reg, 4)
	local mn = reg.CFrame.Position - reg.Size / 2
	local x0, x1, z0, z1, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	local n = 0
	for ix = 1, mats.Size.X do
		for iy = 1, mats.Size.Y do
			for iz = 1, mats.Size.Z do
				if mats[ix][iy][iz] == Enum.Material.Water and occ[ix][iy][iz] > 0.05 then
					local cx, cz = mn.X + (ix - 1) * 4, mn.Z + (iz - 1) * 4
					local cy = mn.Y + (iy - 1) * 4
					x0, x1, z0, z1 = math.min(x0, cx), math.max(x1, cx + 4), math.min(z0, cz), math.max(z1, cz + 4)
					top = math.max(top, cy + occ[ix][iy][iz] * 4)
					n += 1
				end
			end
		end
	end
	if n == 0 then return nil end
	return { x0, x1, z0, z1 }, top, n
end

local function lados(l)
	local cx, cz = (l[1] + l[2]) / 2, (l[3] + l[4]) / 2
	return {
		x0 = { centro = Vector3.new(l[1], 0, cz), sale = Vector3.new(-1, 0, 0), largo = l[4] - l[3] },
		x1 = { centro = Vector3.new(l[2], 0, cz), sale = Vector3.new(1, 0, 0), largo = l[4] - l[3] },
		z0 = { centro = Vector3.new(cx, 0, l[3]), sale = Vector3.new(0, 0, -1), largo = l[2] - l[1] },
		z1 = { centro = Vector3.new(cx, 0, l[4]), sale = Vector3.new(0, 0, 1), largo = l[2] - l[1] },
	}
end

local plan = {}
for _, f in ipairs(FUENTES) do
	local l = f.linea
	local alturas, desc = {}, {}
	for nombre, s in pairs(lados(l)) do
		local p = s.centro + s.sale * (A1 + 3)
		for _, d in ipairs({ -0.25, 0.25 }) do
			local along = s.sale:Cross(UP)
			local q = p + along * (s.largo * d)
			local y, que = suelo(q.X, q.Z)
			if y then table.insert(alturas, y); table.insert(desc, nombre .. "=" .. fmt(y) .. " (" .. que .. ")") end
		end
	end
	table.sort(alturas)
	local pasto = #alturas > 0 and alturas[math.max(1, math.ceil(#alturas / 2))] or PASTO_DEFECTO
	local agua, top, n = medirAgua(l)
	local base = pasto
	local ojo = {}
	log(string.format("%s: linea X %s..%s Z %s..%s", f.nombre, fmt(l[1]), fmt(l[2]), fmt(l[3]), fmt(l[4])))
	log("   pasto:", #alturas > 0 and table.concat(desc, ", ") or "SIN medir (uso " .. PASTO_DEFECTO .. ")", "-> base", fmt(pasto))
	if agua then
		log(string.format("   agua de Terrain: X %s..%s Z %s..%s (celdas de 4), superficie Y %s, %d voxeles", fmt(agua[1]), fmt(agua[2]), fmt(agua[3]), fmt(agua[4]), fmt(top), n))
		if top + 0.25 > base + ZC0 then
			base = top + 0.25 - ZC0
			log("   la cornisa quedaria baja: base subida a", fmt(base), "(+" .. fmt(base - pasto) .. " sobre el pasto)")
		end
		-- el agua no debe salir afuera del cuerpo del borde ni quedar muy lejos de la linea
		local d = { l[1] - agua[1], agua[2] - l[2], l[3] - agua[3], agua[4] - l[4] }
		for i, nom in ipairs({ "x0", "x1", "z0", "z1" }) do
			if d[i] > YCO + 0.5 then table.insert(ojo, nom .. ": el agua sale " .. fmt(d[i]) .. " afuera de la linea") end
			if d[i] < -6 then table.insert(ojo, nom .. ": el agua queda " .. fmt(-d[i]) .. " adentro de la linea") end
		end
	else
		log("   SIN agua de Terrain en la zona")
	end
	if base - pasto > 2 then table.insert(ojo, "el borde quedaria " .. fmt(base - pasto) .. " sobre el pasto") end
	for _, o in ipairs(ojo) do log("   OJO:", o) end
	table.insert(plan, { f = f, base = base, ojo = #ojo > 0 })
end

-- 3) piezas de cada fuente (marcos en el mundo)
local function marcoLado(s, base, xm)
	local along = s.sale:Cross(UP)
	local p = Vector3.new(s.centro.X, base, s.centro.Z) + along * xm
	return CFrame.fromMatrix(p, UP:Cross(s.sale), UP)    -- X local = -a lo largo, Z local = hacia afuera
end
local function marcoEsquina(x, z, sx, sz, base)
	local a, b = Vector3.new(sx, 0, 0), Vector3.new(0, 0, sz)
	if sz ~= -sx then a, b = b, a end                   -- que (-a) x arriba = b
	return CFrame.fromMatrix(Vector3.new(x, base, z), -a, UP, b)
end
local function piezas(pl)
	local f, base, out = pl.f, pl.base, {}
	local l = f.linea
	for nombre, s in pairs(lados(l)) do
		local along = s.sale:Cross(UP)
		local cortes, huecos = { -s.largo / 2, s.largo / 2 }, {}
		for _, p in ipairs(f.pasos) do
			if p[1] == nombre then
				local w = Vector3.new(nombre:sub(1, 1) == "z" and p[2] or s.centro.X, 0, nombre:sub(1, 1) == "x" and p[2] or s.centro.Z)
				local xm = (w - s.centro):Dot(along)
				local e = p[3] / 2 + PH
				table.insert(cortes, xm - e); table.insert(cortes, xm + e)
				table.insert(huecos, { xm - e, xm + e })
				table.insert(out, { "FT_Pilar", marcoLado(s, base, xm - e), 1 })
				table.insert(out, { "FT_Pilar", marcoLado(s, base, xm + e), 1 })
			end
		end
		table.sort(cortes)
		for i = 1, #cortes - 1 do
			local a, b = cortes[i], cortes[i + 1]
			local mid, dentro = (a + b) / 2, false
			for _, h in ipairs(huecos) do if mid > h[1] and mid < h[2] then dentro = true end end
			if not dentro and b - a > 0.5 then
				local n = math.max(1, math.ceil((b - a) / LEN)); local k = (b - a) / n
				for j = 1, n do table.insert(out, { "FT_Tramo", marcoLado(s, base, a + (j - 0.5) * k), k / LEN }) end
			end
		end
		if f.canios[nombre] then
			local libre = true
			for _, h in ipairs(huecos) do if h[1] < 3 and h[2] > -3 then libre = false end end
			if libre then table.insert(out, { "FT_Canio", marcoLado(s, base, 0), 1 }) end
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			table.insert(out, { "FT_Esquina", marcoEsquina(sx < 0 and l[1] or l[2], sz < 0 and l[3] or l[4], sx, sz, base), 1 })
		end
	end
	return out
end

-- 4) estorbos donde van esquinas, pilares y caños (solo informe)
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = excl
local function L(x, y, z) return Vector3.new(-x, z, y) end
for _, pl in ipairs(plan) do
	local cuenta = {}
	for _, pz in ipairs(piezas(pl)) do
		cuenta[pz[1]] = (cuenta[pz[1]] or 0) + 1
		if pz[1] ~= "FT_Tramo" then
			local cf = pz[2] * CFrame.new(L(pz[1] == "FT_Esquina" and 0.5 or 0, 1.5, 3.2))
			local nombres = {}
			for _, h in ipairs(workspace:GetPartBoundsInBox(cf, Vector3.new(4, 2.5, 4), op)) do
				local s = h.Size
				if h.Transparency < 0.95 and math.max(s.X, s.Y, s.Z) < 300 and not h.Name:match("^Pared_") and not h.Name:match("Agua") then
					table.insert(nombres, h:GetFullName())
				end
				if #nombres >= 3 then break end
			end
			if #nombres > 0 then log(string.format("   %s %s (%.0f, %.0f): estorbo %s", pl.f.nombre, pz[1], cf.Position.X, cf.Position.Z, table.concat(nombres, " | "))) end
		end
	end
	log(string.format("   %s: %d tramos, %d esquinas, %d pilares, %d canios", pl.f.nombre, cuenta.FT_Tramo or 0, cuenta.FT_Esquina or 0, cuenta.FT_Pilar or 0, cuenta.FT_Canio or 0))
end
if SOLO_LISTAR or faltan > 0 then
	log(faltan > 0 and "Faltan plantillas: importa Fuentes_Borde.glb" or "SOLO_LISTAR: no se cambio nada")
	escribirInforme(); return
end

-- 5) plantillas a ServerStorage con su tamano real (el importador las trae a 0.28)
pf = pf or Instance.new("Folder"); pf.Name = "Fuentes_Plantillas"; pf.Parent = SS
local importados = {}
for nombre, m in pairs(plant) do
	if not m:IsDescendantOf(pf) then
		local mod = m:FindFirstAncestorWhichIsA("Model"); if mod then importados[mod] = true end
		local vieja = pf:FindFirstChild(nombre); if vieja then vieja:Destroy() end
		m.Name = nombre; m.Anchored = true; m.Size = DATOS[nombre].tam
		m.CanCollide = false; m.CanTouch = false; m.CanQuery = false
		m.RenderFidelity = Enum.RenderFidelity.Automatic
		m.Parent = pf; plant[nombre] = m
	end
end
for mod in pairs(importados) do
	if mod.Parent and not mod:FindFirstChildWhichIsA("BasePart", true) then mod:Destroy() end
end

-- 6) bordes nuevos + colisiones invisibles + chorros
if viejo then viejo:Destroy() end
local raiz = Instance.new("Folder"); raiz.Name = "Fuentes_Borde"
local function col(carpeta, cf, x0, x1, y0, y1, z0, z1, nombre)
	local p = Instance.new("Part"); p.Name = nombre; p.Anchored = true; p.Transparency = 1
	p.CanTouch = false; p.CastShadow = false
	p.Size = Vector3.new(x1 - x0, z1 - z0, y1 - y0)
	p.CFrame = cf * CFrame.new(L((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	p.Parent = carpeta
end
local function chorro(parte, pos, dir)
	local a = Instance.new("Attachment"); a.Name = "Chorro"; a.Parent = parte
	a.WorldCFrame = CFrame.lookAt(pos, pos + dir)
	local e = Instance.new("ParticleEmitter"); e.Name = "Agua"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(214, 236, 240), Color3.fromRGB(170, 210, 220))
	e.LightEmission = 0.15; e.LightInfluence = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.55) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(3.7, 4); e.SpreadAngle = Vector2.new(5, 5)
	e.Acceleration = Vector3.new(0, -22, 0); e.Lifetime = NumberRange.new(0.4, 0.48)
	e.Rate = 45; e.EmissionDirection = Enum.NormalId.Front; e.Drag = 0.3
	e.Parent = a
end
local cuantos, tris = 0, 0
for _, pl in ipairs(plan) do
	if pl.ojo and not FORZAR then
		log("NO colocada", pl.f.nombre, "(tiene OJO; revisa y pon FORZAR = true)")
	else
		local mod = Instance.new("Model"); mod.Name = pl.f.nombre
		local cols = Instance.new("Folder"); cols.Name = "Colisiones"; cols.Parent = mod
		for _, pz in ipairs(piezas(pl)) do
			local tipo, cf, k = pz[1], pz[2], pz[3]
			local boca
			for nombre, t in pairs(plant) do
				if nombre:sub(1, #tipo + 1) == tipo .. "_" then
					local d = DATOS[nombre]
					local c = t:Clone(); c.Anchored = true
					c.Size = Vector3.new(d.tam.X * k, d.tam.Y, d.tam.Z)
					c.CFrame = cf * CFrame.new(d.centro.X * k, d.centro.Y, d.centro.Z) * t.CFrame.Rotation
					c.CanCollide = false; c.CanTouch = false; c.CanQuery = false
					c.Parent = mod
					if nombre == "FT_Canio_Piedra" then boca = c end
				end
			end
			if tipo == "FT_Tramo" then
				local h = LEN * k / 2
				col(cols, cf, -h, h, YCI, YCO + 0.3, ZB, ZC0, "Cuerpo")
				col(cols, cf, -h, h, YI, YO, ZC0, ZC1, "Cornisa")
			elseif tipo == "FT_Esquina" or tipo == "FT_Pilar" then
				local x0, x1 = tipo == "FT_Esquina" and A0 or -PH, tipo == "FT_Esquina" and A1 or PH
				col(cols, cf, x0, x1, A0, A1, ZB, 3.45, "Poste")
				local cx, cy = (x0 + x1) / 2, (A0 + A1) / 2
				col(cols, cf, cx - 1.5, cx + 1.5, cy - 1.5, cy + 1.5, 3.45, tipo == "FT_Esquina" and 5.3 or 4.55, "Remate")
			elseif tipo == "FT_Canio" then
				col(cols, cf, -1.8, 1.8, -0.8, 2.6, ZC1, ZC1 + 1.35, "Bloque")
				col(cols, cf, -1.1, 1.1, -3.7, -0.5, ZC1 - 0.25, ZC1 + 1.35, "Cabeza")
				if boca then
					chorro(boca, (cf * CFrame.new(L(0, -3.35, ZC1 + 0.15))).Position, cf:VectorToWorldSpace(L(0, -1, -0.3)).Unit)
				end
			end
		end
		for _, d in ipairs(mod:GetDescendants()) do if d:IsA("MeshPart") then tris += 1 end end
		mod:SetAttribute("Base", pl.base)
		mod.Parent = raiz
		cuantos += 1
	end
end
raiz.Parent = padre
log("COLOCADAS:", cuantos, "de", #plan, "fuentes en", raiz:GetFullName(), "(" .. tris .. " MeshParts); plantillas en ServerStorage.Fuentes_Plantillas")
escribirInforme()
