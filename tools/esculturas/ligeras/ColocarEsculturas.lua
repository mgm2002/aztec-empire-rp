-- ColocarEsculturas: pone las 19 esculturas ligeras en los 36 marcadores rosas (Workspace.Marcadores_Esculturas).
-- 1) Max importa Esculturas_Ligeras.glb (Archivo > Importar 3D). 2) Correr con SOLO_LISTAR = true y leer el informe
-- (ServerStorage._Informe_Claude). 3) Correr con SOLO_LISTAR = false. Se puede volver a correr: rehace Workspace.Esculturas.
local DATOS = {
	Brasero_Mono = {tam = Vector3.new(5.366, 5.251, 5.765), centro = Vector3.new(0.018, 2.625, -0.154)},
	Cabeza_Aguila = {tam = Vector3.new(5.611, 5.958, 11.03), centro = Vector3.new(0.019, 2.979, -0.015)},
	Cabeza_Jaguar = {tam = Vector3.new(5.4, 5.641, 7.57), centro = Vector3.new(0.0, 2.82, 0.084)},
	Cabeza_Serpiente_Emplumada = {tam = Vector3.new(11.367, 8.152, 9.821), centro = Vector3.new(-0.0, 4.072, -1.068)},
	Cabeza_Serpiente_Huitzilopochtli = {tam = Vector3.new(7.165, 6.707, 12.592), centro = Vector3.new(-0.005, 3.326, -2.046)},
	Cabeza_Serpiente_Tlaloc = {tam = Vector3.new(7.165, 6.707, 12.592), centro = Vector3.new(-0.005, 3.326, -2.046)},
	Chac_Mool = {tam = Vector3.new(3.14, 4.433, 4.974), centro = Vector3.new(-0.0, 2.216, 0.753)},
	Coyolxauhqui = {tam = Vector3.new(10.4, 10.4, 1.52), centro = Vector3.new(-0.0, 5.2, -0.31)},
	Guerrero_Aguila = {tam = Vector3.new(3.24, 5.65, 3.1), centro = Vector3.new(-0.0, 2.825, -0.03)},
	Idolo_Ehecatl = {tam = Vector3.new(3.44, 9.0, 2.935), centro = Vector3.new(-0.0, 4.5, -0.098)},
	Idolo_Huitzilopochtli = {tam = Vector3.new(4.852, 9.35, 4.045), centro = Vector3.new(0.199, 4.675, -0.603)},
	Idolo_Tlaloc = {tam = Vector3.new(4.346, 9.25, 3.49), centro = Vector3.new(-0.0, 4.625, -0.325)},
	Jaguar_Monumental = {tam = Vector3.new(5.3, 6.033, 9.928), centro = Vector3.new(-0.0, 3.016, 0.086)},
	Medallon_Solar = {tam = Vector3.new(7.962, 7.954, 1.944), centro = Vector3.new(0.002, 4.194, -0.372)},
	Medallon_Tlaloc = {tam = Vector3.new(8.111, 8.086, 1.592), centro = Vector3.new(-0.034, 4.174, -0.196)},
	Portada_Serpiente = {tam = Vector3.new(22.0, 23.19, 11.741), centro = Vector3.new(-0.0, 11.452, -2.871)},
	Portaestandarte = {tam = Vector3.new(2.77, 6.55, 2.04), centro = Vector3.new(-0.165, 3.275, 0.0)},
	Quetzalcoatl_Enroscado = {tam = Vector3.new(5.599, 5.859, 6.881), centro = Vector3.new(0.002, 2.929, -0.669)},
	Vasija_Tlaloc = {tam = Vector3.new(4.2, 4.423, 4.165), centro = Vector3.new(-0.0, 2.21, -0.008)},
}
local SOLO_LISTAR = true
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local informe = {}
local function log(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end informe[#informe + 1] = table.concat(t, " ") end
local function escribirInforme()
	local m = SS:FindFirstChild("_Informe_Claude") or Instance.new("ModuleScript")
	m.Name = "_Informe_Claude"; m.Parent = SS
	m.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]\nreturn nil"
end

local marc = workspace:FindFirstChild("Marcadores_Esculturas")
if not marc then log("NO existe Workspace.Marcadores_Esculturas"); escribirInforme(); return end
local lista = {}
for _, p in ipairs(marc:GetDescendants()) do if p:IsA("BasePart") then table.insert(lista, p) end end
table.sort(lista, function(a, b) return a.Name < b.Name end)
log("marcadores:", #lista)

-- linea norte-sur del Templo Mayor: promedio Z de las cabezas de serpiente (Z bajo = norte = Tlaloc)
local zs, nz = 0, 0
for _, p in ipairs(lista) do
	local n = p.Name
	if n:match("^Marca_cabeza_serpiente_plat_sup") or n:match("^Marca_cabeza_serpiente_cen") or n:match("^Marca_cabeza_serpiente_ext") then
		zs += p.Position.Z; nz += 1
	end
end
local ZMID = nz > 0 and zs / nz or 544.5
log(string.format("ZMID (linea Tlaloc|Huitzilopochtli) = %.1f con %d cabezas", ZMID, nz))
-- plaza entre la Casa de Aguilas (norte) y la de Jaguares (sur)
local function asignar(p)
	local n, z = p.Name, p.Position.Z
	local norte = z < ZMID
	if n:match("^Marca_cabeza_serpiente_embarcadero") then return "Cabeza_Serpiente_Tlaloc", "X+" end
	if n:match("^Marca_cabeza_serpiente") then return norte and "Cabeza_Serpiente_Tlaloc" or "Cabeza_Serpiente_Huitzilopochtli", "X-" end
	if n:match("^Marca_medallon") then return norte and "Medallon_Tlaloc" or "Medallon_Solar", "X-" end
	if n == "Marca_chac_mool" then return "Chac_Mool", "X-" end
	if n == "Marca_techcatl" then return "Brasero_Mono", "X-" end
	if n == "Marca_idolo_Tlaloc" then return "Idolo_Tlaloc", "X-", "Tlaloc" end
	if n == "Marca_idolo_Huitzilopochtli" then return "Idolo_Huitzilopochtli", "X-", "Huitzilopochtli" end
	if n == "Marca_idolo_Adoratorio_Tlaloc" then return "Vasija_Tlaloc", "X-" end
	if n == "Marca_idolo_Adoratorio_Huitzilopochtli" then return "Portaestandarte", "X-" end
	if n == "Marca_Coyolxauhqui" then return "Coyolxauhqui", "X-" end
	if n:match("^TQ_Marca_cabeza_serpiente") then return "Cabeza_Serpiente_Emplumada", "X+" end
	if n == "TQ_Marca_idolo_Ehecatl" then return "Idolo_Ehecatl", "X+", "Quetzalcoatl" end
	if n == "TQ_Marca_portada_serpiente" then return "Portada_Serpiente", "X+" end
	if n == "CM_Marca_idolo_oratorio" then return "Quetzalcoatl_Enroscado", "Z+", "Serpiente" end
	-- casas de guerreros: por EDIFICIO (Max 12-dic): norte (Z bajo) = Casa_Aguila, sur = Casa_Jaguar; miran a la plaza
	-- (los prefijos RA_/RJ_ de los marcadores estan al reves de los edificios)
	if n:match("^R[AJ]_") then
		local mira = norte and "Z+" or "Z-"
		if n:match("idolo") then return norte and "Guerrero_Aguila" or "Jaguar_Monumental", mira, "Guerrero" end
		return norte and "Cabeza_Aguila" or "Cabeza_Jaguar", mira
	end
	return nil
end
local DIRS = {["X-"] = Vector3.new(-1, 0, 0), ["X+"] = Vector3.new(1, 0, 0), ["Z+"] = Vector3.new(0, 0, 1), ["Z-"] = Vector3.new(0, 0, -1)}

-- piso bajo cada marcador: base del cubo; si un rayo encuentra piso mas abajo (>1.5) se avisa (idolos que flotan)
local viejo = workspace:FindFirstChild("Esculturas")
local excl = {marc}; if viejo then table.insert(excl, viejo) end
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
local function rayoPiso(pos)
	local ign = table.clone(excl)
	for _ = 1, 12 do
		rp.FilterDescendantsInstances = ign
		local r = workspace:Raycast(pos + Vector3.new(0, 0.4, 0), Vector3.new(0, -60, 0), rp)
		if not r then return nil end
		local i = r.Instance
		if i:IsA("BasePart") and not i:IsA("Terrain") and (math.max(i.Size.X, i.Size.Z) > 600 or i.Transparency >= 0.99) then
			table.insert(ign, i)
		else return r.Position.Y, i end
	end
end

-- plantillas importadas (MeshPart "Esc_<Nombre>...")
local rec = SS:FindFirstChild("Recinto")
local pf = rec and rec:FindFirstChild("Esculturas_Plantillas")
local plant = {}
for nombre in pairs(DATOS) do
	local m
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name:sub(1, #nombre + 4) == "Esc_" .. nombre and not (viejo and d:IsDescendantOf(viejo)) then m = d end
	end
	if not m and pf then m = pf:FindFirstChild(nombre) end
	plant[nombre] = m
	local t = DATOS[nombre].tam
	if m then
		log(string.format("plantilla %-34s %s tam %.2f %.2f %.2f (esperado %.2f %.2f %.2f)", nombre, m:GetFullName(), m.Size.X, m.Size.Y, m.Size.Z, t.X, t.Y, t.Z))
	else log("FALTA plantilla", nombre) end
end

local plan, faltan = {}, 0
for _, p in ipairs(lista) do
	local modelo, mirar, dios = asignar(p)
	local yb = p.Position.Y - p.Size.Y / 2
	local yr, ir = rayoPiso(p.Position)
	local nota = ""
	if yr and yb - yr > 1.5 then nota = string.format("  FLOTA %.1f sobre %s", yb - yr, ir:GetFullName()) end
	log(string.format("%-40s (%.1f, %.1f, %.1f) -> %s mira %s%s%s", p.Name, p.Position.X, yb, p.Position.Z, tostring(modelo), tostring(mirar), dios and (" dios " .. dios) or "", nota))
	if modelo and plant[modelo] then
		table.insert(plan, {p = p, modelo = modelo, mirar = mirar, dios = dios, y = yb, yr = yr})
	else faltan += 1 end
end
log("a colocar:", #plan, " sin modelo/plantilla:", faltan)
if SOLO_LISTAR then log("SOLO_LISTAR: no se coloco nada"); escribirInforme(); return end

-- guardar plantillas en ServerStorage.Recinto.Esculturas_Plantillas con su tamano real (el importador las trae a 0.28)
rec = rec or Instance.new("Folder", SS); rec.Name = "Recinto"
pf = pf or Instance.new("Folder", rec); pf.Name = "Esculturas_Plantillas"
local importados = {}
for nombre, m in pairs(plant) do
	if not m:IsDescendantOf(pf) then
		local mod = m:FindFirstAncestorWhichIsA("Model"); if mod then importados[mod] = true end
		local vieja = pf:FindFirstChild(nombre); if vieja then vieja:Destroy() end
		m.Name = nombre; m.Anchored = true; m.Size = DATOS[nombre].tam
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		m.RenderFidelity = Enum.RenderFidelity.Automatic
		m.Parent = pf
	end
end
for mod in pairs(importados) do
	if mod.Parent and not mod:FindFirstChildWhichIsA("BasePart", true) then mod:Destroy() end
end

if viejo then viejo:Destroy() end
local raiz = Instance.new("Folder"); raiz.Name = "Esculturas"
local cuenta = {}
for _, e in ipairs(plan) do
	local t = pf[e.modelo]; local d = DATOS[e.modelo]
	local dir = DIRS[e.mirar]
	local yaw = math.atan2(-dir.X, -dir.Z)          -- el frente del modelo es -Z (LookVector)
	local pos = Vector3.new(e.p.Position.X, e.y, e.p.Position.Z)
	local F = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local c = t:Clone()
	c.Name = e.modelo; c.Anchored = true
	c.CFrame = F * CFrame.new(d.centro) * t.CFrame.Rotation
	c:SetAttribute("Marcador", e.p.Name)
	if e.dios then
		CS:AddTag(c, "Idolo"); c:SetAttribute("Dios", e.dios)
		local a = Instance.new("Attachment"); a.Name = "Aviso"; a.Parent = c
		a.WorldPosition = pos + dir * (d.tam.Z / 2 + 2.5) + Vector3.new(0, 0.5, 0)
	end
	c.Parent = raiz
	cuenta[e.modelo] = (cuenta[e.modelo] or 0) + 1
end
raiz.Parent = workspace
local tot = 0
for k, v in pairs(cuenta) do log("colocadas", k, v); tot += v end
log("TOTAL colocadas:", tot, "en Workspace.Esculturas; plantillas en ServerStorage.Recinto.Esculturas_Plantillas")
escribirInforme()
