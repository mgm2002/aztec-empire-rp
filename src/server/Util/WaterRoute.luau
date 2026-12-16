--!strict
-- WaterRoute: busca un camino por el agua del terreno entre dos puntos (para
-- que la canoa de comercio navegue de un muelle al otro; Maxi, 15-dic).
--
-- Lee una capa de voxeles del Terrain a la altura del agua (celdas de 4
-- studs), deja como "navegable" lo que es agua con `clearance` celdas libres a
-- cada lado (así la canoa no roza las orillas) y busca con A*. El camino se
-- endereza (de punto a punto con vista libre) y se reparte en puntos cada
-- `every` studs. Se calcula una sola vez por ruta; puede tardar unos segundos
-- (cede el turno cada tanto para no frenar el servidor).
--
--   local points, length = WaterRoute.Find(from, to, {
--       waterY = 48, margin = 500, clearances = { 2, 1 }, every = 18 })
--   -- points: { Vector3 } a la altura del agua, o nil si no hay camino.

local Workspace = game:GetService("Workspace")

local WaterRoute = {}

local CELL = 4
local MAP_LIMIT = 5400
local MAX_CELLS = 2400000

export type Options = {
	waterY: number,
	margin: number,
	clearances: { number },
	every: number,
	-- Centros de celda (de 4 studs) que no se pueden pasar aunque haya agua:
	-- piezas sólidas como pilotes de puentes (ver WaterObstacles).
	blocked: { Vector3 }?,
}

type Grid = {
	minX: number,
	minZ: number,
	width: number,
	height: number,
	water: buffer, -- 1 = agua
}

local function readGrid(from: Vector3, to: Vector3, margin: number, waterY: number): Grid?
	local lowX = math.max(math.min(from.X, to.X) - margin, -MAP_LIMIT)
	local highX = math.min(math.max(from.X, to.X) + margin, MAP_LIMIT)
	local lowZ = math.max(math.min(from.Z, to.Z) - margin, -MAP_LIMIT)
	local highZ = math.min(math.max(from.Z, to.Z) + margin, MAP_LIMIT)
	local region = Region3.new(Vector3.new(lowX, waterY - 3, lowZ), Vector3.new(highX, waterY - 1, highZ))
		:ExpandToGrid(CELL)
	local materials, occupancies = Workspace.Terrain:ReadVoxels(region, CELL)
	local size = materials.Size
	local width, layers, height = size.X, size.Y, size.Z
	if width * height > MAX_CELLS then
		warn("[WaterRoute] La región es demasiado grande:", width, height)
		return nil
	end
	local corner = region.CFrame.Position - region.Size / 2
	local water = buffer.create(width * height)
	for z = 1, height do
		for x = 1, width do
			local isWater = false
			for y = 1, layers do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] >= 0.5 then
					isWater = true
					break
				end
			end
			if isWater then
				buffer.writeu8(water, (z - 1) * width + (x - 1), 1)
			end
		end
		if z % 40 == 0 then
			task.wait()
		end
	end
	return { minX = corner.X, minZ = corner.Z, width = width, height = height, water = water }
end

-- Agua con `clearance` celdas libres alrededor (en cuadro).
local function erode(grid: Grid, clearance: number): buffer
	local width, height = grid.width, grid.height
	if clearance <= 0 then
		return grid.water
	end
	local horizontal = buffer.create(width * height)
	for z = 0, height - 1 do
		local run = 0
		for x = 0, width - 1 do
			if buffer.readu8(grid.water, z * width + x) == 1 then
				run += 1
			else
				run = 0
			end
			-- La celda x - clearance es buena si hay agua desde x - 2c hasta x.
			if run >= clearance * 2 + 1 then
				buffer.writeu8(horizontal, z * width + (x - clearance), 1)
			end
		end
		if z % 60 == 0 then
			task.wait()
		end
	end
	local result = buffer.create(width * height)
	for x = 0, width - 1 do
		local run = 0
		for z = 0, height - 1 do
			if buffer.readu8(horizontal, z * width + x) == 1 then
				run += 1
			else
				run = 0
			end
			if run >= clearance * 2 + 1 then
				buffer.writeu8(result, (z - clearance) * width + x, 1)
			end
		end
		if x % 60 == 0 then
			task.wait()
		end
	end
	return result
