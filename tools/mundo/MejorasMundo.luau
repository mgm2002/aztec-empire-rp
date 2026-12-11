--!nocheck
-- MejorasMundo: cambios al mapa de MALLAS (agua, luz, fuegos, árboles, orilla,
-- antorchas y CASA_A..N). Va en ServerStorage como ModuleScript, con el hijo
-- DatosAntorchas. Cada paso se corre por separado desde la barra de comandos:
--
--   local M = require(game.ServerStorage.MejorasMundo)
--   M.Agua()          agua turbia verde-café
--   M.Luz()           sombras suaves, desenfoque lejano leve (lo de la hora lo hace el ciclo)
--   M.Fuegos()        llamas con partículas en vez del cono amarillo y el Fire de Roblox
--   M.AjustarLlamas() sube las llamas a la boca de fogones y braseros (Fuegos ya lo llama)
--   M.Arboles()       quita árboles que flotan y acerca a la orilla los de la isla
--   M.Orilla()        orilla de la isla: piedra gris-café + franja de lodo en el agua
--   M.Antorchas()     antorchas de pared en las 14 casas (según los planos)
--   M.Casas()         renombra las casas a CASA_A..CASA_N y las junta en Workspace.Casas
--   M.AntorchasExtra() más antorchas en interiores, siguiendo a cada casa aunque se haya movido
--   (M.Antorchas() usa coordenadas de antes de mover las casas: ya no correrlo)
--
-- Todo lo que se quita o se cambia se guarda antes en ServerStorage._Respaldo_Mundo
-- y cada paso imprime un resumen en la Salida. Nada se guarda en el archivo hasta
-- que Max guarde el lugar.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local M = {}

local C = Color3.fromRGB

-- Valores por defecto (si el repo ya está sincronizado, se usan los de Config.Lighting)
local function config()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local cfg = shared and shared:FindFirstChild("Config")
	local mod = cfg and cfg:FindFirstChild("Lighting")
	if mod then
		local ok, t = pcall(require, mod)
		if ok then
			return t
		end
	end
	return {
		Water = { WaterColor = C(52, 66, 48), WaterTransparency = 0.15, WaterReflectance = 0.6, WaterWaveSize = 0.06, WaterWaveSpeed = 4 },
		Static = {
			GlobalShadows = true,
			ShadowSoftness = 0.2,
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 0.7,
			DepthOfField = { FarIntensity = 0.04, FocusDistance = 120, InFocusRadius = 260, NearIntensity = 0 },
		},
	}
end

local function respaldo(nombre: string): Folder
	local root = ServerStorage:FindFirstChild("_Respaldo_Mundo")
	if not root then
		root = Instance.new("Folder")
		root.Name = "_Respaldo_Mundo"
		root.Parent = ServerStorage
	end
	local f = root:FindFirstChild(nombre)
	if not f then
		f = Instance.new("Folder")
		f.Name = nombre
		f.Parent = root
	end
	return f
end

local function grabar(nombre: string, fn: () -> ())
	local rec = ChangeHistoryService:TryBeginRecording("MejorasMundo." .. nombre)
	local ok, err = pcall(fn)
	if rec then
		ChangeHistoryService:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		warn("[MejorasMundo." .. nombre .. "] error: " .. tostring(err))
	end
end

------------------------------------------------------------------------------
-- 1. Agua
------------------------------------------------------------------------------
function M.Agua()
	grabar("Agua", function()
		local t = workspace.Terrain
		local r = respaldo("Agua")
		r:SetAttribute("WaterColor", t.WaterColor)
		r:SetAttribute("WaterTransparency", t.WaterTransparency)
		r:SetAttribute("WaterReflectance", t.WaterReflectance)
		r:SetAttribute("WaterWaveSize", t.WaterWaveSize)
		r:SetAttribute("WaterWaveSpeed", t.WaterWaveSpeed)
		for k, v in config().Water do
			t[k] = v
		end
		print("[MejorasMundo] Agua lista (antes guardada en _Respaldo_Mundo/Agua)")
	end)
end

------------------------------------------------------------------------------
-- 2. Luz fija (lo que cambia por hora lo aplica el ciclo día-noche)
------------------------------------------------------------------------------
function M.Luz()
	grabar("Luz", function()
		local s = config().Static
		local r = respaldo("Luz")
		r:SetAttribute("ShadowSoftness", Lighting.ShadowSoftness)
		r:SetAttribute("EnvironmentSpecularScale", Lighting.EnvironmentSpecularScale)
		Lighting.GlobalShadows = s.GlobalShadows
		Lighting.ShadowSoftness = s.ShadowSoftness
		Lighting.EnvironmentDiffuseScale = s.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = s.EnvironmentSpecularScale
		local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
		if dof and s.DepthOfField then
			r:SetAttribute("DoF_FarIntensity", dof.FarIntensity)
			r:SetAttribute("DoF_InFocusRadius", dof.InFocusRadius)
			for k, v in s.DepthOfField do
				dof[k] = v
			end
		end
		print("[MejorasMundo] Luz fija lista")
	end)
end

------------------------------------------------------------------------------
-- 3. Fuegos: partículas en vez del cono y el Fire de Roblox
------------------------------------------------------------------------------
local TEX_FUEGO = "rbxasset://textures/particles/fire_main.dds"
local TEX_CHISPA = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_HUMO = "rbxasset://textures/particles/smoke_main.dds"
local LUZ_COLOR = C(255, 178, 112) -- ámbar, menos naranja que antes (255,150,70)

local function ns(points)
	local k = {}
	for _, p in points do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(k)
end

local function emisores(padre: Instance, S: number)
	-- S = tamaño del fuego (Fire.Size): antorcha ~2, brasero ~4, pebetero ~6
	local llama = Instance.new("ParticleEmitter")
	llama.Name = "Llama"
	llama.Texture = TEX_FUEGO
	llama.LightEmission = 1
	llama.LightInfluence = 0
	llama.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C(255, 214, 140)),
		ColorSequenceKeypoint.new(0.35, C(255, 150, 60)),
		ColorSequenceKeypoint.new(1, C(190, 60, 25)),
	})
	llama.Size = ns({ { 0, 0.30 * S }, { 0.4, 0.26 * S }, { 1, 0.04 * S } })
	llama.Transparency = ns({ { 0, 1 }, { 0.12, 0.2 }, { 0.65, 0.45 }, { 1, 1 } })
	llama.Lifetime = NumberRange.new(0.35, 0.65)
	llama.Rate = 26
	llama.Speed = NumberRange.new(0.5 * S, 0.9 * S)
	llama.Acceleration = Vector3.new(0, 0.8 * S, 0)
	llama.Drag = 1.5
	llama.SpreadAngle = Vector2.new(9, 9)
	llama.Rotation = NumberRange.new(0, 360)
	llama.RotSpeed = NumberRange.new(-70, 70)
	llama.EmissionDirection = Enum.NormalId.Top
	llama.ZOffset = 0.1
	llama.Parent = padre

	local nucleo = llama:Clone()
	nucleo.Name = "Nucleo"
	nucleo.Color = ColorSequence.new(C(255, 236, 190), C(255, 170, 80))
	nucleo.Size = ns({ { 0, 0.16 * S }, { 1, 0.03 * S } })
	nucleo.Lifetime = NumberRange.new(0.25, 0.4)
	nucleo.Rate = 18
	nucleo.Speed = NumberRange.new(0.3 * S, 0.5 * S)
	nucleo.ZOffset = 0.2
	nucleo.Parent = padre

	local chispas = Instance.new("ParticleEmitter")
	chispas.Name = "Chispas"
	chispas.Texture = TEX_CHISPA
	chispas.LightEmission = 1
	chispas.LightInfluence = 0
	chispas.Color = ColorSequence.new(C(255, 200, 110), C(255, 110, 40))
	chispas.Size = ns({ { 0, 0.05 * S }, { 1, 0 } })
	chispas.Transparency = ns({ { 0, 0 }, { 1, 1 } })
	chispas.Lifetime = NumberRange.new(0.8, 1.6)
	chispas.Rate = 2.5
	chispas.Speed = NumberRange.new(0.8 * S, 1.6 * S)
	chispas.Acceleration = Vector3.new(0, 0.4 * S, 0)
	chispas.Drag = 2
	chispas.SpreadAngle = Vector2.new(25, 25)
	chispas.EmissionDirection = Enum.NormalId.Top
	chispas.Parent = padre

	local humo = Instance.new("ParticleEmitter")
	humo.Name = "Humo"
	humo.Texture = TEX_HUMO
	humo.LightInfluence = 1
	humo.Color = ColorSequence.new(C(70, 64, 58), C(110, 104, 98))
	humo.Size = ns({ { 0, 0.3 * S }, { 1, 1.4 * S } })
	humo.Transparency = ns({ { 0, 1 }, { 0.15, 0.86 }, { 1, 1 } })
	humo.Lifetime = NumberRange.new(3, 5)
	humo.Rate = 2
	humo.Speed = NumberRange.new(0.6 * S, 1 * S)
	humo.Drag = 0.6
	humo.SpreadAngle = Vector2.new(8, 8)
	humo.Rotation = NumberRange.new(0, 360)
	humo.RotSpeed = NumberRange.new(-15, 15)
	humo.EmissionDirection = Enum.NormalId.Top
	humo.Parent = padre
