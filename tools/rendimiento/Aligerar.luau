--!nocheck
-- Columnas y muebles aligerados (Aligerados_v1.glb): la misma pieza sin las caras que nunca se ven.
-- Conservan las UV originales, así que la SurfaceAppearance de cada pieza sigue sirviendo: solo ApplyMesh.
-- ACCION = "plantillas" | "mapa" | "aplicar" | "revertir". Barra de comandos de Studio.
-- Cada malla de Studio se empareja con su plantilla por número de triángulos y por las UV (las variantes de
-- color, p. ej. Águilas Roja/Azul/Jade, tienen la misma forma pero UV distintas).
local SS = game:GetService("ServerStorage")
local AS = game:GetService("AssetService")

-- triángulos de la malla original de cada plantilla
local ORIG = {
	L_Columna_Calmecac = 17742, L_Columna_Mercado = 8618, L_Columna_Puertas = 19392, L_Columna_Palacio = 12146,
	L_Columna_Aguilas_Roja = 11284, L_Columna_Aguilas_Azul = 11284, L_Columna_Aguilas_Jade = 11284,
	L_Columna_Jaguar_Roja = 19068, L_Columna_Jaguar_Portico = 19068, L_Columna_Jaguar_Comedor = 19068,
	L_Tlecuilli_Pedestal = 8298, L_Pebetero_Alto_0 = 9946, L_Pebetero_Alto_1 = 9714,
	L_Repisa_Adobe_0 = 10202, L_Repisa_Adobe_1 = 9794, L_Banca_Adosada = 10660,
}

-- solo se revisan mallas con estos nombres (leer todas tarda ~13 min)
-- Empates exactos (Roja y Jade tienen las mismas UV visibles): se deciden por el nombre en Studio.
local FORZAR = {
	["94211931820577"] = "L_Columna_Aguilas_Roja", -- Columna_Aguilas_Roja x83
	["88337090498428"] = "L_Columna_Aguilas_Jade", -- x3
}
local function FILTRO(n)
	n = n:lower()
	for _, k in ipairs({"columna", "tlecuilli", "pebetero", "repisa", "banca"}) do
		if n:find(k, 1, true) then return true end
	end
	return false
end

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
local function carpeta(nombre)
	local f = SS:FindFirstChild(nombre) or Instance.new("Folder")
	f.Name = nombre
	f.Parent = SS
	return f
end

local function plantillas()
	local pl = carpeta("Aligerados_Plantillas")
	local contenedores = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and ORIG[d.Name] then
			local top = d
			while top.Parent ~= workspace do top = top.Parent end
			if top ~= d then contenedores[top] = true end
			local old = pl:FindFirstChild(d.Name)
			if old then old:Destroy() end
			d.Anchored = true
			d.Parent = pl
		end
	end
	for c in pairs(contenedores) do
		local partes = 0
		for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") then partes += 1 end end
		if partes == 0 then c:Destroy() end
	end
	return pl
end

