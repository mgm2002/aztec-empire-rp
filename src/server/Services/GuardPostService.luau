--!strict
-- GuardPostService: guardias fijos del recinto imperial (Max, 15-dic).
-- Dónde van y cuántos: Config.GuardPosts (2 por cada entrada de la Casa de
-- Águilas, 2 por cada puerta de la barda y 4 en el Gran Salón del Trono).
--
-- Cada guardia es un R15 del servidor (Workspace > Guardias_Fijos) vestido por
-- OutfitService ("Guardia", igual que los guardias del Séquito), quieto, con
-- la animación de respirar. No camina, no pelea (todavía), no se puede
-- lastimar y no estorba a los rayos de otros sistemas (CanQuery apagado).
-- Si Config.GuardPosts.Solid, una caja invisible lo hace sólido para los
-- jugadores; el cuerpo y la lanza no chocan.
--
-- Las posiciones se calculan al arrancar desde el mapa (Vano + Interior de
-- cada puerta, el asiento ThroneSpawn del trono y las Parts con la etiqueta
-- GuardPost), así que siguen a la puerta o al trono si se mueven.
--
-- En Studio (chat): /guardias imprime el estado; /guardias rehacer los
-- vuelve a poner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Tags = require(Shared.Tags)
local Posts = require(Shared.Config.GuardPosts)
local Strings = require(Shared.Strings)
local OutfitService = require(script.Parent.OutfitService)

local GuardPostService = {
	Priority = 160, -- después del mapa y de los NPC de ambiente
}

type Spot = {
	name: string,
	ground: Vector3, -- punto en el piso donde se para
	look: Vector3, -- hacia dónde mira (horizontal)
	seed: number,
}

type Guard = {
	spot: Spot,
	model: Model,
}

local FOLDER_NAME = "Guardias_Fijos"

local folder: Folder
local guards: { Guard } = {}
local missing: { string } = {}
local building = false
local idleAnimation: Animation? = nil

---------------------------------------------------------------- utilidades

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-3 then
		return nil
	end
	return f.Unit
end

-- Semilla fija por nombre: el mismo guardia sale igual en cada servidor.
local function seedOf(name: string): number
	local h = 5381
	for i = 1, #name do
		h = (h * 33 + string.byte(name, i)) % 2147483647
	end
	return h
end

local function rayParams(): RaycastParams
	local exclude: { Instance } = { folder }
	local sequito = Workspace:FindFirstChild("Sequito")
	if sequito then
		table.insert(exclude, sequito)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

-- Piso bajo (x, z) cerca de refY. Sin piso, refY.
local function groundAt(x: number, z: number, refY: number): Vector3
	local origin = Vector3.new(x, refY + Posts.RayUp, z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -(Posts.RayUp + Posts.RayDown), 0), rayParams())
	return Vector3.new(x, if hit then hit.Position.Y else refY, z)
end

---------------------------------------------------------------- lugares

local function findDoor(name: string): Model?
	for _, door in Tagged.Get(Tags.HouseDoor) do
		if door.Name == name and door:IsA("Model") then
			return door
		end
	end
	return nil
end

local function doorSpots(spots: { Spot })
	for _, post in Posts.Doors do
		local door = findDoor(post.Door)
		if not door then
			table.insert(missing, post.Door)
			continue
		end
		local found = door:FindFirstChild("Vano")
		local interior = door:GetAttribute("Interior")
		local inward = if typeof(interior) == "Vector3" then flat(interior) else nil
		if not (found and found:IsA("BasePart") and inward) then
			table.insert(missing, `{post.Door} (Vano o Interior)`)
			continue
		end
		local vano = found :: BasePart
		local side = inward:Cross(Vector3.yAxis)
		local alto = door:GetAttribute("Alto")
		local bottomY = vano.Position.Y - (if type(alto) == "number" then alto else vano.Size.Y) / 2
		local center = Vector3.new(vano.Position.X, 0, vano.Position.Z) - inward * post.Out
		for i, sign in { -1, 1 } do
			local p = center + side * (post.Side * sign)
			local name = `{post.Door}_{i}`
			table.insert(spots, {
				name = name,
				ground = groundAt(p.X, p.Z, bottomY),
				look = -inward, -- hacia afuera
				seed = seedOf(name),
			})
		end
	end
