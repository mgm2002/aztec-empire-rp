-- Locales del mercado (nave sur): Herramientas | Granero | pasillo | Textiles | Cerámica (Max 14-dic).
-- Este archivo lo escribe tools/mercado/gen_studio.py con las medidas de locales_v2.py; no editar a mano.
--
-- Pasos en Studio (barra de comandos, Ctrl+Enter). No guarda el lugar.
--   1. Importar 3D: Locales_Mercado.glb a Workspace (tal cual, sin mover).
--   2. _G.LOCALES_ACCION = "ensayo"  y pegar este script: arma la plantilla en
--      ServerStorage.Mercado_Locales y pone una copia en Workspace.Locales_Ensayo.
--      El Granero suelto de la plaza NO se toca. Revisar a ojo (y en Play los letreros/vendedores).
--   3. _G.LOCALES_ACCION = "aplicar": quita el ensayo, guarda el Granero suelto en
--      ServerStorage._Respaldo_Granero_Plaza (sin su etiqueta) y pone:
--        * Workspace.Granero          = el local del Granero (etiqueta Granero; GraneroService lo usa)
--        * Workspace.Model.Mercado.Locales_Mercado = Herramientas, Textiles y Cerámica
--   4. _G.LOCALES_ACCION = "deshacer": quita los locales y regresa el Granero suelto.
-- Informe en ServerStorage._Informe_Locales.

local ACCION = _G.LOCALES_ACCION or "ensayo"
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local old = SS:FindFirstChild("_Informe_Locales")
if old then old:Destroy() end
local INF = Instance.new("ModuleScript"); INF.Name = "_Informe_Locales"; INF.Parent = SS
local LOG = {}
local function log(s) table.insert(LOG, s); INF.Source = "--[[\n" .. table.concat(LOG, "\n") .. "\n]]" end
local function abrir() pcall(function() game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(INF) end) end

local O_MUNDO = Vector3.new(845.6, 61.1, 988)   -- origen de Blender en el mundo
local LOCALES = { "Herramientas", "Granero", "Textiles", "Ceramica" }

