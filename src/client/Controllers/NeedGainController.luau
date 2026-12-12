--!strict
-- NeedGainController: cuando el servidor sube una necesidad (rezar a un
-- ídolo, y luego comer, beber, etc.) sale a media pantalla un letrero
-- flotante del color de su barra, por ejemplo "+1% Alimentación", que sube
-- y se desvanece. Pedido de Max (11 dic). Remote: NeedGain(need, amount).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local ICONS = {
	Hunger = "🌽",
	Thirst = "💧",
	Energy = "⚡",
	Cleanliness = "🛁",
	Wisdom = "📜",
}
local RISE = 80 -- px que sube
local SHOW = 1.9 -- segundos en pantalla
local GAP = 46 -- px entre letreros si salen varios juntos

local NeedGainController = {}

function NeedGainController.Start()
	local player = Players.LocalPlayer
	local gui = Kit.make("ScreenGui", {
		Name = "NeedGain",
		DisplayOrder = 6,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	gui.Parent = player:WaitForChild("PlayerGui")

	local holder = Kit.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromOffset(0, 0),
	})
	holder.Parent = gui
	local scale = Kit.make("UIScale", {})
	scale.Parent = holder

	local function fit()
		local camera = Workspace.CurrentCamera
		if camera then
			scale.Scale = math.clamp(math.min(camera.ViewportSize.X / 1000, camera.ViewportSize.Y / 560), 0.6, 1.2)
		end
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local live = 0
	Remotes.Get("NeedGain").OnClientEvent:Connect(function(need: string, amount: number)
		if type(need) ~= "string" or type(amount) ~= "number" or not Theme.Needs[need] then
			return
		end
		local name = Strings.Get("NEED_" .. string.upper(need))
		local key = if need == "Wisdom" then "IDOL_GIFT_POINTS" else "IDOL_GIFT_PERCENT"
		local text = `{ICONS[need] or ""} {Strings.Get(key, { amount = math.abs(amount), need = name })}`
		if amount < 0 then
			text = string.gsub(text, "%+", "-", 1)
		end

		local offset = live * GAP
		live += 1
		local label = Kit.make("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = Theme.FontTitle,
			Position = UDim2.fromOffset(0, offset),
			Size = UDim2.fromOffset(0, 44),
			Text = text,
			TextColor3 = Theme.Needs[need],
			TextSize = 38,
			TextStrokeColor3 = Color3.fromRGB(25, 18, 10),
			TextStrokeTransparency = 0.1,
			TextTransparency = 1,
		})
		local stroke = Kit.make("UIStroke", {
			Color = Color3.fromRGB(25, 18, 10),
			Thickness = 2.5,
			Transparency = 1,
		})
		stroke.Parent = label
		label.Parent = holder

		local appear = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(label, appear, { TextTransparency = 0 }):Play()
		TweenService:Create(stroke, appear, { Transparency = 0 }):Play()
		TweenService:Create(label, TweenInfo.new(SHOW, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(0, offset - RISE),
		}):Play()
		task.delay(SHOW - 0.6, function()
			local fade = TweenInfo.new(0.6)
			TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
		end)
		task.delay(SHOW, function()
			label:Destroy()
			live -= 1
		end)
	end)
end

return NeedGainController
