local PIEZAS = {
	{"Tramo_Calaveras", 37.504, 7.193, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 8.643, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 10.093, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 11.543, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 12.993, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 14.443, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 15.893, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 17.343, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 18.793, -18.430, 0},
	{"Tramo_Calaveras", 37.504, 20.243, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 7.193, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 8.643, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 10.093, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 11.543, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 12.993, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 14.443, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 15.893, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 17.343, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 18.793, -18.430, 0},
	{"Tramo_Calaveras", 29.104, 20.243, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 7.193, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 8.643, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 10.093, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 11.543, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 12.993, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 14.443, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 15.893, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 17.343, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 18.793, -18.430, 0},
	{"Tramo_Calaveras", 20.704, 20.243, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 7.193, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 8.643, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 10.093, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 11.543, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 12.993, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 14.443, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 15.893, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 17.343, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 18.793, -18.430, 0},
	{"Tramo_Calaveras", 12.304, 20.243, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 7.193, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 8.643, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 10.093, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 11.543, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 12.993, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 14.443, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 15.893, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 17.343, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 18.793, -18.430, 0},
	{"Tramo_Calaveras", 3.904, 20.243, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 7.193, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 8.643, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 10.093, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 11.543, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 12.993, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 14.443, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 15.893, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 17.343, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 18.793, -18.430, 0},
	{"Tramo_Calaveras", -4.496, 20.243, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 7.193, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 8.643, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 10.093, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 11.543, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 12.993, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 14.443, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 15.893, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 17.343, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 18.793, -18.430, 0},
	{"Tramo_Calaveras", -12.896, 20.243, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 7.193, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 8.643, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 10.093, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 11.543, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 12.993, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 14.443, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 15.893, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 17.343, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 18.793, -18.430, 0},
	{"Tramo_Calaveras", -21.296, 20.243, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 7.193, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 8.643, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 10.093, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 11.543, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 12.993, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 14.443, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 15.893, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 17.343, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 18.793, -18.430, 0},
	{"Tramo_Calaveras", -29.696, 20.243, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 7.193, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 8.643, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 10.093, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 11.543, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 12.993, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 14.443, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 15.893, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 17.343, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 18.793, -18.430, 0},
	{"Tramo_Calaveras", -38.096, 20.243, -18.430, 0},
	{"Tramo_Calaveras", 38.096, 7.193, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 8.643, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 10.093, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 11.543, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 12.993, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 14.443, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 15.893, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 17.343, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 18.793, 18.430, 180},
	{"Tramo_Calaveras", 38.096, 20.243, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 7.193, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 8.643, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 10.093, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 11.543, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 12.993, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 14.443, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 15.893, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 17.343, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 18.793, 18.430, 180},
	{"Tramo_Calaveras", 29.696, 20.243, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 7.193, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 8.643, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 10.093, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 11.543, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 12.993, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 14.443, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 15.893, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 17.343, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 18.793, 18.430, 180},
	{"Tramo_Calaveras", 21.296, 20.243, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 7.193, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 8.643, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 10.093, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 11.543, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 12.993, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 14.443, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 15.893, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 17.343, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 18.793, 18.430, 180},
	{"Tramo_Calaveras", 12.896, 20.243, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 7.193, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 8.643, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 10.093, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 11.543, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 12.993, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 14.443, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 15.893, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 17.343, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 18.793, 18.430, 180},
	{"Tramo_Calaveras", 4.496, 20.243, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 7.193, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 8.643, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 10.093, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 11.543, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 12.993, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 14.443, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 15.893, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 17.343, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 18.793, 18.430, 180},
	{"Tramo_Calaveras", -3.904, 20.243, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 7.193, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 8.643, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 10.093, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 11.543, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 12.993, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 14.443, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 15.893, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 17.343, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 18.793, 18.430, 180},
	{"Tramo_Calaveras", -12.304, 20.243, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 7.193, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 8.643, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 10.093, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 11.543, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 12.993, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 14.443, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 15.893, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 17.343, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 18.793, 18.430, 180},
	{"Tramo_Calaveras", -20.704, 20.243, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 7.193, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 8.643, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 10.093, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 11.543, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 12.993, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 14.443, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 15.893, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 17.343, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 18.793, 18.430, 180},
	{"Tramo_Calaveras", -29.104, 20.243, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 7.193, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 8.643, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 10.093, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 11.543, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 12.993, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 14.443, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 15.893, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 17.343, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 18.793, 18.430, 180},
	{"Tramo_Calaveras", -37.504, 20.243, 18.430, 180},
	{"Torre_Sector", 47.330, 8.845, 1.992, 0},
	{"Torre_Sector", 49.813, 8.845, 4.004, 45},
	{"Torre_Sector", 52.992, 8.845, 3.670, 90},
	{"Torre_Sector", 55.004, 8.845, 1.187, 135},
	{"Torre_Sector", 54.670, 8.845, -1.992, 180},
	{"Torre_Sector", 52.187, 8.845, -4.004, 225},
	{"Torre_Sector", 49.008, 8.845, -3.670, 270},
	{"Torre_Sector", 46.996, 8.845, -1.187, 315},
	{"Torre_Sector", -54.670, 8.845, 1.992, 0},
	{"Torre_Sector", -52.187, 8.845, 4.004, 45},
	{"Torre_Sector", -49.008, 8.845, 3.670, 90},
	{"Torre_Sector", -46.996, 8.845, 1.187, 135},
	{"Torre_Sector", -47.330, 8.845, -1.992, 180},
	{"Torre_Sector", -49.813, 8.845, -4.004, 225},
	{"Torre_Sector", -52.992, 8.845, -3.670, 270},
	{"Torre_Sector", -55.004, 8.845, -1.187, 315},
	{"Brasero_Copal", 59.800, 5.824, -20.800, 0},
	{"Brasero_Copal", 59.800, 5.824, 20.800, 0},
	{"Brasero_Copal", -59.800, 5.824, -20.800, 0},
	{"Brasero_Copal", -59.800, 5.824, 20.800, 0},
	{"Brasero_Copal", 59.800, 5.824, -10.500, 0},
	{"Brasero_Copal", 59.800, 5.824, 10.500, 0},
	{"Brasero_Copal", -59.800, 5.824, -10.500, 0},
	{"Brasero_Copal", -59.800, 5.824, 10.500, 0},
}
local TAM_ESPERADO = {
	Tramo_Calaveras = Vector3.new(7.241, 0.907, 0.859),
	Torre_Sector = Vector3.new(5.389, 7.549, 4.674),
	Brasero_Copal = Vector3.new(2.035, 1.348, 2.035),
}
-- Tzompantli (Huei Tzompantli) entre el Mercado y el Juego de Pelota. Script de barra de comandos (re-ejecutable).
-- Antes: importar Tzompantli_Piezas.glb (MeshParts Tramo_Calaveras, Torre_Sector, Brasero_Copal).
-- SOLO_REVISAR = true: solo mide el piso y busca estorbos; no coloca nada.
local SOLO_REVISAR = true
local FORZAR = false            -- colocar aunque haya estorbos
local CENTRO_X, CENTRO_Z = 846, 697

