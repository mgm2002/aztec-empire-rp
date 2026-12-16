--!strict
-- ReportController: ventana "Reportar un problema" (botón Reportar del HUD).
-- El jugador escribe qué falló y la manda; el servidor (ReportService) la
-- guarda aparte para que el dueño del juego la lea. Estilo de códice con fondo
-- de amate (UI/CodexMenu).
--
-- Solo pide: el servidor revisa el largo, la frecuencia y el límite por visita.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)
local Kit = require(script.Parent.Parent.UI.Kit)

local make = Kit.make
local Theme = CodexMenu.Theme

local ReportController = {}

local WIDTH, HEIGHT = 520, 470
local MIN_CHARS = 5
local MAX_CHARS = 600 -- el mismo límite que ReportService

local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local box: TextBox? = nil
local counter: TextLabel? = nil

local function close()
	if box then
		box:ReleaseFocus()
	end
	if gui then
		gui.Enabled = false
	end
end

local function updateCounter()
	local textBox, label = box, counter
	if textBox and label then
		label.Text = Strings.Get("REPORT_COUNTER", { n = utf8.len(textBox.Text) or #textBox.Text, max = MAX_CHARS })
	end
end

local function send()
	local textBox = box
	if not textBox then
		return
	end
	local trimmed = string.match(textBox.Text, "^%s*(.-)%s*$") or ""
	if (utf8.len(trimmed) or 0) < MIN_CHARS then
		return -- el servidor también avisa; así no se pierde lo escrito
	end
	Remotes.Get("RequestAction"):FireServer("Reporte", { text = trimmed })
	textBox.Text = ""
	close()
end

local function build(): ScreenGui
	local win = CodexMenu.window("Reporte", Strings.Get("REPORT_TITLE"), WIDTH, HEIGHT, close)
	window = win
	local body = CodexMenu.list(win, win.Top, win.Inset + 6, 6)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	CodexMenu.section(body, nextOrder(), Strings.Get("REPORT_HEADING"))

	local help = CodexMenu.row(body, nextOrder(), 48)
	local helpLabel = Codex.label({
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Get("REPORT_HELP"),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	})
	helpLabel.Parent = help

	local card = CodexMenu.card(body, nextOrder(), 140)
	local textBox = make("TextBox", {
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		FontFace = Theme.Font,
		MultiLine = true,
		PlaceholderColor3 = Theme.TextDim,
		PlaceholderText = Strings.Get("REPORT_PLACEHOLDER"),
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -16),
		Text = "",
		TextColor3 = Codex.INK,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 4,
		Parent = card,
	})
	box = textBox
	textBox:GetPropertyChangedSignal("Text"):Connect(function()
		local text = textBox.Text
		local length = utf8.len(text)
		if length and length > MAX_CHARS then
			local cut = utf8.offset(text, MAX_CHARS + 1)
			if cut then
				textBox.Text = string.sub(text, 1, cut - 1)
				return
			end
		end
		updateCounter()
	end)

	local counterRow = CodexMenu.row(body, nextOrder(), 20)
	local counterLabel = Codex.label({
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	counterLabel.Parent = counterRow
	counter = counterLabel
	updateCounter()

	local buttons = CodexMenu.row(body, nextOrder(), 46)
	CodexMenu.button(buttons, Strings.Get("REPORT_SEND"), 0.05, 0.4, 38, send)
	CodexMenu.button(buttons, Strings.Get("REPORT_CANCEL"), 0.55, 0.4, 38, close, CodexMenu.OFF)

	return win.Screen
end

local function open()
	if not gui then
		gui = build()
	end
	local win = window
	if win then
		win.Fit()
		win.Recenter()
	end
	local screen = gui
	if screen then
		screen.Enabled = true
	end
end

function ReportController.Toggle()
	if gui and gui.Enabled then
		close()
	else
		open()
	end
end

return ReportController
