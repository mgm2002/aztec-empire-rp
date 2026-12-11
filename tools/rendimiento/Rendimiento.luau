-- tools/rendimiento/Rendimiento.luau
-- Cambios de rendimiento al mapa de MALLAS (pedido de Max, 2026-12-11).
-- Se corre una vez desde la barra de comandos de Studio (modo edición):
--
--   local M = loadstring(<este archivo>)()
--   M.Todo()            -- Sombras + Colisiones + Streaming + Scripts
--   M.Todo({SoloRevisar=true})  -- solo cuenta, no cambia nada
--   M.Revertir()        -- deshace todo lo de abajo
--
-- Todo es reversible: cada pieza cambiada guarda lo que tenía en atributos
-- (PerfSombra, PerfCol, PerfLOD) y los scripts quitados quedan en
-- ServerStorage._Respaldo_Rendimiento con su ruta original.

local M = {}

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

local BACKUP_NAME = "_Respaldo_Rendimiento"

-- Reglas (ver tools/rendimiento/README.md) ---------------------------------

-- Sin sombra: todo lo que cuelga de estas carpetas...
local SHADOW_FOLDER_NAMES = { Mobiliario = true, Muebles = true }
local SHADOW_PATHS = {
	{ "Muebles_Imperiales" },
	{ "TenochtitlanDetalles", "Hojas" },
	{ "TenochtitlanDetalles", "Estacas" },
	{ "TenochtitlanDetalles", "Embarcaderos" },
	{ "TenochtitlanDetalles", "Luces_Canales" },
}
-- ...las piezas del tzompantli más chicas que esto (calaveras y estacas;
-- la plataforma y las torres conservan su sombra)...
local TZOMPANTLI_MAX = 20
-- ...y cualquier pieza chica del mapa (adornos).
local SMALL_SHADOW = 4

-- Sin colisión: las estacas de las chinampas (ni tocar ni rayos) y los adornos
-- muy chicos (ni chocar ni tocar). Los muebles tienen sus propias reglas
-- (muebles-colision): no se tocan.
local SMALL_COLLISION = 2

-- Streaming
local STREAMING_TARGET = 512
local LOD_MIN_SIZE = 40 -- modelos de Workspace (o casas) más grandes que esto

-- Scripts viejos que ya reemplazó el código del repo o que sobran
local OLD_SCRIPTS = {
	{ "Workspace", "Sprint on shift" },
	{ "ServerScriptService", "CicloDia" },
	{ "StarterPlayer", "StarterPlayerScripts", "CicloDiaCliente" },
}

-- Utilidades ---------------------------------------------------------------

local function maxSize(p: BasePart): number
	local s = p.Size
	return math.max(s.X, s.Y, s.Z)
end

local function find(root: Instance, path: { string }): Instance?
	local node: Instance? = root
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function inCharacter(d: Instance): boolean
	local model = d:FindFirstAncestorOfClass("Model")
	while model do
		if Players:GetPlayerFromCharacter(model) then
			return true
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function underFurniture(d: Instance): boolean
	local node = d.Parent
	while node and node ~= Workspace do
		if SHADOW_FOLDER_NAMES[node.Name] or node.Name == "Muebles_Imperiales" or node.Name == "Interaccion" then
			return true
		end
		node = node.Parent
	end
	return false
end

local function hasPrompt(p: Instance): boolean
	return p:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
end

local function report(lines: { string })
	for _, line in lines do
		print("[Rendimiento] " .. line)
	end
end

-- Sombras ------------------------------------------------------------------

