--!strict
-- CanoeModels: arma una canoa lista para flotar (Maxi, 15-dic).
--
-- Usa el modelo de Blender si está en ServerStorage.Canoas (Canoa_Personal o
-- Canoa_Comercio; mallas Casco y Origen) y, si no, arma una canoa provisional
-- con partes. En los dos casos queda igual:
--   * PrimaryPart = Origen (invisible, en la línea de flotación; proa a -Z);
--   * Casco = la pieza con la masa y la colisión (todo lo demás va soldado y
--     sin masa ni colisión);
--   * un Seat invisible por asiento (atributo Rol), sin sentarse al tocarlo:
--     los sienta el servidor;
--   * los motores de BoatDrive ("BoatVel" y "BoatAlign").
--
--   local built = CanoeModels.Build("Personal", cframe, parent)

local ServerStorage = game:GetService("ServerStorage")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoatDrive = require(Shared.BoatDrive)
local Canoes = require(Shared.Config.Canoes)

local CanoeModels = {}

-- Lugares ocupados (ver más abajo): canoas vivas y lugares apartados.
type Footprint = { root: BasePart?, cframe: CFrame, width: number, length: number }
local boats: { [Model]: Footprint } = {}
local reserved: { Footprint } = {}
local OVERLAP_MARGIN = 1.5

export type Built = {
	model: Model,
	root: BasePart,
	hull: BasePart,
	boat: BoatDrive.Boat,
	seats: { Seat },
}

local WOOD = Color3.fromRGB(122, 86, 52)
local WOOD_DARK = Color3.fromRGB(84, 58, 36)
local CLOTH = Color3.fromRGB(196, 170, 120)

local function findTemplate(name: string): Model?
	local folder = ServerStorage:FindFirstChild(Canoes.TemplateFolder)
	local found = if folder then folder:FindFirstChild(name) else nil
	if not found then
		found = ServerStorage:FindFirstChild(name)
	end
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.Parent = parent
	return part
end

-- Canoa provisional (sin glb): casco plano con bordes; la de comercio, con
-- toldo, carga y una pértiga.
local function buildProvisional(kind: string, cframe: CFrame): (Model, BasePart, BasePart)
	local config = if kind == "Personal" then Canoes.Personal else Canoes.Ferry
	local size = config.Hull
	local model = Instance.new("Model")
	model.Name = if kind == "Personal" then "Canoa_Personal" else "Canoa_Comercio"

	local root = newPart(model, "Origen", Vector3.new(0.6, 0.6, 0.6), cframe, WOOD, Enum.Material.Wood)
	root.Transparency = 1
	root.CanQuery = false

	-- La base queda 0.55 studs bajo la línea de flotación.
	local hull =
		newPart(model, "Casco", size, cframe * CFrame.new(0, -0.55 + size.Y / 2, 0), WOOD_DARK, Enum.Material.Wood)
	for _, side in { -1, 1 } do
		newPart(
			model,
			"Borde",
			Vector3.new(0.35, 0.7, size.Z * 0.92),
			cframe * CFrame.new(side * (size.X / 2 - 0.2), -0.55 + size.Y + 0.3, 0),
			WOOD,
			Enum.Material.Wood
		)
	end
	for _, end_ in { -1, 1 } do
		newPart(
			model,
			if end_ < 0 then "Proa" else "Popa",
			Vector3.new(size.X * 0.7, 0.9, 2.2),
			cframe
				* CFrame.new(0, -0.55 + size.Y + 0.1, end_ * (size.Z / 2 - 0.4))
				* CFrame.Angles(math.rad(-end_ * 14), 0, 0),
			WOOD,
			Enum.Material.Wood
		)
	end
	if kind == "Personal" then
		newPart(
			model,
			"Remo",
			Vector3.new(0.3, 0.2, 7),
			cframe * CFrame.new(-0.6, 0.45, 3.4) * CFrame.Angles(0, math.rad(8), 0),
			WOOD,
			Enum.Material.Wood
		)
	else
		for index = 1, 4 do
			newPart(
				model,
				"Carga",
				Vector3.new(2.2, 2.2, 2.2),
				cframe * CFrame.new(if index % 2 == 0 then -1.4 else 1.4, 1.7, -7 - index * 2),
				CLOTH,
				Enum.Material.Fabric
			).Shape =
				Enum.PartType.Ball
		end
		newPart(model, "Toldo", Vector3.new(6.6, 0.3, 6), cframe * CFrame.new(0, 6.2, -2), CLOTH, Enum.Material.Fabric)
		for _, x in { -3, 3 } do
			for _, z in { -4.5, 0.5 } do
				newPart(
					model,
					"Varita",
					Vector3.new(0.3, 5.5, 0.3),
					cframe * CFrame.new(x, 3.2, z),
					WOOD,
					Enum.Material.Wood
				)
			end
		end
	end
	return model, root, hull
