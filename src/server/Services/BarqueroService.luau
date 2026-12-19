--!strict
-- BarqueroService: el barquero entre el muelle del mercado y el de la cantera
-- (Maxi, 15-dic; MECANICA.md sección 7).
--
--   * Un barquero (NPC con pértiga) en cada muelle: piezas con la etiqueta
--     MuelleBarquero y el atributo Muelle = "Mercado" o "Cantera". El NPC se
--     para encima mirando a su LookVector. Si la pieza tiene una hija
--     "Llegada", ahí aparece quien llega; si no, 4 studs frente al barquero.
--   * [E] abre su menú (MiningMenusController): "Ir a la cantera, 5 cacao" o
--     "Regresar al mercado, 5 cacao". El cacao va al Emperador.
--   * Viaje real (CanoaComercioService): la canoa de comercio, con el barquero
--     a bordo, espera en un muelle; si está en el otro, se llama. El pasajero
--     paga y queda sentado; sale unos segundos después del primero y navega por
--     el agua hasta el otro muelle.
--   * v1 (si no hay ruta por el agua): el personaje se sube a la canoa (pose
--     "SubirCanoa"), la pantalla se va a negro con "Viajando en canoa..." 6 s y
--     apareces en el otro muelle.
--
-- El cliente pide RequestAction("Barquero", { op = "viajar", desde = "Mercado" }).
-- Atributos del jugador mientras viaja (los lee el cliente para la pantalla
-- negra): ViajeA (muelle de destino), ViajeDesde y ViajeHasta (hora del servidor).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local ActionAnim = require(Shared.ActionAnim)
local Mining = require(Shared.Config.Mining)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DressedNpc = require(script.Parent.Parent.Util.DressedNpc)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local LifeService = require(script.Parent.LifeService)
local CanoaComercio = require(script.Parent.CanoaComercioService)

local Barquero = Mining.Barquero

local BarqueroService = {
	Priority = 85,
}

type Dock = { name: string, spot: BasePart, arrival: CFrame }

local docks: { [string]: Dock } = {}
local traveling: { [Player]: number } = {} -- token del viaje

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function otherDock(name: string): Dock?
	for _, dockName in Barquero.Docks do
		if dockName ~= name then
			return docks[dockName]
		end
	end
	return nil
end

function BarqueroService.Price(): number
	return EconomyService.Price(Barquero.Price)
end

---------------------------------------------------------------- viajar

local function clearTrip(player: Player)
	traveling[player] = nil
	player:SetAttribute("ViajeA", nil)
	player:SetAttribute("ViajeDesde", nil)
	player:SetAttribute("ViajeHasta", nil)
end

local function travel(player: Player, to: Dock)
	local token = (traveling[player] or 0) + 1
	traveling[player] = token
	local now = Workspace:GetServerTimeNow()
	local blackAt = now + Barquero.BoardSeconds
	player:SetAttribute("ViajeA", to.name)
	player:SetAttribute("ViajeDesde", blackAt)
	player:SetAttribute("ViajeHasta", blackAt + Barquero.TravelSeconds)
	ActionAnim.Play(player, "SubirCanoa", Barquero.BoardSeconds + 0.4)

	-- Ya con la pantalla negra: al otro muelle, quieto hasta que se aclare.
	task.delay(Barquero.BoardSeconds + 0.6, function()
		if traveling[player] ~= token then
			return
		end
		local root = rootOf(player)
		if root then
			root.Anchored = true
			local character = player.Character
			if character then
				character:PivotTo(to.arrival)
			end
		end
	end)
	task.delay(Barquero.BoardSeconds + Barquero.TravelSeconds - 0.4, function()
		if traveling[player] ~= token then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = false
		end
		clearTrip(player)
		notify(player, "BARQ_ARRIVED", { dock = Strings.Ref("BARQ_DOCK_" .. string.upper(to.name)) })
	end)
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or data.op ~= "viajar" or type(data.desde) ~= "string" then
		return
	end
	if traveling[player] then
		return
	end
	local from = docks[data.desde]
	local to = from and otherDock(from.name)
	if not (from and to) then
		notify(player, "BARQ_NO_ROUTE")
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - from.spot.Position).Magnitude > Barquero.MaxDistance then
		notify(player, "BARQ_TOO_FAR")
		return
	end
	-- Canoa de comercio de verdad: si no está aquí se llama; si va llena o
	-- navegando, se espera. "off" = sin ruta por el agua: pantalla negra (v1).
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		return
	end
	local status, seconds = CanoaComercio.Status(from.name)
	if status == "away" then
		notify(player, "BARQ_FERRY_AWAY", { seconds = seconds })
		return
	elseif status == "far" then
		notify(player, "BARQ_FERRY_CALLED", { seconds = CanoaComercio.Call(from.name) })
		return
	elseif status == "full" then
		notify(player, "BARQ_FERRY_FULL")
		return
	end
	local price = BarqueroService.Price()
	if price > 0 then
		-- El cacao va al Emperador (sin Emperador se lo queda el imperio).
		local emperor = EconomyService.GetEmperor()
		local paid = if emperor and emperor ~= player
			then DataService.TransferCacao(player, emperor, price, "Barquero")
			else DataService.SpendCacao(player, price, "Barquero")
		if not paid then
			notify(player, "NOT_ENOUGH_CACAO")
			return
		end
	end
	if status == "ready" and CanoaComercio.Board(player, from.name) then
		return
	end
	travel(player, to)