function M.Sombras(opts: { SoloRevisar: boolean? }?)
	local dry = opts and opts.SoloRevisar
	local count: { [string]: number } = {}
	local function off(p: BasePart, group: string)
		if p.CastShadow and p.Transparency < 1 then
			count[group] = (count[group] or 0) + 1
			if not dry then
				p:SetAttribute("PerfSombra", true)
				p.CastShadow = false
			end
		end
	end
	local function offAll(root: Instance, group: string)
		if root:IsA("BasePart") then
			off(root, group)
		end
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				off(d, group)
			end
		end
	end

	for _, d in Workspace:GetDescendants() do
		if (d:IsA("Folder") or d:IsA("Model")) and SHADOW_FOLDER_NAMES[d.Name] then
			offAll(d, "muebles")
		end
	end
	for _, path in SHADOW_PATHS do
		local root = find(Workspace, path)
		if root then
			offAll(root, path[#path])
		end
	end
	local tz = Workspace:FindFirstChild("Tzompantli")
	if tz then
		for _, d in tz:GetDescendants() do
			if d:IsA("BasePart") and maxSize(d) < TZOMPANTLI_MAX then
				off(d, "tzompantli")
			end
		end
	end
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("Terrain") and maxSize(d) < SMALL_SHADOW and not inCharacter(d) then
			off(d, "adornos chicos")
		end
	end

	local lines = {}
	local total = 0
	for group, n in count do
		total += n
		table.insert(lines, `sombra {if dry then "se quitaría" else "quitada"}: {group} {n}`)
	end
	table.insert(lines, `sombra total: {total}`)
	report(lines)
	return total
end

-- Colisiones ---------------------------------------------------------------

local function saveCol(p: BasePart)
	if p:GetAttribute("PerfCol") == nil then
		p:SetAttribute(
			"PerfCol",
			(if p.CanCollide then "1" else "0") .. (if p.CanTouch then "1" else "0") .. (if p.CanQuery then "1" else "0")
		)
	end
end

function M.Colisiones(opts: { SoloRevisar: boolean? }?)
	local dry = opts and opts.SoloRevisar
	local stakes, small = 0, 0
	local estacas = find(Workspace, { "TenochtitlanDetalles", "Estacas" })
	if estacas then
		for _, d in estacas:GetDescendants() do
			if d:IsA("BasePart") and (d.CanCollide or d.CanTouch or d.CanQuery) then
				stakes += 1
				if not dry then
					saveCol(d)
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
				end
			end
		end
	end
	for _, d in Workspace:GetDescendants() do
		if
			d:IsA("BasePart")
			and not d:IsA("Terrain")
			and not d:IsA("Seat")
			and not d:IsA("VehicleSeat")
			and (d.CanCollide or d.CanTouch)
			and maxSize(d) < SMALL_COLLISION
			and not inCharacter(d)
			and not underFurniture(d)
			and not hasPrompt(d)
			and not (estacas and d:IsDescendantOf(estacas))
		then
			small += 1
			if not dry then
				saveCol(d)
				d.CanCollide = false
				d.CanTouch = false
			end
		end
	end
	report({
		`estacas sin colisión: {stakes}`,
		`adornos chicos (<{SMALL_COLLISION} studs) sin colisión: {small}`,
	})
	return stakes + small
end

-- Streaming ----------------------------------------------------------------

local function lodCandidates(): { Model }
	local list = {}
	local function consider(m: Instance)
		if m:IsA("Model") then
			local _, size = m:GetBoundingBox()
			if math.max(size.X, size.Y, size.Z) >= LOD_MIN_SIZE then
				table.insert(list, m)
			end
		end
	end
	for _, c in Workspace:GetChildren() do
		consider(c)
	end
	local casas = Workspace:FindFirstChild("Casas")
	if casas then
		for _, c in casas:GetChildren() do
			consider(c)
		end
	end
	return list
end

function M.Streaming(opts: { SoloRevisar: boolean? }?)
	local dry = opts and opts.SoloRevisar
	local lines = { `streaming: radio {Workspace.StreamingTargetRadius} -> {STREAMING_TARGET}` }
	local models = lodCandidates()
	local changed = 0
	for _, m in models do
		if m.LevelOfDetail ~= Enum.ModelLevelOfDetail.StreamingMesh then
			changed += 1
			if not dry then
				if m:GetAttribute("PerfLOD") == nil then
					m:SetAttribute("PerfLOD", m.LevelOfDetail.Name)
				end
				m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
			end
		end
	end
	if not dry then
		if Workspace:GetAttribute("PerfStreamingOrig") == nil then
			Workspace:SetAttribute("PerfStreamingOrig", Workspace.StreamingTargetRadius)
		end
		Workspace.StreamingTargetRadius = STREAMING_TARGET
	end
	table.insert(lines, `modelos con versión simple de lejos (LevelOfDetail StreamingMesh): {changed}`)
	report(lines)
	return changed
end

-- Scripts viejos -------------------------------------------------------------

local function backupFolder(): Folder
	local f = ServerStorage:FindFirstChild(BACKUP_NAME)
	if not f then
		f = Instance.new("Folder")
		f.Name = BACKUP_NAME
		f.Parent = ServerStorage
	end
	return f :: Folder
end

function M.Scripts(opts: { SoloRevisar: boolean? }?)
	local dry = opts and opts.SoloRevisar
	local lines = {}
	for _, path in OLD_SCRIPTS do
		local service = game:GetService(path[1])
		local rest = table.move(path, 2, #path, 1, {})
		local s = find(service, rest)
		if s and (s:IsA("Script") or s:IsA("LocalScript")) then
			table.insert(lines, `script {if dry then "se respaldaría" else "respaldado"}: {s:GetFullName()}`)
			if not dry then
				s:SetAttribute("PerfPadre", s.Parent and s.Parent:GetFullName() or "")
				s.Enabled = false
				s.Parent = backupFolder()
			end
		end
	end
	if #lines == 0 then
		table.insert(lines, "scripts viejos: ninguno")
	end
	report(lines)
end

-- Todo / Revertir ------------------------------------------------------------

function M.Todo(opts: { SoloRevisar: boolean? }?)
	M.Sombras(opts)
	M.Colisiones(opts)
	M.Streaming(opts)
	M.Scripts(opts)
	print("[Rendimiento] listo" .. (if opts and opts.SoloRevisar then " (solo revisión)" else ""))
end

local function resolve(path: string): Instance?
	local node: Instance? = game
	for name in string.gmatch(path, "[^%.]+") do
		if node == game then
			node = game:FindFirstChild(name) or game:GetService(name)
		else
			node = node and node:FindFirstChild(name)
		end
	end
	return node
end

function M.Revertir()
	local sh, col, lod = 0, 0, 0
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("PerfSombra") then
				d.CastShadow = true
				d:SetAttribute("PerfSombra", nil)
				sh += 1
			end
			local c = d:GetAttribute("PerfCol")
			if type(c) == "string" and #c == 3 then
				d.CanCollide = string.sub(c, 1, 1) == "1"
				d.CanTouch = string.sub(c, 2, 2) == "1"
				d.CanQuery = string.sub(c, 3, 3) == "1"
				d:SetAttribute("PerfCol", nil)
				col += 1
			end
		elseif d:IsA("Model") then
			local l = d:GetAttribute("PerfLOD")
			if type(l) == "string" then
				d.LevelOfDetail = (Enum.ModelLevelOfDetail :: any)[l]
				d:SetAttribute("PerfLOD", nil)
				lod += 1
			end
		end
	end
	local r = Workspace:GetAttribute("PerfStreamingOrig")
	if type(r) == "number" then
		Workspace.StreamingTargetRadius = r
		Workspace:SetAttribute("PerfStreamingOrig", nil)
	end
	local f = ServerStorage:FindFirstChild(BACKUP_NAME)
	if f then
		for _, s in f:GetChildren() do
			local parent = resolve(tostring(s:GetAttribute("PerfPadre") or ""))
			if parent then
				s:SetAttribute("PerfPadre", nil)
				s.Parent = parent
				if s:IsA("Script") or s:IsA("LocalScript") then
					s.Enabled = true
				end
			end
		end
	end
	report({ `revertido: sombras {sh}, colisiones {col}, LOD {lod}, radio {r or "-"}` })
end

return M
