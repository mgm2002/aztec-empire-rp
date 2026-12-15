--!strict
-- WaterObstacles: busca las piezas sólidas (pilotes de puentes, muelles, etc.)
-- que le pegarían al casco de la canoa a la altura del agua, y devuelve los
-- centros de las celdas de 4 studs que ocupan (Maxi, 15-dic).
--
-- El Terrain ya lo ve WaterRoute (voxeles); esto cubre las PIEZAS: el casco
-- choca con ellas aunque el agua de abajo sea navegable.
--
--   local blocked = WaterObstacles.Scan(Vector3.new(minX, 0, minZ), Vector3.new(maxX, 0, maxZ), 48, { folder })
--   -- blocked: { Vector3 } (centros de celda, a la altura del agua)

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WaterObstacles = {}

local CELL = 4
local TILE = 64
-- Alto de lo que cuenta: desde el fondo del casco hasta lo más alto que lo roza.
local LAYER_LOW = -0.5
local LAYER_HIGH = 2.1
local MAX_CELLS_PER_PART = 6000

local function isPerson(part: BasePart): boolean
	local model = part:FindFirstAncestorWhichIsA("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then
			return true
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

-- Esquinas de la caja que envuelve a la pieza, vista desde arriba.
local function footprint(part: BasePart): (number, number, number, number)
	local size = part.Size / 2
	local cf = part.CFrame
	local right, up, back = cf.RightVector, cf.UpVector, cf.LookVector
	local halfX = math.abs(right.X) * size.X + math.abs(up.X) * size.Y + math.abs(back.X) * size.Z
	local halfZ = math.abs(right.Z) * size.X + math.abs(up.Z) * size.Y + math.abs(back.Z) * size.Z
	return cf.Position.X - halfX, cf.Position.X + halfX, cf.Position.Z - halfZ, cf.Position.Z + halfZ
end

-- `low` y `high`: esquinas (x, z) de la zona a revisar. `excluded`: cosas que no
-- cuentan (las canoas). Devuelve centros de celda bloqueados.
function WaterObstacles.Scan(low: Vector3, high: Vector3, waterY: number, excluded: { Instance }): { Vector3 }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excluded
	params.MaxParts = 0

	local layerHeight = LAYER_HIGH - LAYER_LOW
	local layerY = waterY + (LAYER_HIGH + LAYER_LOW) / 2

	-- 1. Qué piezas sólidas hay a esa altura (por losetas, para no pedir todo de golpe).
	local parts: { BasePart } = {}
	local seen: { [BasePart]: boolean } = {}
	local tiles = 0
	for tx = low.X, high.X, TILE do
		for tz = low.Z, high.Z, TILE do
			local found = Workspace:GetPartBoundsInBox(
				CFrame.new(tx + TILE / 2, layerY, tz + TILE / 2),
				Vector3.new(TILE, layerHeight, TILE),
				params
			)
			for _, part in found do
				if not seen[part] then
					seen[part] = true
					if part.CanCollide and part ~= Workspace.Terrain and not isPerson(part) then
						table.insert(parts, part)
					end
				end
			end
			tiles += 1
			if tiles % 80 == 0 then
				task.wait()
			end
		end
	end

	-- 2. Celda por celda dentro de la caja de cada pieza: ¿de verdad la toca?
	--    (GetPartsInPart usa la misma forma de colisión que la física.)
	local probe = Instance.new("Part")
	probe.Name = "SondaCanoa"
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanQuery = false
	probe.CanTouch = false
	probe.Transparency = 1
	probe.Size = Vector3.new(CELL + 1, layerHeight, CELL + 1)
	probe.Parent = Workspace

	local checkParams = OverlapParams.new()
	checkParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { probe }
	for _, item in excluded do
		table.insert(ignore, item)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	checkParams.FilterDescendantsInstances = ignore
	checkParams.MaxParts = 0

	local blocked: { Vector3 } = {}
	local done: { [number]: boolean } = {}
	local checks = 0
	for _, part in parts do
		local minX, maxX, minZ, maxZ = footprint(part)
		local firstX = math.floor(math.max(minX, low.X) / CELL)
		local lastX = math.floor(math.min(maxX, high.X) / CELL)
		local firstZ = math.floor(math.max(minZ, low.Z) / CELL)
		local lastZ = math.floor(math.min(maxZ, high.Z) / CELL)
		if (lastX - firstX + 1) * (lastZ - firstZ + 1) > MAX_CELLS_PER_PART then
			-- Pieza enorme: se toma su caja completa (sería raro que esté a ras del agua).
			for cx = firstX, lastX do
				for cz = firstZ, lastZ do
					local key = cx * 100000 + cz
					if not done[key] then
						done[key] = true
						table.insert(blocked, Vector3.new((cx + 0.5) * CELL, waterY, (cz + 0.5) * CELL))
					end
				end
			end
		else
			for cx = firstX, lastX do
				for cz = firstZ, lastZ do
					local key = cx * 100000 + cz
					if not done[key] then
						done[key] = true
						local center = Vector3.new((cx + 0.5) * CELL, layerY, (cz + 0.5) * CELL)
						probe.CFrame = CFrame.new(center)
						local hits = Workspace:GetPartsInPart(probe, checkParams)
						local solid = false
						for _, hit in hits do
							if hit.CanCollide and hit ~= Workspace.Terrain then
								solid = true
								break
							end
						end
						if solid then
							table.insert(blocked, Vector3.new(center.X, waterY, center.Z))
						end
						checks += 1
						if checks % 400 == 0 then
							task.wait()
						end
					end
				end
			end
		end
	end
	probe:Destroy()
	return blocked
end

return WaterObstacles
