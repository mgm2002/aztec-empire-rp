-- ======================================================================
-- Muebles v6 — salas de ocio (sillones, sillas, siesta, cocina) — Casa de Águilas + Palacio de Descanso (12-dic-2026)
--   v6: además de las plantillas de lujo usa el kit de Max (ServerStorage.Recinto.Muebles) escalado a su tamaño de las casas;
--   el kit conserva su propia interacción [E]. Las plantillas de lujo ya están cambiadas (v5): no se importa nada.
--   1) Si se importó Muebles_Deco_v2.glb: cambia las 26 plantillas por las nuevas (más detalle);
--      las viejas van a ServerStorage._Respaldo_Plantillas_Lujo.
--   2) Manda Workspace.Muebles_Imperiales actual a ServerStorage._Respaldo_Muebles_Imperiales.
--   3) Coloca la distribución v5 (386 muebles, revisada: puertas libres, pasillos, asientos alcanzables)
--      con el tamaño nuevo de cada pieza (escala x1.5 x factor), apoyada en el piso.
--   4) Colisiones: telas, alfombras, cosas de pared y cosas chicas sin colisión; piezas complejas
--      con forma exacta; lo demás con envoltura (Hull). Árboles del patio del palacio: Hull.
--   5) Interacción [E] (Sentarse/Acostarse) como SistemaMuebles: nada se activa al tocar.
--   6) Fuegos con el Fire de Roblox + luz LuzFuego + punto [E] para apagar.
-- SOLO_LISTAR = true solo cuenta. NO guarda el lugar.
-- ======================================================================
local SOLO_LISTAR = true

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local S = 1 / 0.28
local ESC = 1.5
local D = {}
--@@DATOS@@
local function log(s) print("[MueblesV6] " .. s) end
local function aviso(s) warn("[MueblesV6] " .. s) end

local NUEVAS = {Tapiz_Azul = 1, Tapiz_Rojo = 1, Tapiz_Verde = 1, Alfombra_Azul = 1, Alfombra_Roja = 1, Alfombra_Verde = 1,
	Icpalli_Azul = 1, Icpalli_Rojo = 1, Icpalli_Verde = 1, Vasija_Palacio = 1, Mesa_Baja = 1, Cojines_Recepcion = 1,
	Mascara_Mosaico = 1, Pedestal_Ofrenda = 1, Canastos_Lujo = 1, Lienzo_Pared = 1, Estatua_Jaguar = 1, Fuente_Serpiente = 1,
	Brasero_Copal = 1, Banca_Jardin = 1, Escritorio_Noble = 1, Silla_Noble = 1, Estandarte_Oriente = 1, Estandarte_Norte = 1,
	Estandarte_Poniente = 1, Estandarte_Sur = 1}
local PARED = {Colgador_Cocina = true, Hierbas_Pared = true, Estandarte_Oriente = true, Estandarte_Norte = true, Estandarte_Poniente = true, Estandarte_Sur = true,
	Tapiz_Azul = true, Tapiz_Rojo = true, Tapiz_Verde = true, Lienzo_Pared = true, Mascara_Mosaico = true,
	Disco_Solar_Pared = true, Escudo_Mosaico = true}
local SIN = {Colgador_Cocina = true, Hierbas_Pared = true, Calabazas_Grupo = true, Charola_Frutas = true, Molcajete = true, Abanicos_Plumas = true, Alfombra_Azul = true, Alfombra_Imperial = true, Alfombra_Roja = true, Alfombra_Verde = true,
	Charola_Banquete = true, Charola_Oro = true, Cojines_Banquete = true, Cojines_Recepcion = true, Disco_Solar_Pared = true,
	Dosel_Plumas = true, Escudo_Mosaico = true, Estandarte_Norte = true, Estandarte_Oriente = true, Estandarte_Poniente = true,
	Estandarte_Sur = true, Jarra_Chocolate = true, Jicaras_Toallas = true, Lienzo_Pared = true, Mascara_Mosaico = true,
	Patolli_Lujo = true, Tapiz_Azul = true, Tapiz_Rojo = true, Tapiz_Verde = true, Vajilla_Policroma = true,
	Teponaztli = true, Huehuetl_Imperial = true, Canastos_Lujo = true}
local FORMA = {Fogon = true, Tlecuil_Comal = true, Petate_Senorial = true, Estrado_Descanso = true, Estrado_Musicos = true, Lecho_Real = true, Mapa_Imperio = true, Penacho_Capa = true,
	Temazcal = true, Tina_Piedra = true, Trono_Imperial = true, Fuente_Serpiente = true}