end

local function findThroneSeat(): BasePart?
	local first: BasePart? = nil
	for _, seat in Tagged.Get(Tags.ThroneSpawn) do
		if seat:IsA("BasePart") then
			local node: Instance? = seat.Parent
			while node and node ~= Workspace do
				if node:GetAttribute("Trono") == Posts.ThroneName then
					return seat
				end
				node = node.Parent
			end
			first = first or seat
		end
	end
	return first
end

local function throneSpots(spots: { Spot })
	if #Posts.Throne == 0 then
		return
	end
	local seat = findThroneSeat()
	local forward = seat and flat(seat.CFrame.LookVector)
	if not (seat and forward) then
		table.insert(missing, "Trono (ThroneSpawn)")
		return
	end
	local right = forward:Cross(Vector3.yAxis)
	for _, post in Posts.Throne do
		local p = seat.Position + forward * post.Forward + right * post.Side
		local look = forward
		if post.Face == "Aisle" and post.Side ~= 0 then
			look = right * (if post.Side > 0 then -1 else 1)
		end
		local name = `Trono_{post.Name}`
		table.insert(spots, {
			name = name,
			ground = groundAt(p.X, p.Z, seat.Position.Y),
			look = look,
			seed = seedOf(name),
		})
	end
end

local function taggedSpots(spots: { Spot })
	for i, part in Tagged.Get(Posts.Tag) do
		if part:IsA("BasePart") then
			local top = part.Position + Vector3.new(0, part.Size.Y / 2, 0)
			local name = `{Posts.Tag}_{i}_{part.Name}`
			table.insert(spots, {
				name = name,
				ground = groundAt(top.X, top.Z, top.Y),
				look = flat(part.CFrame.LookVector) or Vector3.new(0, 0, -1),
				seed = seedOf(`{part.Name}{math.floor(top.X)}{math.floor(top.Z)}`),
			})
		end
	end
end

---------------------------------------------------------------- cuerpo

