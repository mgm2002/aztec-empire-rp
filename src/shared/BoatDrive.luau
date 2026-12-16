--!strict
-- BoatDrive: la física de una canoa sobre el agua del terreno (Maxi, 15-dic).
--
-- El agua de Roblox (Terrain) no hace flotar nada, así que la canoa es una
-- pieza normal (sin ancla) con dos motores (constraints) que este módulo mueve
-- cada cuadro:
--   * LinearVelocity "BoatVel": la velocidad hacia adelante, el deslizamiento
--     de lado y la subida o bajada para quedarse en la superficie del agua;
--   * AlignOrientation "BoatAlign": el rumbo (con un cabeceo leve de oleaje).
--
-- Quien maneja corre Step cada cuadro: el remero en su cliente (es el dueño de
-- la física de la canoa, así se siente inmediata y se ve suave) o el servidor
-- cuando la lleva el barquero. Las sondas miran solo el Terrain: si adelante
-- no hay agua (orilla, chinampa, calzada), la canoa ya no avanza. Los muelles,
-- pilotes y puentes los frena la colisión normal.
--
-- Servidor, al armar la canoa:   local boat = BoatDrive.Rig(model, root, hull, spec)
-- Cliente (o servidor):          local boat = BoatDrive.Find(model, spec)
-- Cada cuadro:                   BoatDrive.Step(boat, dt, throttle, steer, probe)
--     throttle -1..1 (adelante +), steer -1..1 (derecha +); probe = false
--     para la canoa que sigue una ruta ya calculada (sin sondas de orilla)
-- Al soltar el mando:            BoatDrive.Idle(boat)

local Workspace = game:GetService("Workspace")

local Canoes = require(script.Parent.Config.Canoes)

local BoatDrive = {}

export type Boat = {
	model: Model,
	root: BasePart, -- Origen: la línea de flotación y el rumbo (CFrame de la canoa)
	hull: BasePart, -- la pieza con la masa y la colisión
	velocity: LinearVelocity,
	align: AlignOrientation,
	spec: Canoes.Spec,
	time: number,
	lastWater: number?,
	yaw: number?, -- rumbo que se pide (va un poco adelante del real)
}

local VELOCITY_NAME = "BoatVel"
local ALIGN_NAME = "BoatAlign"
local ATTACHMENT_NAME = "BoatAtt"

local probeParams = RaycastParams.new()
probeParams.FilterType = Enum.RaycastFilterType.Include
probeParams.IgnoreWater = false

local function flat(vector: Vector3): Vector3
	local v = Vector3.new(vector.X, 0, vector.Z)
	return if v.Magnitude > 0.001 then v.Unit else Vector3.new(0, 0, -1)
end

-- Altura de la superficie del agua en (x, z), o nil si ahí no hay agua (orilla,
-- chinampa, calzada). Solo ve el Terrain: lo demás no cuenta como agua ni como
-- orilla. `reference` es la altura de la canoa; el rayo sale un poco arriba.
function BoatDrive.WaterY(x: number, z: number, reference: number): number?
	probeParams.FilterDescendantsInstances = { Workspace.Terrain }
	local result = Workspace:Raycast(
		Vector3.new(x, reference + Canoes.Probe.Rise, z),
		Vector3.new(0, -Canoes.Probe.Drop, 0),
		probeParams
	)
	if result and result.Material == Enum.Material.Water then
		return result.Position.Y
	end
	return nil
end

-- ¿Hay agua en los puntos de la proa (o popa, direction = -1) y a sus lados?
function BoatDrive.Clear(boat: Boat, direction: number, speed: number): boolean
	local cf = boat.root.CFrame
	local look = flat(cf.LookVector) * direction
	local right = Vector3.new(-look.Z, 0, look.X) * direction
	local spec = boat.spec
	local ahead = spec.Length / 2 + 1 + math.abs(speed) * Canoes.Probe.LookAhead
	local base = cf.Position + look * ahead
	local y = cf.Position.Y
	for _, side in { -0.5, 0, 0.5 } do
		local at = base + right * (side * spec.Width)
		if not BoatDrive.WaterY(at.X, at.Z, y) then
			return false
		end
	end
	return true
end

local function approach(value: number, target: number, step: number): number
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

-- Servidor: pone los motores a la canoa. root = Origen, hull = pieza con la masa.
function BoatDrive.Rig(model: Model, root: BasePart, hull: BasePart, spec: Canoes.Spec): Boat
	local attachment = Instance.new("Attachment")
	attachment.Name = ATTACHMENT_NAME
	attachment.Parent = hull

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = VELOCITY_NAME
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	velocity.MaxForce = 1e6
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = hull

	local align = Instance.new("AlignOrientation")
	align.Name = ALIGN_NAME
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.RigidityEnabled = false
	align.MaxTorque = 1e7
	align.MaxAngularVelocity = 4
	align.Responsiveness = 22
	align.CFrame = CFrame.fromEulerAnglesYXZ(0, select(2, root.CFrame:ToOrientation()), 0)
	align.Parent = hull

	return {
		model = model,
		root = root,
		hull = hull,
		velocity = velocity,
		align = align,
		spec = spec,
		time = 0,
		lastWater = nil,
		yaw = nil,
	}
