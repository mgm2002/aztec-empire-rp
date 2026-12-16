--!strict
-- PhotoController: modo foto SOLO PARA STUDIO (no hace nada en el juego
-- publicado). Sirve para sacar las imágenes del ícono y las miniaturas del
-- juego (Maxi, 15-dic): cámara libre sin HUD ni chat, sin el personaje, con
-- clima despejado y la hora del día que se quiera.
--
--   P            entra o sale del modo foto (empieza donde está el personaje:
--                antes se puede ir a un lugar con /ir en el chat)
--   N  y  B      toma elegida siguiente / anterior (también ]  y  [)
--   flechas      girar (izq/der) y mirar arriba/abajo (arriba/abajo)
--   R  y  V      avanzar / retroceder 10 studs
--   Z  y  X      bajar / subir 1 stud
--   Q  y  H      campo de visión más ancho / más cerrado
--   T  y  Y      hora del día +0.5 / -0.5 (también =  y  -)
--   U  y  I      más / menos bruma (I a veces se la come el juego: J hace lo mismo)
--   G             precarga el mapa lejano hacia donde mira y acerca los volcanes (solo en la foto)
--   ,  y  .       volcanes más chicos / más grandes; 9 y 0 los giran; 7 y 8 los bajan / suben
--   ;            imprime en el Output la cámara (para anotar una toma nueva)
-- El clima se fuerza a despejado mientras dura el modo foto.
--
-- Las tomas elegidas salen de la ruta de la intro (Config.Intro), ya revisada
-- para no atravesar edificios. Para agregar una, editar SHOTS.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GuiHider = require(script.Parent.Parent.Cinematic.GuiHider)
local SkyController = require(script.Parent.SkyController)

local PhotoController = {}

type Shot = { Name: string, Pos: Vector3, Look: Vector3, Fov: number, Hour: number }

local V = Vector3.new

local SHOTS: { Shot } = {
	{ Name = "templo_frente", Pos = V(1216.3, 195.7, 555.8), Look = V(1516.1, 205.3, 549.2), Fov = 56, Hour = 14.6 },
	{ Name = "templo_cielo_1", Pos = V(1216.3, 195.7, 555.8), Look = V(1516.1, 262, 549.2), Fov = 62, Hour = 14.6 },
	{ Name = "templo_cielo_2", Pos = V(1124, 214, 543.2), Look = V(1424, 300, 575), Fov = 64, Hour = 14.6 },
	{ Name = "templo_alto", Pos = V(1124, 214, 543.2), Look = V(1421, 220.1, 585), Fov = 56, Hour = 14.6 },
	{ Name = "mercado", Pos = V(748.3, 78, 887.5), Look = V(1020.5, 42.9, 1008.6), Fov = 62, Hour = 14.6 },
	{ Name = "mercado_norte", Pos = V(726.9, 91.5, 739.2), Look = V(976, 67.6, 904.6), Fov = 62, Hour = 14.6 },
	{ Name = "puerto", Pos = V(847.2, 69, 1117.9), Look = V(1085.4, 42.3, 1298.3), Fov = 60, Hour = 14.6 },
	{ Name = "jaguares", Pos = V(1470.8, 110.3, 924.1), Look = V(1733.9, 127.9, 781.1), Fov = 58, Hour = 14.6 },
	{ Name = "palacio", Pos = V(1848.6, 150, 491.7), Look = V(1700.3, 111.7, 233.7), Fov = 58, Hour = 14.6 },
	{ Name = "aguilas", Pos = V(1539.8, 138.9, 224), Look = V(1256.5, 126.1, 321.8), Fov = 58, Hour = 14.6 },
}

local BIND_NAME = "PhotoCamera"
local HOUR_STEP = 0.5
local FOG_STEP = 0.05
local TURN = math.rad(3)
local TILT = math.rad(2)
local MOVE = 10
local DEFAULT_HOUR = 14.6

local active = false
local keepCharacter = false -- true: el personaje se queda donde está y se ve (p. ej. sentado en la canoa)
local index = 1
local hour = DEFAULT_HOUR
local fogLess = 0.1 -- cuánto se le quita a la densidad de la bruma de la hora
local effects: { Instance } = {} -- retoque de color solo para la foto
local restoreGui: (() -> ())? = nil
local savedPivot: CFrame? = nil