local SS = game:GetService("ServerStorage")
local MS = game:GetService("MaterialService")
local informe = {}
local function log(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end informe[#informe + 1] = table.concat(t, " ") end
local function escribirInforme()
	local m = SS:FindFirstChild("_Informe_Claude") or Instance.new("ModuleScript")
	m.Name = "_Informe_Claude"; m.Parent = SS
	m.Source = "--[[\n" .. table.concat(informe, "\n") .. "\n]]\nreturn nil"
end

-- 1) piso y estorbos
local viejo = workspace:FindFirstChild("Tzompantli")
local excl = {}
if viejo then table.insert(excl, viejo) end
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = excl
local ys = {}
for _, dx in ipairs({-70, -35, 0, 35, 70}) do
	for _, dz in ipairs({-25, 0, 25}) do
		local r, ign = nil, table.clone(excl)
		for _ = 1, 10 do
			rp.FilterDescendantsInstances = ign
			r = workspace:Raycast(Vector3.new(CENTRO_X + dx, 300, CENTRO_Z + dz), Vector3.new(0, -400, 0), rp)
			if r and r.Instance:IsA("BasePart") and math.max(r.Instance.Size.X, r.Instance.Size.Z) > 600 and not r.Instance:IsA("Terrain") then
				table.insert(ign, r.Instance)   -- malla enorme (p. ej. Coatepantli): su caja cubre todo el recinto
			else break end
		end
		if r then
			table.insert(ys, r.Position.Y)
			log(string.format("piso (%d,%d): Y=%.2f  %s", dx, dz, r.Position.Y, r.Instance:GetFullName()))
		else
			log(string.format("piso (%d,%d): nada", dx, dz))
		end
	end
end
table.sort(ys)
local Y0 = ys[math.ceil(#ys / 2)] or 57
log("Y del piso (mediana) =", string.format("%.2f", Y0), " min", ys[1], " max", ys[#ys])
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = excl
local caja = CFrame.new(CENTRO_X, Y0 + 13, CENTRO_Z)
local estorbos = workspace:GetPartBoundsInBox(caja, Vector3.new(146, 24, 52), op)
local n = 0
for _, p in ipairs(estorbos) do
	if not p:IsA("Terrain") and math.max(p.Size.X, p.Size.Z) <= 600 then
		n += 1
		if n <= 40 then log("ESTORBO:", p:GetFullName(), string.format("pos %.0f %.0f %.0f  tam %.1f %.1f %.1f", p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z)) end
	end
end
log("estorbos:", n)

-- 2) plantillas
local function buscar(nombre)
	local mejor
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and (d.Name == nombre or d.Name:match("^" .. nombre)) and not (viejo and d:IsDescendantOf(viejo)) then
			mejor = d
		end
	end
	local rec = SS:FindFirstChild("Recinto")
	local pf = rec and rec:FindFirstChild("Tzompantli_Plantillas")
	if not mejor and pf then mejor = pf:FindFirstChild(nombre) end
	return mejor
end
local plant = {}
for nombre, tam in pairs(TAM_ESPERADO) do
	local m = buscar(nombre)
	plant[nombre] = m
	if m then
		log(string.format("plantilla %s: tam %.2f %.2f %.2f (esperado %.2f %.2f %.2f) giro %s", nombre, m.Size.X, m.Size.Y, m.Size.Z, tam.X, tam.Y, tam.Z, tostring(m.CFrame.Rotation)))
	else
		log("FALTA plantilla", nombre)
	end
end

if SOLO_REVISAR or (n > 0 and not FORZAR) or not (plant.Tramo_Calaveras and plant.Torre_Sector and plant.Brasero_Copal) then
	log("NO se coloco nada (SOLO_REVISAR=" .. tostring(SOLO_REVISAR) .. ")")
	escribirInforme(); return
end

-- guardar plantillas
local rec = SS:FindFirstChild("Recinto") or Instance.new("Folder", SS); rec.Name = "Recinto"
local pf = rec:FindFirstChild("Tzompantli_Plantillas") or Instance.new("Folder", rec); pf.Name = "Tzompantli_Plantillas"
local importado = {}
for nombre, m in pairs(plant) do
	if not m:IsDescendantOf(pf) then
		local modelo = m:FindFirstAncestorWhichIsA("Model")
		if modelo and modelo.Parent == workspace then importado[modelo] = true end
		local vieja = pf:FindFirstChild(nombre); if vieja then vieja:Destroy() end
		m.Name = nombre; m.Anchored = true; m.Size = TAM_ESPERADO[nombre]; m.Parent = pf   -- el importador las trae a 0.28
	end
end
for modelo in pairs(importado) do if #modelo:GetDescendants() == 0 or not modelo:FindFirstChildWhichIsA("BasePart", true) then modelo:Destroy() end end

-- 3) construir
if viejo then viejo:Destroy() end
local raiz = Instance.new("Model"); raiz.Name = "Tzompantli"
local BASE = CFrame.new(CENTRO_X, Y0, CENTRO_Z)
local carpetas = {}
local function carpeta(n) local f = carpetas[n] or Instance.new("Folder"); f.Name = n; f.Parent = raiz; carpetas[n] = f; return f end
local function variante(p, mv)
	local v = MS:FindFirstChild(mv)
	if v then p.Material = v.BaseMaterial; p.MaterialVariant = mv else p.Material = Enum.Material.Limestone end
end
local function parte(clase, nombre, tam, cf, mv, color, padre, colision)
	local p = Instance.new(clase); p.Name = nombre; p.Anchored = true; p.Size = tam; p.CFrame = BASE * cf
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if mv then variante(p, mv) else p.Material = Enum.Material.SmoothPlastic end
	if color then p.Color = color end
	p.CanCollide = colision ~= false
	p.Parent = padre
	return p
end
local ROJO = Color3.fromRGB(196, 69, 56)
local CALIZA = Color3.fromRGB(226, 214, 190)
local pl = carpeta("Plataforma")
local hx, hz = 64, 25
parte("Part", "Cuerpo_Bajo", Vector3.new(128, 2.6, 50), CFrame.new(0, 1.3, 0), "Estuco_Caliza", CALIZA, pl)
parte("Part", "Franja_Baja", Vector3.new(128.12, 0.35, 50.12), CFrame.new(0, 2.4, 0), nil, ROJO, pl, false)
parte("Part", "Cuerpo_Alto", Vector3.new(123.6, 2.4, 45.6), CFrame.new(0, 3.8, 0), "Estuco_Caliza", CALIZA, pl)
parte("Part", "Franja_Alta", Vector3.new(123.72, 0.35, 45.72), CFrame.new(0, 4.78, 0), nil, ROJO, pl, false)
parte("Part", "Piso", Vector3.new(123.0, 0.15, 45.0), CFrame.new(0, 5.075, 0), "Plaza_Losas", nil, pl)
-- escaleras en los lados cortos (junto a las torres)
for _, s in ipairs({1, -1}) do
	for i = 0, 4 do
		local x0 = hx - 3
		local x1 = hx + (5 - i) * 1.35 - 2.2 * i / 5
		local h = i + 1
		parte("Part", "Escalon", Vector3.new(x1 - x0, h, 16), CFrame.new(s * (x0 + x1) / 2, h / 2, 0), "Caliza_Escalones", CALIZA, pl)
	end
	for _, z in ipairs({-8.8, 8.8}) do
		local x0, x1 = hx - 2.2, hx + 5.15
		parte("Part", "Alfarda_Base", Vector3.new(x1 - x0, 1.2, 1.6), CFrame.new(s * (x0 + x1) / 2, 0.6, z), "Estuco_Caliza", CALIZA, pl)
		parte("WedgePart", "Alfarda_Rampa", Vector3.new(1.6, 4.1, x1 - x0), CFrame.new(s * (x0 + x1) / 2, 1.2 + 2.05, z) * CFrame.Angles(0, -s * math.pi / 2, 0), "Estuco_Caliza", CALIZA, pl)
	end
end
-- estante: postes, varas y remate (2 paredes, una por orilla larga)
local es = carpeta("Estante")
local ztop = 7.2 + 9 * 1.45 + 1.1
for _, z in ipairs({-18.5, 18.5}) do
	for i = 0, 10 do
		local x = -42 + i * 8.4
		parte("Part", "Poste", Vector3.new(ztop - 5.15, 0.68, 0.68), CFrame.new(x, (5.15 + ztop) / 2, z) * CFrame.Angles(0, 0, math.pi / 2), "Madera_Vigas", Color3.fromRGB(150, 112, 78), es).Shape = Enum.PartType.Cylinder
		parte("Part", "Calzo", Vector3.new(0.4, 1.0, 1.0), CFrame.new(x, 5.35, z) * CFrame.Angles(0, 0, math.pi / 2), "Madera_Vigas", Color3.fromRGB(150, 112, 78), es).Shape = Enum.PartType.Cylinder
	end
	for lv = 0, 9 do
		parte("Part", "Vara", Vector3.new(85, 0.2, 0.2), CFrame.new(0, 7.2 + lv * 1.45, z), "Madera_Vigas", Color3.fromRGB(110, 80, 55), es).Shape = Enum.PartType.Cylinder
	end
	parte("Part", "Remate", Vector3.new(85.4, 0.4, 0.4), CFrame.new(0, ztop - 0.35, z), "Madera_Vigas", Color3.fromRGB(110, 80, 55), es).Shape = Enum.PartType.Cylinder
	-- colision invisible de la pared (para no atravesarla)
	local c = parte("Part", "Colision_Pared", Vector3.new(85, ztop - 5.15, 1.2), CFrame.new(0, (5.15 + ztop) / 2, z), nil, nil, es)
	c.Transparency = 1; c.CanQuery = false; c.CastShadow = false
end
-- torres (nucleo de mortero)
local to = carpeta("Torres")
for _, s in ipairs({1, -1}) do
	local p = parte("Part", "Torre_Nucleo", Vector3.new(7, 11.9, 11.9), CFrame.new(s * 51, 5 + 3.5, 0) * CFrame.Angles(0, 0, math.pi / 2), nil, Color3.fromRGB(96, 91, 84), to)
	p.Shape = Enum.PartType.Cylinder; p.Material = Enum.Material.Slate
end
-- mallas
local cuenta = {}
local br = carpeta("Braseros")
local destino = {Tramo_Calaveras = es, Torre_Sector = to, Brasero_Copal = br}
for _, d in ipairs(PIEZAS) do
	local nombre, x, y, z, rot = d[1], d[2], d[3], d[4], d[5]
	local t = plant[nombre]
	local c = t:Clone()
	c.Anchored = true
	c.CFrame = BASE * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rot), 0) * t.CFrame.Rotation
	if nombre ~= "Brasero_Copal" then c.CanCollide = false; c.CanTouch = false; c.CanQuery = false end
	c.Parent = destino[nombre]
	cuenta[nombre] = (cuenta[nombre] or 0) + 1
	if nombre == "Brasero_Copal" then
		local a = Instance.new("Attachment"); a.Position = Vector3.new(0, c.Size.Y / 2, 0); a.Parent = c
		local fu = Instance.new("Fire"); fu.Size = 2.5; fu.Heat = 4; fu.Parent = a
		local l = Instance.new("PointLight"); l.Range = 16; l.Brightness = 0.5; l.Shadows = false; l.Color = Color3.fromRGB(255, 170, 90); l.Parent = a
	end
end
raiz.Parent = workspace
for k, v in pairs(cuenta) do log("colocadas", k, v) end
log("Tzompantli colocado en", CENTRO_X, string.format("%.2f", Y0), CENTRO_Z)
escribirInforme()
