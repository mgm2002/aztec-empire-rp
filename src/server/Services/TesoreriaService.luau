--!strict
-- TesoreriaService: el mostrador de la Tesorería y reserva (Maxi, 17-dic), el banco
-- de los jugadores en el local del pórtico este del mercado.
--
-- Reglas (Maxi):
--   * Cualquiera puede depositar y retirar cacao, sin cobro ni intereses.
--   * El depósito se guarda en el perfil (DataService, campo Bank) y se trata igual
--     que el cacao del bolsillo: NO se pierde al morir ni al salir del juego
--     (decisión de Maxi en la tarjeta del 17-dic: "se queda, como el cacao").
--   * Solo se pueden mover las cantidades de Config.Economy.Bank.Steps o "todo";
--     el cliente nunca manda una cantidad libre.
--   * Ojo: el salario lo paga el Emperador de su BOLSILLO (EconomyService); el cacao
--     que deja en la Tesorería no entra al salario. Si Maxi no lo quiere así, el
--     salario puede tomar de la Tesorería cuando falte (DataService.Withdraw).
--
-- El cliente (TesoreriaController) abre la ventana con el [E] del mostrador y pide
-- RequestAction("Tesoreria", { op = "depositar" | "retirar", amount = 50 | "all" }).
-- El [E] va enfrente del vendedor del local (pieza VendedorLocal dentro de
-- Local_Tesoreria); mientras no exista el local, un mostrador provisional en
-- Config.Economy.Bank.FallbackCounter.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)

local animModule = Shared:FindFirstChild("ActionAnim")
local ActionAnim: any = if animModule and animModule:IsA("ModuleScript") then require(animModule) :: any else nil

local Bank = Config.Economy.Bank

local TesoreriaService = {
	Priority = 126, -- después de LocalesService (120), que pone al vendedor
}

local counter: BasePart? = nil
local vendorSpot: BasePart? = nil
local provisional: { Instance } = {}

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function clearCounter()
	if counter then
		counter:Destroy()
		counter = nil
	end
	for _, piece in provisional do
		piece:Destroy()
	end
	table.clear(provisional)
end

-- Pieza invisible del [E], sobre el mostrador y enfrente del vendedor.
local function makeCounter(at: Vector3, facing: Vector3)
	clearCounter()
	local part = Instance.new("Part")
	part.Name = "Tesoreria_Mostrador"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(2, 1, 2)
	part.CFrame = CFrame.lookAt(at, at + facing)
	part.Parent = Workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TesoreriaPrompt"
	Strings.Bind(prompt, "ActionText", "TREASURY_ACTION")
	Strings.Bind(prompt, "ObjectText", "SHOP_TESORERIA")
	prompt.MaxActivationDistance = Bank.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	counter = part
end

-- Mesa con letrero para poder probar sin el local de Blender.
local function makeProvisionalTable(at: Vector3)
	local floorY = at.Y - 4.3
	local desk = Instance.new("Part")
	desk.Name = "Tesoreria_MesaProvisional"
	desk.Anchored = true
	desk.Size = Vector3.new(7, 3, 2.5)
	desk.Position = Vector3.new(at.X + 2, floorY + 1.5, at.Z)
	desk.Color = Color3.fromRGB(120, 86, 52)
	desk.Material = Enum.Material.Wood
	desk.Parent = Workspace
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 40)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 80
	gui.Parent = desk
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.Fantasy
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 236, 190)
	text.TextStrokeTransparency = 0.3
	Strings.Bind(text, "Text", "TREASURY_SIGN")
	text.Parent = gui
	table.insert(provisional, desk)
end

local function onVendor(spot: Instance)
	if not spot:IsA("BasePart") or vendorSpot ~= nil then
		return
	end
	local owner = spot:FindFirstAncestor(Bank.LocalName)
	if not owner then
		return
	end
	vendorSpot = spot
	-- El vendedor mira hacia el pasillo; el mostrador está entre él y la gente.
	local look = Vector3.new(spot.CFrame.LookVector.X, 0, spot.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local feet = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	makeCounter(feet + look * 3 + Vector3.new(0, 4.3, 0), look) -- también quita el provisional
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spot = counter
	return root ~= nil
		and root:IsA("BasePart")
		and spot ~= nil
		and (root.Position - spot.Position).Magnitude <= Bank.MaxDistance
end

local function handOver(player: Player)
	if ActionAnim and player.Character then
		ActionAnim.Play(player.Character, "Entregar", 0.9)
	end
end

-- amount: una de Bank.Steps o "all". Devuelve la cantidad pedida (0 = no válida);
-- "all" se pide con un número muy grande y DataService lo recorta a lo que haya.
local function requested(amount: any): number
	if amount == "all" then
		return Bank.MaxBalance
	end
	if type(amount) == "number" then
		for _, step in Bank.Steps do
			if step == amount then
				return step
			end
		end
	end
	return 0
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or (data.op ~= "depositar" and data.op ~= "retirar") then
		return
	end
	if not nearCounter(player) then
		notify(player, "TREASURY_FAR")
		return
	end
	if not DataService.IsLoaded(player) then
		return
	end
	local want = requested(data.amount)
	if want <= 0 then
		return
	end
	if data.op == "depositar" then
		if DataService.GetCacao(player) <= 0 then
			notify(player, "TREASURY_NO_POCKET")
			return
		end
		local moved = DataService.Deposit(player, want)
		if moved <= 0 then
			notify(player, "TREASURY_FULL")
			return
		end
		notify(player, "TREASURY_DEPOSITED", { amount = moved, bank = DataService.GetBank(player) })
	else
		local moved = DataService.Withdraw(player, want)
		if moved <= 0 then
			notify(player, "TREASURY_NO_BANK")
			return
		end
		notify(player, "TREASURY_WITHDRAWN", { amount = moved, bank = DataService.GetBank(player) })
	end
	handOver(player)
end

function TesoreriaService.Start()
	Net.OnAction("Tesoreria", onRequest)
	Tagged.Each("VendedorLocal", onVendor)
	task.delay(4, function()
		if not counter then
			warn(
				"[Tesoreria] No encontré al vendedor de Local_Tesoreria: pongo un mostrador provisional en Config.Economy.Bank.FallbackCounter"
			)
			makeCounter(Bank.FallbackCounter, Vector3.new(-1, 0, 0))
			makeProvisionalTable(Bank.FallbackCounter)
		end
	end)
end

return TesoreriaService