end

local function cellOf(grid: Grid, point: Vector3): (number, number)
	return math.floor((point.X - grid.minX) / CELL), math.floor((point.Z - grid.minZ) / CELL)
end

local function open(walk: buffer, grid: Grid, x: number, z: number): boolean
	return x >= 0 and z >= 0 and x < grid.width and z < grid.height and buffer.readu8(walk, z * grid.width + x) == 1
end

-- La celda navegable más cercana (en anillos) hasta `radius` celdas.
local function snap(walk: buffer, grid: Grid, x: number, z: number, radius: number): (number?, number?)
	if open(walk, grid, x, z) then
		return x, z
	end
	for ring = 1, radius do
		local best: number? = nil
		local bestX, bestZ = 0, 0
		for dz = -ring, ring do
			for dx = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring and open(walk, grid, x + dx, z + dz) then
					local distance = dx * dx + dz * dz
					if not best or distance < best then
						best = distance
						bestX, bestZ = x + dx, z + dz
					end
				end
			end
		end
		if best then
			return bestX, bestZ
		end
	end
	return nil, nil
end

-- Montículo binario (menor primero) con claves y valores en listas paralelas.
local function heapPush(keys: { number }, values: { number }, key: number, value: number)
	local index = #keys + 1
	keys[index] = key
	values[index] = value
	while index > 1 do
		local parent = index // 2
		if keys[parent] <= keys[index] then
			break
		end
		keys[parent], keys[index] = keys[index], keys[parent]
		values[parent], values[index] = values[index], values[parent]
		index = parent
	end
end

local function heapPop(keys: { number }, values: { number }): number?
	local count = #keys
	if count == 0 then
		return nil
	end
	local top = values[1]
	keys[1], values[1] = keys[count], values[count]
	keys[count], values[count] = nil :: any, nil :: any
	count -= 1
	local index = 1
	while true do
		local left, right = index * 2, index * 2 + 1
		local smallest = index
		if left <= count and keys[left] < keys[smallest] then
			smallest = left
		end
		if right <= count and keys[right] < keys[smallest] then
			smallest = right
		end
		if smallest == index then
			break
		end
		keys[smallest], keys[index] = keys[index], keys[smallest]
		values[smallest], values[index] = values[index], values[smallest]
		index = smallest
	end
	return top
end

local NEIGHBORS = {
	{ 1, 0, 1 },
	{ -1, 0, 1 },
	{ 0, 1, 1 },
	{ 0, -1, 1 },
	{ 1, 1, 1.4142 },
	{ 1, -1, 1.4142 },
	{ -1, 1, 1.4142 },
	{ -1, -1, 1.4142 },
}