end

-- Arma lo que el modelo de Blender necesite (Origen, Casco) y lo deja soldado.
local function prepareTemplate(model: Model, cframe: CFrame): (BasePart, BasePart)
	local hull: BasePart? = nil
	local biggest = 0
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local volume = item.Size.X * item.Size.Y * item.Size.Z
			if item.Name == "Casco" then
				hull = item
				break
			elseif volume > biggest then
				biggest = volume
				hull = item
			end
		end
	end
	assert(hull, "La canoa no tiene ninguna pieza")
	local rootFound = model:FindFirstChild("Origen", true)
	local root: BasePart
	if rootFound and rootFound:IsA("BasePart") then
		root = rootFound
	else
		root = Instance.new("Part")
		root.Name = "Origen"
		root.Size = Vector3.new(0.6, 0.6, 0.6)
		root.CFrame = hull.CFrame * CFrame.new(0, 0.55 - hull.Size.Y / 2, 0)
		root.Parent = model
	end
	model.PrimaryPart = root
	model:PivotTo(cframe)
	root.Transparency = 1
	return root, hull
end

local function addSeats(model: Model, root: BasePart, seats: { Canoes.Seat }): { Seat }
	local list: { Seat } = {}
	for index, info in seats do
		local seat = Instance.new("Seat")
		seat.Name = `Asiento_{index}`
		seat.Size = Vector3.new(2, 0.4, 2)
		seat.CFrame = root.CFrame * CFrame.new(info.Pos - Vector3.new(0, 0.2, 0))
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false -- no se sienta al tocarlo: lo sienta el servidor
		seat.CastShadow = false
		seat.Massless = true
		seat:SetAttribute("Rol", info.Role)
		seat.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = seat
		weld.Parent = seat
		table.insert(list, seat)
	end
	return list
end

-- Sienta al personaje. Primero lo pone sobre el asiento: si no, el asiento (que
-- pesa poco) arrastraría la canoa hasta donde esté parado el personaje.
function CanoeModels.Sit(seat: Seat, humanoid: Humanoid)
	local character = humanoid.Parent
	if character and character:IsA("Model") then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			character:PivotTo(
				seat.CFrame
					* CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + root.Size.Y / 2, 0)
					* root.CFrame:ToObjectSpace(character:GetPivot())
			)
		end
	end
	seat:Sit(humanoid)
end

-- kind = "Personal" o "Comercio". Deja la canoa en `parent` (sin ancla).
function CanoeModels.Build(kind: string, cframe: CFrame, parent: Instance): Built
	local config = if kind == "Personal" then Canoes.Personal else Canoes.Ferry
	local template = findTemplate(config.Template)
	local model: Model
	local root: BasePart
	local hull: BasePart
	if template then
		model = template:Clone()
		root, hull = prepareTemplate(model, cframe)
	else
		model, root, hull = buildProvisional(kind, cframe)
		model.PrimaryPart = root
	end

	-- Todo soldado a Origen; solo el casco tiene masa y colisión.
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanTouch = false
			if item ~= root then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = item
				weld.Parent = item
			end
			if item == hull then
				item.CanCollide = true
				item.Massless = false
				if item:IsA("MeshPart") then
					-- Roblox no deja escribir CollisionFidelity mientras corre el juego
					-- (PluginOrOpenCloud): sin pcall la canoa no se creaba (17-dic).
					-- Ponerlo "Box" a mano en la plantilla de ServerStorage.Canoas.
					pcall(function()
						item.CollisionFidelity = Enum.CollisionFidelity.Box
					end)
				end
			else
				item.CanCollide = false
				item.Massless = true
			end
		end
	end
	root.CanCollide = false
	root.CanQuery = false

	local seats = addSeats(model, root, config.Seats)
	local boat = BoatDrive.Rig(model, root, hull, config.Spec)
	model:SetAttribute("Canoa", kind)

	local sound = Instance.new("Sound")
	sound.Name = "Remo"
	sound.SoundId = Canoes.Sounds.Row
	sound.Looped = true
	sound.Volume = 0
	sound.RollOffMaxDistance = 90
	sound.Parent = root

	model.Parent = parent
	boats[model] = { root = root, cframe = root.CFrame, width = config.Spec.Width, length = config.Spec.Length }
	return { model = model, root = root, hull = hull, boat = boat, seats = seats }
end