end

-- Sube las llamas a la boca del fogón/brasero: el Fire de Roblox subía varios studs,
-- las partículas no, y quedaban escondidas dentro de la pieza. Busca con un rayo hacia
-- abajo la superficie visible más alta del mueble justo encima del punto del fuego y
-- pone ahí un Attachment "LlamaFX" con los emisores. Se puede correr varias veces.
local NOMBRES_FX = { Llama = true, Nucleo = true, Chispas = true, Humo = true }

local function ajustarLlamas(opciones)
	opciones = opciones or {}
	local maxSubida = opciones.MaxSubida or 5
	local n, subidas = 0, 0
	for _, llama in workspace:GetDescendants() do
		if llama:IsA("ParticleEmitter") and llama.Name == "Llama" then
			local att = llama.Parent
			if att:IsA("Attachment") and att.Name ~= "LlamaFX" and att.Parent:IsA("BasePart") then
				n += 1
				local mueble = att:FindFirstAncestorOfClass("Model")
				local visibles = {}
				if mueble then
					for _, p in mueble:GetDescendants() do
						if p:IsA("BasePart") and p.Transparency < 0.95 and string.sub(p.Name, 1, 5) ~= "Fuego" then
							table.insert(visibles, p)
						end
					end
				end
				local base = att.WorldPosition
				local y = base.Y
				if #visibles > 0 then
					local rp = RaycastParams.new()
					rp.FilterType = Enum.RaycastFilterType.Include
					rp.FilterDescendantsInstances = visibles
					local hit = workspace:Raycast(base + Vector3.new(0, maxSubida + 0.5, 0), Vector3.new(0, -(maxSubida + 1), 0), rp)
					if hit and hit.Position.Y > y then
						y = hit.Position.Y + 0.05
					end
				end
				local fx = Instance.new("Attachment")
				fx.Name = "LlamaFX"
				fx.Parent = att.Parent
				fx.WorldPosition = Vector3.new(base.X, y, base.Z)
				for _, e in att:GetChildren() do
					if e:IsA("ParticleEmitter") and NOMBRES_FX[e.Name] then
						e.Parent = fx
					end
				end
				if y > base.Y + 0.1 then
					subidas += 1
				end
			end
		end
	end
	print(string.format("[MejorasMundo] Llamas: %d revisadas, %d subidas a la boca del mueble", n, subidas))
end

function M.AjustarLlamas(opciones)
	grabar("Llamas", function()
		ajustarLlamas(opciones)
	end)
end

function M.Fuegos(opciones)
	opciones = opciones or {}
	local sombrasDesde = opciones.SombrasDesde or 5 -- solo fuegos grandes (Size >= 5) dan sombra
	grabar("Fuegos", function()
		local r = respaldo("Fuegos")
		local n, conos, luces = 0, 0, 0
		for _, fire in (opciones.Dentro or workspace):GetDescendants() do
			if fire:IsA("Fire") then
				local padre = fire.Parent
				local S = math.clamp(fire.Size, 1.5, 8)
				local mueble = fire:FindFirstAncestorOfClass("Model")
				-- respaldo del Fire y el Smoke (con su ruta)
				local copia = fire:Clone()
				copia:SetAttribute("Ruta", fire:GetFullName())
				copia.Parent = r
				local smoke = padre:FindFirstChildOfClass("Smoke")
				if smoke then
					smoke:Destroy()
				end
				if not padre:FindFirstChild("Llama") then
					emisores(padre, S)
				end
				local encendido = fire.Enabled
				for _, e in padre:GetChildren() do
					if e:IsA("ParticleEmitter") then
						e.Enabled = encendido
					end
				end
				fire:Destroy()
				n += 1
				-- el cono amarillo: invisible para siempre
				if mueble then
					for _, p in mueble:GetDescendants() do
						if p:IsA("BasePart") and string.sub(p.Name, 1, 5) == "Fuego" then
							p:SetAttribute("TranspOrig", 1)
							p.Transparency = 1
							conos += 1
						end
					end
				end
				-- la luz: ámbar suave, menos alcance, sin sombra salvo fuegos grandes
				for _, l in padre:GetChildren() do
					if l:IsA("PointLight") then
						if l:GetAttribute("BrilloOrig") == nil then
							l:SetAttribute("BrilloOrig", l.Brightness)
							l:SetAttribute("RangoOrig", l.Range)
						end
						local base = (l:GetAttribute("BrilloBase") or l.Brightness) * 0.7
						l.Color = LUZ_COLOR
						l.Brightness = base
						l:SetAttribute("BrilloBase", base)
						l.Range = math.max(10, l.Range * 0.75)
						l.Shadows = S >= sombrasDesde
						luces += 1
					end
				end
			end
		end
		ajustarLlamas()
		print(string.format("[MejorasMundo] Fuegos: %d con partículas nuevas, %d conos ocultos, %d luces ajustadas", n, conos, luces))
	end)
end

-- Quita la sombra a todas las luces de fuego (más FPS). M.SombrasFuego(false)
function M.SombrasFuego(activar: boolean)
	local n = 0
	for _, l in CollectionService:GetTagged("LuzFuego") do
		if l:IsA("Light") then
			l.Shadows = activar
			n += 1
		end
	end
	print("[MejorasMundo] Sombras de fuego " .. (if activar then "activadas" else "quitadas") .. " en " .. n .. " luces")
end

------------------------------------------------------------------------------
-- 4. Árboles
------------------------------------------------------------------------------
local function arboles(): { Model }
	local lista = {}
	local det = workspace:FindFirstChild("TenochtitlanDetalles")
	if not det then
		return lista
	end
	for _, g in det:GetChildren() do
		if string.sub(g.Name, 1, 7) == "Arboles" then
			for _, a in g:GetChildren() do
				if a:IsA("Model") then
					table.insert(lista, a)
				end
			end
		end
	end
	return lista
end

local function suelo(x: number, z: number, desdeY: number, ignorar: { Instance }): RaycastResult?
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = ignorar
	p.IgnoreWater = false
	return workspace:Raycast(Vector3.new(x, desdeY, z), Vector3.new(0, -200, 0), p)
end

