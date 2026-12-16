--!strict
-- Modo de gráficos "Ligeros" del menú de inicio (Opciones), para equipos
-- lentos: quita las sombras y los efectos de cámara (resplandor, rayos de
-- sol, desenfoque). Solo cambia la luz de ESTE jugador (Lighting en el
-- cliente no se replica) y dura lo que dura la sesión.
--
--   Graphics.SetLight(true / false)
--   Graphics.IsLight()
--
-- Roblox no deja que el juego baje la "Calidad de gráficos" del jugador;
-- eso solo se cambia en el menú de Roblox (Esc > Configuración).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Graphics = {}

local EFFECT_CLASSES = { "BloomEffect", "SunRaysEffect", "DepthOfFieldEffect", "BlurEffect" }

local light = false
local shadowsWere = true
local effectsWere: { [PostEffect]: boolean } = {}
local addedConnection: RBXScriptConnection? = nil

local function isHeavyEffect(instance: Instance): boolean
	for _, className in EFFECT_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function muteEffect(effect: PostEffect)
	if effectsWere[effect] == nil then
		effectsWere[effect] = effect.Enabled
	end
	effect.Enabled = false
end

function Graphics.IsLight(): boolean
	return light
end

-- Calidad gráfica que el jugador fijó a mano en Roblox (Esc > Configuración >
-- Gráficos: 1 a 10). nil = en Automático o no se pudo leer: en Automático
-- Roblox siempre dice 0, así que no sirve para saber si el equipo es lento
-- (para eso está la medida de FPS).
function Graphics.ManualQuality(): number?
	local ok, level = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel
	end)
	if not ok or typeof(level) ~= "EnumItem" or level == Enum.SavedQualitySetting.Automatic then
		return nil
	end
	return level.Value
end

-- FPS según la mediana de los cuadros (dt en segundos): un tirón suelto de
-- streaming no baja el número como lo haría un promedio.
function Graphics.MedianFps(samples: { number }): number?
	local count = #samples
	if count < 8 then
		return nil
	end
	local sorted = table.clone(samples)
	table.sort(sorted)
	local median = if count % 2 == 1 then sorted[(count + 1) // 2] else (sorted[count // 2] + sorted[count // 2 + 1]) / 2
	return 1 / math.max(median, 1e-3)
end

function Graphics.SetLight(on: boolean)
	if on == light then
		return
	end
	light = on
	Players.LocalPlayer:SetAttribute("GraficosLigeros", on)
	if on then
		shadowsWere = Lighting.GlobalShadows
		Lighting.GlobalShadows = false
		for _, child in Lighting:GetDescendants() do
			if isHeavyEffect(child) then
				muteEffect(child :: PostEffect)
			end
		end
		-- Efectos que se creen después (cambios de clima, etc.) también se apagan.
		addedConnection = Lighting.DescendantAdded:Connect(function(child)
			if light and isHeavyEffect(child) then
				task.defer(muteEffect, child :: PostEffect)
			end
		end)
	else
		if addedConnection then
			addedConnection:Disconnect()
			addedConnection = nil
		end
		Lighting.GlobalShadows = shadowsWere
		for effect, enabled in effectsWere do
			if effect.Parent then
				effect.Enabled = enabled
			end
		end
		table.clear(effectsWere)
	end
end

return Graphics
