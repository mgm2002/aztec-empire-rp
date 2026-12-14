--!nocheck
-- Flora nueva (ahuejotes con semilla, capulín, árboles de flor, ahuehuete, nopal, maguey, tule).
-- Se pega en la barra de comandos de Studio con DatosFlora inlineado (ver armar.py).
-- ACCION = "plantillas" | "reemplazar" | "plantas" | "revertir_plantas" | "revertir" (todo)
-- Reversible: los árboles viejos van a ServerStorage._Respaldo_Arboles con un ObjectValue _Origen;
-- lo nuevo lleva la etiqueta FloraNueva.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local TAG = "FloraNueva"
local BEECH = {["5547038724"]=1,["5547037961"]=1,["5547038847"]=1,["5547039418"]=1,["5547038810"]=1,["5547037928"]=1}
local RADIO_TRONCO = {Ahuejote=1.1, Ahuehuete=3.2, Capulin=0.8, Cacaloxochitl=0.7, Yoloxochitl=1.0}
local SIN_SOMBRA = {Tule=true}
local rnd = Random.new(20261211)
local rep = {}
local function log(s) table.insert(rep, "-- " .. s) end

local function reporte()
	for _, o in ipairs(SS:GetChildren()) do if o.Name:sub(1, 8) == "_Reporte" then o:Destroy() end end
	local r = Instance.new("Script")
	r.Name = "_Reporte_" .. math.floor(os.clock())
	r.Enabled = false
	r.Source = table.concat(rep, "\n")
	r.Parent = SS
	game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(r)
end

local function plantillas()
	local f = SS:FindFirstChild("Flora_Plantillas") or Instance.new("Folder")
	f.Name = "Flora_Plantillas"
	f.Parent = SS
	local imp = workspace:FindFirstChild("Flora_Importada")
	local n = 0
	if imp then
		for _, d in ipairs(imp:GetDescendants()) do
			local dat = d:IsA("MeshPart") and DATOS[d.Name]
			if dat then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				if dat.Alfa then
					sa = sa or Instance.new("SurfaceAppearance")
					sa.ColorMap = d.TextureID
					sa.AlphaMode = Enum.AlphaMode.Transparency
					sa.Parent = d
				end
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = not SIN_SOMBRA[dat.Esp]
				d.Size = dat.Size
				d.CFrame = CFrame.new()
				local old = f:FindFirstChild(d.Name)
				if old then old:Destroy() end
				d.Parent = f
				n += 1
			end
		end
		if n > 0 then imp:Destroy() end
	end
	log("plantillas " .. #f:GetChildren())
	return f
end

local function esBeech(p)
	return p:IsA("MeshPart") and BEECH[tostring(p.MeshId):match("%d+") or ""] ~= nil
end

local function arbolesViejos(raiz)
	local vistos, lista = {}, {}
	for _, d in ipairs(raiz:GetDescendants()) do
		if esBeech(d) and d.Parent:IsA("Model") and not vistos[d.Parent] then
			vistos[d.Parent] = true
			table.insert(lista, d.Parent)
		end
	end
	return lista
end

local function tronco(m)
	local t = m:FindFirstChild("Trunk")
	if t and t:IsA("BasePart") then return t end
	local best, area
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local a = p.Size.X * p.Size.Z
			if not area or a < area then best, area = p, a end
		end
	end
	return best
end

local function fondo(p)
	local cf, h = p.CFrame, p.Size / 2
	local ey = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z
	return p.Position.Y - ey
end

local excluir = {}
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.IgnoreWater = true
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Exclude

local function suelo(x, yb, z)
	local r = workspace:Raycast(Vector3.new(x, yb + 12, z), Vector3.new(0, -40, 0), rp)
	if r then
		local i = r.Instance
		local grande = i:IsA("BasePart") and not i:IsA("Terrain") and math.max(i.Size.X, i.Size.Y, i.Size.Z) > 600
		if not grande and r.Position.Y > yb - 3 and r.Position.Y < yb + 6 then
			return r.Position.Y
		end
	end
	return yb + 0.8
end

local function libre(base, nombre, s)
	local dat = DATOS[nombre]
	local cf = CFrame.new(base + dat.Centro * s + Vector3.new(0, dat.Size.Y * s * 0.1, 0))
	local partes = workspace:GetPartBoundsInBox(cf, dat.Size * s * Vector3.new(0.7, 0.75, 0.7), op)
	for _, p in ipairs(partes) do
		if not p:IsA("Terrain") and (p.CanCollide or p.Transparency < 1) then
			local tam = math.max(p.Size.X, p.Size.Y, p.Size.Z)
			local _, top = p.Position.Y, p.Position.Y + p.Size.Y / 2
			if tam < 600 and top > base.Y + 3 then return false end
		end
	end
	return true
end

local PL
local function poner(nombre, base, s, padre)
	local dat = DATOS[nombre]
	local m = Instance.new("Model")
	m.Name = dat.Esp
	local p = PL[nombre]:Clone()
	p.Size = dat.Size * s
	local giro = CFrame.new(base) * CFrame.Angles(0, rnd:NextNumber(0, math.pi * 2), 0)
	p.CFrame = giro * CFrame.new(dat.Centro * s)
	p.Parent = m
	local rt = RADIO_TRONCO[dat.Esp]
	if rt then
		local c = Instance.new("Part")
		c.Name = "Colision_Tronco"
		c.Anchored = true
		c.Transparency = 1
		c.CastShadow = false
		c.CanTouch = false
		local h = math.min(14, dat.Size.Y * 0.45) * s
		c.Size = Vector3.new(rt * 2 * s, h, rt * 2 * s)
		c.CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 0.5, 0))
		c.Parent = m
	end
	m.PrimaryPart = p
	m:SetAttribute("Variante", nombre)
	CS:AddTag(m, TAG)
	m.Parent = padre
	return m