local function newBody(seed: number): Model?
	local players: any = Players
	local ok, created = pcall(function()
		return players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok or not created then
		ok, created = pcall(function()
			return players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
	end
	if not ok or not created then
		warn("[Guardias] No se pudo crear el personaje:", created)
		return nil
	end
	local model = created :: Model
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	-- ApplyDescription (al vestirlo) pide que esté en Workspace: lo arma lejos.
	model:PivotTo(CFrame.new(seed % 40 * 8, 3300, 0))
	model.Parent = folder
	local dressed, err = pcall(OutfitService.DressNpc, model, Posts.Outfit, seed)
	if not dressed then
		warn("[Guardias] No se pudo vestir a un guardia:", err)
	end
	return model
end

local function startIdle(humanoid: Humanoid, seed: number)
	if not idleAnimation then
		local anim = Instance.new("Animation")
		anim.AnimationId = Posts.IdleAnimation
		idleAnimation = anim
	end
	local found = humanoid:FindFirstChildOfClass("Animator")
	local animator: Animator = if found then found else Instance.new("Animator")
	animator.Parent = humanoid
	local ok, track = pcall(function()
		return animator:LoadAnimation(idleAnimation :: Animation)
	end)
	if not ok or not track then
		return
	end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Idle
	track:Play(0)
	-- Que no respiren todos al mismo tiempo.
	local rng = Random.new(seed)
	track:AdjustSpeed(rng:NextNumber(0.85, 1.1))
	task.delay(0.5, function()
		if track.IsPlaying and track.Length > 0 then
			track.TimePosition = rng:NextNumber(0, track.Length)
		end
	end)
end

local function build(spot: Spot): Guard?
	local model = newBody(spot.seed)
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) then
		model:Destroy()
		return nil
	end
	model.Name = `Guardia_{spot.name}`
	model.PrimaryPart = root
	model:SetAttribute("Tipo", "GuardiaFijo")
	model:SetAttribute("Puesto", spot.name)

	-- Solo la raíz anclada: así la animación mueve brazos y piernas.
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if d:FindFirstAncestorOfClass("Accessory") then
				d.Massless = true
			end
		end
	end

	Strings.Bind(humanoid, "DisplayName", "GUARD_NPC_NAME")
	humanoid.DisplayDistanceType = if Posts.ShowName
		then Enum.HumanoidDisplayDistanceType.Viewer
		else Enum.HumanoidDisplayDistanceType.None
	humanoid.NameDisplayDistance = 30
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	for _, state in { Enum.HumanoidStateType.Dead, Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.FallingDown } do
		humanoid:SetStateEnabled(state, false)
	end
	humanoid.HealthChanged:Connect(function()
		if humanoid.Health < humanoid.MaxHealth then
			humanoid.Health = humanoid.MaxHealth -- nadie lastima a la guardia
		end
	end)
	-- No camina nunca: sin máquina de estados (la animación sigue).
	humanoid.EvaluateStateMachine = false

	-- De pie sobre el piso, mirando hacia afuera o al pasillo.
	local rise = humanoid.HipHeight + root.Size.Y / 2
	local center = spot.ground + Vector3.new(0, rise, 0)
	model:PivotTo(CFrame.lookAt(center, center + spot.look))

	if Posts.Solid then
		local height = math.max(4, rise * 1.85)
		local box = Instance.new("Part")
		box.Name = "Colision"
		box.Size = Vector3.new(2.6, height, 1.6)
		box.Transparency = 1
		box.Anchored = true
		box.CanCollide = true
		box.CanQuery = false
		box.CanTouch = false
		box.CastShadow = false
		local mid = spot.ground + Vector3.new(0, height / 2, 0)
		box.CFrame = CFrame.lookAt(mid, mid + spot.look)
		box.Parent = model
	end

	startIdle(humanoid, spot.seed)
	return { spot = spot, model = model }
end

---------------------------------------------------------------- poner y quitar

local function clear()
	for _, g in guards do
		g.model:Destroy()
	end
	table.clear(guards)
	table.clear(missing)
end

local function placeAll()
	if building then
		return
	end
	building = true
	clear()
	folder:ClearAllChildren() -- por si quedó alguno a medio vestir
	local spots: { Spot } = {}
	doorSpots(spots)
	throneSpots(spots)
	taggedSpots(spots)
	-- Todos a la vez: vestir a cada uno tarda (carga sus accesorios).
	local pending = #spots
	for _, spot in spots do
		task.spawn(function()
			local ok, result = pcall(build, spot)
			if ok and result then
				table.insert(guards, result)
			elseif not ok then
				warn(`[Guardias] Error al poner {spot.name}:`, result)
			end
			pending -= 1
		end)
	end
	local waited = 0
	while pending > 0 and waited < 60 do
		waited += task.wait(0.2)
	end
	table.sort(guards, function(a, b)
		return a.spot.name < b.spot.name
	end)
	building = false
	if #missing > 0 then
		warn(`[Guardias] No se encontró en el mapa: {table.concat(missing, ", ")}`)
	end
	print(`[Guardias] {#guards} guardias fijos en su puesto`)
end

local function printStatus()
	local lines = { `[Guardias] {#guards} guardias fijos:` }
	for _, g in guards do
		local p = g.spot.ground
		local l = g.spot.look
		table.insert(lines, string.format("  %s  piso (%.1f, %.2f, %.1f)  mira (%.0f, %.0f)", g.spot.name, p.X, p.Y, p.Z, l.X, l.Z))
	end
	if #missing > 0 then
		table.insert(lines, `  falta en el mapa: {table.concat(missing, ", ")}`)
	end
	print(table.concat(lines, "\n"))
end

---------------------------------------------------------------- ciclo de vida

function GuardPostService.Init()
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		existing:ClearAllChildren()
		folder = existing
	else
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = Workspace
		folder = newFolder
	end
end

function GuardPostService.Start()
	if not Posts.Enabled then
		return
	end

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				local text = string.lower(message)
				if text == "/guardias" then
					printStatus()
				elseif text == "/guardias rehacer" then
					task.spawn(function()
						placeAll()
						printStatus()
					end)
				end
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end

	placeAll()
end

return GuardPostService