function M.Arboles(opciones)
	opciones = opciones or {}
	local margen = opciones.Margen or 5 -- studs entre el árbol y el agua
	grabar("Arboles", function()
		local r = respaldo("ArbolesQuitados")
		local todos = arboles()
		local det = workspace.TenochtitlanDetalles
		local ignorar = { det:FindFirstChild("Arboles"), det:FindFirstChild("ArbolesCalzadas"), det:FindFirstChild("ArbolesPlaza"), det:FindFirstChild("Hojas") }
		-- a) flotantes: debajo del tronco hay agua o un hueco de más de 3 studs
		local quitados = 0
		for _, a in todos do
			local cf, size = a:GetBoundingBox()
			local base = cf.Position.Y - size.Y / 2
			local hit = suelo(cf.Position.X, cf.Position.Z, base + size.Y * 0.4, ignorar)
			local flota = (hit == nil) or hit.Material == Enum.Material.Water or (base - hit.Position.Y) > 3
			if flota then
				a:SetAttribute("Ruta", a:GetFullName())
				a.Parent = r
				quitados += 1
			end
		end
		-- b) isla del recinto: cada árbol de ArbolesPlaza camina hacia el agua y se queda a "margen" studs
		local movidos = 0
		local plaza = det:FindFirstChild("ArbolesPlaza")
		if plaza then
			local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
			for _, a in plaza:GetChildren() do
				local p = a:GetPivot().Position
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
			end
			for _, a in plaza:GetChildren() do
				if a:IsA("Model") then
					local cf, size = a:GetBoundingBox()
					local p = cf.Position
					-- lado más cercano de la hilera = hacia dónde está el agua
					local d = { { p.X - minX, Vector3.new(-1, 0, 0) }, { maxX - p.X, Vector3.new(1, 0, 0) }, { p.Z - minZ, Vector3.new(0, 0, -1) }, { maxZ - p.Z, Vector3.new(0, 0, 1) } }
					table.sort(d, function(u, v) return u[1] < v[1] end)
					local dir = d[1][2]
					local base = p.Y - size.Y / 2
					local h0 = suelo(p.X, p.Z, base + 10, ignorar)
					if h0 and h0.Material ~= Enum.Material.Water then
						local y0 = h0.Position.Y
						local paso, borde = 1, nil
						for t = 1, 60, paso do
							local q = p + dir * t
							local h = suelo(q.X, q.Z, y0 + 10, ignorar)
							if not h or h.Material == Enum.Material.Water or h.Material == Enum.Material.Mud or (y0 - h.Position.Y) > 1.5 then
								borde = t
								break
							end
						end
						if borde and borde - margen > 0.5 then
							a:PivotTo(a:GetPivot() + dir * (borde - margen))
							movidos += 1
						end
					end
				end
			end
		end
		print(string.format("[MejorasMundo] Árboles: %d flotantes quitados (en _Respaldo_Mundo/ArbolesQuitados), %d de la isla acercados a la orilla", quitados, movidos))
	end)
end

------------------------------------------------------------------------------
-- 5. Orilla de la isla del recinto
------------------------------------------------------------------------------
function M.Orilla(opciones)
	opciones = opciones or {}
	local color = opciones.Color or C(122, 110, 96) -- gris-café
	local t = workspace.Terrain
	-- caja de la isla a partir de las hileras de árboles (están ~13 studs adentro de la orilla)
	local plaza = workspace.TenochtitlanDetalles:FindFirstChild("ArbolesPlaza")
	local minX, maxX, minZ, maxZ = 448, 2016, -224, 1356
	if plaza then
		minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
		for _, a in plaza:GetChildren() do
			local p = a:GetPivot().Position
			minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
			minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
		end
	end
	local pad = 48
	local function al4(v) return math.floor(v / 4) * 4 end
	-- nivel del agua: rayo en el lago, fuera de la isla
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { t }
	rp.IgnoreWater = false
	local aguaY = 48
	local hitAgua = workspace:Raycast(Vector3.new(minX - 150, 400, (minZ + maxZ) / 2), Vector3.new(0, -600, 0), rp)
	if hitAgua and hitAgua.Material == Enum.Material.Water then
		aguaY = hitAgua.Position.Y
	end
	local y0, y1 = al4(aguaY - 40), al4(aguaY + 24)
	local x0, x1 = al4(minX - pad), al4(maxX + pad) + 4
	local z0, z1 = al4(minZ - pad), al4(maxZ + pad) + 4
	local banda = opciones.Banda or 14 -- studs alrededor de la caja de árboles donde se busca la orilla
	local bx0, bx1, bz0, bz1 = minX - banda, maxX + banda, minZ - banda, maxZ + banda
	grabar("Orilla", function()
		local r = respaldo("Orilla")
		r:SetAttribute("AguaY", aguaY)
		t:SetMaterialColor(Enum.Material.Cobblestone, color)
		local piedra, lodo, columnas = 0, 0, 0
		local TILE = 128
		local function esAgua(m) return m == Enum.Material.Water or m == Enum.Material.Air end
		for tx = x0, x1 - 1, TILE do
			for tz = z0, z1 - 1, TILE do
				-- un vóxel extra por lado para ver a los vecinos
				local ax, az = tx - 4, tz - 4
				local reg = Region3.new(Vector3.new(ax, y0, az), Vector3.new(math.min(tx + TILE, x1) + 4, y1, math.min(tz + TILE, z1) + 4))
				local mats, occ = t:ReadVoxels(reg, 4)
				local sx, sy, sz = mats.Size.X, mats.Size.Y, mats.Size.Z
				-- altura del suelo (índice del vóxel sólido más alto) por columna
				local top = {}
				for x = 1, sx do
					top[x] = {}
					for z = 1, sz do
						local h = 0
						for y = sy, 1, -1 do
							if occ[x][y][z] > 0.05 and not esAgua(mats[x][y][z]) then
								h = y
								break
							end
						end
						top[x][z] = h
					end
				end
				local function cy(y) return y0 + (y - 0.5) * 4 end
				local function tierra(x, z) return top[x][z] > 0 and cy(top[x][z]) > aguaY + 2 end
				local cambio = false
				for x = 2, sx - 1 do
					local wx = ax + (x - 0.5) * 4
					for z = 2, sz - 1 do
						local wz = az + (z - 0.5) * 4
						local enBanda = wx >= bx0 and wx <= bx1 and wz >= bz0 and wz <= bz1
						if enBanda and tierra(x, z) then
							local orilla = false
							for dx = -1, 1 do
								for dz = -1, 1 do
									if not tierra(x + dx, z + dz) then
										orilla = true
									end
								end
							end
							if orilla then
								columnas += 1
								for y = 1, top[x][z] do
									local m = mats[x][y][z]
									if occ[x][y][z] > 0.05 and not esAgua(m) then
										if cy(y) <= aguaY + 1 then
											if m ~= Enum.Material.Mud then mats[x][y][z] = Enum.Material.Mud; lodo += 1 end
										elseif m ~= Enum.Material.Cobblestone then
											mats[x][y][z] = Enum.Material.Cobblestone
											piedra += 1
										end
										cambio = true
									end
								end
							end
						end
					end
				end
				if cambio then
					t:WriteVoxels(reg, 4, mats, occ)
				end
			end
		end
		print(string.format("[MejorasMundo] Orilla: %d columnas de orilla, %d vóxeles a piedra gris-café y %d a lodo (agua en Y %.1f)", columnas, piedra, lodo, aguaY))
	end)
end

------------------------------------------------------------------------------
-- 6. Antorchas de pared (datos: DatosAntorchas, de los planos)
------------------------------------------------------------------------------
local function buscarRuta(ruta: string): Instance?
	local cur: Instance? = workspace
	for parte in string.gmatch(ruta, "[^/]+") do
		cur = cur and cur:FindFirstChild(parte)
	end
	return cur
end