-- Lugares ocupados: canoas vivas y lugares apartados (el de la canoa de
-- comercio en cada muelle, aunque ande navegando). Se comparan como rectángulos
-- vistos desde arriba, con un margen.
local function flatAxes(cframe: CFrame): (Vector2, Vector2)
	local right = Vector2.new(cframe.RightVector.X, cframe.RightVector.Z)
	local look = Vector2.new(cframe.LookVector.X, cframe.LookVector.Z)
	return (if right.Magnitude > 0.01 then right.Unit else Vector2.new(1, 0)),
		(if look.Magnitude > 0.01 then look.Unit else Vector2.new(0, -1))
end

local function overlaps(a: Footprint, b: Footprint): boolean
	local aRight, aLook = flatAxes(a.cframe)
	local bRight, bLook = flatAxes(b.cframe)
	local delta = Vector2.new(b.cframe.Position.X - a.cframe.Position.X, b.cframe.Position.Z - a.cframe.Position.Z)
	local aw, al = a.width / 2 + OVERLAP_MARGIN, a.length / 2 + OVERLAP_MARGIN
	local bw, bl = b.width / 2 + OVERLAP_MARGIN, b.length / 2 + OVERLAP_MARGIN
	for _, axis in { aRight, aLook, bRight, bLook } do
		local radiusA = math.abs(axis:Dot(aRight)) * aw + math.abs(axis:Dot(aLook)) * al
		local radiusB = math.abs(axis:Dot(bRight)) * bw + math.abs(axis:Dot(bLook)) * bl
		if math.abs(axis:Dot(delta)) > radiusA + radiusB then
			return false -- hay un eje que las separa
		end
	end
	return true
end

local function occupied(cframe: CFrame, spec: Canoes.Spec): boolean
	local candidate: Footprint = { cframe = cframe, width = spec.Width, length = spec.Length }
	for model, other in boats do
		local root = other.root
		if not model.Parent or not root or not root.Parent then
			boats[model] = nil
		elseif overlaps(candidate, { cframe = root.CFrame, width = other.width, length = other.length }) then
			return true
		end
	end
	for _, other in reserved do
		if overlaps(candidate, other) then
			return true
		end
	end
	return false
end

-- Aparta un lugar (la canoa de comercio lo necesita libre al llegar).
function CanoeModels.Reserve(cframe: CFrame, spec: Canoes.Spec)
	table.insert(reserved, { cframe = cframe, width = spec.Width, length = spec.Length })
end

-- ¿La canoa (de este tamaño, con este CFrame) cabe sobre agua? Mira 9 puntos
-- del casco.
local function footprintClear(cframe: CFrame, spec: Canoes.Spec): boolean
	for _, along in { -0.5, 0, 0.5 } do
		for _, across in { -0.5, 0, 0.5 } do
			local at = cframe:PointToWorldSpace(Vector3.new(across * spec.Width, 0, along * spec.Length))
			if not BoatDrive.WaterY(at.X, at.Z, Canoes.WaterY) then
				return false
			end
		end
	end
	return true
end

-- Busca dónde dejar una canoa en el agua junto a `origin` (un muelle). `inner`
-- es cuánto mide el muelle hacia el agua (de su centro a su punta). `towards`
-- (opcional) es hacia dónde está el agua, si se sabe. Devuelve el CFrame con
-- la canoa a ras del agua, de lado al muelle, o nil si no hay lugar.
function CanoeModels.FindBerth(origin: Vector3, spec: Canoes.Spec, inner: number, towards: Vector3?): CFrame?
	local candidates: { Vector3 } = {}
	for k = 0, 7 do
		local angle = k * math.pi / 4
		table.insert(candidates, Vector3.new(math.cos(angle), 0, math.sin(angle)))
	end
	table.sort(candidates, function(a: Vector3, b: Vector3): boolean
		-- Primero hacia el agua (si se sabe) y los ejes antes que las diagonales.
		local scoreA = (if towards then a:Dot(towards) else 0) + (if math.abs(a.X * a.Z) < 0.01 then 0.3 else 0)
		local scoreB = (if towards then b:Dot(towards) else 0) + (if math.abs(b.X * b.Z) < 0.01 then 0.3 else 0)
		return scoreA > scoreB
	end)
	local y = Canoes.WaterY
	local first = inner + spec.Width / 2 + 1
	-- Lo más cerca del muelle primero: por distancia y, a igual distancia, por dirección.
	for step = 0, 12 do
		local distance = first + step * 3
		for _, out in candidates do
			local tangent = Vector3.new(-out.Z, 0, out.X)
			local flatCenter = origin + out * distance
			local surface = BoatDrive.WaterY(flatCenter.X, flatCenter.Z, y)
			if surface then
				local center = Vector3.new(flatCenter.X, surface, flatCenter.Z)
				for _, heading in { tangent, out } do
					local cframe = CFrame.lookAt(center, center + heading)
					if footprintClear(cframe, spec) and not occupied(cframe, spec) then
						return cframe
					end
				end
			end
		end
	end
	return nil
end

return CanoeModels
