--!strict
-- PhotoController: modo foto SOLO PARA STUDIO (no hace nada en el juego
-- publicado). Sirve para sacar las imágenes del ícono y las miniaturas del
-- juego (Maxi, 15-dic): cámara fija en tomas elegidas, sin HUD ni chat, sin
-- el personaje y con la hora del día que se quiera.
--
--   P            entra o sale del modo foto
--   ]  y  [      toma siguiente / anterior
--   =  y  -      hora del día +0.5 / -0.5
--   ;            imprime en el Output la toma y la hora (para anotarlas)
--
-- Las tomas salen de la ruta de la intro (Config.Intro), ya revisada para no
-- atravesar edificios. Para cambiar una, editar SHOTS.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GuiHider = require(script.Parent.Parent.Cinematic.GuiHider)
local SkyController = require(script.Parent.SkyController)

local PhotoController = {}

type Shot = { Name: string, Pos: Vector3, Look: Vector3, Fov: number, Hour: number }

local V = Vector3.new

local SHOTS: { Shot } = {
	{ Name = "templo_frente", Pos = V(1216.3, 195.7, 555.8), Look = V(1516.1, 205.3, 549.2), Fov = 56, Hour = 16.5 },
	{ Name = "templo_alto", Pos = V(1124, 214, 543.2), Look = V(1421, 220.1, 585), Fov = 56, Hour = 16.5 },
	{ Name = "mercado", Pos = V(748.3, 78, 887.5), Look = V(1020.5, 42.9, 1008.6), Fov = 62, Hour = 16 },
	{ Name = "mercado_norte", Pos = V(726.9, 91.5, 739.2), Look = V(976, 67.6, 904.6), Fov = 62, Hour = 16 },
	{ Name = "puerto", Pos = V(847.2, 69, 1117.9), Look = V(1085.4, 42.3, 1298.3), Fov = 60, Hour = 16 },
	{ Name = "jaguares", Pos = V(1470.8, 110.3, 924.1), Look = V(1733.9, 127.9, 781.1), Fov = 58, Hour = 16.5 },
	{ Name = "palacio", Pos = V(1848.6, 150, 491.7), Look = V(1700.3, 111.7, 233.7), Fov = 58, Hour = 16.5 },
	{ Name = "aguilas", Pos = V(1539.8, 138.9, 224), Look = V(1256.5, 126.1, 321.8), Fov = 58, Hour = 16.5 },
}

local BIND_NAME = "PhotoCamera"
local HOUR_STEP = 0.5

local active = false
local index = 1
local hour = 16.5
local restoreGui: (() -> ())? = nil

local function shot(): Shot
	return SHOTS[index]
end

local function applyHour()
	SkyController.SetOverride({ Hour = hour, FogDensity = 0, FogHaze = 0, Saturation = 0.05 })
end

-- Pide al servidor que cargue el mundo alrededor de la cámara (streaming).
local function stream()
	local target = shot().Pos
	task.spawn(function()
		pcall(function()
			Players.LocalPlayer:RequestStreamAroundAsync(target, 5)
		end)
	end)
end

local function hideCharacter()
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
		end
	end
end

local function pickShot(newIndex: number)
	index = ((newIndex - 1) % #SHOTS) + 1
	hour = shot().Hour
	applyHour()
	stream()
	print(`[Foto] {index}/{#SHOTS} {shot().Name} hora {hour}`)
end

local function enter()
	active = true
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	restoreGui = GuiHider.Hide({})
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local current = shot()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(current.Pos, current.Look)
		camera.FieldOfView = current.Fov
		hideCharacter()
	end)
	pickShot(index)
end

local function leave()
	active = false
	pcall(function()
		RunService:UnbindFromRenderStep(BIND_NAME)
	end)
	SkyController.SetOverride(nil)
	local restore = restoreGui
	restoreGui = nil
	if restore then
		restore()
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

function PhotoController.Start()
	if not RunService:IsStudio() then
		return
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.P then
			if active then
				leave()
			else
				enter()
			end
		elseif not active then
			return
		elseif key == Enum.KeyCode.RightBracket then
			pickShot(index + 1)
		elseif key == Enum.KeyCode.LeftBracket then
			pickShot(index - 1)
		elseif key == Enum.KeyCode.Equals then
			hour = (hour + HOUR_STEP) % 24
			applyHour()
		elseif key == Enum.KeyCode.Minus then
			hour = (hour - HOUR_STEP) % 24
			applyHour()
		elseif key == Enum.KeyCode.Semicolon then
			print(`[Foto] {shot().Name} hora {hour} pos {shot().Pos} mira {shot().Look}`)
		end
	end)
end

return PhotoController