-- asientos: {alto (m), puestos, tipo, pose, ancho (m)}
local SENTAR = {
	Trono_Imperial = {0.55, 1, "silla", nil, 1.91}, Asiento_Consejero = {0.45, 1, "silla", nil, 0.76},
	Silla_Noble = {0.36, 1, "silla", nil, 0.8}, Banca_Jardin = {0.44, 2, "silla", nil, 2.04}, Banca_Bano = {0.47, 2, "silla", nil, 1.61},
	Divan_Terraza = {0.42, 2, "silla", nil, 2.03}, Taburete_Juego = {0.36, 1, "silla", nil, 0.56},
	Icpalli_Azul = {0.4, 2, "silla", nil, 2.13}, Icpalli_Rojo = {0.4, 2, "silla", nil, 2.13}, Icpalli_Verde = {0.4, 2, "silla", nil, 2.13},
	Cojines_Banquete = {0.2, 2, "pose", "cruzado", 1.84}, Cojines_Recepcion = {0.3, 2, "pose", "cruzado", 1.52},
	Lecho_Real = {0.56, 1, "pose", "acostado", 2.52},
}
local NOMBRE = {Trono_Imperial = "Trono imperial", Asiento_Consejero = "Asiento de consejero", Silla_Noble = "Silla de noble",
	Banca_Jardin = "Banca", Banca_Bano = "Banca", Divan_Terraza = "Diván", Taburete_Juego = "Taburete", Icpalli_Azul = "Icpalli",
	Icpalli_Rojo = "Icpalli", Icpalli_Verde = "Icpalli", Cojines_Banquete = "Cojines", Cojines_Recepcion = "Cojines", Lecho_Real = "Lecho real"}

-- ---------------------------------------------------------------- 1) plantillas
local rec = SS:FindFirstChild("Recinto")
local lujo = rec and rec:FindFirstChild("Muebles_Lujo")
if not lujo then aviso("No encontré ServerStorage.Recinto.Muebles_Lujo"); return end
local plantillas = {}
for _, m in ipairs(lujo:GetChildren()) do plantillas[(m.Name:gsub("^Mueble_", ""))] = m end
local kitF = rec:FindFirstChild("Muebles")
local esKit = {}
for nombre in pairs(D.kit) do
	local m = kitF and (kitF:FindFirstChild(nombre) or kitF:FindFirstChild("Mueble_" .. nombre))
	if m and m:IsA("Model") then plantillas[nombre] = m; esKit[nombre] = true end
end
-- frente del mueble del kit: hacia donde mira su asiento (si tiene); si no, el LookVector del pivote
local function frenteKit(m)
	local piv = m:GetPivot()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Seat") or (d:IsA("BasePart") and d.Name:match("^Punto") and d:GetAttribute("Pose") ~= "acostado" and d:GetAttribute("Tipo") ~= "fuego" and d:GetAttribute("Tipo") ~= "fuego_auto") then
			local lv = d.CFrame.LookVector; lv = Vector3.new(lv.X, 0, lv.Z)
			if lv.Magnitude > 0.5 then return piv:VectorToObjectSpace(lv.Unit) end
		end
	end
	return Vector3.new(0, 0, -1)
end
local function fuegoKit(m)
	local n = 0
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and (p.Name:match("^Fuego") or p.Name:match("^Brasa")) then
			for _, e in ipairs(p:GetChildren()) do if e:IsA("ParticleEmitter") and (e.Name:match("Llama") or e.Texture:match("fire")) then e:Destroy() end end
			if p.Name:match("^Fuego") and not p:FindFirstChildWhichIsA("Fire") then
				p.Transparency = 1; local tam = math.clamp(math.max(p.Size.X, p.Size.Z) * 1.1, 1.5, 6)
				local fi = Instance.new("Fire"); fi.Size = tam; fi.Heat = math.clamp(tam * 2, 4, 12); fi.Parent = p; n += 1
			end
		end
	end
	return n
end
if not plantillas.Cojines_Recepcion and plantillas.Cojines_Piso then plantillas.Cojines_Recepcion = plantillas.Cojines_Piso end

local function refPos(m, tag)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == tag or d.Name:match("^" .. tag .. "[%._]")) then return d.Position, d end
	end
end
local function partesReales(m)
	local c = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and not d.Name:match("^REF_") and not d:IsA("Seat") then c += 1 end
	end
	return c
