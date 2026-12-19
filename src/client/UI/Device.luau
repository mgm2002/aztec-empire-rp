--!strict
-- Device: qué pantalla tiene el jugador (celular, tablet o computadora) y
-- cuánto espacio útil le queda, para que todas las ventanas se acomoden igual.
--
-- Max (19-dic): "optimiza los GUIs para tablet, celular y computadora; lo que ya
-- esté bien no lo muevas". El HUD ya se acomoda solo (HudController.layout);
-- esto cubre las VENTANAS (Gobierno, Leyes, Séquito, menús del mercado...):
--   * miden el espacio real debajo de la barra de Roblox (no la pantalla entera);
--   * en celular las plumas del marco pueden salirse un poco de la pantalla;
--   * si la pantalla es muy baja, la ventana se hace menos alta (la lista de
--     adentro ya tiene scroll) en vez de encogerse hasta no poder leerse;
--   * la X de cerrar tiene una zona de toque más grande para el dedo;
--   * al girar el celular o cambiar el tamaño de la ventana se vuelven a acomodar.
-- En computadora con pantalla normal todo queda igual que antes.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

export type Kind = "Phone" | "Tablet" | "Desktop"

local Device = {}

-- Escala mínima para que el texto de una ventana siga leyéndose: debajo de
-- esto la ventana se hace más baja (hasta MIN_HEIGHT) en vez de encogerse más.
Device.READABLE_SCALE = 0.75
Device.MIN_HEIGHT = 300
Device.TOUCH_TARGET = 46 -- lado mínimo de un botón para el dedo, en píxeles de pantalla
Device.CLOSE_SIZE = 34 -- la X de Codex.header

local FEATHER_PHONE = 0.35 -- en celular solo se reserva esta parte de las plumas

-- Misma regla que el HUD: táctil y sin teclado.
function Device.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

-- Celular = táctil con el lado corto menor a 600 (igual que el HUD).
function Device.kind(): Kind
	if not Device.isTouch() then
		return "Desktop"
	end
	local view = viewport()
	return if math.min(view.X, view.Y) < 600 then "Phone" else "Tablet"
end

-- Espacio donde se puede dibujar: el del ScreenGui (ya descuenta la barra de
-- Roblox y las muescas); si aún no tiene tamaño, la cámara menos la barra.
function Device.available(screen: ScreenGui?): Vector2
	if screen then
		local size = screen.AbsoluteSize
		if size.X >= 1 and size.Y >= 1 then
			return size
		end
	end
	local view = viewport()
	local inset = GuiService:GetGuiInset()
	return Vector2.new(view.X, math.max(view.Y - inset.Y, 1))
end

-- Espacio con el que se calcula la ventana. En computadora y tablet es la
-- pantalla completa (como siempre; 92% de alto ya deja sitio a la barra de
-- Roblox); en celular el espacio real, porque ahí la barra pesa más.
local function area(screen: ScreenGui?): Vector2
	if Device.kind() == "Phone" then
		return Device.available(screen)
	end
	return viewport()
end

-- Qué parte de la pantalla puede ocupar una ventana y cuánto de las plumas
-- (sobresalen por los cuatro lados) debe caber en pantalla.
local function margins(): (number, number, number, number)
	if Device.kind() == "Phone" then
		return 0.98, 0.97, FEATHER_PHONE, 0.3
	end
	return 0.95, 0.92, 1, 0.4
end

-- Escala (UIScale) para una ventana de width x height; `out` = lo que las
-- plumas sobresalen por cada lado (Kit.STONE_OUT, o 0 si no tiene).
function Device.windowScale(screen: ScreenGui?, width: number, height: number, out: number): number
	local view = area(screen)
	local mx, my, feather, floor = margins()
	local fullWidth = width + out * 2 * feather
	local fullHeight = height + out * 2 * feather
	return math.clamp(math.min(view.X * mx / fullWidth, view.Y * my / fullHeight), floor, 1.15)
end

-- Alto con el que la ventana se lee bien: el original si con él la escala llega
-- a READABLE_SCALE; si no, el que sí llega (sin bajar de MIN_HEIGHT). Solo para
-- ventanas cuyo contenido es una lista con scroll.
function Device.compactHeight(screen: ScreenGui?, width: number, height: number, out: number): number
	if Device.windowScale(screen, width, height, out) >= Device.READABLE_SCALE then
		return height
	end
	local view = area(screen)
	local _, my, feather = margins()
	local target = math.floor(view.Y * my / Device.READABLE_SCALE - out * 2 * feather)
	return math.clamp(target, math.min(Device.MIN_HEIGHT, height), height)
end

-- Lado de la zona de toque de la X: para el dedo, TOUCH_TARGET píxeles de
-- pantalla (se divide entre la escala de la ventana); con ratón, el de la X.
function Device.closeHitSize(scale: number): number
	if not Device.isTouch() then
		return Device.CLOSE_SIZE
	end
	return math.clamp(math.ceil(Device.TOUCH_TARGET / math.max(scale, 0.1)), Device.CLOSE_SIZE, 84)
end

-- Ajusta la zona de toque de la X (la pone Codex.header, se llama "CerrarToque").
function Device.sizeCloseHit(panel: Instance?, scale: number)
	local hit = if panel then panel:FindFirstChild("CerrarToque", true) else nil
	if hit and hit:IsA("GuiObject") then
		local side = Device.closeHitSize(scale)
		hit.Size = UDim2.fromOffset(side, side)
	end
end

local bound: { [ScreenGui]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Vuelve a llamar `refit` cuando cambia el tamaño de la pantalla (girar el
-- celular, cambiar el tamaño de la ventana) y la ventana está abierta.
function Device.onResize(screen: ScreenGui, refit: () -> ())
	if bound[screen] then
		return
	end
	bound[screen] = true
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if screen.Enabled then
			refit()
		end
	end)
end

-- Acomodo completo de una ventana con UIScale dentro de su panel:
--   uiScale   el UIScale (su padre es el panel de la ventana)
--   compact   true si el contenido es una lista con scroll (puede hacerse más baja)
--   refit     la función que vuelve a acomodar (para girar la pantalla)
-- Devuelve la escala puesta.
function Device.fitWindow(
	screen: ScreenGui?,
	uiScale: UIScale,
	width: number,
	height: number,
	out: number,
	compact: boolean,
	refit: (() -> ())?
): number
	local panel = uiScale.Parent
	local tall = if compact then Device.compactHeight(screen, width, height, out) else height
	if panel and panel:IsA("GuiObject") then
		panel.Size = UDim2.fromOffset(width, tall)
	end
	local scale = Device.windowScale(screen, width, tall, out)
	uiScale.Scale = scale
	Device.sizeCloseHit(panel, scale)
	if screen and refit then
		Device.onResize(screen, refit)
	end
	return scale
end

return Device
