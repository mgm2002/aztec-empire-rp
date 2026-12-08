--!strict
-- Barras del imperio de arriba al centro: Alegría de los Dioses (sol) y
-- Reputación del Imperio (águila).
--
--   * con imagen (Assets.EmpireBars): el marco doble de Max; el relleno y
--     el texto van por código dentro de cada hueco de piedra.
--   * dibujado (sin imagen): marco de piedra por código (UI/Kit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type EmpireBars = {
	Frame: GuiObject,
	Scale: UIScale,
	BaseSize: Vector2,
	-- value de 0 a 1
	SetGods: (value: number) -> (),
	SetReputation: (value: number) -> (),
	-- Botón invisible sobre el medallón de abajo (flecha) para contraer las
	-- barras; nil en la versión dibujada.
	CollapseButton: GuiButton?,
	-- Parte del alto que sube al contraer (queda visible el medallón).
	CollapseShift: number,
}

local FILL_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function percent(value: number): string
	return Strings.Get("HUD_PERCENT", { value = math.floor(math.clamp(value, 0, 1) * 100 + 0.5) })
end

------------------------------------------------------------ con imagen

-- Medidas tomadas sobre la imagen recortada de Max (2565 x 494).
local IMAGE_W, IMAGE_H = 2565, 494
local GODS_SLOT = { 425, 112, 1140, 232 }
local REP_SLOT = { 1670, 112, 2365, 232 }
local MEDALLION = { 1165, 255, 1400, 494 } -- medallón con flecha, abajo al centro
local COLLAPSE_SHIFT = 0.5 -- al contraer sube hasta dejar solo el medallón

local function newImageBars(): EmpireBars
	local base = Vector2.new(684, math.floor(684 * IMAGE_H / IMAGE_W + 0.5))
	local scale = make("UIScale", {})
	local frame = make("ImageLabel", {
		Name = "Empire",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Image = Assets.EmpireBars,
		Size = UDim2.fromOffset(base.X, base.Y),
	}, { scale })

	local function slot(rect: { number }, color: Color3, titleKey: string): (Frame, TextLabel)
		local fill = make("Frame", {
			Name = "Fill",
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}, {
			Kit.corner(4),
			make("UIGradient", {
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(160, 160, 160)),
				Rotation = 90,
			}),
		})
		local text = Kit.label({
			Name = "Text",
			Size = UDim2.fromScale(1, 1),
			TextStrokeTransparency = 0,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		})
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}).Parent = text
		local track = make("Frame", {
			Name = titleKey,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromScale(rect[1] / IMAGE_W, rect[2] / IMAGE_H),
			Size = UDim2.fromScale((rect[3] - rect[1]) / IMAGE_W, (rect[4] - rect[2]) / IMAGE_H),
			ZIndex = 2,
		}, { Kit.corner(4), fill, text } :: { any })
		track.Parent = frame
		return fill, text
	end

	local godsFill, godsText = slot(GODS_SLOT, Theme.Gods, "Gods")
	local repFill, repText = slot(REP_SLOT, Theme.Reputation, "Reputation")

	-- Texto en UNA línea, lo más grande que quepa en el hueco (TextScaled
	-- partía "REPUTACIÓN DEL IMPERIO" en dos renglones).
	local function fitText(text: TextLabel, rect: { number }, content: string)
		local width = (rect[3] - rect[1]) * base.X / IMAGE_W - 12
		local height = (rect[4] - rect[2]) * base.Y / IMAGE_H
		local size = math.floor(height * 0.62)
		while size > 8 do
			local bounds = TextService:GetTextSize(content, size, Enum.Font.GothamBold, Vector2.new(10000, 10000))
			if bounds.X <= width then
				break
			end
			size -= 1
		end
		text.TextSize = size
		text.Text = content
	end

	local function setter(fill: Frame, text: TextLabel, rect: { number }, titleKey: string): (number) -> ()
		return function(value: number)
			local size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
			TweenService:Create(fill, FILL_TWEEN, { Size = size }):Play()
			fitText(text, rect, `{Strings.Get(titleKey)}  {percent(value)}`)
		end
	end

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		SetGods = setter(godsFill, godsText, GODS_SLOT, "HUD_GODS"),
		SetReputation = setter(repFill, repText, REP_SLOT, "HUD_REPUTATION"),
		CollapseButton = make("TextButton", {
			Name = "Collapse",
			BackgroundTransparency = 1,
			Parent = frame,
			Position = UDim2.fromScale(MEDALLION[1] / IMAGE_W, MEDALLION[2] / IMAGE_H),
			Size = UDim2.fromScale((MEDALLION[3] - MEDALLION[1]) / IMAGE_W, (MEDALLION[4] - MEDALLION[2]) / IMAGE_H),
			Text = "",
			ZIndex = 4,
		}),
		CollapseShift = COLLAPSE_SHIFT,
	}
end

-------------------------------------------------------------- dibujado

local function newDrawnBars(): EmpireBars
	local function half(icon: string, titleKey: string, color: Color3, x: UDim): (Frame, Kit.Bar)
		local bar = Kit.bar(color, 14)
		bar.Track.Position = UDim2.fromOffset(46, 20)
		bar.Track.Size = UDim2.new(1, -46, 0, 22)
		local frame = make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(x.Scale, x.Offset, 0, 10),
			Size = UDim2.new(0.5, -22, 1, -20),
			ZIndex = 2,
		}, {
			Kit.label({
				Name = "Icon",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(40, 40),
				Text = icon,
				TextSize = 32,
				TextStrokeTransparency = 1,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 2,
			}),
			Kit.label({
				Name = "Title",
				Position = UDim2.fromOffset(46, 0),
				Size = UDim2.new(1, -46, 0, 16),
				Text = Strings.Get(titleKey),
				TextColor3 = Theme.Gold,
				TextSize = 13,
				ZIndex = 2,
			}),
			bar.Track,
		} :: { any })
		return frame, bar
	end

	local godsHalf, godsBar = half("🌞", "HUD_GODS", Theme.Gods, UDim.new(0, 14))
	local repHalf, repBar = half("🦅", "HUD_REPUTATION", Theme.Reputation, UDim.new(0.5, 8))

	local greca = Kit.greca(7)
	greca.AnchorPoint = Vector2.new(0.5, 0.5)
	greca.Position = UDim2.fromScale(0.5, 0)

	local base = Vector2.new(540, 68)
	local scale = make("UIScale", {})
	local frame = Kit.panel({
		Name = "Empire",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(base.X, base.Y),
	})
	for _, child in
		{
			scale,
			godsHalf,
			repHalf,
			greca,
			make("Frame", { -- separador
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Theme.GoldDark,
				BorderSizePixel = 0,
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(0, 2, 1, -22),
				ZIndex = 2,
			}),
		} :: { any }
	do
		child.Parent = frame
	end

	local function setter(bar: Kit.Bar): (number) -> ()
		return function(value: number)
			Kit.setFill(bar, value)
			bar.Text.Text = percent(value)
		end
	end

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		SetGods = setter(godsBar),
		SetReputation = setter(repBar),
		CollapseButton = nil,
		CollapseShift = 0,
	}
end

local EmpireBars = {}

function EmpireBars.new(): EmpireBars
	if Assets.EmpireBars ~= "" then
		return newImageBars()
	end
	return newDrawnBars()
end

return EmpireBars