local COLISIONES = { -- {local, nombre, centro x, y, z, tamaño x, y, z}
	{ "Herramientas", "Colision_Muro", 768.888, 69.45, 987.9, 0.675, 16.7, 3 },
	{ "Herramientas", "Colision_Dintel", 772.325, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Herramientas", "Colision_Muro", 782.712, 69.45, 987.9, 14.575, 16.7, 3 },
	{ "Herramientas", "Colision_Dintel", 793.1, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Herramientas", "Colision_Muro", 799.6, 69.45, 987.9, 6.8, 16.7, 3 },
	{ "Herramientas", "Colision_Muro", 785.775, 69.45, 1006.05, 34.45, 16.7, 1.5 },
	{ "Herramientas", "Colision_Fondo", 785.775, 69.45, 1007.55, 34.45, 16.7, 1.5 },
	{ "Herramientas", "Colision_Muro", 767.05, 69.45, 989.5, 3, 16.7, 37.6 },
	{ "Herramientas", "Colision_Mostrador", 783.275, 62.8, 978, 24.05, 3.4, 3 },
	{ "Herramientas", "Colision_Bastidor", 802.1, 64.1, 978.75, 1.4, 6, 12.5 },
	{ "Herramientas", "Colision_Repisa", 769.75, 64.85, 978.5, 2, 7.5, 12 },
	{ "Herramientas", "Colision_Banco_Carpintero", 778.55, 62.725, 997.5, 9, 3.25, 2.6 },
	{ "Herramientas", "Colision_Troncos", 773.05, 62.2, 1002.45, 7, 2.2, 4.3 },
	{ "Herramientas", "Colision_Afiladora", 788.55, 62.7, 1001.5, 2.4, 3.2, 3 },
	{ "Granero", "Colision_Muro", 807.8, 69.45, 987.9, 6.8, 16.7, 3 },
	{ "Granero", "Colision_Dintel", 814.3, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Granero", "Colision_Muro", 824.737, 69.45, 987.9, 14.675, 16.7, 3 },
	{ "Granero", "Colision_Dintel", 835.175, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Granero", "Colision_Muro", 838.662, 69.45, 987.9, 0.775, 16.7, 3 },
	{ "Granero", "Colision_Muro", 821.725, 69.45, 1006.05, 34.65, 16.7, 1.5 },
	{ "Granero", "Colision_Fondo", 821.725, 69.45, 1007.55, 34.65, 16.7, 1.5 },
	{ "Granero", "Colision_Muro", 803.7, 69.45, 989.5, 1.4, 16.7, 37.6 },
	{ "Granero", "Colision_Muro", 840.35, 69.45, 989.5, 2.6, 16.7, 37.6 },
	{ "Granero", "Colision_Mostrador", 819.225, 62.8, 978, 24.25, 3.4, 3 },
	{ "Granero", "Colision_Repisa", 837.85, 63.35, 978.5, 2, 4.5, 12 },
	{ "Granero", "Colision_Troje", 809.4, 66, 1000.5, 6.8, 9.8, 6.8 },
	{ "Granero", "Colision_Troje", 817.4, 66, 1000.5, 6.8, 9.8, 6.8 },
	{ "Granero", "Colision_Costales", 824.85, 62.15, 1002.45, 6.3, 2.1, 4.1 },
	{ "Granero", "Colision_Fogon", 835.55, 62.35, 1002.5, 3, 2.5, 3 },
	{ "Textiles", "Colision_Muro", 852.537, 69.45, 987.9, 0.775, 16.7, 3 },
	{ "Textiles", "Colision_Dintel", 856.025, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Textiles", "Colision_Muro", 866.463, 69.45, 987.9, 14.675, 16.7, 3 },
	{ "Textiles", "Colision_Dintel", 876.9, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Textiles", "Colision_Muro", 883.4, 69.45, 987.9, 6.8, 16.7, 3 },
	{ "Textiles", "Colision_Muro", 869.475, 69.45, 1006.05, 34.65, 16.7, 1.5 },
	{ "Textiles", "Colision_Fondo", 869.475, 69.45, 1007.55, 34.65, 16.7, 1.5 },
	{ "Textiles", "Colision_Muro", 850.85, 69.45, 989.5, 2.6, 16.7, 37.6 },
	{ "Textiles", "Colision_Mostrador", 871.975, 62.8, 978, 24.25, 3.4, 3 },
	{ "Textiles", "Colision_Repisa", 853.55, 64.45, 978.5, 2.4, 6.7, 12 },
	{ "Textiles", "Colision_Telar", 857.15, 64.6, 1001.15, 4, 7, 8.3 },
	{ "Textiles", "Colision_Telar", 865.15, 64.6, 1001.15, 4, 7, 8.3 },
	{ "Textiles", "Colision_Tinas", 876.15, 61.9, 1002, 9, 1.6, 2.8 },
	{ "Ceramica", "Colision_Muro", 891.625, 69.45, 987.9, 6.85, 16.7, 3 },
	{ "Ceramica", "Colision_Dintel", 898.15, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Ceramica", "Colision_Muro", 908.525, 69.45, 987.9, 14.55, 16.7, 3 },
	{ "Ceramica", "Colision_Dintel", 918.9, 74.45, 987.9, 6.2, 6.7, 3 },
	{ "Ceramica", "Colision_Muro", 922.35, 69.45, 987.9, 0.7, 16.7, 3 },
	{ "Ceramica", "Colision_Muro", 905.45, 69.45, 1006.05, 34.5, 16.7, 1.5 },
	{ "Ceramica", "Colision_Fondo", 905.45, 69.45, 1007.55, 34.5, 16.7, 1.5 },
	{ "Ceramica", "Colision_Muro", 887.5, 69.45, 989.5, 1.4, 16.7, 37.6 },
	{ "Ceramica", "Colision_Muro", 924.2, 69.45, 989.5, 3, 16.7, 37.6 },
	{ "Ceramica", "Colision_Mostrador", 907.95, 62.8, 978, 24.1, 3.4, 3 },
	{ "Ceramica", "Colision_Repisa", 889.6, 64.45, 978.5, 2.4, 6.7, 12 },
	{ "Ceramica", "Colision_Repisa", 921.3, 64.45, 978.5, 2.4, 6.7, 12 },
	{ "Ceramica", "Colision_Tinajas", 894.3, 62.7, 973.2, 7.8, 3.2, 2.6 },
	{ "Ceramica", "Colision_Horno", 916.2, 63.9, 1000.5, 7.4, 5.6, 7.4 },
	{ "Ceramica", "Colision_Mesa", 898.2, 62.5, 996.5, 8, 2.8, 2.6 },
	{ "Ceramica", "Colision_Repisa", 897.7, 64.55, 1004.2, 17, 6.9, 1.8 },
}
local LETREROS = { -- {local, clave de Strings, x, y, z, ancho, alto}
	{ "Herramientas", "SHOP_HERRAMIENTAS", 785.77, 79.85, 966.49, 13, 3.4 },
	{ "Granero", "SHOP_GRANERO", 821.72, 79.85, 966.49, 13, 3.4 },
	{ "Textiles", "SHOP_TEXTILES", 869.47, 79.85, 966.49, 13, 3.4 },
	{ "Ceramica", "SHOP_CERAMICA", 905.45, 79.85, 966.49, 13, 3.4 },
}
local VENDEDORES = { -- {local, x, y (pies), z, tipo}
	{ "Herramientas", 782.77, 61.1, 981, "Comerciante" },
	{ "Textiles", 871.47, 61.1, 981, "Comerciante" },
	{ "Ceramica", 907.45, 61.1, 981, "Comerciante" },
}
local PROXIMAMENTE = { -- {local, x, y (tabla del mostrador), z}
	{ "Herramientas", 782.77, 73.2, 978 },
	{ "Textiles", 871.47, 64.5, 978 },
	{ "Ceramica", 907.45, 64.5, 978 },
}
local PIEZAS = { -- Granero: {objeto de ServerStorage.Agricultura.Objetos, x, y (abajo), z, giro}
	{ "Costal_Maiz", 805.8, 61.1, 973.5, 90 },
	{ "Costal_Maiz", 807.4, 61.1, 974.2, 60 },
	{ "Costal_Frijol", 805.8, 61.1, 975.7, 90 },
	{ "Costal_Frijol", 807.4, 61.1, 976.4, 60 },
	{ "Costal_Calabaza", 805.8, 61.1, 977.9, 90 },
	{ "Costal_Calabaza", 807.4, 61.1, 978.6, 60 },
	{ "Costal_Chile", 805.8, 61.1, 980.1, 90 },
	{ "Costal_Chile", 807.4, 61.1, 980.8, 60 },
	{ "Costal_Chia", 805.8, 61.1, 982.3, 90 },
	{ "Costal_Chia", 807.4, 61.1, 983, 60 },
	{ "Semillas_Maiz", 808.9, 64.5, 977.6, 180 },
	{ "Semillas_Frijol", 810.4, 64.5, 977.6, 180 },
	{ "Semillas_Calabaza", 811.9, 64.5, 977.6, 180 },
	{ "Semillas_Chile", 813.4, 64.5, 977.6, 180 },
	{ "Semillas_Chia", 814.9, 64.5, 977.6, 180 },
	{ "Masa_Nixtamal", 809.2, 64.5, 978.6, 180 },
	{ "Frijol_Desgranado", 810.7, 64.5, 978.6, 180 },
	{ "Calabaza_Picada", 812.2, 64.5, 978.6, 180 },
	{ "Chile_Molido", 813.7, 64.5, 978.6, 180 },
	{ "Chia_Remojada", 815.2, 64.5, 978.6, 180 },
}
local FUEGOS = { -- {nombre, x, y, z, tamaño}
	{ "Fuego_Granero", 835.55, 61.7, 1002.5, 1.6 },
	{ "Fuego_Textiles", 883.8, 61.7, 1002.5, 1.2 },
	{ "Fuego_Horno", 916.2, 62.1, 997.1, 2 },
}
local TRABAJO = { -- puestos de trabajo de los talleres (para la actualización): {local, nombre, x, y, z}
	{ "Herramientas", "Banco_Carpintero", 778.55, 64.4, 995.7 },
	{ "Textiles", "Telar_1", 857.15, 62.1, 995.4 },
	{ "Textiles", "Telar_2", 865.15, 62.1, 995.4 },
	{ "Ceramica", "Mesa_Barro", 898.2, 62.3, 994.3 },
}
local PANTALLA = { x = 824.6, y = 68.8, z = 986.04, ancho = 10, alto = 7 }
local METATE = Vector3.new(831.55, 62.6, 995.4)
local MOSTRADOR = Vector3.new(816.4, 64.5, 978)

-- Aspecto de cada malla (el nombre de la malla es su material). Pintura_* y Estuco_Caliza se copian
-- de las mallas del mercado con el mismo nombre; si no hay, se usan estos colores.
local LISOS = {
	Pintura_Roja = { Enum.Material.SmoothPlastic, Color3.fromRGB(150, 40, 30) },
	Pintura_Negra = { Enum.Material.SmoothPlastic, Color3.fromRGB(26, 24, 22) },
	Pintura_Blanca = { Enum.Material.SmoothPlastic, Color3.fromRGB(232, 226, 212) },
	Pintura_Amarilla = { Enum.Material.SmoothPlastic, Color3.fromRGB(176, 166, 74) },
	Pintura_Verde_Jade = { Enum.Material.SmoothPlastic, Color3.fromRGB(35, 124, 96) },
	Estuco_Caliza = { Enum.Material.Plaster, Color3.fromRGB(214, 206, 190) },
	Madera = { Enum.Material.Wood, Color3.fromRGB(118, 80, 48) },
	Madera_Oscura = { Enum.Material.Wood, Color3.fromRGB(80, 54, 34) },
	Adobe = { Enum.Material.Plaster, Color3.fromRGB(172, 124, 88) },
	Paja = { Enum.Material.Fabric, Color3.fromRGB(196, 164, 96) },
	Barro = { Enum.Material.Plaster, Color3.fromRGB(164, 92, 56) },
	Obsidiana = { Enum.Material.SmoothPlastic, Color3.fromRGB(22, 22, 28) },
	Piedra = { Enum.Material.Slate, Color3.fromRGB(92, 90, 86) },
	Cuerda = { Enum.Material.Fabric, Color3.fromRGB(176, 150, 104) },
}
local COPIAR = { Pintura_Roja = true, Pintura_Negra = true, Pintura_Blanca = true, Pintura_Amarilla = true, Pintura_Verde_Jade = true, Estuco_Caliza = true }

local function carpeta(padre, nombre, clase)
	local f = padre:FindFirstChild(nombre)
	if not f then f = Instance.new(clase or "Folder"); f.Name = nombre; f.Parent = padre end
	return f
end
local function pieza(nombre, cf, tam, padre)
	local p = Instance.new("Part")
	p.Name = nombre; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = false; p.Transparency = 1; p.Size = tam; p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end
local FRENTE = Vector3.new(0, 0, -1)   -- los locales miran a la plaza (-Z)

---------------------------------------------------------------- 1. armar la plantilla desde lo importado
local function armar()
	local origen
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Locales_Origen" then origen = d; break end
	end
	if not origen then return nil end
	local raiz = origen
	while raiz.Parent and raiz.Parent ~= workspace do raiz = raiz.Parent end
	local O = origen.Position - Vector3.new(0, 0.5, 0)
	local delta = O_MUNDO - O
	log(("Importado: %s; se mueve %.1f, %.1f, %.1f"):format(raiz:GetFullName(), delta.X, delta.Y, delta.Z))

	-- aspecto copiado del mercado
	local fuente = {}
	local merc = workspace:FindFirstChild("Model") and workspace.Model:FindFirstChild("Mercado")
	if merc then
		for _, d in ipairs(merc:GetDescendants()) do
			if d:IsA("MeshPart") then
				local pre = d.Name:match("^(.-)__")
				if pre and COPIAR[pre] and not fuente[pre] and d.TextureID == "" and not d:FindFirstChildOfClass("SurfaceAppearance") then
					fuente[pre] = d
				end
			end
		end
	end

	local raizSS = carpeta(SS, "Mercado_Locales")
	local viejaPl = raizSS:FindFirstChild("Plantilla")
	if viejaPl then viejaPl:Destroy() end
	local pl = Instance.new("Folder"); pl.Name = "Plantilla"; pl.Parent = raizSS
	local centros = {}
	for _, nombre in ipairs(LOCALES) do
		local src = raiz:FindFirstChild("Local_" .. nombre, true)
		if not src then log("FALTA Local_" .. nombre .. " en lo importado") return nil end
		local M = Instance.new("Model"); M.Name = "Local_" .. nombre; M.Parent = pl
		local suma, n = Vector3.zero, 0
		for _, p in ipairs(src:GetDescendants()) do
			if p:IsA("MeshPart") then
				local mat = p.Name:gsub("%.%d+$", "")
				p.Name = mat
				p.CFrame = p.CFrame + delta
				p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false; p.CastShadow = true
				if mat ~= "Pintado" then
					local f = fuente[mat]
					if f then
						p.Material = f.Material; p.MaterialVariant = f.MaterialVariant; p.Color = f.Color
					elseif LISOS[mat] then
						p.Material = LISOS[mat][1]; p.Color = LISOS[mat][2]
					end
					p.TextureID = ""
					local sa = p:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
					if mat == "Obsidiana" then p.Reflectance = 0.15 end
				end
				p.Parent = M
				suma += p.Position; n += 1
			end
		end
		centros[nombre] = n > 0 and suma / n or Vector3.zero
		log(("  Local_%s: %d mallas, centro x %.1f"):format(nombre, n, centros[nombre].X))
	end
	-- revisión: Herramientas al poniente (x chica) y Cerámica al oriente; Granero entre 800 y 845
	if not (centros.Herramientas.X < centros.Granero.X and centros.Granero.X < centros.Textiles.X and centros.Textiles.X < centros.Ceramica.X
		and centros.Granero.X > 800 and centros.Granero.X < 845) then
		log("ERROR: los locales quedaron volteados o fuera de lugar (la importación giró distinto). No sigo; avisa a Claude.")
		pl:Destroy()
		return nil
	end
	raiz:Destroy()

	-- colisiones invisibles
	for _, c in ipairs(COLISIONES) do
		local M = pl:FindFirstChild("Local_" .. c[1])
		local f = carpeta(M, "Colisiones")
		local p = pieza(c[2], CFrame.new(c[3], c[4], c[5]), Vector3.new(c[6], c[7], c[8]), f)
		p.CanCollide = true; p.CanQuery = true
	end
	-- letreros de la fachada (el nombre lo escribe LocalesService, traducible)
	for _, l in ipairs(LETREROS) do
		local M = pl:FindFirstChild("Local_" .. l[1])
		local p = pieza("Letrero_Nombre", CFrame.new(l[3], l[4], l[5]), Vector3.new(l[6], l[7], 0.1), M)
		p:SetAttribute("Texto", l[2]); p:SetAttribute("Cara", "Front"); CS:AddTag(p, "LetreroLocal")
	end
	-- vendedores y letreros de "Próximamente" (solo mientras Config.Features.Talleres esté apagado)
	for _, v in ipairs(VENDEDORES) do
		local M = pl:FindFirstChild("Local_" .. v[1])
		local pos = Vector3.new(v[2], v[3] + 0.1, v[4])
		local p = pieza("Vendedor", CFrame.lookAt(pos, pos + FRENTE), Vector3.new(1, 0.2, 1), M)
		p:SetAttribute("NpcType", v[5]); CS:AddTag(p, "VendedorLocal")
	end
	for _, v in ipairs(PROXIMAMENTE) do
		local M = pl:FindFirstChild("Local_" .. v[1])
		local pos = Vector3.new(v[2], v[3] + 1.1, v[4])
		local p = pieza("Letrero_Proximamente", CFrame.lookAt(pos, pos + FRENTE), Vector3.new(4.6, 2.0, 0.25), M)
		p.Transparency = 0; p.Material = Enum.Material.Wood; p.Color = Color3.fromRGB(96, 62, 36); p.CastShadow = true
		p:SetAttribute("Texto", "COMING_SOON"); p:SetAttribute("Cara", "Front"); p:SetAttribute("Color", Color3.fromRGB(242, 228, 196))
		p:SetAttribute("Funcion", "Talleres"); CS:AddTag(p, "LetreroLocal"); CS:AddTag(p, "SoloSin")
	end
	-- fuegos (fogones y horno), siempre prendidos
	for _, f in ipairs(FUEGOS) do
		local local_ = f[2] < 803.7 and "Herramientas" or f[2] < 845.6 and "Granero" or f[2] < 887.5 and "Textiles" or "Ceramica"
		local p = pieza(f[1], CFrame.new(f[2], f[3], f[4]), Vector3.new(1, 1, 1), pl:FindFirstChild("Local_" .. local_))
		local fire = Instance.new("Fire"); fire.Size = f[5]; fire.Heat = 3; fire.Parent = p
		local luz = Instance.new("PointLight"); luz.Color = Color3.fromRGB(255, 150, 80); luz.Range = 14; luz.Brightness = 1; luz.Parent = p
	end
	-- puestos de trabajo de los talleres (marcas para la actualización de talleres)
	for _, t in ipairs(TRABAJO) do
		local p = pieza("Puesto_" .. t[2], CFrame.new(t[3], t[4], t[5]), Vector3.new(1, 1, 1), pl:FindFirstChild("Local_" .. t[1]))
		p:SetAttribute("Funcion", "Talleres")
	end
	-- Granero: piezas del mostrador, tablero de existencias, mostrador y metate del encargado
	local G = pl:FindFirstChild("Local_Granero")
	local objetos = SS:FindFirstChild("Agricultura") and SS.Agricultura:FindFirstChild("Objetos")
	local piezas = carpeta(G, "Piezas")
	local faltan = {}
	for _, it in ipairs(PIEZAS) do
		local src = objetos and objetos:FindFirstChild(it[1])
		if not src then faltan[it[1]] = true continue end
		local k = src:Clone(); k.Name = it[1]
		local giro = CFrame.Angles(0, math.rad(it[5]), 0)
		if k:IsA("Model") then
			for _, d in ipairs(k:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanTouch = false end end
			k:PivotTo(CFrame.new(it[2], it[3], it[4]) * giro)
			local cf, tam = k:GetBoundingBox()
			k:PivotTo(k:GetPivot() + Vector3.new(0, it[3] - (cf.Position.Y - tam.Y / 2), 0))
		elseif k:IsA("BasePart") then
			k.Anchored = true; k.CanCollide = false; k.CanTouch = false
			k.CFrame = CFrame.new(it[2], it[3] + k.Size.Y / 2, it[4]) * giro
		end
		k.Parent = piezas
	end
	for n in pairs(faltan) do log("  falta en ServerStorage.Agricultura.Objetos: " .. n) end
	local pa = pieza("Letrero_Pantalla", CFrame.lookAt(Vector3.new(PANTALLA.x, PANTALLA.y, PANTALLA.z), Vector3.new(PANTALLA.x, PANTALLA.y, PANTALLA.z) + FRENTE),
		Vector3.new(PANTALLA.ancho, PANTALLA.alto, 0.1), G)
	pa:SetAttribute("Cara", "Front")
	pieza("Mostrador", CFrame.new(MOSTRADOR + Vector3.new(0, 0.5, 0)), Vector3.new(1, 1, 1), G)
	pieza("Metate_Encargado", CFrame.new(METATE), Vector3.new(1, 1, 1), G)
	log(("Plantilla lista: %d colisiones, %d letreros, %d vendedores, %d piezas del Granero"):format(#COLISIONES, #LETREROS, #VENDEDORES, #piezas:GetChildren()))
	return pl
end

local function plantilla()
	local pl = armar()
	if pl then return pl end
	local raizSS = SS:FindFirstChild("Mercado_Locales")
	pl = raizSS and raizSS:FindFirstChild("Plantilla")
	if pl then log("Uso la plantilla que ya estaba en ServerStorage.Mercado_Locales") end
	return pl
end

---------------------------------------------------------------- 2. acciones
local function quitarNuevos()
	local e = workspace:FindFirstChild("Locales_Ensayo"); if e then e:Destroy() end
	local merc = workspace:FindFirstChild("Model") and workspace.Model:FindFirstChild("Mercado")
	local lm = merc and merc:FindFirstChild("Locales_Mercado"); if lm then lm:Destroy() end
	local g = workspace:FindFirstChild("Granero")
	if g and g:GetAttribute("LocalMercado") then g:Destroy() end
end

if ACCION == "ensayo" then
	local pl = plantilla()
	if not pl then log("No encontré lo importado (Locales_Origen) ni una plantilla. Importa Locales_Mercado.glb primero.") abrir() return end
	local e = workspace:FindFirstChild("Locales_Ensayo"); if e then e:Destroy() end
	local f = Instance.new("Model"); f.Name = "Locales_Ensayo"
	for _, m in ipairs(pl:GetChildren()) do m:Clone().Parent = f end
	f.Parent = workspace
	log("ENSAYO en Workspace.Locales_Ensayo (el Granero suelto sigue igual). Siguiente: _G.LOCALES_ACCION = \"aplicar\". NO guardé.")
elseif ACCION == "aplicar" then
	local pl = plantilla()
	if not pl then log("No hay plantilla: corre primero el ensayo con Locales_Mercado.glb importado.") abrir() return end
	quitarNuevos()
	local merc = workspace:FindFirstChild("Model") and workspace.Model:FindFirstChild("Mercado")
	if not merc then log("No encontré Workspace.Model.Mercado") abrir() return end
	-- respaldo del Granero suelto de la plaza
	local viejo = workspace:FindFirstChild("Granero")
	if viejo then
		local r = SS:FindFirstChild("_Respaldo_Granero_Plaza"); if r then r:Destroy() end
		r = Instance.new("Folder"); r.Name = "_Respaldo_Granero_Plaza"; r.Parent = SS
		local tenia = CS:HasTag(viejo, "Granero")
		if tenia then CS:RemoveTag(viejo, "Granero") end
		viejo:SetAttribute("TeniaEtiqueta", tenia)
		viejo.Parent = r
		log("Granero suelto guardado en ServerStorage._Respaldo_Granero_Plaza")
	end
	for _, d in ipairs(CS:GetTagged("Granero")) do
		if not d:IsDescendantOf(workspace) then CS:RemoveTag(d, "Granero") end
	end
	local lm = Instance.new("Model"); lm.Name = "Locales_Mercado"
	for _, m in ipairs(pl:GetChildren()) do
		local k = m:Clone()
		if m.Name == "Local_Granero" then
			k.Name = "Granero"; k:SetAttribute("LocalMercado", true); CS:AddTag(k, "Granero"); k.Parent = workspace
		else
			k.Parent = lm
		end
	end
	lm.Parent = merc
	log("APLICADO: Workspace.Granero (local nuevo) y Workspace.Model.Mercado.Locales_Mercado. Prueba en Play y guarda si está bien.")
elseif ACCION == "deshacer" then
	quitarNuevos()
	local r = SS:FindFirstChild("_Respaldo_Granero_Plaza")
	local viejo = r and r:FindFirstChildOfClass("Model") or (r and r:GetChildren()[1])
	if viejo then
		if viejo:GetAttribute("TeniaEtiqueta") then CS:AddTag(viejo, "Granero") end
		viejo.Parent = workspace
		r:Destroy()
		log("DESHECHO: regresé el Granero suelto a la plaza.")
	else
		log("DESHECHO: quité los locales (no había respaldo del Granero suelto).")
	end
else
	log("Acción desconocida: " .. tostring(ACCION) .. " (usa ensayo, aplicar o deshacer)")
end
abrir()