end
local importados, tops = {}, {}
for _, d in ipairs({}) do
	if d:IsA("Model") and d.Name:match("^Mueble_") and NUEVAS[(d.Name:gsub("^Mueble_", ""):gsub("%d+$", ""))]
		and refPos(d, "REF_A") and refPos(d, "REF_B") and refPos(d, "REF_C") and partesReales(d) > 0 then
		local nombre = d.Name:gsub("^Mueble_", ""):gsub("%d+$", "")
		if not importados[nombre] or partesReales(d) > partesReales(importados[nombre]) then importados[nombre] = d end
		local t = d; while t.Parent ~= workspace do t = t.Parent end
		if t ~= d then tops[t] = true end
	end
end
local nImp = 0
for _ in pairs(importados) do nImp += 1 end


local function prepararPlantilla(m, nombre)
	local A, B, C = refPos(m, "REF_A"), refPos(m, "REF_B"), refPos(m, "REF_C")
	local f = -(C - A); f = Vector3.new(f.X, 0, f.Z).Unit
	m.WorldPivot = CFrame.fromMatrix(A, Vector3.yAxis:Cross(f), Vector3.yAxis, f)
	m:ScaleTo(m:GetScale() * (10 * S) / (B - A).Magnitude)
	for _, t in ipairs({"REF_A", "REF_B", "REF_C"}) do
		local _, p = refPos(m, t)
		while p do
			local obj = (p.Parent ~= m and p.Parent:IsA("Model") and #p.Parent:GetChildren() == 1) and p.Parent or p
			obj:Destroy(); _, p = refPos(m, t)
		end
	end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true; p.CanTouch = false end
	end
	m.Name = "Mueble_" .. nombre
	m:SetAttribute("MuebleLujo", true); m:SetAttribute("Version", "v2_detalle")
end

-- ---------------------------------------------------------------- reglas de colisión, [E] y fuego (para cada copia)
local function colisiones(m, nombre)
	local regla = SIN[nombre] and "sin" or (FORMA[nombre] and "forma" or "envoltura")
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and not (p.Parent and p.Parent.Name == "Interaccion") and not p.Name:match("^Punto") then
			p.CanTouch = false
			if p.Name:match("^Fuego") or p.Name:match("^Brasa") then p.CanCollide = false; p.CanQuery = false
			elseif regla == "sin" or math.max(p.Size.X, p.Size.Y, p.Size.Z) < 1 then p.CanCollide = false
			else
				p.CanCollide = true
				if p:IsA("MeshPart") then
					pcall(function() p.CollisionFidelity = (regla == "forma") and Enum.CollisionFidelity.PreciseConvexDecomposition or Enum.CollisionFidelity.Hull end)
				end
			end
		end
	end
end
local function interaccion(m, nombre, k)
	local cfg = SENTAR[nombre]
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Seat") or (d.Name == "Interaccion" and d:IsA("Folder")) then d:Destroy() end
	end
	if not cfg then return 0 end
	local piv = m:GetPivot()
	local f, der = -piv.LookVector, piv.RightVector   -- el frente visual de los muebles de lujo es su -LookVector
	local fol = Instance.new("Folder"); fol.Name = "Interaccion"; fol.Parent = m
	local ancho = cfg[5] * k
	for i = 1, cfg[2] do
		local lado = (cfg[2] == 1) and 0 or ((i - 1.5) * ancho / 2)
		local base = piv.Position + Vector3.yAxis * cfg[1] * k + der * lado
		local p
		if cfg[3] == "silla" then
			p = Instance.new("Seat"); p.Name = "Asiento_" .. i; p.Size = Vector3.new(1.8, 0.25, 1.8)
			p.CFrame = CFrame.fromMatrix(base + f * 0.3 - Vector3.yAxis * 0.12, f:Cross(Vector3.yAxis), Vector3.yAxis, -f)
		else
			p = Instance.new("Part"); p.Name = "Punto_" .. i; p.Size = Vector3.new(1.6, 0.2, 1.6)
			if cfg[4] == "acostado" then
				p.CFrame = CFrame.fromMatrix(base - Vector3.yAxis * 0.1, der, Vector3.yAxis, -f)
			else
				p.CFrame = CFrame.fromMatrix(base - Vector3.yAxis * 0.1, f:Cross(Vector3.yAxis), Vector3.yAxis, -f)
			end
			p:SetAttribute("Pose", cfg[4])
		end
		p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
		p.Transparency = 1; p.CastShadow = false; p.Massless = true
		p:SetAttribute("Tipo", cfg[3]); CS:AddTag(p, "MuebleInteractivo")
		local at = Instance.new("Attachment"); at.Name = "Aviso"; at.Position = Vector3.new(0, 1.7, 0); at.Parent = p
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = (cfg[4] == "acostado") and "Acostarse" or "Sentarse"
		pr.ObjectText = NOMBRE[nombre]; pr.HoldDuration = 0; pr.MaxActivationDistance = 9
		pr.RequiresLineOfSight = false; pr.KeyboardKeyCode = Enum.KeyCode.E; pr.Parent = at
		p.Parent = fol
		if nombre == "Trono_Imperial" then CS:AddTag(p, "ThroneSpawn") end
	end
	m:SetAttribute("Mueble", true); m:SetAttribute("Interactivo", true)
	return cfg[2]
end
local function fuego(m)
	local n = 0
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Name:match("^Fuego") then
			for _, e in ipairs(p:GetChildren()) do if e:IsA("ParticleEmitter") or e:IsA("Fire") or e:IsA("Smoke") then e:Destroy() end end
			p.Transparency = 1; p.CastShadow = false
			local tam = math.clamp(math.max(p.Size.X, p.Size.Z) * 1.1, 1.5, 6)
			local fi = Instance.new("Fire"); fi.Size = tam; fi.Heat = math.clamp(tam * 2, 4, 12); fi.Parent = p
			local l = p:FindFirstChildWhichIsA("PointLight")
			if not l then
				l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 90); l.Brightness = 0.75; l.Range = 16; l.Shadows = false; l.Parent = p
				l:SetAttribute("BrilloBase", 0.75)
			end
			CS:AddTag(l, "LuzFuego")
			local pt = Instance.new("Part"); pt.Name = "Punto_Fuego"; pt.Transparency = 1; pt.Anchored = true
			pt.CanCollide = false; pt.CanTouch = false; pt.CanQuery = false; pt.Size = Vector3.new(1, 1, 1); pt.CFrame = CFrame.new(p.Position)
			pt:SetAttribute("Tipo", "fuego")
			local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Apagar fuego"; pr.ObjectText = "Fuego"
			pr.HoldDuration = 0; pr.MaxActivationDistance = 10; pr.RequiresLineOfSight = false; pr.Parent = pt
			pt.Parent = m; CS:AddTag(pt, "MuebleInteractivo")
			n += 1
		end
	end
	return n