-- malla -> {caras, firma}; firma = posición normalizada en su caja -> UV, por esquina de cara
local cache = {}
local function leer(meshId, conFirma)
	local key = meshId .. (conFirma and "+" or "")
	if cache[key] ~= nil then return cache[key] end
	local ok, em = pcall(function() return AS:CreateEditableMeshAsync(Content.fromUri(meshId)) end)
	if not ok or not em then cache[key] = false return false end
	local caras = em:GetFaces()
	local res = {caras = #caras}
	if conFirma then
		local vs = em:GetVertices()
		local mn, mx = Vector3.one * 1e9, Vector3.one * -1e9
		for _, v in ipairs(vs) do local p = em:GetPosition(v) mn = mn:Min(p) mx = mx:Max(p) end
		local ext = mx - mn
		local function k(p)
			local q = (p - mn) / Vector3.new(math.max(ext.X, 1e-6), math.max(ext.Y, 1e-6), math.max(ext.Z, 1e-6))
			return string.format("%.3f,%.3f,%.3f", q.X, q.Y, q.Z)
		end
		local firma = {}
		for _, f in ipairs(caras) do
			local fv, fu = em:GetFaceVertices(f), em:GetFaceUVs(f)
			for i = 1, #fv do
				local uv = fu[i] and em:GetUV(fu[i])
				if uv then
					local kk = k(em:GetPosition(fv[i]))
					local l = firma[kk] or {}
					firma[kk] = l
					local esta = false
					for _, u in ipairs(l) do if (u - uv).Magnitude < 1e-4 then esta = true break end end
					if not esta then table.insert(l, uv) end
				end
			end
		end
		res.firma = firma
	end
	em:Destroy()
	cache[key] = res
	return res
end

-- empareja cada MeshId de Workspace con su plantilla
local function mapa()
	local pl = plantillas()
	local porCaras = {}
	for _, t in ipairs(pl:GetChildren()) do
		if ORIG[t.Name] then
			porCaras[ORIG[t.Name]] = porCaras[ORIG[t.Name]] or {}
			table.insert(porCaras[ORIG[t.Name]], t)
		end
	end
	local ids = {}
	for _, p in ipairs(workspace:GetDescendants()) do
		if p:IsA("MeshPart") and not p:GetAttribute("Aligerada") and p.MeshId ~= "" and FILTRO(p.Name) then
			ids[p.MeshId] = (ids[p.MeshId] or 0) + 1
		end
	end
	local M = {}
	for id, n in pairs(ids) do
		local r = leer(id, false)
		if r and porCaras[r.caras] then
			local ro = leer(id, true)
			local mejor, mejorP, segP = nil, 0, 0
			for _, t in ipairs(porCaras[r.caras]) do
				local rt = leer(t.MeshId, true)
				local tot, igual = 0, 0
				for kk, lt in pairs(rt.firma) do
					local lo = ro.firma[kk]
					if lo then
						for _, uv in ipairs(lt) do
							tot += 1
							for _, uo in ipairs(lo) do
								if math.abs(uo.X - uv.X) < 0.002 and math.abs(uo.Y - uv.Y) < 0.002 then igual += 1 break end
							end
						end
					end
				end
				local pct = tot > 0 and igual / tot or 0
				if pct > mejorP then mejor, mejorP, segP = t, pct, mejorP elseif pct > segP then segP = pct end
			end
			-- la variante correcta coincide casi toda (las diferencias son redondeos); las otras casi nada
			-- la variante correcta coincide ~100%; las de otro color comparten casi todas las UV (89-98%)
			local f = FORZAR[(id:gsub("%D", ""))]
			if f and mejorP > 0.97 and pl:FindFirstChild(f) then
				M[id] = pl[f]
				log(string.format("%.1f/%.1f %s x%d -> %s (empate, por nombre)", mejorP * 100, segP * 100, id:gsub("%D", ""), n, f))
			elseif mejor and mejorP > 0.97 and mejorP - segP > 0.005 then
				M[id] = mejor
				log(string.format("%.1f/%.1f %s x%d -> %s", mejorP * 100, segP * 100, id:gsub("%D", ""), n, mejor.Name))
			else
				log(string.format("SIN %.1f/%.1f %s x%d (%s)", mejorP * 100, segP * 100, id:gsub("%D", ""), n, mejor and mejor.Name or "-"))
			end
		end
	end
	return M
end

local function aplicar()
	local M = mapa()
	local resp = carpeta("_Respaldo_Aligerados")
	local cuenta = {}
	for _, p in ipairs(workspace:GetDescendants()) do
		local t = p:IsA("MeshPart") and not p:GetAttribute("Aligerada") and M[p.MeshId]
		if t then
			local orig = p.MeshId
			local nombreR = "R_" .. orig:gsub("%D", "")
			if not resp:FindFirstChild(nombreR) then
				local c = p:Clone()
				for _, k in ipairs(c:GetChildren()) do k:Destroy() end
				c.Name = nombreR
				c.Parent = resp
			end
			local cf, sz = p.CFrame, p.Size
			p:ApplyMesh(t)
			p.Size = sz
			p.CFrame = cf
			p:SetAttribute("Aligerada", t.Name)
			p:SetAttribute("MeshOrig", orig)
			cuenta[t.Name] = (cuenta[t.Name] or 0) + 1
		end
	end
	local total = 0
	for k, v in pairs(cuenta) do log("aplicado " .. k .. " x" .. v) total += v end
	log("total piezas " .. total)
end

local function revertir()
	local resp = SS:FindFirstChild("_Respaldo_Aligerados")
	assert(resp, "no hay respaldo")
	local n = 0
	for _, p in ipairs(workspace:GetDescendants()) do
		if p:IsA("MeshPart") and p:GetAttribute("Aligerada") then
			local o = resp:FindFirstChild("R_" .. tostring(p:GetAttribute("MeshOrig")):gsub("%D", ""))
			if o then
				local cf, sz = p.CFrame, p.Size
				p:ApplyMesh(o)
				p.Size = sz
				p.CFrame = cf
				p:SetAttribute("Aligerada", nil)
				p:SetAttribute("MeshOrig", nil)
				n += 1
			end
		end
	end
	log("revertidas " .. n)
end

local ok, err = pcall(function()
	if ACCION == "aplicar" then aplicar()
	elseif ACCION == "revertir" then revertir()
	elseif ACCION == "mapa" then mapa()
	elseif ACCION == "plantillas" then plantillas() end
end)
if not ok then log("ERROR " .. tostring(err)) end
reporte()