end

---------------------------------------------------------------- muelles

local function givePole(npc: Model)
	local hand = npc:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local pole = Instance.new("Part")
	pole.Name = "Pertiga"
	pole.Shape = Enum.PartType.Cylinder
	pole.Size = Vector3.new(16, 0.35, 0.35)
	pole.Color = Color3.fromRGB(112, 80, 48)
	pole.Material = Enum.Material.Wood
	pole.CanCollide = false
	pole.CanQuery = false
	pole.CanTouch = false
	pole.Massless = true
	-- El cilindro va a lo largo de X: se para en vertical en la mano.
	pole.CFrame = hand.CFrame * CFrame.new(0, -2, 0) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = pole
	weld.Parent = pole
	pole.Parent = npc
end

-- El modelo del muelle (Blender: Muelle_Barquero) trae "Letrero_Barquero" sin
-- texto: se le pone aquí. Los provisionales ya traen su SurfaceGui "Texto".
local function labelSign(spot: BasePart)
	local model = spot:FindFirstAncestorWhichIsA("Model")
	local board = model and model:FindFirstChild("Letrero_Barquero", true)
	if not (board and board:IsA("BasePart")) or board:FindFirstChild("Texto") then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Texto"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.MaxDistance = 200
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(130, 30, 20)
	Strings.Bind(label, "Text", "BARQ_TITLE")
	label.Parent = gui
	gui.Parent = board
end

local function setupDock(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local spot = instance :: BasePart
	local name = spot:GetAttribute("Muelle")
	if type(name) ~= "string" or not table.find(Barquero.Docks, name) then
		warn(`[Barquero] {spot:GetFullName()} necesita el atributo Muelle = "Mercado" o "Cantera"`)
		return
	end
	if docks[name] and docks[name].spot ~= spot then
		warn(`[Barquero] Hay dos muelles "{name}"; se usa el primero`)
		return
	end
	spot.Transparency = 1
	spot.CanCollide = false
	labelSign(spot)
	local landing = spot:FindFirstChild("Llegada")
	local arrivalAt = if landing and landing:IsA("BasePart")
		then landing.Position
		else spot.Position + spot.CFrame.LookVector * 4
	-- Llega de pie (3 studs arriba de la pieza) mirando hacia donde mira el barquero.
	local look = spot.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local standAt = arrivalAt + Vector3.new(0, 3.5, 0)
	docks[name] = { name = name, spot = spot, arrival = CFrame.lookAt(standAt, standAt + flat) }
	CanoaComercio.AddDock(name, spot, docks[name].arrival)

	local attachment = Instance.new("Attachment")
	attachment.Name = "BarqueroAviso"
	attachment.Position = Vector3.new(0, 3, 0)
	attachment.Parent = spot
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BarqueroPrompt"
	Strings.Bind(prompt, "ActionText", "BARQ_ACTION")
	Strings.Bind(prompt, "ObjectText", "BARQ_TITLE")
	prompt.MaxActivationDistance = Barquero.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Muelle", name)
	prompt.Parent = attachment

	task.spawn(function()
		local npc = DressedNpc.Spawn(spot, "Barquero_" .. name, "Cargador", spot, Strings.Ref("BARQ_TITLE"))
		if npc then
			givePole(npc)
			ActionAnim.Play(npc, "Pertiga")
		end
	end)
end

---------------------------------------------------------------- ciclo

local function forget(player: Player)
	if traveling[player] then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = false
		end
		clearTrip(player)
	end
end

function BarqueroService.Start()
	Tagged.Each(Barquero.Tag, setupDock)
	Net.OnAction("Barquero", onRequest)
	LifeService.NewLife:Connect(forget)
	Players.PlayerRemoving:Connect(function(player)
		traveling[player] = nil
	end)
	local function hook(player: Player)
		player.CharacterRemoving:Connect(function()
			if traveling[player] then
				clearTrip(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return BarqueroService