end

-- ---------------------------------------------------------------- conteo
local tipos, faltan = {}, {}
for _, it in ipairs(D.pos) do
	tipos[it[1]] = (tipos[it[1]] or 0) + 1
	if not plantillas[it[1]] and not importados[it[1]] then faltan[it[1]] = true end
end
local lf = {}
for k in pairs(faltan) do table.insert(lf, k) end
table.sort(lf)
if #lf > 0 then aviso("Faltan plantillas: " .. table.concat(lf, ", ")) end
local nk = 0 for _ in pairs(esKit) do nk += 1 end
log(("Colocaría %d muebles (%d tipos del kit encontrados)"):format(#D.pos, nk))
if SOLO_LISTAR then log("SOLO_LISTAR = true: no moví nada.") return end

-- ---------------------------------------------------------------- 1b) cambiar plantillas
local RP = SS:FindFirstChild("_Respaldo_Plantillas_Lujo") or Instance.new("Folder")
RP.Name = "_Respaldo_Plantillas_Lujo"; RP.Parent = SS
local np = 0
for nombre, m in pairs(importados) do
	local ok, e = pcall(prepararPlantilla, m, nombre)
	if ok then
		local vieja = plantillas[nombre]
		if nombre == "Cojines_Recepcion" and lujo:FindFirstChild("Mueble_Cojines_Piso") then vieja = lujo.Mueble_Cojines_Piso end
		if vieja and vieja ~= m then vieja.Name = vieja.Name .. "_v1"; vieja.Parent = RP end
		m.Parent = lujo; plantillas[nombre] = m; np += 1
	else aviso("No pude preparar " .. nombre .. ": " .. tostring(e)) end
end
for top in pairs(tops) do
	if top.Parent == workspace and not top:FindFirstChildWhichIsA("BasePart", true) then top:Destroy() end
end
log(("Plantillas cambiadas por las nuevas: %d"):format(np))

-- ---------------------------------------------------------------- 2) respaldo de lo colocado
local raizW = workspace:FindFirstChild("Muebles_Imperiales")
if raizW then
	local R = SS:FindFirstChild("_Respaldo_Muebles_Imperiales") or Instance.new("Folder")
	R.Name = "_Respaldo_Muebles_Imperiales"; R.Parent = SS
	raizW.Name = "Muebles_Imperiales_v5_" .. os.time(); raizW.Parent = R
end
raizW = Instance.new("Folder"); raizW.Name = "Muebles_Imperiales"; raizW.Parent = workspace
raizW:SetAttribute("Distribucion", "v6")