-- Cámara libre.
local camPos = Vector3.zero
local camYaw = 0
local camPitch = 0
local camFov = 60

local function camCFrame(): CFrame
	return CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
end

local function aim(position: Vector3, look: Vector3, fov: number)
	camPos = position
	local direction = (look - position).Unit
	camYaw = math.atan2(-direction.X, -direction.Z)
	camPitch = math.asin(math.clamp(direction.Y, -1, 1))
	camFov = fov
end

local function shot(): Shot
	return SHOTS[index]
end

local function applyHour()
	-- SkyController SUMA estos valores a los de la hora: negativos = menos bruma.
	SkyController.SetOverride({
		Hour = hour,
		FogDensity = -fogLess,
		FogHaze = -fogLess * 8,
		Saturation = 0.05,
		Clear = true,
	})
end

local applyVolcanoes: () -> () -- se define más abajo (la usa preloadFar)

-- Lleva al personaje (invisible, anclado) un poco detrás de la cámara: el
-- streaming sigue al personaje, así el mapa de la toma sí se carga.
local function follow()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	if not keepCharacter then
		if not savedPivot then
			savedPivot = character:GetPivot()
		end
		root.Anchored = true
		character:PivotTo(CFrame.new(camPos - camCFrame().LookVector * 14))
	end
	local target = camPos
	task.spawn(function()
		pcall(function()
			Players.LocalPlayer:RequestStreamAroundAsync(target, 5)
		end)
	end)
end

-- G: va cargando el mapa que hay hacia donde mira la cámara, en abanico y cada
-- vez más lejos, para que el fondo de la foto salga completo. El personaje
-- (invisible y anclado) hace de foco de streaming: se pasea por los puntos y
-- vuelve detrás de la cámara. Con C (personaje visible) solo pide el streaming.
local preloading = false
local function preloadFar()
	if preloading then
		return
	end
	preloading = true
	task.spawn(function()
		local forward = camCFrame().LookVector
		local flat = Vector3.new(forward.X, 0, forward.Z)
		if flat.Magnitude < 0.01 then
			flat = Vector3.new(0, 0, -1)
		end
		flat = flat.Unit
		local origin = camPos
		local total = 0
		for _, distance in { 900, 1800, 2700, 3600, 4500, 5400, 6300, 7200 } do
			for _, degrees in { -35, 0, 35 } do
				local direction = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(flat)
				local point = Vector3.new(origin.X, 120, origin.Z) + direction * distance
				local character = Players.LocalPlayer.Character
				if not keepCharacter and character and active then
					character:PivotTo(CFrame.new(point))
				end
				pcall(function()
					Players.LocalPlayer:RequestStreamAroundAsync(point, 2)
				end)
				task.wait(1.2)
				total += 1
			end
			print(`[Foto] mapa lejano cargado hasta {distance} studs`)
		end
		if active then
			follow()
			applyVolcanoes()
		end
		print(`[Foto] mapa lejano pedido ({total} puntos)`)
		preloading = false
	end)
end

-- Llamas de utilería (solo para la foto, solo en este cliente): en el salón del
-- trono las copas de los pebeteros están vacías. Al entrar al modo foto cerca del
-- trono se busca lo que tenga nombre de brasero, pebetero, copa o antorcha y se
-- le pone fuego y luz arriba. Se quitan al salir. Imprime lo que encontró.
local FIRE_WORDS = { "pebetero", "brasero", "copa", "bowl", "tlecuilli", "antorcha", "torch", "brazier", "cazuela", "fogata" }
local propFires: { Instance } = {}

local function matchesFire(name: string): boolean
	local lower = string.lower(name)
	for _, word in FIRE_WORDS do
		if string.find(lower, word, 1, true) then
			return true
		end
	end
	return false
end

local function removeFires()
	for _, item in propFires do
		item:Destroy()
	end
	propFires = {}
end

