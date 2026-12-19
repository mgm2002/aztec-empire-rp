--!strict
-- RequestController: tarjetas con Aceptar y Rechazar que manda el servidor
-- (Util/Requests): "Max te da una llave de su casa", "Ana te ofrece 500
-- cacao por tu casa"... Una a la vez; las demás esperan en fila. Si no
-- contestas a tiempo cuenta como Rechazar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Parent.UI.Kit)
local Device = require(script.Parent.Parent.UI.Device)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make

local RequestController = {}

type Request = { id: number, text: string, timeout: number }

local queue: { Request } = {}
local showing = false
local gui: ScreenGui? = nil

local function button(text: string, color: Color3, x: number): TextButton
	return make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		AutoButtonColor = true,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(x, 0, 1, -12),
		Size = UDim2.new(0.42, 0, 0, if Device.isTouch() then 40 else 30), -- botón de 40 px para el dedo
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = 15,
		ZIndex = 3,
	}, {
		Kit.corner(6),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1 }),
	})
end

local function showNext()
	if showing or #queue == 0 then
		return
	end
	showing = true
	local request = table.remove(queue, 1) :: Request
	if not gui then
		gui = make("ScreenGui", {
			Name = "Solicitudes",
			DisplayOrder = 30,
			IgnoreGuiInset = false,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		})
	end
	local card = Kit.panel({
		Name = "Solicitud",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 120),
		Size = UDim2.fromOffset(380, if Device.isTouch() then 142 else 130),
	})
	Kit.label({
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 60),
		Text = request.text,
		TextSize = 16,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}).Parent = card
	local timer = make("Frame", {
		BackgroundColor3 = Theme.Gold,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 16, 0, 76),
		Size = UDim2.new(1, -32, 0, 3),
		ZIndex = 3,
	})
	timer.Parent = card
	local yes = button(Strings.Get("REQUEST_ACCEPT"), Theme.TurquoiseDark, 0.27)
	local no = button(Strings.Get("REQUEST_DECLINE"), Color3.fromRGB(122, 42, 34), 0.73)
	yes.Parent = card
	no.Parent = card
	card.Parent = gui

	local answered = false
	local function answer(accepted: boolean)
		if answered then
			return
		end
		answered = true
		Remotes.Get("RespondRequest"):FireServer(request.id, accepted)
		card:Destroy()
		showing = false
		showNext()
	end
	yes.Activated:Connect(function()
		answer(true)
	end)
	no.Activated:Connect(function()
		answer(false)
	end)
	TweenService:Create(timer, TweenInfo.new(request.timeout, Enum.EasingStyle.Linear), {
		Size = UDim2.new(0, 0, 0, 3),
	}):Play()
	task.delay(request.timeout, function()
		answer(false)
	end)
end

function RequestController.Start()
	Remotes.Get("PromptRequest").OnClientEvent:Connect(function(id: any, key: any, args: any, timeout: any)
		if type(id) ~= "number" or type(key) ~= "string" then
			return
		end
		table.insert(queue, {
			id = id,
			text = Strings.Get(key, if type(args) == "table" then args else nil),
			timeout = if type(timeout) == "number" then timeout else 20,
		})
		showNext()
	end)
end

return RequestController
