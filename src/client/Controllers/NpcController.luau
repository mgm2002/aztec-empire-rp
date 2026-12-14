--!strict
-- NpcController: dibuja en ESTE cliente la gente de ambiente que tiene cerca.
--
-- El servidor (NpcService) manda los tramos de la red y los viajes; aquí se calcula
-- dónde va cada NPC con NpcTrip y solo se dibujan los más cercanos a la cámara
-- (Config.Npcs.Visible: menos en celular). Los modelos son copias locales de
-- ReplicatedStorage.NpcMoldes: nadie más los ve, no chocan y no pesan en la red.
-- Solo se mueve la HumanoidRootPart anclada; brazos, piernas y accesorios la siguen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local NpcTrip = require(Shared.NpcTrip)
local Remotes = require(Shared.Remotes)

local Npcs = Config.Npcs
local VISIBLE = Npcs.Visible

local NpcController = {}

type Body = {
	model: Model,
	root: BasePart,
	parts: { BasePart | Decal },
	walk: AnimationTrack?,
	idle: AnimationTrack?,
	moving: boolean?,
	animating: boolean,
	alpha: number,
	feet: number,
}

type Live = {
	trip: NpcTrip.Trip,
	body: Body?,
	hint: number,
	distance: number,
}

local legs: { [number]: NpcTrip.Leg } = {}
local waiting: { NpcTrip.Wire } = {} -- viajes cuyos tramos aún no llegan
local live: { [number]: Live } = {}
local shown: { Live } = {}
local pool: { [string]: { Body } } = {}
local folder: Folder? = nil
local molds: Folder? = nil
local walkAnim = Instance.new("Animation")
walkAnim.AnimationId = Npcs.Animations.Walk
local idleAnim = Instance.new("Animation")
idleAnim.AnimationId = Npcs.Animations.Idle

local function maxVisible(): number
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return if phone then VISIBLE.MaxPhone else VISIBLE.MaxDesktop
end

---------------------------------------------------------------- modelos

local function newBody(moldName: string): Body?
	local list = pool[moldName]
	if list and #list > 0 then
		return table.remove(list)
	end
	local mold = molds and molds:FindFirstChild(moldName)
	if not mold or not mold:IsA("Model") then
		return nil
	end
	local model = mold:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	local parts: { BasePart | Decal } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(parts, d)
		end
	end
	local body: Body = {
		model = model,
		root = root,
		parts = parts,
		animating = false,
		alpha = 1,
		feet = tonumber(model:GetAttribute("AlturaPies")) or 3,
	}
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local okWalk, walk = pcall(function()
			return animator:LoadAnimation(walkAnim)
		end)
		local okIdle, idle = pcall(function()
			return animator:LoadAnimation(idleAnim)
		end)
		if okWalk then
			body.walk = walk
			walk.Looped = true
		end
		if okIdle then
			body.idle = idle
			idle.Looped = true
		end
	end
	return body
end

local function setAlpha(body: Body, alpha: number)
	if math.abs(body.alpha - alpha) < 0.02 then
		return
	end
	body.alpha = alpha
	local hidden = 1 - alpha
	for _, part in body.parts do
		part.LocalTransparencyModifier = hidden
	end
end

local function stopAnimations(body: Body)
	if body.walk then
		body.walk:Stop(0)
	end
	if body.idle then
		body.idle:Stop(0)
	end
	body.moving = nil
	body.animating = false
end

local function release(item: Live)
	local body = item.body
	if not body then
		return
	end
	item.body = nil
	stopAnimations(body)
	body.model.Parent = nil
	local list = pool[item.trip.mold]
	if not list then
		list = {}
		pool[item.trip.mold] = list
	end
	table.insert(list, body)
end

local function animate(body: Body, moving: boolean, speed: number, near: boolean)
	if not near then
		if body.animating then
			stopAnimations(body)
		end
		return
	end
	if body.moving == moving and body.animating then
		return
	end
	body.moving = moving
	body.animating = true
	if moving then
		if body.idle then
			body.idle:Stop(0.25)
		end
		if body.walk then
			body.walk:Play(0.25)
			body.walk:AdjustSpeed(speed / Npcs.Animations.WalkSpeedForAnimation)
		end
	else
		if body.walk then
			body.walk:Stop(0.25)
		end
		if body.idle then
			body.idle:Play(0.25)
		end
	end
end

---------------------------------------------------------------- viajes