end

local VAR = {}
for k, v in pairs(DATOS) do VAR[v.Esp] = VAR[v.Esp] or {}; table.insert(VAR[v.Esp], k) end
for _, l in pairs(VAR) do table.sort(l) end
local function variante(esp) local l = VAR[esp]; return l[rnd:NextInteger(1, #l)] end

local ALTO = {Ahuejote=45.4, Ahuehuete=61.5, Capulin=23.8, Cacaloxochitl=17.4, Yoloxochitl=31.2}
local ESCALA = {Ahuejote={0.7,1.3}, Ahuehuete={0.7,0.85}, Capulin={0.95,1.4}, Cacaloxochitl={1.0,1.5}, Yoloxochitl={0.9,1.3}}
local function escala(esp, altoViejo, f)
	local e = ESCALA[esp]
	return math.clamp(altoViejo / ALTO[esp] * (f or 1), e[1], e[2]) * rnd:NextNumber(0.95, 1.05)
end

-- Mezcla de la plaza: probabilidad y orden de respaldo si no cabe
local MEZCLA = {{"Capulin",0.34},{"Yoloxochitl",0.26},{"Cacaloxochitl",0.30},{"Ahuehuete",0.10}}
local function elegirMezcla()
	local x, acc = rnd:NextNumber(), 0
	for _, e in ipairs(MEZCLA) do acc += e[2]; if x <= acc then return e[1] end end
	return "Capulin"
end

local function reemplazar()
	PL = SS:FindFirstChild("Flora_Plantillas")
	assert(PL and #PL:GetChildren() >= 28, "faltan plantillas")
	local resp = SS:FindFirstChild("_Respaldo_Arboles") or Instance.new("Folder")
	resp.Name = "_Respaldo_Arboles"
	resp.Parent = SS
	local T = workspace.TenochtitlanDetalles
	local RI = workspace:FindFirstChild("Recinto_Imperial")
	local grupos = {
		{T:FindFirstChild("Arboles"), "Ahuejote"},
		{T:FindFirstChild("ArbolesCalzadas"), "Ahuejote"},
		{T:FindFirstChild("ArbolesPlaza"), "Mezcla"},
		{RI and RI:FindFirstChild("Recinto_Exterior") and RI.Recinto_Exterior:FindFirstChild("Ahuejotes"), "Ahuejote"},
		{RI and RI:FindFirstChild("Palacio_Privado") and RI.Palacio_Privado:FindFirstChild("Ahuejotes"), "Ahuejote"},
		{workspace:FindFirstChild("Jardin_Calmecac"), "Ahuejote"},
	}
	for _, g in ipairs(grupos) do if g[1] then table.insert(excluir, g[1]) end end
	local fi = workspace:FindFirstChild("Flora_Importada")
	if fi then table.insert(excluir, fi) end
	rp.FilterDescendantsInstances = excluir
	op.FilterDescendantsInstances = excluir
	local cuenta = {}
	for _, g in ipairs(grupos) do
		local raiz, modo = g[1], g[2]
		if raiz then
			local lista = arbolesViejos(raiz)
			local hechos = 0
			for _, m in ipairs(lista) do
				local t = tronco(m)
				if t then
					local _, bb = m:GetBoundingBox()
					local yb = fondo(t)
					local base = Vector3.new(t.Position.X, suelo(t.Position.X, yb, t.Position.Z), t.Position.Z)
					local esp = modo
					if modo == "Mezcla" then
						esp = elegirMezcla()
						local orden = {esp, "Capulin", "Cacaloxochitl"}
						for _, e in ipairs(orden) do
							local nom = variante(e)
							local s = escala(e, bb.Y, 0.85)
							if libre(base, nom, s) or e == "Cacaloxochitl" then esp = e; break end
						end
					end
					local nom = variante(esp)
					local s = escala(esp, bb.Y, modo == "Mezcla" and 0.85 or 1)
					local padre = m.Parent
					local ov = Instance.new("ObjectValue")
					ov.Name = "_Origen"
					ov.Value = padre
					ov.Parent = m
					m.Parent = resp
					poner(nom, base, s, padre)
					cuenta[esp] = (cuenta[esp] or 0) + 1
					hechos += 1
				end
			end
			log(raiz:GetFullName() .. " reemplazados " .. hechos .. " de " .. #lista)
		end
	end
	for k, v in pairs(cuenta) do log("especie " .. k .. " " .. v) end
	log("respaldo " .. #resp:GetChildren() .. " nuevos " .. #CS:GetTagged(TAG))
end

local function revertir()
	local n, b = 0, 0
	for _, m in ipairs(CS:GetTagged(TAG)) do m:Destroy(); b += 1 end
	local resp = SS:FindFirstChild("_Respaldo_Arboles")
	if resp then
		for _, m in ipairs(resp:GetChildren()) do
			local ov = m:FindFirstChild("_Origen")
			if ov and ov.Value then m.Parent = ov.Value; ov:Destroy(); n += 1 end
		end
		if #resp:GetChildren() == 0 then resp:Destroy() end
	end
	log("revertir: restaurados " .. n .. " borrados nuevos " .. b)
end

-- Plantas chicas: tule en las orillas de los canales y magueyes/nopales alrededor de las casas.
local TAG_P = "FloraPlantas"
local function carpetaPlantas()
	local T = workspace.TenochtitlanDetalles
	local f = T:FindFirstChild("Flora_Plantas") or Instance.new("Folder")
	f.Name = "Flora_Plantas"
	f.Parent = T
	return f
end

local function ponerChica(nombre, base, s, padre)
	local m = poner(nombre, base, s, padre)
	CS:RemoveTag(m, TAG)
	CS:AddTag(m, TAG_P)
	return m
end

local function hayEstorbo(pos, tam)
	for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, tam.Y / 2 + 0.5, 0)), tam, op)) do
		if not p:IsA("Terrain") and (p.CanCollide or p.Transparency < 1) and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 600 then
			return true
		end
	end
	return false
end

local function plantas()
	PL = SS:FindFirstChild("Flora_Plantillas")
	assert(PL, "faltan plantillas")
	local f = carpetaPlantas()
	local soloT = RaycastParams.new()
	soloT.FilterType = Enum.RaycastFilterType.Include
	soloT.FilterDescendantsInstances = {workspace.Terrain}
	soloT.IgnoreWater = false
	local T = workspace.TenochtitlanDetalles
	op.FilterDescendantsInstances = {T, f}
	-- Tule: junto a ~15% de los ahuejotes de canal, en el primer punto con agua (orilla)
	local nt = 0
	for _, m in ipairs(CS:GetTagged(TAG)) do
		if m.Name == "Ahuejote" and m:IsDescendantOf(T) and rnd:NextNumber() < 0.15 then
			local b = m:GetPivot().Position
			local c = m:FindFirstChild("Colision_Tronco")
			local by = c and (c.Position.Y - c.Size.Y / 2 + 0.5) or b.Y
			local a0 = rnd:NextNumber(0, math.pi * 2)
			for k = 0, 7 do
				local a = a0 + k * math.pi / 4
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				local hecho = false
				for d = 3, 15, 2 do
					local q = Vector3.new(b.X, by + 15, b.Z) + dir * d
					local r = workspace:Raycast(q, Vector3.new(0, -40, 0), soloT)
					if r and r.Material == Enum.Material.Water then
						local pos = Vector3.new(q.X, r.Position.Y - 1.2, q.Z) + dir * rnd:NextNumber(0.5, 2)
						if not hayEstorbo(pos, Vector3.new(5, 6, 5)) then
							ponerChica(variante("Tule"), pos, rnd:NextNumber(0.85, 1.2), f)
							nt += 1
						end
						hecho = true
						break
					elseif r and r.Position.Y < by - 6 then
						break
					end
				end
				if hecho then break end
			end
		end
	end
	log("tule " .. nt)
	-- Magueyes y nopales alrededor de cada casa (tierra seca, sin estorbos)
	local nm, nn = 0, 0
	local casas = workspace:FindFirstChild("Casas")
	if casas then
		op.FilterDescendantsInstances = {T, f}
		for _, casa in ipairs(casas:GetChildren()) do
			if casa:IsA("Model") or casa:IsA("Folder") then
				local cf, sz
				if casa:IsA("Model") then cf, sz = casa:GetBoundingBox() end
				if cf then
					local piso = cf.Position.Y - sz.Y / 2
					local quiere = {Maguey = rnd:NextInteger(3, 5), Nopal = rnd:NextInteger(2, 4)}
					local intentos = 0
					while (quiere.Maguey > 0 or quiere.Nopal > 0) and intentos < 120 do
						intentos += 1
						local lado = rnd:NextInteger(1, 4)
						local hx, hz = sz.X / 2, sz.Z / 2
						local sep = rnd:NextNumber(5, 16)
						local u = rnd:NextNumber(-1, 1)
						local loc
						if lado == 1 then loc = Vector3.new(hx + sep, 0, u * hz)
						elseif lado == 2 then loc = Vector3.new(-hx - sep, 0, u * hz)
						elseif lado == 3 then loc = Vector3.new(u * hx, 0, hz + sep)
						else loc = Vector3.new(u * hx, 0, -hz - sep) end
						local w = cf:PointToWorldSpace(loc)
						local r = workspace:Raycast(Vector3.new(w.X, piso + 20, w.Z), Vector3.new(0, -40, 0), soloT)
						if r and r.Material ~= Enum.Material.Water and math.abs(r.Position.Y - piso) < 5 then
							local esp = quiere.Maguey > 0 and (quiere.Nopal == 0 or rnd:NextNumber() < 0.55) and "Maguey" or "Nopal"
							local pos = Vector3.new(w.X, r.Position.Y - 0.3, w.Z)
							local caja = esp == "Maguey" and Vector3.new(10, 5, 10) or Vector3.new(6, 8, 6)
							if not hayEstorbo(pos, caja) then
								ponerChica(variante(esp), pos, rnd:NextNumber(0.8, 1.15), f)
								quiere[esp] -= 1
								if esp == "Maguey" then nm += 1 else nn += 1 end
							end
						end
					end
				end
			end
		end
	end
	log("magueyes " .. nm .. " nopales " .. nn)
end

local function revertirPlantas()
	local b = 0
	for _, m in ipairs(CS:GetTagged(TAG_P)) do m:Destroy(); b += 1 end
	log("plantas borradas " .. b)
end

local ok, err = pcall(function()
	if ACCION == "plantillas" then plantillas()
	elseif ACCION == "reemplazar" then plantillas(); reemplazar()
	elseif ACCION == "revertir" then revertirPlantas(); revertir()
	elseif ACCION == "plantas" then plantas()
	elseif ACCION == "revertir_plantas" then revertirPlantas()
	end
end)
if not ok then log("ERROR " .. tostring(err)) end
reporte()
