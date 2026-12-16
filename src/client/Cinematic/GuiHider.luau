--!strict
-- Oculta toda la interfaz del juego mientras corre una escena (la intro) y
-- la deja como estaba al terminar, sin tocar el código del HUD ni de los
-- menús.
--
--   local restore = GuiHider.Hide({ miScreenGui, pantallaDeCarga })
--   ...
--   restore()
--
-- Cada cuadro, antes de dibujar, apaga cualquier ScreenGui/BillboardGui del
-- jugador que esté prendida (también las que se crean durante la escena,
-- como el HUD que arranca al mismo tiempo) y recuerda que debía verse.
-- También esconde el chat de Roblox y los avisos [E] de los ProximityPrompt.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local GuiHider = {}

local BIND_NAME = "GuiHiderEscena"

function GuiHider.Hide(keep: { Instance }): () -> ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local keepSet: { [Instance]: boolean } = {}
	for _, gui in keep do
		keepSet[gui] = true
	end
	-- gui -> true si debe verse al terminar
	local wanted: { [LayerCollector]: boolean } = {}

	local function sweep()
		for _, child in playerGui:GetChildren() do
			if child:IsA("LayerCollector") and not keepSet[child] then
				local gui = child :: LayerCollector
				if wanted[gui] == nil then
					wanted[gui] = gui.Enabled
				end
				if gui.Enabled then
					wanted[gui] = true
					gui.Enabled = false
				end
			end
		end
	end
	sweep()
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Last.Value, sweep)

	-- Chat de Roblox (el HUD no lo usa, así que aquí sí se puede apagar y prender).
	local chatWas = true
	pcall(function()
		chatWas = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
	end)
	local promptsWere = true
	pcall(function()
		promptsWere = ProximityPromptService.Enabled
		ProximityPromptService.Enabled = false
	end)

	local restored = false
	return function()
		if restored then
			return
		end
		restored = true
		RunService:UnbindFromRenderStep(BIND_NAME)
		for gui, enabled in wanted do
			if gui.Parent and enabled then
				gui.Enabled = true
			end
		end
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, chatWas)
		end)
		pcall(function()
			ProximityPromptService.Enabled = promptsWere
		end)
	end
end

return GuiHider