function M.Antorchas(opciones)
	opciones = opciones or {}
	local alto = opciones.Alto or 6.5 -- studs sobre el piso
	local rango = opciones.Rango or 14
	local brillo = opciones.Brillo or 0.75
	local sombras = opciones.Sombras == true
	local soloLetra = opciones.Letra -- p. ej. "N" para probar en una sola casa
	local aprobados = ServerStorage:FindFirstChild("MUEBLES APROBADOS")
	local plantilla = aprobados and aprobados:FindFirstChild("Mueble_Antorcha_Pared")
	if not plantilla then
		warn("[MejorasMundo] Falta ServerStorage/MUEBLES APROBADOS/Mueble_Antorcha_Pared")
		return
	end
	local datos = require(script.DatosAntorchas)
	grabar("Antorchas", function()
		local total, avisos = 0, 0
		for _, casa in datos do
			if soloLetra and casa.letra ~= soloLetra then
				continue
			end
			local modelo = workspace:FindFirstChild("Casas") and workspace.Casas:FindFirstChild("CASA_" .. casa.letra) or buscarRuta(casa.ruta)
			if not modelo then
				warn("[MejorasMundo] No encontré la casa " .. casa.ruta)
				continue
			end
			local carpeta = modelo:FindFirstChild("Antorchas")
			if carpeta then
				carpeta:Destroy() -- se vuelven a poner (así se puede correr de nuevo tras ajustar)
			end
			carpeta = Instance.new("Folder")
			carpeta.Name = "Antorchas"
			carpeta.Parent = modelo
			for _, a in casa.antorchas do
				local n = Vector3.new(a.nx, 0, a.nz)
				local pos = Vector3.new(a.x, a.y, a.z)
				-- piso real: rayo hacia abajo un poco adentro del cuarto
				local p = RaycastParams.new()
				p.FilterType = Enum.RaycastFilterType.Exclude
				p.FilterDescendantsInstances = { carpeta }
				local desde = pos + n * 1.5 + Vector3.new(0, 2, 0)
				local hit = workspace:Raycast(desde, Vector3.new(0, -14, 0), p)
				if hit then
					pos = Vector3.new(pos.X, hit.Position.Y + alto, pos.Z)
				else
					avisos += 1
					warn(string.format("[MejorasMundo] CASA_%s antorcha %s %d: no encontré piso, queda a la altura del plano", casa.letra, a.tipo, a.n))
				end
				local t = plantilla:Clone()
				t.Name = string.format("Antorcha_%s_%d", if a.tipo == "puerta" then "Puerta" else "Dentro", a.n)
				local tex = t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart
				local quiero = CFrame.lookAt(pos, pos + n)
				t:PivotTo(quiero * tex.CFrame:ToObjectSpace(t:GetPivot()))
				for _, d in t:GetDescendants() do
					if d:IsA("PointLight") then
						d.Color = LUZ_COLOR
						d.Range = rango
						d.Brightness = brillo
						d:SetAttribute("BrilloBase", brillo)
						d.Shadows = sombras
					elseif d:IsA("BasePart") then
						d.CastShadow = false
					end
				end
				t.Parent = carpeta
				total += 1
			end
		end
		print(string.format("[MejorasMundo] Antorchas: %d puestas (%d avisos). Corre M.Fuegos() después para darles llama de partículas.", total, avisos))
	end)
end

------------------------------------------------------------------------------
-- 7. CASA_A .. CASA_N
------------------------------------------------------------------------------
function M.Casas()
	local datos = require(script.DatosAntorchas)
	grabar("Casas", function()
		local destino = workspace:FindFirstChild("Casas")
		if not destino then
			destino = Instance.new("Folder")
			destino.Name = "Casas"
			destino.Parent = workspace
		end
		local carpetasViejas = {}
		for _, casa in datos do
			local modelo = buscarRuta(casa.ruta)
			if modelo then
				local padre = modelo.Parent
				modelo:SetAttribute("NombreOriginal", modelo.Name)
				modelo:SetAttribute("Letra", casa.letra)
				modelo.Name = "CASA_" .. casa.letra
				modelo.Parent = destino
				CollectionService:AddTag(modelo, "House")
				if padre ~= workspace then
					carpetasViejas[padre] = true
				end
			elseif not destino:FindFirstChild("CASA_" .. casa.letra) then
				warn("[MejorasMundo] No encontré " .. casa.ruta)
			end
		end
		for carpeta in carpetasViejas do
			if #carpeta:GetChildren() == 0 then
				carpeta:Destroy()
			end
		end
		print("[MejorasMundo] Casas renombradas CASA_A..CASA_N en Workspace.Casas (atributo NombreOriginal con el nombre de antes)")
	end)
end