local function addFireAt(position: Vector3, big: boolean)
	local holder = Instance.new("Part")
	holder.Name = "FotoLlama"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = position
	local fire = Instance.new("Fire")
	fire.Size = if big then 7 else 4
	fire.Heat = 9
	fire.Color = Color3.fromRGB(255, 150, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 70, 10)
	fire.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 165, 80)
	light.Brightness = if big then 0.8 else 0.5
	light.Range = if big then 20 else 13
	light.Shadows = false
	light.Parent = holder
	holder.Parent = Workspace
	table.insert(propFires, holder)
end

local function lightBraziers(center: Vector3, radius: number)
	local parts = Workspace:GetPartBoundsInRadius(center, radius)
	local groups: { [Instance]: { BasePart } } = {}
	local seen: { [string]: number } = {}
	for _, part in parts do
		local label = `{if part.Parent then part.Parent.Name else "?"}/{part.Name}`
		seen[label] = (seen[label] or 0) + 1
		local holder: Instance? = nil
		local current: Instance? = part
		local depth = 0
		while current and current ~= Workspace and depth < 8 do
			if matchesFire(current.Name) then
				holder = current
				break
			end
			current = current.Parent
			depth += 1
		end
		if holder then
			local key: Instance = if holder:IsA("BasePart") or holder:IsA("Model") then holder else part
			groups[key] = groups[key] or {}
			table.insert(groups[key], part)
		end
	end
	local count = 0
	for key, members in groups do
		local minV = Vector3.new(math.huge, math.huge, math.huge)
		local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, member in members do
			local half = member.Size / 2
			minV = minV:Min(member.Position - half)
			maxV = maxV:Max(member.Position + half)
		end
		local size = maxV - minV
		if size.X < 40 and size.Z < 40 then
			addFireAt(Vector3.new((minV.X + maxV.X) / 2, maxV.Y - 0.6, (minV.Z + maxV.Z) / 2), size.X > 5)
			count += 1
			print(`[Foto] llama en {key:GetFullName()}`)
		end
	end
	print(`[Foto] llamas de utilería: {count}`)
	local labels = {}
	for label, n in seen do
		table.insert(labels, `{label} x{n}`)
	end
	table.sort(labels)
	print(`[Foto] cerca ({#labels}): {table.concat(labels, ", ", 1, math.min(#labels, 70))}`)
end

-- Volcanes (Workspace.Volcanes): están a ~10,000 studs y en Play no se dibujan
-- (pasan de la distancia de dibujo); en la cámara de Studio sí. Para la foto se
-- acercan SOLO en este cliente: cada pieza se mueve hacia la cámara (x0.2) y
-- se agranda por VolcanoSize respecto a su tamaño real x0.2 (1 = se ven con el
-- mismo tamaño aparente que de verdad; más = más imponentes).
--   G  precarga el mapa y deja los volcanes como estén
--   ,  los achica (x0.8)   .  los agranda (x1.25)
--   9 / 0  los gira 5° a la izquierda / derecha de la cámara
--   7 / 8  los baja / sube 20 studs (el pie debe tocar la orilla lejana)
local volcanoOriginals: { [BasePart]: { Cf: CFrame, Size: Vector3 } } = {}
local VOLCANO_DISTANCE = 0.2
local volcanoSize = 1.8
local volcanoYaw = 20 -- grados: acerca los volcanes al centro de la toma
local volcanoDrop = 0

function applyVolcanoes()
	local folder = Workspace:FindFirstChild("Volcanes")
	if not folder then
		return
	end
	for part, original in volcanoOriginals do
		if part.Parent then
			part.Size = original.Size
			part.CFrame = original.Cf
		end
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and not volcanoOriginals[d] then
			volcanoOriginals[d] = { Cf = d.CFrame, Size = d.Size }
		end
	end
	local spin = CFrame.Angles(0, math.rad(volcanoYaw), 0)
	local count = 0
	for part, original in volcanoOriginals do
		if part.Parent then
			local offset = spin:VectorToWorldSpace(original.Cf.Position - camPos)
			part.Size = original.Size * VOLCANO_DISTANCE * volcanoSize
			part.CFrame = CFrame.new(camPos + offset * VOLCANO_DISTANCE + Vector3.new(0, volcanoDrop, 0))
				* spin.Rotation
				* original.Cf.Rotation
			count += 1
		end
	end
	print(`[Foto] volcanos: {count} piezas, tamaño x{volcanoSize}, giro {volcanoYaw}, baja {volcanoDrop}`)