local function addWire(wire: NpcTrip.Wire): boolean
	local trip = NpcTrip.FromWire(wire, legs)
	if not trip then
		return false
	end
	if live[trip.id] then
		release(live[trip.id])
	end
	live[trip.id] = { trip = trip, hint = 1, distance = math.huge }
	return true
end

local function retryWaiting()
	if #waiting == 0 then
		return
	end
	local still = {}
	for _, wire in waiting do
		if not addWire(wire) then
			table.insert(still, wire)
		end
	end
	waiting = still
end

local function onSync(kind: string, data: any)
	if kind == "reset" then
		for _, item in live do
			release(item)
		end
		live = {}
		shown = {}
		legs = {}
		waiting = {}
	elseif kind == "legs" and type(data) == "table" then
		for _, wire in data do
			legs[wire.i] = NpcTrip.LegFromWire(wire)
		end
		retryWaiting()
	elseif kind == "trips" and type(data) == "table" then
		for _, wire in data do
			if not addWire(wire) then
				table.insert(waiting, wire)
			end
		end
	end
end

-- Cada ChooseEvery: quiénes se dibujan (los más cercanos a la cámara).
local function choose()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = Workspace:GetServerTimeNow()
	local candidates: { Live } = {}
	for id, item in live do
		local trip = item.trip
		if now > trip.t0 + trip.duration then
			release(item)
			live[id] = nil
			continue
		end
		local pos, _, _, _, hint = NpcTrip.Evaluate(trip, now, 0, item.hint)
		if pos then
			item.hint = hint
			item.distance = (pos - eye).Magnitude
			if item.distance <= VISIBLE.Radius then
				table.insert(candidates, item)
				continue
			end
		end
		item.distance = math.huge
		release(item)
	end
	table.sort(candidates, function(a: Live, b: Live)
		return a.distance < b.distance
	end)
	local limit = maxVisible()
	local nextShown: { Live } = {}
	for index, item in candidates do
		if index > limit then
			release(item)
			continue
		end
		table.insert(nextShown, item)
	end
	shown = nextShown
end

local rootCFrames: { CFrame } = {}
local rootParts: { BasePart } = {}

local function step()
	if #shown == 0 then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local fade = Npcs.FadeSeconds
	table.clear(rootParts)
	table.clear(rootCFrames)
	local parent = folder
	for _, item in shown do
		local trip = item.trip
		local pos, dir, moving, alpha, hint = NpcTrip.Evaluate(trip, now, fade, item.hint)
		if not pos or not dir then
			continue
		end
		item.hint = hint
		local body = item.body
		if not body then
			body = newBody(trip.mold)
			if not body then
				continue
			end
			item.body = body
			body.alpha = -1 -- fuerza a poner la transparencia
		end
		assert(body)
		local center = pos + Vector3.new(0, body.feet, 0)
		table.insert(rootParts, body.root)
		table.insert(rootCFrames, CFrame.lookAt(center, center + dir))
		setAlpha(body, alpha)
		animate(body, moving, trip.speed, item.distance <= VISIBLE.AnimateRadius)
		if body.model.Parent ~= parent then
			body.model.Parent = parent
		end
	end
	if #rootParts > 0 then
		Workspace:BulkMoveTo(rootParts, rootCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------- ciclo de vida

function NpcController.Start()
	if not Npcs.Enabled then
		return
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "NpcAmbiente"
	newFolder.Parent = Workspace
	folder = newFolder

	local remote = Remotes.Get("NpcSync")
	remote.OnClientEvent:Connect(onSync)
	-- Los moldes los arma el servidor al arrancar; pueden tardar unos segundos.
	task.spawn(function()
		local found = ReplicatedStorage:WaitForChild("NpcMoldes", 120)
		if found and found:IsA("Folder") then
			molds = found
		end
	end)
	remote:FireServer("hello")

	task.spawn(function()
		while true do
			local ok, err = pcall(choose)
			if not ok then
				warn("[NPC] Error eligiendo NPC cercanos:", err)
			end
			task.wait(VISIBLE.ChooseEvery)
		end
	end)
	local warned = false
	RunService.PreRender:Connect(function()
		local ok, err = pcall(step)
		if not ok and not warned then
			warned = true
			warn("[NPC] Error moviendo NPC:", err)
		end
	end)
	-- Por si el jugador se va lejos y vuelve: los cuerpos sobrantes se guardan.
	Players.LocalPlayer.CharacterRemoving:Connect(function()
		for _, item in shown do
			release(item)
		end
		shown = {}
	end)
end

return NpcController
