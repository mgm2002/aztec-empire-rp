-- ColocarPuentes: cambia los 17 puentes de las calzadas (Parts del generador de terreno) por el "puente de vigas".
-- 1) Max importa Puentes_Calzadas.glb (Inicio > Importar 3D). 2) Correr con SOLO_LISTAR = true y leer
-- ServerStorage._Informe_Claude. 3) Correr con SOLO_LISTAR = false. Re-ejecutable: rehace Workspace.Puentes_Calzadas.
-- Deshacer: ACCION = "deshacer" (regresa los puentes viejos desde ServerStorage._Respaldo_Puentes).
local SOLO_LISTAR = true
local ACCION = "colocar"
local DATOS = {
	PB28_Cuerda = {tam = Vector3.new(83.72, 0.2, 31.82), centro = Vector3.new(-0.0, 13.15, 0.0)},
	PB28_Losas = {tam = Vector3.new(95.8, 2.8, 46.8), centro = Vector3.new(-0.0, 8.9, 0.0)},
	PB28_Ocre = {tam = Vector3.new(90.8, 2.1, 42.0), centro = Vector3.new(-0.0, 18.05, 0.0)},
	PB28_Papel = {tam = Vector3.new(89.2, 3.15, 40.48), centro = Vector3.new(-0.0, 22.275, 0.0)},
	PB28_Pluma = {tam = Vector3.new(89.0, 0.9, 40.4), centro = Vector3.new(-0.0, 20.25, 0.0)},
	PB28_Roja = {tam = Vector3.new(95.9, 16.12, 46.9), centro = Vector3.new(-0.0, 15.64, 0.0)},
	PB28_Sillares = {tam = Vector3.new(95.0, 13.7, 46.0), centro = Vector3.new(-0.0, 3.85, 0.0)},
	PB28_Tablon = {tam = Vector3.new(90.4, 10.7, 41.6), centro = Vector3.new(-0.0, 13.45, 0.0)},
	PB28_Tablones = {tam = Vector3.new(85.557, 0.405, 31.92), centro = Vector3.new(-0.001, 10.123, 0.0)},
	PB28_Tronco = {tam = Vector3.new(89.384, 15.331, 40.584), centro = Vector3.new(-0.0, 16.434, 0.0)},
	PB28_Turquesa = {tam = Vector3.new(90.46, 5.4, 41.66), centro = Vector3.new(-0.0, 20.1, 0.0)},
	PB40_Cuerda = {tam = Vector3.new(83.72, 0.2, 43.82), centro = Vector3.new(-0.0, 13.15, 0.0)},
	PB40_Losas = {tam = Vector3.new(95.8, 2.8, 58.8), centro = Vector3.new(-0.0, 8.9, 0.0)},
	PB40_Ocre = {tam = Vector3.new(90.8, 2.1, 54.0), centro = Vector3.new(-0.0, 18.05, 0.0)},
	PB40_Papel = {tam = Vector3.new(89.2, 3.15, 52.48), centro = Vector3.new(-0.0, 22.275, 0.0)},
	PB40_Pluma = {tam = Vector3.new(89.0, 0.9, 52.4), centro = Vector3.new(-0.0, 20.25, 0.0)},
	PB40_Roja = {tam = Vector3.new(95.9, 16.12, 58.9), centro = Vector3.new(-0.0, 15.64, 0.0)},
	PB40_Sillares = {tam = Vector3.new(95.0, 13.7, 58.0), centro = Vector3.new(-0.0, 3.85, 0.0)},
	PB40_Tablon = {tam = Vector3.new(90.4, 10.95, 53.6), centro = Vector3.new(-0.0, 13.325, 0.0)},
	PB40_Tablones = {tam = Vector3.new(85.578, 0.402, 43.92), centro = Vector3.new(-0.011, 10.125, 0.0)},
	PB40_Tronco = {tam = Vector3.new(89.384, 26.107, 52.584), centro = Vector3.new(-0.0, 11.046, 0.0)},
	PB40_Turquesa = {tam = Vector3.new(90.46, 5.4, 53.66), centro = Vector3.new(-0.0, 20.1, 0.0)},
	PB44_Cuerda = {tam = Vector3.new(83.72, 0.2, 47.82), centro = Vector3.new(-0.0, 13.15, 0.0)},
	PB44_Losas = {tam = Vector3.new(95.8, 2.8, 62.8), centro = Vector3.new(-0.0, 8.9, 0.0)},
	PB44_Ocre = {tam = Vector3.new(90.8, 2.1, 58.0), centro = Vector3.new(-0.0, 18.05, 0.0)},
	PB44_Papel = {tam = Vector3.new(89.2, 3.15, 56.48), centro = Vector3.new(-0.0, 22.275, 0.0)},
	PB44_Pluma = {tam = Vector3.new(89.0, 0.9, 56.4), centro = Vector3.new(-0.0, 20.25, 0.0)},
	PB44_Roja = {tam = Vector3.new(95.9, 16.12, 62.9), centro = Vector3.new(-0.0, 15.64, 0.0)},
	PB44_Sillares = {tam = Vector3.new(95.0, 13.7, 62.0), centro = Vector3.new(-0.0, 3.85, 0.0)},
	PB44_Tablon = {tam = Vector3.new(90.4, 10.95, 57.6), centro = Vector3.new(-0.0, 13.325, 0.0)},
	PB44_Tablones = {tam = Vector3.new(85.578, 0.403, 47.92), centro = Vector3.new(-0.011, 10.126, 0.0)},
	PB44_Tronco = {tam = Vector3.new(89.384, 26.107, 56.584), centro = Vector3.new(-0.0, 11.046, 0.0)},
	PB44_Turquesa = {tam = Vector3.new(90.46, 5.4, 57.66), centro = Vector3.new(-0.0, 20.1, 0.0)},
	PB72_Cuerda = {tam = Vector3.new(83.72, 0.2, 75.82), centro = Vector3.new(-0.0, 13.15, 0.0)},
	PB72_Losas = {tam = Vector3.new(95.8, 2.8, 90.8), centro = Vector3.new(-0.0, 8.9, 0.0)},
	PB72_Ocre = {tam = Vector3.new(90.8, 2.1, 86.0), centro = Vector3.new(-0.0, 18.05, 0.0)},
	PB72_Papel = {tam = Vector3.new(89.2, 3.15, 84.48), centro = Vector3.new(-0.0, 22.275, 0.0)},
	PB72_Pluma = {tam = Vector3.new(89.0, 0.9, 84.4), centro = Vector3.new(-0.0, 20.25, 0.0)},
	PB72_Roja = {tam = Vector3.new(95.9, 16.12, 90.9), centro = Vector3.new(-0.0, 15.64, 0.0)},
	PB72_Sillares = {tam = Vector3.new(95.0, 13.7, 90.0), centro = Vector3.new(-0.0, 3.85, 0.0)},
	PB72_Tablon = {tam = Vector3.new(90.4, 10.95, 85.6), centro = Vector3.new(-0.0, 13.325, 0.0)},
	PB72_Tablones = {tam = Vector3.new(85.578, 0.406, 75.92), centro = Vector3.new(-0.011, 10.127, 0.0)},
	PB72_Tronco = {tam = Vector3.new(89.384, 26.107, 84.584), centro = Vector3.new(-0.0, 11.046, 0.0)},
	PB72_Turquesa = {tam = Vector3.new(90.46, 5.4, 85.66), centro = Vector3.new(-0.0, 20.1, 0.0)},
	PB84_Cuerda = {tam = Vector3.new(83.72, 0.2, 87.82), centro = Vector3.new(-0.0, 13.15, 0.0)},
	PB84_Losas = {tam = Vector3.new(95.8, 2.8, 102.8), centro = Vector3.new(-0.0, 8.9, 0.0)},
	PB84_Ocre = {tam = Vector3.new(90.8, 2.1, 98.0), centro = Vector3.new(-0.0, 18.05, 0.0)},
	PB84_Papel = {tam = Vector3.new(89.2, 3.15, 96.48), centro = Vector3.new(-0.0, 22.275, 0.0)},
	PB84_Pluma = {tam = Vector3.new(89.0, 0.9, 96.4), centro = Vector3.new(-0.0, 20.25, 0.0)},
	PB84_Roja = {tam = Vector3.new(95.9, 16.12, 102.9), centro = Vector3.new(-0.0, 15.64, 0.0)},
	PB84_Sillares = {tam = Vector3.new(95.0, 13.7, 102.0), centro = Vector3.new(-0.0, 3.85, 0.0)},
	PB84_Tablon = {tam = Vector3.new(90.4, 10.95, 97.6), centro = Vector3.new(-0.0, 13.325, 0.0)},
	PB84_Tablones = {tam = Vector3.new(85.578, 0.406, 87.92), centro = Vector3.new(-0.011, 10.127, 0.0)},
	PB84_Tronco = {tam = Vector3.new(89.384, 26.107, 96.584), centro = Vector3.new(-0.0, 11.046, 0.0)},
	PB84_Turquesa = {tam = Vector3.new(90.46, 5.4, 97.66), centro = Vector3.new(-0.0, 20.1, 0.0)},
}
local TAMANOS = {28, 40, 44, 72, 84}             -- claro de agua de cada modelo (largo del tablero viejo - 4)
-- medidas del modelo (studs, coordenadas de Blender: x de lado, y a lo largo, z arriba; agua z = 0)
local W, HW, CALZ, TAB, TT, RL, RAMPA, RH = 84, 42, 8, 10.3, 0.35, 0.6, 6, 3.3
local ZLB = TAB - TT - 2 * RL
local SS = game:GetService("ServerStorage")
local informe = {}
local function log(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end informe[#informe + 1] = table.concat(t, " ") end
local function escribirInforme()
	local m = SS:FindFirstChild("_Informe_Claude") or Instance.new("ModuleScript")
	m.Name = "_Informe_Claude"; m.Parent = SS
	m.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]\nreturn nil"
end
local resp = SS:FindFirstChild("_Respaldo_Puentes")
local det = workspace:FindFirstChild("TenochtitlanDetalles")
local carpeta = det and det:FindFirstChild("Puentes")

if ACCION == "deshacer" then
	local nuevo = workspace:FindFirstChild("Puentes_Calzadas")
	if not resp then log("No hay ServerStorage._Respaldo_Puentes: nada que deshacer"); escribirInforme(); return end
	if SOLO_LISTAR then log("SOLO_LISTAR: se regresarian", #resp:GetChildren(), "puentes viejos"); escribirInforme(); return end
	if not carpeta then
		carpeta = Instance.new("Model"); carpeta.Name = "Puentes"; carpeta.Parent = det or workspace
	end
	for _, p in ipairs(resp:GetChildren()) do p.Parent = carpeta end
	resp:Destroy()
	if nuevo then nuevo:Destroy() end
	log("Deshecho: puentes viejos regresados a", carpeta:GetFullName()); escribirInforme(); return
end

-- 1) puentes viejos (en Workspace o ya respaldados)
local viejos = {}
local fuente = (resp and #resp:GetChildren() > 0) and resp or carpeta
if not fuente then log("NO encontre TenochtitlanDetalles.Puentes ni el respaldo"); escribirInforme(); return end
for _, m in ipairs(fuente:GetChildren()) do
	if m:IsA("Model") then
		local deck, alongZ = m.PrimaryPart, nil
		if not deck then
			for _, p in ipairs(m:GetChildren()) do
				if p:IsA("Part") and math.abs(p.Size.Y - 1.2) < 0.05 and (not deck or p.Size.Magnitude > deck.Size.Magnitude) then deck = p end
			end
		end
		for _, p in ipairs(m:GetChildren()) do       -- barandal viejo: 1 x 3 x largo
			if p:IsA("Part") and math.abs(p.Size.Y - 3) < 0.05 then alongZ = math.abs(p.Size.X - 1) < 0.05 end
		end
		if deck then
			if alongZ == nil then alongZ = math.abs(deck.Position.X - 1218) < 2 end
			local largo = alongZ and deck.Size.Z or deck.Size.X
			local G = largo - 4
			local mejor = TAMANOS[1]
			for _, g in ipairs(TAMANOS) do if math.abs(g - G) < math.abs(mejor - G) then mejor = g end end
			local top = deck.Position.Y + deck.Size.Y / 2
			table.insert(viejos, {m = m, G = mejor, Greal = G, alongZ = alongZ,
				origen = Vector3.new(deck.Position.X, top - TAB, deck.Position.Z)})
		end
	end
end
table.sort(viejos, function(a, b) return a.origen.X + a.origen.Z * 0.001 < b.origen.X + b.origen.Z * 0.001 end)
log("puentes viejos:", #viejos, "en", fuente:GetFullName())
for _, v in ipairs(viejos) do
	log(string.format("  (%.0f, %.1f, %.0f) %s claro %.0f -> modelo %d%s", v.origen.X, v.origen.Y, v.origen.Z, v.alongZ and "norte-sur" or "este-oeste",
		v.Greal, v.G, math.abs(v.Greal - v.G) > 1 and "  OJO: claro distinto" or ""))
end

-- 2) plantillas importadas (MeshPart con "PB<claro>_<Material>" en su nombre o en el de un ancestro)
local pf = SS:FindFirstChild("Puentes_Plantillas")
local plant, faltan = {}, 0
for _, d in ipairs(workspace:GetDescendants()) do       -- una sola pasada
	if d:IsA("MeshPart") then
		local o = d
		while o and o ~= workspace do
			local clave = o.Name:match("^(PB%d+_%a+)")
			if clave and DATOS[clave] then
				if not plant[clave] and not d:FindFirstAncestor("Puentes_Calzadas") then plant[clave] = d end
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
log("plantillas encontradas:", 55 - faltan, "de 55")

-- 3) estorbos junto a los bastiones (fuera de la calzada)
local function L(x, y, z) return Vector3.new(-x, z, y) end
local function F(v) return CFrame.new(v.origen) * CFrame.Angles(0, v.alongZ and 0 or math.pi / 2, 0) end
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
local excl = {}
for _, v in ipairs(viejos) do table.insert(excl, v.m) end
local nuevoViejo = workspace:FindFirstChild("Puentes_Calzadas"); if nuevoViejo then table.insert(excl, nuevoViejo) end
op.FilterDescendantsInstances = excl
for _, v in ipairs(viejos) do
	local E = v.G / 2
	for _, s in ipairs({-1, 1}) do
		for _, sx in ipairs({-1, 1}) do
			local c = F(v) * CFrame.new(L(sx * (HW + 2.5), s * (E + 4), CALZ + 6))
			local hits = workspace:GetPartBoundsInBox(c, Vector3.new(6, 12, 10), op)
			local nombres = {}
			for _, h in ipairs(hits) do
				if h.Transparency < 1 and not h:IsA("Terrain") then table.insert(nombres, h:GetFullName()) end
				if #nombres >= 3 then break end
			end
			if #nombres > 0 then log(string.format("  estorbo junto al bastion (%.0f, %.0f): %s", c.Position.X, c.Position.Z, table.concat(nombres, " | "))) end
		end
	end
end
if SOLO_LISTAR or faltan > 0 then
	log(faltan > 0 and "Faltan plantillas: importa Puentes_Calzadas.glb" or "SOLO_LISTAR: no se cambio nada")
	escribirInforme(); return
end

-- 4) plantillas a ServerStorage con su tamano real (el importador las trae a 0.28)
pf = pf or Instance.new("Folder"); pf.Name = "Puentes_Plantillas"; pf.Parent = SS
local importados = {}
for nombre, m in pairs(plant) do
	if not m:IsDescendantOf(pf) then
		local mod = m:FindFirstAncestorWhichIsA("Model"); if mod then importados[mod] = true end
		local vieja = pf:FindFirstChild(nombre); if vieja then vieja:Destroy() end
		m.Name = nombre; m.Anchored = true; m.Size = DATOS[nombre].tam
		m.CanCollide = false; m.CanTouch = false; m.CanQuery = false
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		m.RenderFidelity = Enum.RenderFidelity.Automatic
		m.Parent = pf; plant[nombre] = m
	end