end

local function restoreVolcanoes()
	for part, original in volcanoOriginals do
		if part.Parent then
			part.Size = original.Size
			part.CFrame = original.Cf
		end
	end
end

local function hideCharacter()
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if keepCharacter then 0 else 1
		end
	end
end

-- C: el personaje se queda donde está (por ejemplo sentado en la canoa) y se ve.
local function toggleKeepCharacter()
	keepCharacter = not keepCharacter
	if keepCharacter then
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and savedPivot then
			character:PivotTo(savedPivot)
			savedPivot = nil
		end
		if root and root:IsA("BasePart") then
			root.Anchored = false
		end
	end
	print(`[Foto] personaje visible y en su sitio: {keepCharacter}`)
end

local function printCamera()
	local look = camPos + camCFrame().LookVector * 100
	print(
		string.format(
			"[Foto] Pos = V(%.1f, %.1f, %.1f), Look = V(%.1f, %.1f, %.1f), Fov = %d, Hour = %.1f, bruma quitada %.2f",
			camPos.X,
			camPos.Y,
			camPos.Z,
			look.X,
			look.Y,
			look.Z,
			math.round(camFov),
			hour,
			fogLess
		)
	)
end

local function pickShot(newIndex: number)
	index = ((newIndex - 1) % #SHOTS) + 1
	local current = shot()
	hour = current.Hour
	aim(current.Pos, current.Look, current.Fov)
	applyHour()
	follow()
	print(`[Foto] {index}/{#SHOTS} {current.Name} hora {hour}`)
end

-- Retoque de color solo para la foto (se quita al salir): más viveza, tono
-- cálido, brillo suave y rayos de sol.
local function addEffects()
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "FotoColor"
	color.Saturation = 0.2
	color.Contrast = 0.1
	color.TintColor = Color3.fromRGB(255, 245, 232)
	color.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "FotoBrillo"
	bloom.Intensity = 0.3
	bloom.Size = 22
	bloom.Threshold = 1.05
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "FotoRayos"
	rays.Intensity = 0.1
	rays.Spread = 0.7
	rays.Parent = Lighting
	effects = { color, bloom, rays }
end

local function removeEffects()
	for _, effect in effects do
		effect:Destroy()
	end
	effects = {}
end

local function enter()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	active = true
	hour = DEFAULT_HOUR

	-- Empieza donde está el personaje (mirando hacia donde mira).
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local eye = root.Position + Vector3.new(0, 2.5, 0)
		aim(eye, eye + root.CFrame.LookVector * 100, 66)
	else
		local current = shot()
		aim(current.Pos, current.Look, current.Fov)
	end

	camera.CameraType = Enum.CameraType.Scriptable
	restoreGui = GuiHider.Hide({})
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", false) -- botones de Roblox arriba a la izquierda
	end)
	addEffects()
	applyHour()
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = camCFrame()
		camera.FieldOfView = camFov
		hideCharacter()
	end)
	print("[Foto] modo foto: P sale, N/B tomas, flechas giran, R/V avanzan, Z/X altura, Q/H zoom")
	-- cerca del trono o del Templo Mayor: llamas en los braseros (utilería solo de la foto)
	-- (trono: x 1424..1497, z 264..283; Templo Mayor: base cerca de x 1450, z 550)
	if root then
		local function near(x: number, z: number, limit: number): boolean
			return (Vector3.new(x, root.Position.Y, z) - root.Position).Magnitude < limit
		end
		if near(1460, 273, 160) then
			task.spawn(function()
				task.wait(1)
				if active then
					lightBraziers(Vector3.new(1460, 63, 273), 95)
				end
			end)
		elseif near(1450, 550, 600) then
			task.spawn(function()
				task.wait(1)
				if active then
					lightBraziers(Vector3.new(1450, 70, 550), 170)
				end
			end)
		end
	end
	-- diagnóstico de los volcanes (en Play no se ven; ¿llegan al cliente?)
	local volcanes = Workspace:FindFirstChild("Volcanes")
	if volcanes then
		local count = 0
		local first: BasePart? = nil
		for _, d in volcanes:GetDescendants() do
			if d:IsA("BasePart") then
				count += 1
				if not first then
					first = d
				end
			end
		end
		local detail = "-"
		if first then
			detail = string.format("pos %s tam %s transp %.2f", tostring(first.Position), tostring(first.Size), first.Transparency)
		end
		print(`[Foto] Volcanes en el cliente: {count} piezas, primera {detail}`)
	else
		print("[Foto] Volcanes: NO existe en Workspace del cliente")
	end