end

-- Cliente (o servidor): encuentra lo que armó Rig.
function BoatDrive.Find(model: Model, spec: Canoes.Spec): Boat?
	local root = model.PrimaryPart
	local velocity = model:FindFirstChild(VELOCITY_NAME, true)
	local align = model:FindFirstChild(ALIGN_NAME, true)
	if not (root and velocity and velocity:IsA("LinearVelocity") and align and align:IsA("AlignOrientation")) then
		return nil
	end
	local hull = velocity.Parent
	if not (hull and hull:IsA("BasePart")) then
		return nil
	end
	return {
		model = model,
		root = root,
		hull = hull,
		velocity = velocity,
		align = align,
		spec = spec,
		time = 0,
		lastWater = nil,
		yaw = nil,
	}
end

-- Un cuadro de manejo. Devuelve la velocidad hacia adelante (para el sonido).
function BoatDrive.Step(boat: Boat, dt: number, throttle: number, steer: number, probe: boolean?): number
	local spec = boat.spec
	local root = boat.root
	local cf = root.CFrame
	local look = flat(cf.LookVector)
	local right = Vector3.new(-look.Z, 0, look.X)
	local velocity = boat.hull.AssemblyLinearVelocity
	local forward = velocity:Dot(look)
	local lateral = velocity:Dot(right)
	boat.time += dt

	-- Velocidad que se busca y con qué fuerza se llega a ella.
	local target = 0
	if throttle > 0.05 then
		target = math.min(throttle, 1) * spec.MaxSpeed
	elseif throttle < -0.05 then
		target = math.max(throttle, -1) * spec.ReverseSpeed
	end
	local speeding = math.abs(target) > math.abs(forward) and target * forward >= 0
	forward = approach(forward, target, (if speeding then spec.Accel else spec.Brake) * dt)

	-- Orilla: sin agua adelante (o atrás) ya no se avanza.
	if probe ~= false then
		if forward > 0.3 and not BoatDrive.Clear(boat, 1, forward) then
			forward = math.min(forward, 0)
		elseif forward < -0.3 and not BoatDrive.Clear(boat, -1, forward) then
			forward = math.max(forward, 0)
		end
	end
	lateral *= math.exp(-spec.SlipDrag * dt)

	-- Rumbo: gira más rápido si va rápido, pero también un poco parado.
	local _, yawNow = cf:ToOrientation()
	local speedFraction = math.clamp(math.abs(forward) / spec.MaxSpeed, 0, 1)
	local turn = -steer * spec.TurnRate * math.clamp(0.4 + speedFraction, 0.4, 1)
	local lean = -steer * speedFraction * math.rad(spec.LeanDegrees)
	local pitch = math.sin(boat.time * 1.3) * 0.012
	local roll = lean + math.sin(boat.time * 0.9 + 1) * 0.015
	-- El rumbo pedido avanza con el timón, sin alejarse mucho del real (si la
	-- canoa choca, no se acumula giro).
	local wanted = boat.yaw or yawNow
	local diff = (wanted - yawNow + math.pi) % (2 * math.pi) - math.pi
	wanted = yawNow + math.clamp(diff, -0.7, 0.7) + turn * dt
	boat.yaw = wanted
	boat.align.CFrame = CFrame.fromEulerAnglesYXZ(pitch, wanted, roll)

	-- Altura: se queda en la superficie del agua que hay debajo.
	local position = cf.Position
	local water = BoatDrive.WaterY(position.X, position.Z, position.Y)
	if water then
		boat.lastWater = water
	end
	local surface = water or boat.lastWater or spec.WaterY
	local vertical = math.clamp((surface - position.Y) * 6, -10, 10)

	boat.velocity.MaxForce = math.max(2e4, boat.hull.AssemblyMass * spec.ForcePerMass)
	boat.velocity.VectorVelocity = look * forward + right * lateral + Vector3.new(0, vertical, 0)
	return forward
end

-- Sin mando: se queda quieta donde está (sin cabeceo).
function BoatDrive.Idle(boat: Boat)
	local _, yaw = boat.root.CFrame:ToOrientation()
	boat.yaw = nil
	boat.align.CFrame = CFrame.fromEulerAnglesYXZ(0, yaw, 0)
	boat.velocity.VectorVelocity = Vector3.zero
end

return BoatDrive
