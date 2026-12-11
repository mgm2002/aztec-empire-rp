--!nocheck
-- Cambia la malla de cortinas y antorchas por versiones ligeras (Ligeros_v1.glb) sin mover nada.
-- ACCION = "aplicar" | "revertir". Barra de comandos de Studio (ApplyMesh necesita permisos de plugin).
-- Cortinas: misma UV que el original, se queda su SurfaceAppearance.
-- Antorchas: UV nuevas con texturas horneadas, se cambia el SurfaceAppearance por el de la plantilla.
local SS = game:GetService("ServerStorage")
local TIPOS = {
	Antorcha_Pared_Tex = {nuevo = "Antorcha_Pared_Ligera", sa = true},
	Antorcha_Ocote_Tex = {nuevo = "Antorcha_Ocote_Ligera", sa = true},
	Cortina_Puerta_Tex = {nuevo = "Cortina_Puerta_Ligera", sa = false},
	Cortina_Ventana_Tex = {nuevo = "Cortina_Ventana_Ligera", sa = false},
}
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
	local pl = carpeta("Ligeros_Plantillas")
	local contenedores = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name:match("_Ligera$") then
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
	for _, p in ipairs(pl:GetChildren()) do
		log("plantilla " .. p.Name .. " sa " .. tostring(p:FindFirstChildOfClass("SurfaceAppearance") ~= nil) .. " tex " .. p.TextureID)
	end
	return pl
end

local function aplicar()
	local pl = plantillas()
	local resp = carpeta("_Respaldo_Ligeros")
	local cuenta = {}
	for _, p in ipairs(workspace:GetDescendants()) do
		local t = p:IsA("MeshPart") and TIPOS[p.Name]
		if t and not p:GetAttribute("Ligera") then
			local nuevo = pl:FindFirstChild(t.nuevo)
			if nuevo then
				if not resp:FindFirstChild(p.Name) then
					local c = p:Clone()
					for _, k in ipairs(c:GetChildren()) do if not k:IsA("SurfaceAppearance") then k:Destroy() end end
					c.Parent = resp
				end
				local cf, sz = p.CFrame, p.Size
				p:ApplyMesh(nuevo)
				p.Size = sz
				p.CFrame = cf
				if t.sa then
					local saN = nuevo:FindFirstChildOfClass("SurfaceAppearance")
					local saV = p:FindFirstChildOfClass("SurfaceAppearance")
					if saN then
						if saV then saV:Destroy() end
						saN:Clone().Parent = p
					elseif nuevo.TextureID ~= "" then
						if saV then saV:Destroy() end
						p.TextureID = nuevo.TextureID
					end
				end
				p:SetAttribute("Ligera", true)
				cuenta[p.Name] = (cuenta[p.Name] or 0) + 1
			end
		end
	end
	for k, v in pairs(cuenta) do log("aplicado " .. k .. " " .. v) end
end

local function revertir()
	local resp = SS:FindFirstChild("_Respaldo_Ligeros")
	assert(resp, "no hay respaldo")
	local n = 0
	for _, p in ipairs(workspace:GetDescendants()) do
		if p:IsA("MeshPart") and p:GetAttribute("Ligera") then
			local o = resp:FindFirstChild(p.Name)
			if o then
				local cf, sz = p.CFrame, p.Size
				p:ApplyMesh(o)
				p.Size = sz
				p.CFrame = cf
				p.TextureID = o.TextureID
				local saO = o:FindFirstChildOfClass("SurfaceAppearance")
				if saO and TIPOS[p.Name].sa then
					local saV = p:FindFirstChildOfClass("SurfaceAppearance")
					if saV then saV:Destroy() end
					saO:Clone().Parent = p
				end
				p:SetAttribute("Ligera", nil)
				n += 1
			end
		end
	end
	log("revertidos " .. n)
end

local ok, err = pcall(function()
	if ACCION == "aplicar" then aplicar()
	elseif ACCION == "revertir" then revertir()
	elseif ACCION == "plantillas" then plantillas() end
end)
if not ok then log("ERROR " .. tostring(err)) end
reporte()
