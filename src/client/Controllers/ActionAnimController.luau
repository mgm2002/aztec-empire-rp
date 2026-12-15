--!strict
-- ActionAnimController: pone las poses de Shared.ActionAnim a todos los
-- personajes y NPC cercanos (los tuyos y los de los demás), cuadro por cuadro.
--
-- Cada pose es un ModuleScript en Client.Poses (src/client/Poses/<Nombre>.luau).
-- El Animator de Roblox escribe Motor6D.Transform antes de RunService.Stepped;
-- aquí, en Stepped, se mezcla la pose encima. Al terminar, el peso baja a 0 y
-- el Animator vuelve a mandar solo (caminar, idle...).
--
-- Solo se anima lo que está a menos de MAX_DISTANCE de la cámara.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActionAnim = require(Shared.ActionAnim)
local Tagged = require(Shared.Util.Tagged)

local ActionAnimController = {}

local MAX_DISTANCE = 220
local DEFAULT_FADE_IN = 0.15
local DEFAULT_FADE_OUT = 0.25

type Info = { Model: Model, Duration: number, Weight: number, State: { [any]: any } }
type Setter = (joint: string, cframe: CFrame) -> ()
type PoseDef = {
	Pose: (t: number, set: Setter, info: Info) -> (),
	Start: ((model: Model, info: Info) -> (() -> ())?)?,
	FadeIn: number?,
	FadeOut: number?,
}
type Active = {
	name: string,
	def: PoseDef,
	start: number, -- hora del servidor
	duration: number,
	joints: { [string]: Motor6D },
	info: Info,
	cleanup: (() -> ())?,
	stopping: number?, -- os.clock() cuando empezó a salir
	stopWeight: number,
	-- Lo último que se escribió en cada articulación y la base sobre la que se
	-- mezcla. Si el Animator no la reescribe (p. ej. Root sin animación), la base
	-- es la que tenía antes de empezar, no lo que dejó el cuadro anterior.
	written: { [Motor6D]: CFrame },
	bases: { [Motor6D]: CFrame },
}

local poses: { [string]: PoseDef } = {}
local active: { [Model]: Active } = {}
local watched: { [Model]: boolean } = {}

local function loadPoses()
	local client = script.Parent.Parent
	local folder = client:FindFirstChild("Poses")
	if not folder then
		warn("[ActionAnim] No está la carpeta Client.Poses")
		return
	end
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "function" then
				poses[module.Name] = { Pose = result :: any }
			elseif ok and type(result) == "table" and type(result.Pose) == "function" then
				poses[module.Name] = result :: any
			else
				warn(`[ActionAnim] La pose {module.Name} no se pudo cargar: {result}`)
			end
		end
	end
end

local function jointsOf(model: Model): { [string]: Motor6D }
	local joints: { [string]: Motor6D } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") then
			joints[item.Name] = item
		end
	end
	return joints
end

-- Devuelve a su base las articulaciones que nadie más reescribe.
local function restoreJoints(entry: Active)
	for joint, value in entry.written do
		if joint.Parent and joint.Transform == value then
			joint.Transform = entry.bases[joint] or CFrame.identity
		end
	end
	table.clear(entry.written)
end

local function runCleanup(entry: Active)
	restoreJoints(entry)
	local cleanup = entry.cleanup
	entry.cleanup = nil
	if cleanup then
		local ok, err = pcall(cleanup)
		if not ok then
			warn(`[ActionAnim] Error al limpiar {entry.name}: {err}`)
		end
	end
end

local function finish(model: Model)
	local entry = active[model]
	if entry then
		active[model] = nil
		runCleanup(entry)
	end
end

local function beginStop(model: Model)
	local entry = active[model]
	if entry and not entry.stopping then
		entry.stopping = os.clock()
		entry.stopWeight = entry.info.Weight
	end
end

