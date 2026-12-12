--!strict
-- IdolController: al acercarte a un ídolo (etiqueta "Idolo", ver
-- Config.Idols) aparece, junto al aviso [E] Rezar, el pergamino de Max con
-- quién es ese dios en palabras simples y qué da al rezarle. Se va al
-- alejarte. Con la X se cierra hasta que vuelvas a acercarte.
-- El rezo lo hace el servidor (IdolService); aquí solo se muestra.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local GodScroll = require(script.Parent.Parent.UI.GodScroll)
local Kit = require(script.Parent.Parent.UI.Kit)

local I = Config.Idols
local PROMPT_NAME = "RezarIdolo"
local BOTTOM_GAP = 128 -- px sobre la orilla de abajo (arriba de la barra de objetos)

local IdolController = {}

local function giftText(god: any): string
	local need = Strings.Get("NEED_" .. string.upper(god.Need))
	local key = if god.Need == "Wisdom" then "IDOL_GIFT_POINTS" else "IDOL_GIFT_PERCENT"
	return Strings.Get(key, { amount = god.Amount, need = need })
end

function IdolController.Start()
	local player = Players.LocalPlayer
	local gui = Kit.make("ScreenGui", {
		Name = "Dioses",
		DisplayOrder = 4,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local scroll = GodScroll.new()
	scroll.Frame.AnchorPoint = Vector2.new(0.5, 1)
	scroll.Frame.Position = UDim2.new(0.5, 0, 1, -BOTTOM_GAP)
	scroll.Frame.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Cabe en celular: nunca más ancho que la pantalla ni más alto que un tercio.
	local function fit()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local view = camera.ViewportSize
		local s = math.min(1, (view.X - 24) / scroll.BaseSize.X, view.Y * 0.3 / scroll.BaseSize.Y)
		scroll.Scale.Scale = math.max(0.45, s)
		scroll.Frame.Position = UDim2.new(0.5, 0, 1, -math.round(BOTTOM_GAP * math.max(0.6, s)))
	end
	fit()
	local function watchCamera()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		end
	end
	watchCamera()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watchCamera()
		fit()
	end)

	local current: ProximityPrompt? = nil
	local closedFor: ProximityPrompt? = nil
	local currentGod: any = nil

	local function footerText(): string
		if not currentGod then
			return ""
		end
		local untilTime = player:GetAttribute("RezoIdoloHasta")
		local left = if type(untilTime) == "number" then math.ceil(untilTime - Workspace:GetServerTimeNow()) else 0
		if left > 0 then
			return Strings.Get("IDOL_SCROLL_WAIT", { seconds = left })
		end
		return Strings.Get("IDOL_SCROLL_GIFT", { gift = giftText(currentGod), seconds = I.Cooldown })
	end

	scroll.Closed.Event:Connect(function()
		closedFor = current
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name ~= PROMPT_NAME then
			return
		end
		local god = I.Gods[prompt:GetAttribute("Dios") :: any]
		if not god then
			return
		end
		current = prompt
		currentGod = god
		if closedFor == prompt then
			return
		end
		scroll.Show(Strings.Get(god.Name), Strings.Get(god.Title), Strings.Get(god.Info), footerText())
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if prompt == current then
			current = nil
			currentGod = nil
			closedFor = nil
			scroll.Hide()
		end
	end)

	-- Cuenta regresiva para volver a rezar
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		if current and scroll.Frame.Visible then
			scroll.SetFooter(footerText())
		end
	end)
end

return IdolController
