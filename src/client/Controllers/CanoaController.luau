--!strict
-- CanoaController: el remero maneja su canoa (Maxi, 15-dic).
--
-- Cuando el jugador está sentado en el asiento "Remero" de una canoa personal,
-- su cliente es el dueño de la física de la canoa (el servidor se la da) y
-- cada cuadro corre Shared.BoatDrive con lo que oprime:
--   W / S o flechas = avanzar y retroceder, A / D = girar (también el joystick
--   de la pantalla táctil y el control). Saltar = bajar de la canoa.
--
-- Solo mueve los motores de la canoa; el servidor revisa que no se salga del
-- agua (CanoaService) y el personaje no se mueve por su cuenta sentado.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoatDrive = require(Shared.BoatDrive)
local Canoes = require(Shared.Config.Canoes)

local CanoaController = {}

local player = Players.LocalPlayer
local controls: any = nil
local controlsTried = false

local current: Model? = nil
local boat: BoatDrive.Boat? = nil

local function getControls(): any
	if controls or controlsTried then
		return controls
	end
	controlsTried = true
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type((result :: any).GetControls) == "function" then
			controls = (result :: any):GetControls()
		end
	end
	return controls
end

local function keyValue(positive: { Enum.KeyCode }, negative: { Enum.KeyCode }): number
	local value = 0
	for _, key in positive do
		if UserInputService:IsKeyDown(key) then
			value += 1
			break
		end
	end
	for _, key in negative do
		if UserInputService:IsKeyDown(key) then
			value -= 1
			break
		end
	end
	return value
end

-- (acelerador, timón): -1..1; adelante y derecha son positivos.
local function readInput(): (number, number)
	local throttle, steer = 0, 0
	local source: any = getControls()
	if source ~= nil then
		local ok, move = pcall(function(): any
			return source:GetMoveVector()
		end)
		if ok and typeof(move) == "Vector3" then
			throttle, steer = -move.Z, move.X
		end
	end
	if UserInputService:GetFocusedTextBox() == nil then
		if math.abs(throttle) < 0.01 then
			throttle = keyValue({ Enum.KeyCode.W, Enum.KeyCode.Up }, { Enum.KeyCode.S, Enum.KeyCode.Down })
		end
		if math.abs(steer) < 0.01 then
			steer = keyValue({ Enum.KeyCode.D, Enum.KeyCode.Right }, { Enum.KeyCode.A, Enum.KeyCode.Left })
		end
	end
	return math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1)
end

local function rowerSeat(): Seat?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat and seat:IsA("Seat") and seat:GetAttribute("Rol") == "Remero" then
		return seat
	end
	return nil
end

function CanoaController.Start()
	RunService.Heartbeat:Connect(function(dt: number)
		local seat = rowerSeat()
		if not seat then
			current = nil
			boat = nil
			return
		end
		local model = seat:FindFirstAncestorOfClass("Model")
		if not model then
			return
		end
		if model ~= current then
			current = model
			boat = nil
		end
		if not boat then
			boat = BoatDrive.Find(model, Canoes.Personal.Spec)
		end
		local active = boat
		if active then
			local throttle, steer = readInput()
			BoatDrive.Step(active, dt, throttle, steer)
		end
	end)
end

return CanoaController