local function refresh(model: Model)
	local name = model:GetAttribute(ActionAnim.NameAttribute)
	if type(name) ~= "string" or name == "" then
		beginStop(model)
		return
	end
	local def = poses[name]
	if not def then
		warn(`[ActionAnim] No hay pose "{name}" en Client.Poses`)
		beginStop(model)
		return
	end
	local start = model:GetAttribute(ActionAnim.StartAttribute)
	local duration = model:GetAttribute(ActionAnim.DurationAttribute)
	local old = active[model]
	if old then
		active[model] = nil
		runCleanup(old)
	end
	local info: Info = {
		Model = model,
		Duration = if type(duration) == "number" then duration else 0,
		Weight = 0,
		State = {},
	}
	local entry: Active = {
		name = name,
		def = def,
		start = if type(start) == "number" then start else Workspace:GetServerTimeNow(),
		duration = info.Duration,
		joints = jointsOf(model),
		info = info,
		cleanup = nil,
		stopping = nil,
		stopWeight = 0,
		written = {},
		bases = {},
	}
	-- Ya terminó (p. ej. entraste al juego después): no se pone.
	if entry.duration > 0 and Workspace:GetServerTimeNow() - entry.start > entry.duration then
		return
	end
	active[model] = entry
	local startFn = def.Start
	if startFn then
		local ok, result = pcall(startFn, model, info)
		if ok and type(result) == "function" then
			entry.cleanup = result
		elseif not ok then
			warn(`[ActionAnim] Error al empezar {name}: {result}`)
		end
	end
end

local function watch(instance: Instance)
	if not instance:IsA("Model") or watched[instance] then
		return
	end
	local model = instance :: Model
	watched[model] = true
	-- Nombre y hora cambian juntos; se espera al final del cuadro para leer los dos.
	local pending = false
	local function changed()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if model.Parent then
				refresh(model)
			end
		end)
	end
	model:GetAttributeChangedSignal(ActionAnim.NameAttribute):Connect(changed)
	model:GetAttributeChangedSignal(ActionAnim.StartAttribute):Connect(changed)
	model.Destroying:Connect(function()
		watched[model] = nil
		finish(model)
	end)
	changed()
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

local function step(_time: number, _dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = Workspace:GetServerTimeNow()
	local clock = os.clock()
	for model, entry in active do
		local root = rootOf(model)
		if not model.Parent or not root then
			finish(model)
			continue
		end
		local t = now - entry.start
		local weight: number
		local stopping = entry.stopping
		if not stopping and entry.duration > 0 and t >= entry.duration then
			entry.stopping = clock
			entry.stopWeight = entry.info.Weight
			stopping = clock
		end
		if stopping then
			local fadeOut = entry.def.FadeOut or DEFAULT_FADE_OUT
			weight = entry.stopWeight * (1 - (clock - stopping) / math.max(fadeOut, 0.01))
			if weight <= 0 then
				finish(model)
				continue
			end
		else
			local fadeIn = entry.def.FadeIn or DEFAULT_FADE_IN
			weight = if fadeIn > 0 then math.clamp(t / fadeIn, 0, 1) else 1
		end
		entry.info.Weight = weight
		if (root.Position - eye).Magnitude > MAX_DISTANCE then
			continue
		end
		local joints = entry.joints
		local written = entry.written
		local bases = entry.bases
		local function set(name: string, cframe: CFrame)
			local joint = joints[name]
			if joint and joint.Parent then
				local current = joint.Transform
				local last = written[joint]
				local base: CFrame
				if last ~= nil and current == last then
					base = bases[joint] or CFrame.identity
				else
					base = current
					bases[joint] = current
				end
				local value = if weight >= 1 then cframe else base:Lerp(cframe, weight)
				joint.Transform = value
				written[joint] = value
			end
		end
		local ok, err = pcall(entry.def.Pose, t, set, entry.info)
		if not ok then
			warn(`[ActionAnim] Error en la pose {entry.name}: {err}`)
			finish(model)
		end
	end
end

function ActionAnimController.Start()
	loadPoses()
	Tagged.Each(ActionAnim.Tag, watch)
	RunService.Stepped:Connect(step)
end

return ActionAnimController