end

local function leave()
	active = false
	pcall(function()
		RunService:UnbindFromRenderStep(BIND_NAME)
	end)
	SkyController.SetOverride(nil)
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", true)
	end)
	removeEffects()
	removeFires()
	restoreVolcanoes()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and savedPivot then
		character:PivotTo(savedPivot)
	end
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
	savedPivot = nil
	keepCharacter = false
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
		elseif key == Enum.KeyCode.RightBracket or key == Enum.KeyCode.N then
			pickShot(index + 1)
		elseif key == Enum.KeyCode.LeftBracket or key == Enum.KeyCode.B then
			pickShot(index - 1)
		elseif key == Enum.KeyCode.Left then
			camYaw += TURN
		elseif key == Enum.KeyCode.Right then
			camYaw -= TURN
		elseif key == Enum.KeyCode.Up then
			camPitch = math.min(camPitch + TILT, math.rad(80))
		elseif key == Enum.KeyCode.Down then
			camPitch = math.max(camPitch - TILT, math.rad(-80))
		elseif key == Enum.KeyCode.R then
			camPos += camCFrame().LookVector * MOVE
			follow()
		elseif key == Enum.KeyCode.V then
			camPos -= camCFrame().LookVector * MOVE
			follow()
		elseif key == Enum.KeyCode.C then
			toggleKeepCharacter()
		elseif key == Enum.KeyCode.K then
			camPos += camCFrame().LookVector * 2
			follow()
		elseif key == Enum.KeyCode.L then
			camPos -= camCFrame().LookVector * 2
			follow()
		elseif key == Enum.KeyCode.Z then
			camPos -= Vector3.new(0, 1, 0)
			follow()
		elseif key == Enum.KeyCode.X then
			camPos += Vector3.new(0, 1, 0)
			follow()
		elseif key == Enum.KeyCode.Q then
			camFov = math.min(camFov + 3, 90)
		elseif key == Enum.KeyCode.H then
			camFov = math.max(camFov - 3, 20)
		elseif key == Enum.KeyCode.Equals or key == Enum.KeyCode.T then
			hour = (hour + HOUR_STEP) % 24
			applyHour()
			print(`[Foto] hora {hour}`)
		elseif key == Enum.KeyCode.Minus or key == Enum.KeyCode.Y then
			hour = (hour - HOUR_STEP) % 24
			applyHour()
			print(`[Foto] hora {hour}`)
		elseif key == Enum.KeyCode.U then
			fogLess = math.max(fogLess - FOG_STEP, -0.3)
			applyHour()
			print(`[Foto] bruma quitada {fogLess}`)
		elseif key == Enum.KeyCode.G then
			preloadFar()
		elseif key == Enum.KeyCode.Comma then
			volcanoSize = math.max(volcanoSize * 0.8, 0.2)
			applyVolcanoes()
		elseif key == Enum.KeyCode.Period then
			volcanoSize = math.min(volcanoSize * 1.25, 6)
			applyVolcanoes()
		elseif key == Enum.KeyCode.Nine then
			volcanoYaw -= 5
			applyVolcanoes()
		elseif key == Enum.KeyCode.Zero then
			volcanoYaw += 5
			applyVolcanoes()
		elseif key == Enum.KeyCode.Seven then
			volcanoDrop -= 20
			applyVolcanoes()
		elseif key == Enum.KeyCode.Eight then
			volcanoDrop += 20
			applyVolcanoes()
		elseif key == Enum.KeyCode.I or key == Enum.KeyCode.J then
			fogLess = math.min(fogLess + FOG_STEP, 0.6)
			applyHour()
			print(`[Foto] bruma quitada {fogLess}`)
		elseif key == Enum.KeyCode.Semicolon then
			printCamera()
		end
	end)
end

return PhotoController