------------------------------------------------------------------------------
-- 8. Antorchas extra en interiores (datos: DatosAntorchasExtra)
------------------------------------------------------------------------------
-- Las casas se movieron/giraron después del 8 dic. Cada casa ya tiene sus antorchas de
-- antes (Antorcha_Dentro_N / Antorcha_Puerta_N): se comparan con sus coordenadas del plano
-- (DatosAntorchas) para saber cuánto se movió y giró la casa en planta; la altura sale de la
-- mediana de lo que subieron (así una antorcha mal puesta no la desvía).
-- Además deja TODAS las antorchas de las casas en Rango/Brillo del plan (20 / 0.75).
local function moverCasa(carpeta: Instance, base)
	local viejos, nuevos, dys = {}, {}, {}
	for _, a in base.antorchas do
		local t = carpeta:FindFirstChild(string.format("Antorcha_%s_%d", if a.tipo == "puerta" then "Puerta" else "Dentro", a.n))
		local tex = t and (t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart)
		if tex then
			table.insert(viejos, Vector2.new(a.x, a.z))
			table.insert(nuevos, Vector2.new(tex.Position.X, tex.Position.Z))
			table.insert(dys, tex.Position.Y - a.y)
		end
	end
	if #viejos < 3 then
		return nil
	end
	local cv, cn = Vector2.zero, Vector2.zero
	for i = 1, #viejos do
		cv += viejos[i]
		cn += nuevos[i]
	end
	cv /= #viejos
	cn /= #nuevos
	local sc, ss = 0, 0
	for i = 1, #viejos do
		local u, w = viejos[i] - cv, nuevos[i] - cn
		sc += u.X * w.X + u.Y * w.Y
		ss += u.X * w.Y - u.Y * w.X
	end
	local ang = math.atan2(ss, sc)
	local co, si = math.cos(ang), math.sin(ang)
	local function rot(v: Vector2): Vector2
		return Vector2.new(v.X * co - v.Y * si, v.X * si + v.Y * co)
	end
	table.sort(dys)
	local dy = dys[math.ceil(#dys / 2)]
	return {
		punto = function(x, y, z)
			local q = rot(Vector2.new(x, z) - cv) + cn
			return Vector3.new(q.X, y + dy, q.Y)
		end,
		normal = function(nx, nz)
			local q = rot(Vector2.new(nx, nz))
			return Vector3.new(q.X, 0, q.Y).Unit
		end,
		grados = math.deg(ang),
		dy = dy,
	}
end

-- Compara las antorchas que ya están con donde deberían estar según DatosAntorchas.
-- Con arreglar=true regresa a su lugar las de adentro que estén a más de 1.5 studs (p. ej. en
-- una azotea). Las de la puerta no: su altura salió del suelo de la calle, que es correcta.
local function revisarOriginales(carpeta: Instance, base, mv, arreglar: boolean?)
	local dxz, dy, arregladas = 0, {}, 0
	for _, a in base.antorchas do
		local t = carpeta:FindFirstChild(string.format("Antorcha_%s_%d", if a.tipo == "puerta" then "Puerta" else "Dentro", a.n))
		local tex = t and (t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart)
		if tex then
			local esperado = mv.punto(a.x, a.y, a.z)
			local d = tex.Position - esperado
			dxz = math.max(dxz, Vector2.new(d.X, d.Z).Magnitude)
			table.insert(dy, string.format("%+.0f", d.Y))
			if arreglar and a.tipo == "dentro" and d.Magnitude > 1.5 then
				local n = mv.normal(a.nx, a.nz)
				t:PivotTo(CFrame.lookAt(esperado, esperado + n) * tex.CFrame:ToObjectSpace(t:GetPivot()))
				arregladas += 1
			end
		end
	end
	return dxz, table.concat(dy, ","), arregladas
end

function M.AntorchasExtra(opciones)
	opciones = opciones or {}
	local rango = opciones.Rango or 20
	local brillo = opciones.Brillo or 0.75
	local soloLetra = opciones.Letra
	local soloRevisar = opciones.SoloRevisar == true
	local aprobados = ServerStorage:FindFirstChild("MUEBLES APROBADOS")
	local plantilla = aprobados and aprobados:FindFirstChild("Mueble_Antorcha_Pared")
	if not plantilla then
		warn("[MejorasMundo] Falta ServerStorage/MUEBLES APROBADOS/Mueble_Antorcha_Pared")
		return
	end
	local base = {}
	for _, c in require(script.DatosAntorchas) do
		base[c.letra] = c
	end
	local casas = workspace:FindFirstChild("Casas")
	grabar("AntorchasExtra", function()
		local total, ajustadas, avisos = 0, 0, 0
		local resumen = {}
		for _, casa in require(script.DatosAntorchasExtra) do
			if soloLetra and casa.letra ~= soloLetra then
				continue
			end
			local modelo = casas and casas:FindFirstChild("CASA_" .. casa.letra)
			local carpeta = modelo and modelo:FindFirstChild("Antorchas")
			if not carpeta then
				warn("[MejorasMundo] CASA_" .. casa.letra .. " no tiene carpeta Antorchas")
				avisos += 1
				continue
			end
			local mv = moverCasa(carpeta, base[casa.letra])
			if not mv then
				warn("[MejorasMundo] CASA_" .. casa.letra .. ": faltan antorchas de antes para ubicarla")
				avisos += 1
				continue
			end
			local dxz, dys = revisarOriginales(carpeta, base[casa.letra], mv)
			print(string.format("[MejorasMundo] CASA_%s giro %.0f°, subió %.1f, antorchas de antes desfasadas %.1f studs en planta, altura %s", casa.letra, mv.grados, mv.dy, dxz, dys))
			if dxz <= 2 and opciones.Reacomodar and not soloRevisar then
				local _, _, k = revisarOriginales(carpeta, base[casa.letra], mv, true)
				print(string.format("[MejorasMundo] CASA_%s: %d antorchas de antes regresadas a su altura del plano", casa.letra, k))
			end
			if dxz > 2 then
				warn("[MejorasMundo] CASA_" .. casa.letra .. ": la referencia no cuadra con las antorchas de antes; la salto")
				avisos += 1
				continue
			end
			table.insert(resumen, string.format("%s+%d(%.0f° dxz%.1f h[%s])", casa.letra, #casa.antorchas, mv.grados, dxz, dys))
			if soloRevisar then
				continue
			end
			for _, viejo in carpeta:GetChildren() do
				if string.sub(viejo.Name, 1, 15) == "Antorcha_Extra_" then
					viejo:Destroy() -- se puede correr otra vez
				end
			end
			local nuevas = Instance.new("Folder")
			nuevas.Name = "_Nuevas"
			nuevas.Parent = carpeta
			for _, a in casa.antorchas do
				local n = mv.normal(a.nx, a.nz)
				local pos = mv.punto(a.x, a.y, a.z)
				local t = plantilla:Clone()
				t.Name = "Antorcha_Extra_" .. a.n
				local tex = t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart
				t:PivotTo(CFrame.lookAt(pos, pos + n) * tex.CFrame:ToObjectSpace(t:GetPivot()))
				for _, d in t:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
					end
				end
				t.Parent = nuevas
				total += 1
			end
			M.Fuegos({ Dentro = nuevas })
			for _, t in nuevas:GetChildren() do
				t.Parent = carpeta
			end
			nuevas:Destroy()
			-- todas las antorchas de la casa: luz del plan
			for _, d in carpeta:GetDescendants() do
				if d:IsA("PointLight") then
					d.Color = LUZ_COLOR
					d.Range = rango
					d.Brightness = brillo
					d:SetAttribute("BrilloBase", brillo)
					d.Shadows = false
					ajustadas += 1
				end
			end
		end
		print(string.format("[MejorasMundo] Antorchas extra: %d puestas, %d luces a rango %d / brillo %.2f, %d avisos. %s",
			total, ajustadas, rango, brillo, avisos, table.concat(resumen, " ")))
	end)
end

------------------------------------------------------------------------------
-- 9. Calmécac y mercado (datos: DatosAntorchasEdificios)
------------------------------------------------------------------------------
-- Antorchas de pared en cuartos y galerías techadas (mismas que las casas) y fuegos de pie
-- en patios y plaza (tlecuilli de pedestal y antorchas de ocote). Todo va a una carpeta
-- "Antorchas" dentro del edificio; se puede correr otra vez (la borra y la vuelve a poner).
-- Antes revisa que el edificio siga donde estaba cuando se hizo el plano (caja de sus Colision).
local function plantillaMueble(nombre: string): Instance?
	for _, ruta in { "MUEBLES APROBADOS", "Recinto/Muebles" } do
		local cur: Instance? = ServerStorage
		for parte in string.gmatch(ruta, "[^/]+") do
			cur = cur and cur:FindFirstChild(parte)
		end
		local t = cur and cur:FindFirstChild(nombre)
		if t then
			return t
		end
	end
	return nil
end

local function cajaColisiones(modelo: Instance): { number }?
	local carpeta = modelo:FindFirstChild("Colisiones")
	if not carpeta then
		return nil
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in carpeta:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Colision" then
			x0, x1 = math.min(x0, p.Position.X), math.max(x1, p.Position.X)
			z0, z1 = math.min(z0, p.Position.Z), math.max(z1, p.Position.Z)
		end
	end
	if x0 == math.huge then
		return nil
	end
	return { x0, x1, z0, z1 }
end

function M.AntorchasEdificios(opciones)
	opciones = opciones or {}
	local soloEdificio = opciones.Edificio -- "Calmecac" o "Mercado"
	local soloRevisar = opciones.SoloRevisar == true
	local pared = plantillaMueble("Mueble_Antorcha_Pared")
	if not pared then
		warn("[MejorasMundo] Falta Mueble_Antorcha_Pared en MUEBLES APROBADOS")
		return
	end
	grabar("AntorchasEdificios", function()
		local resumen, avisos = {}, 0
		for _, e in require(script.DatosAntorchasEdificios) do
			if soloEdificio and e.edificio ~= soloEdificio then
				continue
			end
			local modelo = buscarRuta(e.ruta)
			local caja = modelo and cajaColisiones(modelo)
			if not caja then
				warn("[MejorasMundo] No encontré " .. e.ruta .. " con su carpeta Colisiones")
				avisos += 1
				continue
			end
			local dif = 0
			for i = 1, 4 do
				dif = math.max(dif, math.abs(caja[i] - e.caja[i]))
			end
			print(string.format("[MejorasMundo] %s: caja de colisiones X %.1f..%.1f Z %.1f..%.1f (plano: diferencia %.1f studs)",
				e.edificio, caja[1], caja[2], caja[3], caja[4], dif))
			if dif > 2 then
				warn("[MejorasMundo] " .. e.edificio .. " ya no está donde dice el plano; no pongo nada")
				avisos += 1
				continue
			end
			if soloRevisar then
				continue
			end
			local vieja = modelo:FindFirstChild("Antorchas")
			if vieja then
				vieja:Destroy()
			end
			local nuevas = Instance.new("Folder")
			nuevas.Name = "Antorchas"
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { nuevas }
			local sinMuro, sinPiso = 0, 0
			for _, a in e.antorchas do
				local n = Vector3.new(a.nx, 0, a.nz)
				local pos = Vector3.new(a.x, a.y, a.z)
				local t = pared:Clone()
				t.Name = "Antorcha_" .. a.n
				t:SetAttribute("Rango", 20)
				t:SetAttribute("Brillo", 0.75)
				local tex = t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart
				t:PivotTo(CFrame.lookAt(pos, pos + n) * tex.CFrame:ToObjectSpace(t:GetPivot()))
				t.Parent = nuevas
				if not workspace:Raycast(pos + n * 1.5, -n * 4, rp) then
					sinMuro += 1
				end
			end
			for _, f in e.libres do
				local plantilla = plantillaMueble(f.tipo)
				if not plantilla then
					warn("[MejorasMundo] Falta la plantilla " .. f.tipo)
					avisos += 1
					continue
				end
				local t = plantilla:Clone()
				t.Name = (if string.find(f.tipo, "Ocote") then "Ocote_" else "Tlecuilli_") .. f.n
				t:SetAttribute("Rango", f.rango)
				t:SetAttribute("Brillo", f.brillo)
				local cf, size = t:GetBoundingBox()
				local piv = t:GetPivot()
				local d = cf.Position - piv.Position
				local destino = Vector3.new(f.x - d.X, f.piso + size.Y / 2 - d.Y, f.z - d.Z)
				t:PivotTo(CFrame.new(destino) * piv.Rotation)
				t.Parent = nuevas
				local hit = workspace:Raycast(Vector3.new(f.x, f.piso + 3, f.z), Vector3.new(0, -6, 0), rp)
				if not hit or math.abs(hit.Position.Y - f.piso) > 1 then
					sinPiso += 1
				end
			end
			for _, d in nuevas:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false
				end
			end
			nuevas.Parent = modelo
			M.Fuegos({ Dentro = nuevas })
			local luces = 0
			for _, t in nuevas:GetChildren() do
				for _, d in t:GetDescendants() do
					if d:IsA("PointLight") then
						d.Color = LUZ_COLOR
						d.Range = t:GetAttribute("Rango")
						d.Brightness = t:GetAttribute("Brillo")
						d:SetAttribute("BrilloBase", t:GetAttribute("Brillo"))
						d.Shadows = false
						luces += 1
					end
				end
			end
			if sinMuro + sinPiso > 0 then
				warn(string.format("[MejorasMundo] %s: %d antorchas sin muro detrás y %d fuegos sin piso abajo (revisar)", e.edificio, sinMuro, sinPiso))
			end
			table.insert(resumen, string.format("%s %d de pared + %d de pie (%d luces, sin muro %d, sin piso %d)",
				e.edificio, #e.antorchas, #e.libres, luces, sinMuro, sinPiso))
		end
		print(string.format("[MejorasMundo] Antorchas en edificios: %s. %d avisos.", table.concat(resumen, "; "), avisos))
	end)
end

------------------------------------------------------------------------------
-- 10. Luces tenues: templos, juego de pelota y coatepantli (datos: DatosLucesTenues)
------------------------------------------------------------------------------
-- Todo va a una carpeta "Luces_Noche" dentro de cada modelo (se borra y se vuelve a poner).
-- Los fuegos de pie buscan el piso con un rayo hacia abajo contra las Colisiones del modelo.
-- El coatepantli se lee en vivo (ya se cortó en el centro palaciego): una antorcha de pared
-- por tramo de muro en la cara que da a la plaza y un pebetero frente a cada torre de puerta.
local function colocarDePie(t: Model, x: number, piso: number, z: number)
	local cf, size = t:GetBoundingBox()
	local piv = t:GetPivot()
	local d = cf.Position - piv.Position
	t:PivotTo(CFrame.new(Vector3.new(x - d.X, piso + size.Y / 2 - d.Y, z - d.Z)) * piv.Rotation)
end

local function prepararLuz(t: Instance, rango: number, brillo: number)
	t:SetAttribute("Rango", rango)
	t:SetAttribute("Brillo", brillo)
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
end

local function carpetaNueva(modelo: Instance, nombre: string?): Folder
	nombre = nombre or "Luces_Noche"
	local vieja = modelo:FindFirstChild(nombre)
	if vieja then
		vieja:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = nombre :: string
	return f
end

-- fuegoRoblox = true deja el Fire de Roblox (sin humo) y solo oculta el cono amarillo;
-- si no, M.Fuegos lo cambia por partículas.
local function encender(carpeta: Folder, fuegoRoblox: boolean?)
	if fuegoRoblox then
		for _, f in carpeta:GetDescendants() do
			if f:IsA("Fire") then
				f.Enabled = true
				local humo = f.Parent and f.Parent:FindFirstChildOfClass("Smoke")
				if humo then
					humo:Destroy()
				end
			elseif f:IsA("BasePart") and string.sub(f.Name, 1, 5) == "Fuego" then
				f:SetAttribute("TranspOrig", 1)
				f.Transparency = 1
			end
		end
	else
		M.Fuegos({ Dentro = carpeta })
	end
	local n = 0
	for _, t in carpeta:GetChildren() do
		for _, d in t:GetDescendants() do
			if d:IsA("PointLight") then
				d.Color = LUZ_COLOR
				d.Range = t:GetAttribute("Rango")
				d.Brightness = t:GetAttribute("Brillo")
				d:SetAttribute("BrilloBase", t:GetAttribute("Brillo"))
				d.Shadows = false
				n += 1
			end
		end
	end
	return n
end

local function topeColisiones(carpeta: Instance, x: number, z: number, desde: number, hasta: number)
	local mejor: number? = nil
	for _, p in carpeta:GetDescendants() do
		if p:IsA("BasePart") and math.abs(p.CFrame.UpVector.Y) > 0.99 then
			local l = p.CFrame:PointToObjectSpace(Vector3.new(x, p.Position.Y, z))
			if math.abs(l.X) <= p.Size.X / 2 and math.abs(l.Z) <= p.Size.Z / 2 then
				local arriba = p.Position.Y + math.abs(p.CFrame.UpVector.Y) * p.Size.Y / 2
				if arriba >= desde and arriba <= hasta and (not mejor or arriba > mejor) then
					mejor = arriba
				end
			end
		end
	end
	if not mejor then
		return nil
	end
	return { Position = Vector3.new(x, mejor, z), Normal = Vector3.yAxis }
end

function M.LucesTenues(opciones)
	opciones = opciones or {}
	local datos = require(script.DatosLucesTenues)
	local pared = plantillaMueble("Mueble_Antorcha_Pared")
	local pebetero = plantillaMueble("Mueble_Pebetero_Columna")
	grabar("LucesTenues", function()
		local resumen, avisos = {}, 0
		-- fuegos de pie por edificio
		local porEdificio = {}
		for _, f in datos.fuegos do
			porEdificio[f.edificio] = porEdificio[f.edificio] or {}
			table.insert(porEdificio[f.edificio], f)
		end
		for nombre, lista in porEdificio do
			-- el Templo Mayor ya no es un modelo (desde el v7 sus piezas y colisiones están sueltas en
			-- Workspace): su carpeta va en Workspace como Luces_Noche_Templo_Mayor
			local modelo = workspace:FindFirstChild(nombre)
			local col = modelo and modelo:FindFirstChild("Colisiones")
			local nombreCarpeta = "Luces_Noche"
			if not modelo then
				modelo = workspace
				col = workspace:FindFirstChild("Colisiones")
				nombreCarpeta = "Luces_Noche_" .. nombre
			end
			if not col then
				warn("[MejorasMundo] No encontré " .. nombre .. " con Colisiones")
				avisos += 1
				continue
			end
			local carpeta = carpetaNueva(modelo :: Instance, nombreCarpeta)
			local rpTodo = RaycastParams.new()
			rpTodo.FilterType = Enum.RaycastFilterType.Exclude
			rpTodo.FilterDescendantsInstances = { carpeta }
			local puestos, inclinados = 0, 0
			for _, f in lista do
				local plantilla = plantillaMueble(f.tipo)
				-- piso: la cara de arriba de una colisión a ±3 studs de la altura esperada (sin rayos:
				-- algunas colisiones tienen CanQuery apagado); si no hay, rayo corto desde arriba de la
				-- altura esperada; si tampoco, la altura esperada
				local hit = topeColisiones(col :: Instance, f.x, f.z, f.piso - 3, f.piso + 3)
					or workspace:Raycast(Vector3.new(f.x, f.piso + 6, f.z), Vector3.new(0, -14, 0), rpTodo)
				if not hit or math.abs(hit.Position.Y - f.piso) > 3 then
					hit = { Position = Vector3.new(f.x, f.piso, f.z), Normal = Vector3.yAxis }
				end
				if not plantilla or not hit then
					warn(string.format("[MejorasMundo] %s fuego %d: sin %s", nombre, f.n, if plantilla then "piso" else "plantilla"))
					avisos += 1
					continue
				end
				if hit.Normal.Y < 0.95 then
					inclinados += 1
				end
				local t = plantilla:Clone()
				t.Name = "Fuego_" .. f.n
				prepararLuz(t, f.rango, f.brillo)
				colocarDePie(t, f.x, hit.Position.Y, f.z)
				t.Parent = carpeta
				puestos += 1
			end
			carpeta.Parent = modelo :: Instance
			local luces = encender(carpeta)
			table.insert(resumen, string.format("%s %d (luces %d, en piso inclinado %d)", nombre, puestos, luces, inclinados))
		end
		-- coatepantli
		local coate = workspace:FindFirstChild("Coatepantli")
		local col = coate and coate:FindFirstChild("Colisiones")
		if col and pared and pebetero then
			local carpeta = carpetaNueva(coate)
			local cfg = datos.coatepantli
			local centro = Vector3.new(cfg.centro[1], 0, cfg.centro[2])
			local tramos, puertas = 0, 0
			for _, p in col:GetChildren() do
				if not p:IsA("BasePart") or p.Name ~= "Colision" then
					continue
				end
				local s, cf = p.Size, p.CFrame
				local largo, ancho, lado
				if s.X >= s.Z then
					largo, ancho, lado = s.X, s.Z, cf.LookVector
				else
					largo, ancho, lado = s.Z, s.X, cf.RightVector
				end
				local n = Vector3.new(lado.X, 0, lado.Z).Unit
				local c = p.Position
				if n:Dot(centro - Vector3.new(c.X, 0, c.Z)) < 0 then
					n = -n
				end
				if math.abs(s.Y - 8.9) < 1 and largo >= 40 and ancho >= 20 and ancho <= 35 then
					local pos = Vector3.new(c.X, c.Y - s.Y / 2 + 5, c.Z) + n * (ancho / 2 + 0.5)
					local t = pared:Clone()
					tramos += 1
					t.Name = "Antorcha_" .. tramos
					local tex = t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart
					t:PivotTo(CFrame.lookAt(pos, pos + n) * tex.CFrame:ToObjectSpace(t:GetPivot()))
					prepararLuz(t, cfg.rango, cfg.brillo)
					t.Parent = carpeta
				elseif s.Y > 30 and largo >= 35 then
					local q = Vector3.new(c.X, 0, c.Z) + n * (ancho / 2 + 5)
					local hit = workspace:Raycast(Vector3.new(q.X, c.Y + s.Y, q.Z), Vector3.new(0, -s.Y * 2, 0))
					if hit then
						local t = pebetero:Clone()
						puertas += 1
						t.Name = "Pebetero_" .. puertas
						prepararLuz(t, 18, 0.55)
						colocarDePie(t, q.X, hit.Position.Y, q.Z)
						t.Parent = carpeta
					end
				end
			end
			carpeta.Parent = coate
			local luces = encender(carpeta)
			table.insert(resumen, string.format("Coatepantli %d antorchas + %d pebeteros (luces %d)", tramos, puertas, luces))
		else
			warn("[MejorasMundo] No encontré Coatepantli/Colisiones o las plantillas")
			avisos += 1
		end
		print(string.format("[MejorasMundo] Luces tenues: %s. %d avisos.", table.concat(resumen, "; "), avisos))
	end)
end

------------------------------------------------------------------------------
-- 11. Luz austera en los canales de las chinampas (datos: DatosLucesCanales)
------------------------------------------------------------------------------
-- Una antorcha de pared en el marco de la puerta de cada embarcadero (mirando al agua) y una
-- antorcha de ocote en la orilla donde no hay embarcadero en 170 studs. Todo va a
-- Workspace.TenochtitlanDetalles.Luces_Canales (se borra y se vuelve a poner).
function M.LucesCanales(opciones)
	opciones = opciones or {}
	local rango = opciones.Rango or 20
	local brillo = opciones.Brillo or 0.7
	local fuegoRoblox = opciones.FuegoRoblox ~= false -- Max: usar el Fire de Roblox
	local det = workspace:FindFirstChild("TenochtitlanDetalles")
	local muelles = det and det:FindFirstChild("Embarcaderos")
	local pared = plantillaMueble("Mueble_Antorcha_Pared")
	local ocote = plantillaMueble("Mueble_Antorcha_Ocote")
	if not (muelles and pared and ocote) then
		warn("[MejorasMundo] Faltan TenochtitlanDetalles.Embarcaderos o las plantillas")
		return
	end
	grabar("LucesCanales", function()
		local carpeta = carpetaNueva(det :: Instance, "Luces_Canales")
		local enMuelle, enOrilla, avisos = 0, 0, 0
		for _, m in muelles:GetChildren() do
			local postes, cubierta = {}, nil
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") then
					if p.Size.Y > 12 and p.Size.X < 2 and p.Size.Z < 2 then
						table.insert(postes, p)
					elseif p.Size.Y <= 1.2 and math.max(p.Size.X, p.Size.Z) >= 12 then
						cubierta = p
					end
				end
			end
			if #postes < 2 or not cubierta then
				avisos += 1
				continue
			end
			local medio = (postes[1].Position + postes[2].Position) / 2
			local d = cubierta.Position - medio
			local n = Vector3.new(d.X, 0, d.Z)
			if n.Magnitude < 0.5 then
				avisos += 1
				continue
			end
			n = n.Unit
			local poste = postes[1]
			local pos = Vector3.new(poste.Position.X, poste.Position.Y + 2.8, poste.Position.Z) + n * (poste.Size.X / 2 + 0.5)
			local t = pared:Clone()
			enMuelle += 1
			t.Name = "Muelle_" .. enMuelle
			local tex = t:FindFirstChild("Antorcha_Pared_Tex") or t.PrimaryPart
			t:PivotTo(CFrame.lookAt(pos, pos + n) * tex.CFrame:ToObjectSpace(t:GetPivot()))
			prepararLuz(t, rango, brillo)
			t.Parent = carpeta
		end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { workspace.Terrain }
		rp.IgnoreWater = true
		for _, o in require(script.DatosLucesCanales) do
			local hit = workspace:Raycast(Vector3.new(o.x, 120, o.z), Vector3.new(0, -100, 0), rp)
			if not hit or hit.Position.Y < 49 then
				avisos += 1
				continue
			end
			local t = ocote:Clone()
			enOrilla += 1
			t.Name = "Orilla_" .. o.n
			prepararLuz(t, rango + 2, brillo)
			colocarDePie(t, o.x, hit.Position.Y, o.z)
			t.Parent = carpeta
		end
		carpeta.Parent = det
		local luces = encender(carpeta, fuegoRoblox)
		print(string.format("[MejorasMundo] Canales: %d antorchas en embarcaderos, %d en la orilla (%d luces), %d avisos",
			enMuelle, enOrilla, luces, avisos))
	end)
end


------------------------------------------------------------------------------
-- 12. Volver al Fire de Roblox (Max, 2026-12-10): cambia las llamas de partículas de las
-- antorchas de edificios, templos y coatepantli por un Fire. El Fire va donde estaba la
-- llama (en LlamaFX si M.AjustarLlamas la subió). Las luces no cambian.
------------------------------------------------------------------------------
local function carpetasDeLuces(): { Instance }
	local lista = {}
	local function meter(x: Instance?)
		if x then
			table.insert(lista, x)
		end
	end
	local calm = workspace:FindFirstChild("Calmecac")
	meter(calm and calm:FindFirstChild("Antorchas"))
	local modelo = workspace:FindFirstChild("Model")
	local mercado = modelo and modelo:FindFirstChild("Mercado")
	meter(mercado and mercado:FindFirstChild("Antorchas"))
	for _, nombre in { "Templos_Gemelos", "Templo_Quetzalcoatl", "Juego_de_Pelota", "Coatepantli" } do
		local m = workspace:FindFirstChild(nombre)
		meter(m and m:FindFirstChild("Luces_Noche"))
	end
	meter(workspace:FindFirstChild("Luces_Noche_Templo_Mayor"))
	return lista
end

function M.FuegoRoblox(opciones)
	opciones = opciones or {}
	-- Todo = true: todas las llamas de M.Fuegos en Workspace (casas, muebles, fogones)
	local carpetas = opciones.Carpetas or (if opciones.Todo then { workspace } else carpetasDeLuces())
	grabar("FuegoRoblox", function()
		local resumen = {}
		local total = 0
		for _, carpeta in carpetas do
			local n = 0
			local padres = {}
			-- solo llamas puestas por M.Fuegos (Llama con nuestra textura); el humo o vapor
			-- de otros muebles no se toca
			for _, e in carpeta:GetDescendants() do
				if e:IsA("ParticleEmitter") and e.Name == "Llama" and e.Texture == TEX_FUEGO then
					padres[e.Parent] = true
				end
			end
			for padre in padres do
				local llama = padre:FindFirstChild("Llama")
				local S = 2
				local encendido = true
				if llama and llama:IsA("ParticleEmitter") then
					S = math.clamp(llama.Size.Keypoints[1].Value / 0.30, 1.5, 8)
					encendido = llama.Enabled
				end
				for _, e in padre:GetChildren() do
					if e:IsA("ParticleEmitter") and NOMBRES_FX[e.Name] then
						e:Destroy()
					end
				end
				if llama and not padre:FindFirstChildOfClass("Fire") then
					local f = Instance.new("Fire")
					f.Size = S
					f.Heat = math.clamp(S * 2, 4, 12)
					f.Enabled = encendido
					f.Parent = padre
					n += 1
				end
			end
			total += n
			table.insert(resumen, carpeta:GetFullName() .. " " .. n)
		end
		print("[MejorasMundo] Fuego de Roblox: " .. total .. " fuegos (" .. table.concat(resumen, ", ") .. ")")
	end)
end


------------------------------------------------------------------------------
-- 13. Volcanes lejanos (Popocatépetl humeante e Iztaccíhuatl) al sureste
------------------------------------------------------------------------------
-- Toma los modelos importados (Popocatepetl.glb / Iztaccihuatl.glb, en Workspace o
-- ServerStorage), los pone en Workspace.Volcanes sin colisión ni sombras y siempre cargados
-- (aunque haya StreamingEnabled). Este = +X, sur = +Z. Escala y lugar se ajustan con opciones.
-- El glb ya viene en studs (el importador lee 1 unidad = 1 stud) y cada pieza mide menos de
-- 2048 (límite de MeshPart): no escalar a más de 1.1 o Roblox aplasta las piezas.
local VOLCANES = {
	-- x, z = centro de la base; giro = grados alrededor de Y
	Popocatepetl = { x = 6800, z = 4900, giro = 0 },
	Iztaccihuatl = { x = 7800, z = 1000, giro = 0 },
}

local function buscarModelo(nombre: string): Model?
	for _, lugar in { workspace, game:GetService("ServerStorage") } do
		for _, d in lugar:GetDescendants() do
			-- el importado puede llamarse Popocatepetl o Popocatepetl_v2 (el último gana)
			if d:IsA("Model") and string.sub(d.Name, 1, #nombre) == nombre and d.Parent ~= workspace:FindFirstChild("Volcanes")
				and d:FindFirstChildWhichIsA("MeshPart", true) then
				return d
			end
		end
	end
	return nil
end

function M.Volcanes(opciones)
	opciones = opciones or {}
	local escala = opciones.Escala or 1
	local baseY = opciones.BaseY or 20
	grabar("Volcanes", function()
		local carpeta = workspace:FindFirstChild("Volcanes")
		if not carpeta then
			carpeta = Instance.new("Model")
			carpeta.Name = "Volcanes"
			carpeta.Parent = workspace
		end
		if carpeta:IsA("Model") then
			carpeta.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end
		local resumen = {}
		for nombre, d in VOLCANES do
			-- un importado nuevo reemplaza al que ya estaba en Workspace.Volcanes
			local nuevo = buscarModelo(nombre)
			local m = nuevo or carpeta:FindFirstChild(nombre)
			if not m then
				table.insert(resumen, nombre .. " NO encontrado")
				continue
			end
			if nuevo then
				local viejo = carpeta:FindFirstChild(nombre)
				if viejo then
					viejo:Destroy()
				end
			end
			m.Name = nombre
			m.Parent = carpeta
			if escala ~= 1 then
				m:ScaleTo(m:GetScale() * escala)
			end
			local partes = 0
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
					p.CanTouch = false
					p.CastShadow = false
					p.Locked = true
					partes += 1
					if string.find(p.Name, "Fumarola") or (p.Parent and string.find(p.Parent.Name, "Fumarola")) then
						p.Material = Enum.Material.SmoothPlastic
						p.Color = Color3.fromRGB(206, 201, 196)
						p.Transparency = 0.35
						if p:IsA("MeshPart") then
							p.TextureID = ""
						end
					else
						p.Material = Enum.Material.SmoothPlastic
					end
				end
			end
			local x = opciones[nombre .. "X"] or d.x
			local z = opciones[nombre .. "Z"] or d.z
			local cf, size = m:GetBoundingBox()
			local piv = m:GetPivot()
			-- centro de la base de las faldas (sin la fumarola) en (x, baseY, z)
			local ref = cf
			local refSize = size
			local faldas = {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and not string.find(p:GetFullName(), "Fumarola") then
					table.insert(faldas, p)
				end
			end
			if #faldas > 0 then
				local mn, mx = Vector3.new(math.huge, math.huge, math.huge), -Vector3.new(math.huge, math.huge, math.huge)
				for _, p in faldas do
					local h = p.Size / 2
					mn = mn:Min(p.Position - h)
					mx = mx:Max(p.Position + h)
				end
				ref = CFrame.new((mn + mx) / 2)
				refSize = mx - mn
			end
			local base = ref.Position - Vector3.new(0, refSize.Y / 2, 0)
			local offset = piv.Position - base
			m:PivotTo(CFrame.new(Vector3.new(x, baseY, z) + offset) * CFrame.Angles(0, math.rad(opciones[nombre .. "Giro"] or d.giro), 0) * piv.Rotation)
			local _, s2 = m:GetBoundingBox()
			table.insert(resumen, string.format("%s %d piezas, %.0f x %.0f x %.0f", nombre, partes, s2.X, s2.Y, s2.Z))
		end
		print("[MejorasMundo] Volcanes: " .. table.concat(resumen, "; "))
	end)
end

return M