-- A* de la celda (sx, sz) a (gx, gz). Devuelve la lista de celdas (x, z).
local function search(walk: buffer, grid: Grid, sx: number, sz: number, gx: number, gz: number): { { number } }?
	local width = grid.width
	local startIndex = sz * width + sx
	local goalIndex = gz * width + gx
	local gScore: { [number]: number } = { [startIndex] = 0 }
	local parent: { [number]: number } = {}
	local closed = buffer.create(width * grid.height)
	local keys: { number }, values: { number } = {}, {}
	heapPush(keys, values, 0, startIndex)
	local steps = 0
	while true do
		local current = heapPop(keys, values)
		if not current then
			return nil
		end
		if buffer.readu8(closed, current) == 0 then
			buffer.writeu8(closed, current, 1)
			if current == goalIndex then
				break
			end
			local cx, cz = current % width, current // width
			local base = gScore[current]
			for _, step in NEIGHBORS do
				local nx, nz = cx + step[1], cz + step[2]
				if open(walk, grid, nx, nz) then
					local diagonalBlocked = step[3] > 1.1
						and not (open(walk, grid, cx + step[1], cz) and open(walk, grid, cx, cz + step[2]))
					local index = nz * width + nx
					if not diagonalBlocked and buffer.readu8(closed, index) == 0 then
						local cost = base + step[3]
						local known = gScore[index]
						if not known or cost < known then
							gScore[index] = cost
							parent[index] = current
							local dx, dz = math.abs(nx - gx), math.abs(nz - gz)
							local heuristic = math.max(dx, dz) + 0.4142 * math.min(dx, dz)
							heapPush(keys, values, cost + heuristic, index)
						end
					end
				end
			end
			steps += 1
			if steps % 6000 == 0 then
				task.wait()
			end
		end
	end
	local cells: { { number } } = {}
	local index: number? = goalIndex
	while index do
		table.insert(cells, 1, { index % width, index // width })
		index = parent[index]
	end
	return cells
end

-- ¿Hay camino libre en línea recta entre las dos celdas?
local function lineOpen(walk: buffer, grid: Grid, ax: number, az: number, bx: number, bz: number): boolean
	local distance = math.max(math.abs(bx - ax), math.abs(bz - az))
	local count = math.max(1, math.ceil(distance * 2))
	for step = 0, count do
		local t = step / count
		if not open(walk, grid, math.floor(ax + (bx - ax) * t + 0.5), math.floor(az + (bz - az) * t + 0.5)) then
			return false
		end
	end
	return true
end

local function straighten(walk: buffer, grid: Grid, cells: { { number } }): { { number } }
	local result = { cells[1] }
	local anchor = 1
	local index = 2
	while index <= #cells do
		-- Se avanza mientras se vea libre; si no, se queda en el punto anterior.
		local from = cells[anchor]
		local reach = index
		while
			reach + 1 <= #cells and lineOpen(walk, grid, from[1], from[2], cells[reach + 1][1], cells[reach + 1][2])
		do
			reach += 1
		end
		table.insert(result, cells[reach])
		anchor = reach
		index = reach + 1
	end
	return result
end

local function toWorld(grid: Grid, cell: { number }, y: number): Vector3
	return Vector3.new(grid.minX + (cell[1] + 0.5) * CELL, y, grid.minZ + (cell[2] + 0.5) * CELL)
end

-- Devuelve los puntos (a la altura del agua) y el largo en studs, o nil.
function WaterRoute.Find(from: Vector3, to: Vector3, options: Options): ({ Vector3 }?, number?)
	local grid = readGrid(from, to, options.margin, options.waterY)
	if not grid then
		return nil, nil
	end
	if options.blocked then
		for _, point in options.blocked do
			local cx, cz = cellOf(grid, point)
			if cx >= 0 and cz >= 0 and cx < grid.width and cz < grid.height then
				buffer.writeu8(grid.water, cz * grid.width + cx, 0)
			end
		end
	end
	for _, clearance in options.clearances do
		local walk = erode(grid, clearance)
		local fx, fz = cellOf(grid, from)
		local tx, tz = cellOf(grid, to)
		local sx, sz = snap(walk, grid, fx, fz, 8)
		local gx, gz = snap(walk, grid, tx, tz, 8)
		if sx and sz and gx and gz then
			local cells = search(walk, grid, sx, sz, gx, gz)
			if cells then
				local pulled = straighten(walk, grid, cells)
				local points: { Vector3 } = { Vector3.new(from.X, options.waterY, from.Z) }
				local length = 0
				local last = points[1]
				for index = 2, #pulled do
					local target = toWorld(grid, pulled[index], options.waterY)
					local segment = target - last
					local segmentLength = segment.Magnitude
					local pieces = math.max(1, math.floor(segmentLength / options.every))
					for piece = 1, pieces do
						local point = last + segment * (piece / pieces)
						table.insert(points, point)
					end
					length += segmentLength
					last = target
				end
				table.insert(points, Vector3.new(to.X, options.waterY, to.Z))
				length += (points[#points] - last).Magnitude
				return points, length
			end
		end
	end
	return nil, nil
end

return WaterRoute
