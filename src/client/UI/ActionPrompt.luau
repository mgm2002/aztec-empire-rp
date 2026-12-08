--!strict
-- Aviso de interacción "[E] Hablar con el Sacerdote" (referencia de Max):
-- reemplaza el dibujo de Roblox de los ProximityPrompt.
--
--   * con imagen (Assets.ActionPrompt): la barra angosta de Max con
--     esquinas turquesa y plumas; tecla, texto y relleno de "mantener"
--     van por código dentro de la piedra.
--   * dibujada (sin imagen): panel de piedra por código (UI/Kit).
--
-- En celular no hay tecla: se toca la barra (y se mantiene si el aviso
-- pide mantener).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type ActionPrompt = {
	Frame: GuiButton,
	Scale: UIScale,
	BaseSize: Vector2,
	-- key = "" en celular (no se muestra la tecla)
	Show: (key: string, text: string) -> (),
	Hide: () -> (),
	-- Llena la barra en `seconds` (mantener presionado); 0 = vaciar.
	StartHold: (seconds: number) -> (),
	StopHold: () -> (),
	-- 0 = opaco, 1 = invisible (el texto queda un poco más visible).
	SetTransparency: (value: number) -> (),
}

-- Medidas tomadas sobre la imagen recortada de Max (2583 x 414).
local IMAGE_W, IMAGE_H = 2583, 414
local INNER = { 353, 76, 2232, 341 } -- piedra oscura dentro del marco
local BASE_WIDTH = 440

local ActionPrompt = {}

function ActionPrompt.new(): ActionPrompt
	local scale = make("UIScale", {})
	local base: Vector2
	local frame: ImageButton
	local inner: Frame

	if Assets.ActionPrompt ~= "" then
		base = Vector2.new(BASE_WIDTH, math.floor(BASE_WIDTH * IMAGE_H / IMAGE_W + 0.5))
		frame = make("ImageButton", {
			Name = "ActionPrompt",
			AnchorPoint = Vector2.new(0.5, 1),
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Image = Assets.ActionPrompt,
			Size = UDim2.fromOffset(base.X, base.Y),
			Visible = false,
		}, { scale })
		inner = make("Frame", {
			Name = "Inner",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromScale(INNER[1] / IMAGE_W, INNER[2] / IMAGE_H),
			Size = UDim2.fromScale((INNER[3] - INNER[1]) / IMAGE_W, (INNER[4] - INNER[2]) / IMAGE_H),
			ZIndex = 2,
		})
	else
		base = Vector2.new(360, 48)
		frame = make("ImageButton", {
			Name = "ActionPrompt",
			AnchorPoint = Vector2.new(0.5, 1),
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(base.X, base.Y),
			Visible = false,
		}, { scale })
		local panel = Kit.panel({ Size = UDim2.fromScale(1, 1) })
		panel.Parent = frame
		inner = make("Frame", {
			Name = "Inner",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.new(1, -20, 1, -16),
			ZIndex = 2,
		})
	end
	inner.Parent = frame

	local fill = make("Frame", {
		Name = "Hold",
		BackgroundColor3 = Theme.Gold,
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 2,
	})
	fill.Parent = inner

	local label = Kit.label({
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		TextSize = 22,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	label.Parent = inner

	local holdTween: Tween? = nil
	local function stopHold()
		if holdTween then
			holdTween:Cancel()
			holdTween = nil
		end
		fill.Size = UDim2.fromScale(0, 1)
	end

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		Show = function(key: string, text: string)
			stopHold()
			local keyText = if key ~= "" then Strings.Get("PROMPT_KEY", { key = key }) .. "  " else ""
			label.Text = keyText .. text
			frame.Visible = true
		end,
		Hide = function()
			stopHold()
			frame.Visible = false
		end,
		StartHold = function(seconds: number)
			stopHold()
			if seconds > 0 then
				local tween = TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
					Size = UDim2.fromScale(1, 1),
				})
				holdTween = tween
				tween:Play()
			end
		end,
		StopHold = stopHold,
		SetTransparency = function(value: number)
			frame.ImageTransparency = value
			label.TextTransparency = value * 0.5
			label.TextStrokeTransparency = 0.3 + value * 0.5
		end,
	}
end

return ActionPrompt