end
for mod in pairs(importados) do
	if mod.Parent and not mod:FindFirstChildWhichIsA("BasePart", true) then mod:Destroy() end
end

-- 5) respaldo de los puentes viejos
if not resp then resp = Instance.new("Folder"); resp.Name = "_Respaldo_Puentes"; resp.Parent = SS end
for _, v in ipairs(viejos) do v.m.Parent = resp end

-- 6) puentes nuevos + colisiones invisibles
if nuevoViejo then nuevoViejo:Destroy() end
local raiz = Instance.new("Folder"); raiz.Name = "Puentes_Calzadas"
local function col(modelo, cf, x0, x1, y0, y1, z0, z1, nombre)
	local p = Instance.new("Part"); p.Name = nombre or "Colision"; p.Anchored = true; p.Transparency = 1
	p.CanTouch = false; p.CastShadow = false
	p.Size = Vector3.new(x1 - x0, z1 - z0, y1 - y0)
	p.CFrame = cf * CFrame.new(L((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	p.Parent = modelo
end
local tris = 0
for i, v in ipairs(viejos) do
	local G, E = v.G, v.G / 2
	local L2 = E + 2
	local cf = F(v)
	local mod = Instance.new("Model"); mod.Name = string.format("Puente_%02d_G%d", i, G)
	mod:SetAttribute("Claro", G)
	for nombre, t in pairs(plant) do
		if nombre:match("^PB" .. G .. "_") then
			local c = t:Clone(); c.Anchored = true
			c.CFrame = cf * CFrame.new(DATOS[nombre].centro) * t.CFrame.Rotation
			c.Parent = mod
		end
	end
	local cols = Instance.new("Folder"); cols.Name = "Colisiones"; cols.Parent = mod
	col(cols, cf, -HW, HW, -L2, L2, TAB - 1.2, TAB, "Tablero")
	for _, sx in ipairs({-1, 1}) do col(cols, cf, sx * (HW - 0.45) - 0.3, sx * (HW - 0.45) + 0.3, -L2, L2, TAB, TAB + RH, "Barandal") end
	for _, s in ipairs({-1, 1}) do
		local y0, y1 = math.min(s * (E - 0.3), s * (E + 3)), math.max(s * (E - 0.3), s * (E + 3))
		col(cols, cf, -HW + 0.5, HW - 0.5, y0, y1, -3, CALZ, "Estribo")
		-- rampa: cuna de la calzada (z 8) al tablero (z 10.3)
		local w = Instance.new("WedgePart"); w.Name = "Rampa"; w.Anchored = true; w.Transparency = 1; w.CanTouch = false; w.CastShadow = false
		w.Size = Vector3.new(W, TAB - CALZ, RAMPA)
		local rc = (cf * CFrame.new(L(0, s * (L2 + RAMPA / 2), CALZ + (TAB - CALZ) / 2))).Position
		local haciaTablero = cf:VectorToWorldSpace(L(0, -s, 0))
		w.CFrame = CFrame.lookAt(rc, rc - haciaTablero)      -- la cara alta de la cuna queda en +Z
		w.Parent = cols
		for _, sx in ipairs({-1, 1}) do
			local xa, xb = math.min(sx * (HW - 0.5), sx * (HW + 5.5)), math.max(sx * (HW - 0.5), sx * (HW + 5.5))
			local ya, yb = math.min(s * (E - 1), s * (E + 9)), math.max(s * (E - 1), s * (E + 9))
			col(cols, cf, xa, xb, ya, yb, -3, CALZ + 0.1, "Bastion")
			local x, y = sx * (HW + 2.6), s * (E + 6.2)
			col(cols, cf, x - 1.3, x + 1.3, y - 1.3, y + 1.3, CALZ + 0.1, CALZ + 1.3, "Poste_Dado")
			col(cols, cf, x - 0.6, x + 0.6, y - 0.6, y + 0.6, CALZ + 1.3, CALZ + 11.1, "Poste")
			local yb2 = s * (E + 2.2)
			col(cols, cf, x - 1.1, x + 1.1, yb2 - 1.1, yb2 + 1.1, CALZ + 0.1, CALZ + 2.7, "Brasero")
		end
	end
	local nb = math.max(0, math.ceil(G / 30) - 1)
	for k = 1, nb do
		local y = -G / 2 + G * k / (nb + 1)
		col(cols, cf, -HW, HW, y - 0.6, y + 0.6, -2, ZLB, "Pilotes")
	end
	for _, p in ipairs(mod:GetDescendants()) do
		if p:IsA("MeshPart") then p.CanCollide = false; p.CanTouch = false; p.CanQuery = false end
	end
	mod.Parent = raiz
end
raiz.Parent = workspace
log("COLOCADOS:", #viejos, "puentes en Workspace.Puentes_Calzadas; viejos en ServerStorage._Respaldo_Puentes; plantillas en ServerStorage.Puentes_Plantillas")
escribirInforme()
