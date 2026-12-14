--!strict
-- Pergamino con la historia de un dios (IdolController). Usa la imagen de
-- Max assets/ui/pergamino.png (Assets.Scroll); sin ID se dibuja con el
-- panel de piedra de UI/Kit. Textos por código encima.

local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

-- Medidas de la imagen recortada de Max (1024 x 411), en fracciones.
local IMAGE_W, IMAGE_H = 1024, 411
local TITLE = { 0.11, 0.105, 0.86, 0.27 } -- x0, y0, x1, y1
local BODY = { 0.08, 0.29, 0.92, 0.78 }
local FOOTER = { 0.08, 0.79, 0.92, 0.91 }
local CLOSE = { 0.876, 0.0, 1.0, 0.30 } -- botón X del dibujo

local BASE_W = 560
local INK = Color3.fromRGB(66, 40, 22)
local INK_SOFT = Color3.fromRGB(110, 70, 36)

export type GodScroll = {
	Frame: GuiObject,
	Scale: UIScale,
	BaseSize: Vector2,
	Closed: BindableEvent,
	Show: (title: string, subtitle: string, body: string, footer: string) -> (),
	SetFooter: (text: string) -> (),
	Hide: () -> (),
}

local GodScroll = {}

local function area(r: { number }): (UDim2, UDim2)
	return UDim2.fromScale(r[1], r[2]), UDim2.fromScale(r[3] - r[1], r[4] - r[2])
end

function GodScroll.new(): GodScroll
	local useImage = Assets.Scroll ~= nil and Assets.Scroll ~= ""
	local base = Vector2.new(BASE_W, math.round(BASE_W * IMAGE_H / IMAGE_W))
	local scale = make("UIScale", {})
	local closed = Instance.new("BindableEvent")

	local frame: GuiObject
	if useImage then
		frame = make("ImageLabel", {
			Name = "GodScroll",
			BackgroundTransparency = 1,
			Image = Assets.Scroll,
			ScaleType = Enum.ScaleType.Stretch,
		})
	else
		frame = Kit.panel({ Name = "GodScroll" })
	end
	frame.Size = UDim2.fromOffset(base.X, base.Y)
	frame.Visible = false
	scale.Parent = frame

	local ink = if useImage then INK else Theme.Text
	local soft = if useImage then INK_SOFT else Theme.TextDim
	local stroke = if useImage then 1 else 0.5

	local pos, size = area(TITLE)
	local title = Kit.label({
		Name = "Title",
		Position = pos,
		Size = size,
		FontFace = Theme.FontTitle,
		TextColor3 = ink,
		TextStrokeTransparency = stroke,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
	})
	title.Parent = frame

	pos, size = area(BODY)
	local body = Kit.label({
		Name = "Body",
		Position = pos,
		Size = size,
		FontFace = Theme.FontRegular,
		TextColor3 = ink,
		TextStrokeTransparency = stroke,
		TextSize = 15,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	body.Parent = frame

	pos, size = area(FOOTER)
	local footer = Kit.label({
		Name = "Footer",
		Position = pos,
		Size = size,
		FontFace = Theme.Font,
		TextColor3 = soft,
		TextStrokeTransparency = stroke,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	footer.Parent = frame

	-- Botón de cerrar: encima de la X del dibujo (o una X dorada sin imagen).
	pos, size = area(CLOSE)
	local close = make("TextButton", {
		Name = "Close",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = pos,
		Size = size,
		Text = if useImage then "" else "X",
		FontFace = Theme.Font,
		TextColor3 = Theme.Gold,
		TextSize = 22,
		ZIndex = 5,
	})
	close.Parent = frame
	close.Activated:Connect(function()
		frame.Visible = false
		closed:Fire()
	end)

	local scroll: GodScroll
	scroll = {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		Closed = closed,
		Show = function(titleText: string, subtitle: string, bodyText: string, footerText: string)
			title.Text = `{titleText}  <font size="15">· {subtitle}</font>`
			body.Text = bodyText
			footer.Text = footerText
			frame.Visible = true
		end,
		SetFooter = function(text: string)
			footer.Text = text
		end,
		Hide = function()
			frame.Visible = false
		end,
	}
	return scroll
end

return GodScroll
