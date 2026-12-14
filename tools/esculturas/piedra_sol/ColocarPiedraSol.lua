-- ColocarPiedraSol: pone la Piedra del Sol pintada (4 m) con su plataforma redonda frente al Templo Mayor, lado sur,
-- con la escalinata mirando al poniente (-X). 1) Max importa Piedra_Sol_Conjunto.glb. 2) Correr con SOLO_LISTAR = true
-- y leer ServerStorage._Informe_Claude. 3) Correr con SOLO_LISTAR = false. Re-ejecutable (mueve Workspace.Piedra_Sol).
local SOLO_LISTAR = true
local PREF = Vector3.new(1245, 0, 700)            -- lugar preferido (entre Templo Mayor y Quetzalcoatl, lado sur)
local CENTRO = nil                                -- poner Vector3.new(x, 0, z) para forzar el lugar
local DIAM_PIEDRA = 4 / 0.28                      -- 14.29 studs
local SS = game:GetService("ServerStorage")
local informe = {}
local function log(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end informe[#informe + 1] = table.concat(t, " ") end
local function escribirInforme()
	local m = SS:FindFirstChild("_Informe_Claude") or Instance.new("ModuleScript")
	m.Name = "_Informe_Claude"; m.Parent = SS
	m.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]\nreturn nil"
end

-- 1) piezas
local modelo = workspace:FindFirstChild("Piedra_Sol")
local partes = {}
if modelo then
	for _, d in ipairs(modelo:GetDescendants()) do if d:IsA("BasePart") then table.insert(partes, d) end end
else
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name:sub(1, 3) == "PS_" then table.insert(partes, d) end
	end
end
log("piezas encontradas:", #partes)
local cuerpo, plat = nil, {}
for _, p in ipairs(partes) do
	log(string.format("  %s tam %.2f %.2f %.2f pos %.1f %.1f %.1f", p:GetFullName(), p.Size.X, p.Size.Y, p.Size.Z, p.Position.X, p.Position.Y, p.Position.Z))
	if p.Name:find("Piedra_Sol_Cuerpo") then cuerpo = p end
	if p.Name:find("Base_Plataforma") then table.insert(plat, p) end
end
if not cuerpo or #plat == 0 then log("FALTA el cuerpo de la piedra o la plataforma: importar Piedra_Sol_Conjunto.glb"); escribirInforme(); return end
local escala = DIAM_PIEDRA / math.max(cuerpo.Size.X, cuerpo.Size.Z)
log(string.format("escala necesaria x%.3f", escala))

-- 2) piso y lugar libre
local excl = {}
for _, p in ipairs(partes) do table.insert(excl, p) end
local marc = workspace:FindFirstChild("Marcadores_Esculturas"); if marc then table.insert(excl, marc) end
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
local function piso(x, z)
	local ign = table.clone(excl)
	for _ = 1, 15 do
		rp.FilterDescendantsInstances = ign
		local r = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), rp)
		if not r then return nil end
		local i = r.Instance
		if i:IsA("BasePart") and not i:IsA("Terrain") and (math.max(i.Size.X, i.Size.Z) > 600 or i.Transparency >= 0.99 or not i.CanCollide) then
			table.insert(ign, i)
		else return r.Position.Y, i end
	end
end
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = excl
local function estorbos(x, z, y)
	-- huella: 13.35 al oriente, 18.75 al poniente (escalinata), 13.35 norte/sur
	local caja = CFrame.new(x - 2.7, y + 3.5, z)
	local lista = {}
	for _, p in ipairs(workspace:GetPartBoundsInBox(caja, Vector3.new(33.4, 6, 28), op)) do
		if not p:IsA("Terrain") and math.max(p.Size.X, p.Size.Z) <= 600 and (p.CanCollide or p.Transparency < 0.99) then
			table.insert(lista, p)
		end
	end
	return lista
end
local mejor, mejorD
local candidatos = {}
if CENTRO then
	candidatos = {CENTRO}