-- ---------------------------------------------------------------- 3) colocar
local excl = {raizW}
for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do if pl.Character then table.insert(excl, pl.Character) end end
local function rayo(o, d)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = excl; rp.RespectCanCollide = true; rp.IgnoreWater = true
	return workspace:Raycast(o, d, rp)
end
local FRENTE = {E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0), N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1)}
local n, nE, nF, pegados, pisoRaro = 0, 0, 0, 0, {}
for _, it in ipairs(D.pos) do
	local pz, X, Z, fr, sobre, yG, ed, k, sala = table.unpack(it)
	local pl = plantillas[pz]
	if pl then
		local fol = raizW:FindFirstChild(ed) or Instance.new("Folder"); fol.Name = ed; fol.Parent = raizW
		local hit = rayo(Vector3.new(X, yG + 5, Z), Vector3.new(0, -9, 0))
		local y = yG
		if hit and math.abs(hit.Position.Y - yG) < 4 then y = hit.Position.Y
		else table.insert(pisoRaro, ("%s (%.0f, %.0f)"):format(pz, X, Z)) end
		local esc = ESC * k
		local f = FRENTE[fr]
		local dim = D.dims[pz]
		if PARED[pz] and dim then
			-- pegar al muro que tiene detrás (sin recorrerlo a los lados)
			local z0 = ((dim[4] or 0) + sobre) * S * ESC
			local h = math.max(z0, 1.5) + 0.5 * dim[3] * S * esc
			local o = Vector3.new(X, y + h, Z) + f * 3
			local w = rayo(o, -f * 7)
			if w then
				local dist = (w.Position - o):Dot(-f) - 3
				local prof = dim[2] * S * esc
				local mv = -f * (dist - prof / 2 - 0.05)
				X += mv.X; Z += mv.Z; pegados += 1
			end
		end
		local c = pl:Clone()
		local pos = Vector3.new(X, y + sobre * S * ESC, Z)
		if esKit[pz] then
			local fl = frenteKit(c)                                  -- frente en el espacio del pivote
			local ang = math.atan2(fl.X, -fl.Z)                      -- giro que lleva ese frente a -Z del pivote
			c:PivotTo(CFrame.new(0, 2000, 0))
			local _, sz0 = c:GetBoundingBox()
			c:ScaleTo(c:GetScale() * D.kit[pz][2] / math.max(sz0.Y, 0.05))
			local base = CFrame.lookAt(Vector3.zero, f) * CFrame.Angles(0, ang, 0)
			c:PivotTo(CFrame.new(pos) * base)
			local cf, sz = c:GetBoundingBox()
			c:PivotTo(c:GetPivot() + Vector3.new(pos.X - cf.X, pos.Y - (cf.Y - sz.Y / 2), pos.Z - cf.Z))
		else
			c:ScaleTo(pl:GetScale() * esc)
			c:PivotTo(CFrame.fromMatrix(pos, Vector3.yAxis:Cross(f), Vector3.yAxis, f))
		end
		c.Name = "Mueble_" .. pz
		c:SetAttribute("Edificio", ed); c:SetAttribute("Sala", sala); c:SetAttribute("Escala", k)
		colisiones(c, pz)
		if esKit[pz] then
			nF += fuegoKit(c); c:SetAttribute("Kit", true)
			for _, d in ipairs(c:GetDescendants()) do if d:IsA("ProximityPrompt") and d.Parent and d.Parent.Parent and d.Parent.Parent:GetAttribute("Tipo") ~= "fuego" then nE += 1 end end
		else
			nE += interaccion(c, pz, S * esc)
			nF += fuego(c)
		end
		if pz == "Trono_Imperial" then c:SetAttribute("Trono", ed) end
		c.Parent = fol
		n += 1
	end
end
-- árboles del patio del palacio: su colisión era una caja enorme (estorba el paso)
local nA = 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("MeshPart") and d.Name == "Trunk" then
		local p = d.Position
		if p.X > 1885 and p.X < 1970 and p.Z > 165 and p.Z < 298 then
			pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Hull end); nA += 1
		end
	end
end
if #pisoRaro > 0 then aviso(("%d piezas sin piso a la altura esperada (se dejó la del plano): %s"):format(#pisoRaro, table.concat(pisoRaro, ", "))) end
log(("LISTO: %d muebles, %d puntos [E] para sentarse/acostarse, %d fuegos (Fire de Roblox), %d piezas de pared pegadas al muro, %d troncos de árbol con colisión Hull"):format(n, nE, nF, pegados, nA))
log("Lo anterior quedó en ServerStorage._Respaldo_Muebles_Imperiales. Revisa en Play y guarda tú si te gusta.")