else
	for dx = -25, 25, 5 do for dz = -60, 60, 5 do table.insert(candidatos, PREF + Vector3.new(dx, 0, dz)) end end
end
for _, c in ipairs(candidatos) do
	local y = piso(c.X, c.Z) or 57.34
	local e = estorbos(c.X, c.Z, y)
	local d = (Vector3.new(c.X, 0, c.Z) - PREF).Magnitude
	if c == PREF or CENTRO then
		log(string.format("lugar %.0f,%.0f: piso %.2f, estorbos %d", c.X, c.Z, y, #e))
		for i = 1, math.min(#e, 15) do log("   ESTORBO", e[i]:GetFullName(), string.format("(%.0f, %.0f, %.0f)", e[i].Position.X, e[i].Position.Y, e[i].Position.Z)) end
	end
	if #e == 0 and (not mejor or d < mejorD) then mejor = Vector3.new(c.X, y, c.Z); mejorD = d end
end
if not mejor then log("NO hay lugar libre cerca de", PREF, ": poner CENTRO a mano"); escribirInforme(); return end
log(string.format("LUGAR ELEGIDO: X %.1f  Z %.1f  piso Y %.2f (a %.0f studs del preferido)", mejor.X, mejor.Z, mejor.Y, mejorD))
if SOLO_LISTAR then log("SOLO_LISTAR: no se movio nada"); escribirInforme(); return end

-- 3) agrupar, escalar, girar y colocar
if not modelo then
	local importado = {}
	for _, p in ipairs(partes) do local m = p:FindFirstAncestorWhichIsA("Model"); if m then importado[m] = true end end
	modelo = Instance.new("Model"); modelo.Name = "Piedra_Sol"; modelo.Parent = workspace
	for _, p in ipairs(partes) do p.Parent = modelo end
	for m in pairs(importado) do if m.Parent and not m:FindFirstChildWhichIsA("BasePart", true) then m:Destroy() end end
end
for _, p in ipairs(partes) do
	p.Anchored = true; p.CastShadow = true
	if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Automatic end
	p.Name = p.Name:gsub("^PS_", "")
end
if math.abs(escala - 1) > 0.02 then modelo:ScaleTo(modelo:GetScale() * escala) end
-- direccion de la escalinata = centro de la caja de la plataforma menos el centro de la piedra
local bmin, bmax = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
for _, p in ipairs(plat) do
	local cf, s = p.CFrame, p.Size / 2
	for _, sx in ipairs({-1, 1}) do for _, sy in ipairs({-1, 1}) do for _, sz in ipairs({-1, 1}) do
		local w = cf:PointToWorldSpace(Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)); bmin = bmin:Min(w); bmax = bmax:Max(w)
	end end end
end
local bc = (bmin + bmax) / 2
local d = Vector3.new(bc.X - cuerpo.Position.X, 0, bc.Z - cuerpo.Position.Z)
local phi = math.atan2(-d.Z, d.X)
local theta = math.pi - phi                      -- girar para que la escalinata mire a -X
modelo.WorldPivot = CFrame.new(cuerpo.Position.X, bmin.Y, cuerpo.Position.Z)
modelo:PivotTo(CFrame.new(mejor) * CFrame.Angles(0, theta, 0))
for _, p in ipairs(modelo:GetDescendants()) do
	if p:IsA("BasePart") then
		if p.Name:find("Base_Plataforma") then
			p.CanCollide = true; p.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
		elseif p.Name:find("Piedra_Sol_Cuerpo") then
			p.CanCollide = true; p.CollisionFidelity = Enum.CollisionFidelity.Box
		else
			p.CanCollide = false; p.CanTouch = false
		end
	end
end
modelo:SetAttribute("Escultura", "Piedra del Sol")
log(string.format("COLOCADA Workspace.Piedra_Sol en X %.1f Z %.1f piso %.2f, escalinata al poniente (giro %.1f grados)", mejor.X, mejor.Z, mejor.Y, math.deg(theta)))
escribirInforme()
