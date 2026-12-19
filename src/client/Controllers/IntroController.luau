--!strict
-- IntroController: la intro cinemática y el menú de inicio (Config/Intro).
--
--   1. Espera la versión que decidió el servidor (atributo IntroVersion del
--      Player: "Full" la primera vez, "Short" si ya la vio, "Off").
--   2. Con la pantalla en negro (ReplicatedFirst > LoadingScreen, que deja
--      una barra discreta de carga abajo) espera la precarga del streaming
--      que hace IntroService (atributo IntroStreamed, máximo MaxPrefetchWait).
--   3. Vuelo: cámara en Scriptable, HUD, chat y avisos ocultos
--      (Cinematic/GuiHider), controles apagados, hora y niebla de la intro
--      (SkyController.SetOverride). La cámara recorre la curva
--      (Cinematic/Spline) con franjas negras y botón Saltar (Cinematic/IntroUi).
--   4. Menú de inicio (Cinematic/MainMenu): la cámara se queda frente al
--      Templo Mayor meciéndose despacio; logo y Jugar / Opciones / Tienda.
--      Saltar lleva directo aquí. Opciones > "Ver la intro otra vez" repite la Full.
--   5. Jugar: creación de personaje (Cinematic/Onboarding: género, piel,
--      rostro y rol con el personaje en vivo; Max, 19-dic). Al confirmar, la
--      cámara baja hasta el personaje, regresa todo como estaba y sale la
--      tarjeta de rol.
--
-- Nada de esto toca el guardado ni el cacao: el servidor solo anota
-- IntroSeen = 1 en el perfil cuando el cliente llega al menú.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Settings = require(Shared.Config:WaitForChild("Intro"))
local Clock = require(Shared.Clock)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local SkyController = require(script.Parent.SkyController)
local Spline = require(script.Parent.Parent.Cinematic.Spline)
local IntroUi = require(script.Parent.Parent.Cinematic.IntroUi)
local GuiHider = require(script.Parent.Parent.Cinematic.GuiHider)
local MainMenu = require(script.Parent.Parent.Cinematic.MainMenu)
local Graphics = require(script.Parent.Parent.Cinematic.Graphics)
local IntroMusic = require(script.Parent.Parent.Cinematic.IntroMusic)
local Onboarding = require(script.Parent.Parent.Cinematic.Onboarding)

local player = Players.LocalPlayer
local isStudio = RunService:IsStudio()

local IntroController = {}

type Point = Spline.Point
type Segment = { Path: Spline.Path, Start: number, End: number }

local LOOK_DISTANCE = 300 -- la cámara "mira" a un punto a esta distancia
local RENDER_NAME = "IntroCamara"
local DRIFT_NAME = "IntroMenuCamara"
local DEFAULT_FOV = 70

local playing = false
-- Lo que hay que deshacer si algo falla a la mitad (cámara, HUD, controles...).
local cleanups: { () -> () } = {}

local function runCleanups()
	for index = #cleanups, 1, -1 do
		pcall(cleanups[index])
	end
	table.clear(cleanups)
end

-- Utilidades -------------------------------------------------------------

local function waitAttribute(instance: Instance, name: string, timeout: number): any
	local deadline = os.clock() + timeout
	while instance:GetAttribute(name) == nil and os.clock() < deadline do
		task.wait(0.1)
	end
	return instance:GetAttribute(name)
end

local function hourGap(a: number, b: number): number
	local d = math.abs(a - b) % 24
	return math.min(d, 24 - d)
end

local function flat(direction: Vector3): Vector3
	local v = Vector3.new(direction.X, 0, direction.Z)
	return if v.Magnitude > 1e-3 then v.Unit else Vector3.new(0, 0, -1)
end

local function point(t: number, position: Vector3, look: Vector3, fov: number, fog: number, roll: number): Point
	local direction = look - position
	direction = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.new(0, 0, -1)
	return {
		T = t,
		Position = position,
		Look = position + direction * LOOK_DISTANCE,
		Extra = Vector3.new(fov, fog, roll),
	}
end

-- Punto de vista del juego al terminar: detrás del personaje, un poco arriba,
-- a la distancia normal de la cámara de Roblox (así el relevo no da salto).
local function gameplayPoint(t: number, focus: Vector3, forward: Vector3, fov: number): Point
	local pitch = math.rad(Settings.EndPitch)
	local direction = forward * math.cos(pitch) - Vector3.yAxis * math.sin(pitch)
	return point(t, focus - direction * Settings.EndDistance, focus, fov, 0, 0)
end

-- true si algo sólido tapa la vista entre `from` y el personaje.
local function blocked(from: Vector3, focus: Vector3, character: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	pcall(function()
		params.RespectCanCollide = true -- ignora mallas sin colisión (frisos gigantes, etc.)
	end)
	local offset = focus - from
	local hit = Workspace:Raycast(from, offset, params)
	return hit ~= nil and (hit.Position - focus).Magnitude > 4
end

-- Rutas --------------------------------------------------------------------

type Plan = {
	Segments: { Segment },
	Start: number,
	Finish: number,
	EndFade: boolean, -- terminar con fundido (hora distinta o personaje tapado)
	Hour: number?,
	EaseIn: boolean,
}

local function makePlan(raw: { { Point } }, easeIn: boolean, endFade: boolean): Plan?
	local segments: { Segment } = {}
	for _, points in raw do
		if #points > 0 then
			local path = Spline.new(points)
			table.insert(segments, { Path = path, Start = path.StartTime, End = path.EndTime })
		end
	end
	if #segments == 0 then
		return nil
	end
	return {
		Segments = segments,
		Start = segments[1].Start,
		Finish = segments[#segments].End,
		EndFade = endFade,
		Hour = Settings.Hour,
		EaseIn = easeIn,
	}
end

-- Los puntos de Config/Intro desde el segundo `fromT`, en tramos (se parten
-- en cada Cut). La Short es el final de la misma ruta.
local function flightPlan(fromT: number): Plan?
	local segments: { { Point } } = {}
	local current: { Point } = {}
	local fov, fog, roll = DEFAULT_FOV, 0, 0
	for _, key in Settings.Full.Keys do
		local cf: CFrame
		if key.CFrame then
			cf = key.CFrame
		elseif key.Position and key.LookAt then
			cf = CFrame.lookAt(key.Position, key.LookAt)
		else
			warn(`[Intro] El punto T={key.T} no tiene CFrame ni Position/LookAt; se salta`)
			continue
		end
		-- Fov / Fog / Roll siguen al punto anterior aunque ese no entre.
		fov = key.Fov or fov
		fog = key.Fog or fog
		roll = key.Roll or roll
		if key.T < fromT - 1e-3 then
			continue
		end
		if key.Cut and #current > 0 then
			table.insert(segments, current)
			current = {}
		end
		table.insert(current, point(key.T, cf.Position, cf.Position + cf.LookVector, fov, fog, roll))
	end
	if #current > 0 then
		table.insert(segments, current)
	end
	return makePlan(segments, Settings.Full.EaseIn ~= false and fromT <= 0, false)
end

-- Bajada desde donde está la cámara (el menú) hasta el personaje.
local function landingPlan(from: CFrame, fromFov: number, fromFog: number, character: Model, focus: Vector3, forward: Vector3, endFov: number): Plan?
	local landing = Settings.Landing
	local first = point(0, from.Position, from.Position + from.LookVector, fromFov, fromFog, 0)
	local points: { Point } = { first }
	local approach = focus - forward * landing.ApproachBack + Vector3.yAxis * landing.ApproachUp
	local route: { Vector3 } = {}
	local distance = (approach - first.Position).Magnitude
	if distance > 300 then
		-- En trayectos largos cruza alto (sobre techos y ahuejotes) y baja al final.
		local far = distance > 500
		if far then
			local climb = first.Position:Lerp(approach, 0.12)
			climb = Vector3.new(climb.X, math.max(climb.Y, landing.CruiseHeight - 5), climb.Z)
			table.insert(route, climb)
		end
		local middle = first.Position:Lerp(approach, if far then 0.6 else 0.5)
		middle = Vector3.new(middle.X, math.max(middle.Y, landing.CruiseHeight, approach.Y + 60), middle.Z)
		table.insert(route, middle)
	end
	table.insert(route, approach)
	local isBlocked = blocked(approach, focus, character)
	local final = gameplayPoint(0, focus, forward, endFov)
	if not isBlocked then
		table.insert(route, final.Position)
	end

	-- Duración según la distancia total, repartida por tramos.
	local lengths: { number } = {}
	local total = 0
	local previous = first.Position
	for _, position in route do
		local length = (position - previous).Magnitude
		table.insert(lengths, length)
		total += length
		previous = position
	end
	local seconds = math.clamp(total / landing.Speed, landing.MinSeconds, landing.MaxSeconds)
	local t = 0
	for index, position in route do
		t += seconds * (if total > 0 then lengths[index] / total else 1 / #route)
		local isFinal = (not isBlocked) and index == #route
		if isFinal then
			table.insert(points, gameplayPoint(t, focus, forward, endFov))
		else
			local fov = if position == approach then (fromFov + endFov) / 2 else fromFov
			table.insert(points, point(t, position, focus, fov, 0, 0))
		end
	end
	local hour = Settings.Hour
	local endFade = isBlocked or (hour ~= nil and hourGap(hour, Clock.GetHours()) > 0.75)
	return makePlan({ points }, true, endFade)
end

-- Cámara y negro (0-1) en el segundo `u` del plan. Entre tramos hay negro.
local function sample(plan: Plan, u: number): (Vector3, Vector3, Vector3, number)
	local segments = plan.Segments
	for index, segment in segments do
		if u < segment.Start then
			local position, look, extra = segment.Path:At(segment.Start)
			return position, look, extra, 1
		end
		if u <= segment.End then
			local alpha = 0
			if index > 1 then
				alpha = math.max(alpha, 1 - (u - segment.Start) / Settings.FadeInSeconds)
			end
			if index < #segments then
				alpha = math.max(alpha, 1 - (segment.End - u) / Settings.FadeOutSeconds)
			end
			local position, look, extra = segment.Path:At(u)
			return position, look, extra, math.clamp(alpha, 0, 1)
		end
	end
	local last = segments[#segments]
	local position, look, extra = last.Path:At(last.End)
	return position, look, extra, 0
end

local function report(data: { [string]: any })
	Remotes.Get("RequestAction"):FireServer("Intro", data)
end

local function getControls(): any
	local ok, controls = pcall(function()
		local playerScripts = player:WaitForChild("PlayerScripts")
		local module = playerScripts:WaitForChild("PlayerModule", 5)
		return (require :: any)(module):GetControls()
	end)
	return if ok then controls else nil
end

local function roleInfo(): (string, string?, Color3)
	local team = player.Team
	local role = Config.Roles.ById[Config.Roles.StartingRole]
	if team then
		for _, candidate in Config.Roles.List do
			if candidate.Team == team.Name then
				role = candidate
				break
			end
		end
	end
	local infoKey = `ROLE_INFO_{role.Id}`
	local info = if Strings.Has(infoKey) then Strings.Get(infoKey) else nil
	return Strings.Get(role.Name), info, role.Color
end

-- Personaje listo y quieto (RoleSpawnService lo mueve a su lugar justo
-- después de aparecer: se espera a que deje de moverse, máximo 3 s).
local function waitCharacter(timeout: number): (Model?, BasePart?)
	local deadline = os.clock() + timeout
	while not player.Character and os.clock() < deadline do
		task.wait(0.1)
	end
	local character = player.Character
	local root = character and character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character and character:WaitForChild("Humanoid", 5)
	if not (character and root and root:IsA("BasePart") and humanoid) then
		return nil, nil
	end
	local last = root.Position
	local still = 0
	local stillDeadline = os.clock() + 3
	while still < 0.4 and os.clock() < stillDeadline do
		task.wait(0.1)
		local now = root.Position
		still = if (now - last).Magnitude < 1 then still + 0.1 else 0
		last = now
	end
	return character, root
end

-- Intro y menú ---------------------------------------------------------------

local function play(version: string, loading: ScreenGui?)
	local playerGui = player:WaitForChild("PlayerGui")
	local function releaseLoading()
		-- La pantalla de carga quita el negro y deja solo la barra hasta que
		-- termine de cargar; ella sola se borra.
		if loading and loading.Parent then
			loading:SetAttribute("Release", true)
		end
	end

	-- Precarga del mundo (IntroService). Mientras, la pantalla sigue en negro.
	do
		local started = os.clock()
		while player:GetAttribute("IntroStreamed") ~= true and os.clock() - started < Settings.MaxPrefetchWait do
			task.wait(0.1)
		end
	end

	local camera = Workspace.CurrentCamera
	local endFov = if camera then camera.FieldOfView else DEFAULT_FOV
	local firstPlan = flightPlan(if version == "Full" then 0 else Settings.Short.FromT)
	if not firstPlan or not camera then
		releaseLoading()
		return
	end

	------------------------------------------------------------ preparar

	local ui = IntroUi.new(playerGui, Settings.LetterboxAspect, Settings.LetterboxSeconds, nil)
	table.insert(cleanups, function()
		ui:Destroy()
	end)
	local menu = MainMenu.new(playerGui, Settings.LogoImage)
	table.insert(cleanups, function()
		menu:Destroy()
	end)
	-- Música de fondo (si hay SoundId): suena desde que empieza el vuelo y
	-- sigue en el menú; con Jugar baja sola.
	local music = IntroMusic.start(Settings.Music)
	if music then
		local handle = music
		table.insert(cleanups, function()
			handle:Destroy()
		end)
	end
	local flow = Onboarding.new(playerGui)
	table.insert(cleanups, function()
		flow:Destroy()
	end)
	local keep: { Instance } = { ui.Gui, menu.Gui, flow.Gui }
	if loading then
		table.insert(keep, loading)
	end
	local restoreGui = GuiHider.Hide(keep)
	table.insert(cleanups, restoreGui)
	local controls = getControls()
	if controls then
		pcall(function()
			controls:Disable()
		end)
		table.insert(cleanups, function()
			controls:Enable()
		end)
	end

	camera.CameraType = Enum.CameraType.Scriptable
	table.insert(cleanups, function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
		RunService:UnbindFromRenderStep(DRIFT_NAME)
		SkyController.SetOverride(nil)
		camera.FieldOfView = endFov
		local humanoidNow = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoidNow then
			camera.CameraSubject = humanoidNow
		end
		camera.CameraType = Enum.CameraType.Custom
	end)

	local lookWeight = 1 -- 1 = niebla y color de la intro; 0 = los del juego
	local currentHour: number? = Settings.Hour
	local function applySky(fog: number)
		local w = lookWeight
		fog = math.clamp(fog, -1, 1)
		SkyController.SetOverride({
			Hour = currentHour,
			FogDensity = Settings.FogDensity * fog * w,
			FogHaze = Settings.FogHaze * fog * w,
			Saturation = Settings.Saturation * w,
		})
	end
	local function setCamera(cf: CFrame, fov: number, roll: number)
		if math.abs(roll) > 0.01 then
			cf *= CFrame.Angles(0, 0, math.rad(roll))
		end
		camera.CFrame = cf
		camera.FieldOfView = math.clamp(fov, 20, 100)
	end
	local function applyPlan(plan: Plan, u: number): (number, number)
		local position, look, extra, alpha = sample(plan, u)
		setCamera(CFrame.lookAt(position, look), extra.X, extra.Z)
		return alpha, extra.Y
	end

	playing = true
	local released = false
	-- Calidad gráfica que el jugador fijó a mano en Roblox: si es baja, los
	-- Ligeros se ponen desde antes del vuelo (en Automático no se puede saber).
	local manualQuality = Graphics.ManualQuality()
	if manualQuality and manualQuality <= Settings.LowQualityLevel then
		Graphics.SetLight(true)
	end
	local measuredFps = false -- la medida de FPS del vuelo se hace una sola vez por sesión

	------------------------------------------------------------ correr un plan

	-- Corre un plan cuadro a cuadro. Devuelve si se saltó y los segundos vistos.
	--   Skippable: botón Saltar (fundido a negro y se corta)
	--   Funnel:    cuenta los pasos del embudo (solo la Full)
	--   ToMenu:    las franjas salen al llegar (queda el menú de fondo)
	--   ToGame:    el aspecto de la intro se va al final (relevo al juego)
	--   FadeIn:    entra desde negro
	--   AutoCut:   si el equipo va muy lento, corta solo al menú (Settings.SlowFps)
	-- Devuelve: si se saltó (o se cortó), los segundos vistos y si el corte fue
	-- por equipo lento (no por el botón Saltar).
	type RunOptions = {
		Skippable: boolean,
		Funnel: boolean,
		ToMenu: boolean,
		ToGame: boolean,
		FadeIn: boolean,
		AutoCut: boolean,
	}
	local function runPlan(plan: Plan, options: RunOptions): (boolean, number, boolean)
		local total = plan.Finish - plan.Start
		local startedAt = os.clock()
		local skipAt: number? = nil
		local endWindow = Settings.FadeOutSeconds + Settings.LetterboxSeconds
		local letterboxOut = false
		local nextFunnel = 1
		local fpsSamples: { number } = {}
		local slowCut = false
		local done = false
		local doneThread = coroutine.running()

		local function startSkip(fromSlow: boolean)
			if skipAt == nil and not done then
				skipAt = os.clock()
				slowCut = fromSlow
				ui:SetSkipVisible(false)
			end
		end

		local function onFrame(dt: number)
			if done then
				return
			end
			local elapsed = os.clock() - startedAt
			local u = plan.Start + Spline.Ease(elapsed, total, Settings.EaseSeconds, plan.EaseIn, not plan.EndFade)

			-- Últimos segundos: salen las franjas (y en el relevo, el aspecto de la intro).
			if not letterboxOut and u >= plan.Finish - endWindow then
				letterboxOut = true
				if options.ToMenu or (options.ToGame and not plan.EndFade) then
					ui:SetLetterbox(false)
				end
				ui:SetSkipVisible(false)
			end
			if options.ToGame and letterboxOut and not plan.EndFade then
				lookWeight = math.clamp((plan.Finish - u) / endWindow, 0, 1)
			end

			local alpha, fog = applyPlan(plan, u)
			applySky(fog)
			if options.ToGame and plan.EndFade then
				alpha = math.max(alpha, 1 - (plan.Finish - u) / Settings.FadeOutSeconds)
			end
			if skipAt then
				alpha = math.max(alpha, (os.clock() - skipAt) / Settings.FadeOutSeconds)
			end
			if options.FadeIn then
				alpha = math.max(alpha, 1 - elapsed / Settings.FadeInSeconds)
			end
			alpha = math.clamp(alpha, 0, 1)
			ui:SetFade(alpha)

			-- Pasos del embudo (solo Full).
			if options.Funnel and not skipAt then
				local step = Settings.Full.FunnelSteps[nextFunnel]
				if step and u >= step.At then
					report({ Step = "Funnel", Index = nextFunnel })
					nextFunnel += 1
				end
			end

			-- Equipo lento: se miden los FPS (mediana) y, si van bajos, gráficos
			-- Ligeros para toda la sesión (se pueden regresar en Opciones); si
			-- van muy bajos y es la primera vez, se corta al menú.
			if not measuredFps then
				local windowStart, windowEnd = Settings.FpsWindow[1], Settings.FpsWindow[2]
				if elapsed >= windowStart and elapsed < windowEnd then
					table.insert(fpsSamples, dt)
				elseif elapsed >= windowEnd then
					measuredFps = true
					local fps = Graphics.MedianFps(fpsSamples)
					if isStudio then
						fps = Settings.StudioFakeFps -- en Studio solo cuenta el FPS de prueba (si hay)
					end
					if fps and fps < Settings.LowFps and not Graphics.IsLight() then
						Graphics.SetLight(true)
					end
					if fps and fps < Settings.SlowFps and options.AutoCut and Settings.AutoCutSlow then
						startSkip(true)
					end
				end
			end

			local finished = u >= plan.Finish and elapsed >= total
			local skipped = skipAt ~= nil and alpha >= 1
			if finished or skipped then
				done = true
				task.defer(doneThread, skipAt ~= nil, elapsed, slowCut)
			end
		end

		-- Un error dentro del cuadro no debe dejar la cámara atorada: se corta
		-- el plan como si se hubiera saltado.
		local function forceFinish(reason: string)
			if not done then
				warn(`[Intro] {reason}; se corta`)
				done = true
				task.defer(doneThread, true, os.clock() - startedAt, false)
			end
		end
		local function guardedFrame(dt: number)
			local ok, err = pcall(onFrame, dt)
			if not ok then
				forceFinish(`Error en el cuadro: {err}`)
			end
		end
		task.delay(total + 10, function()
			forceFinish("Tardó demasiado")
		end)

		local skipConnection: any = nil
		if options.Skippable then
			ui:SetSkipVisible(true)
			skipConnection = ui.SkipPressed:Connect(function()
				startSkip(false)
			end)
		end

		local _, firstFog = applyPlan(plan, plan.Start)
		applySky(firstFog)
		if options.FadeIn then
			ui:SetFade(1)
		end
		RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, guardedFrame)
		if not released then
			released = true
			releaseLoading()
		end

		local skipped: boolean, watched: number, slow: boolean = coroutine.yield()
		RunService:UnbindFromRenderStep(RENDER_NAME)
		if skipConnection then
			skipConnection:Disconnect()
		end
		ui:SetSkipVisible(false)
		return skipped, watched, slow
	end

	------------------------------------------------------------ menú

	-- Vuelo (Full o Short) y llegada al menú. Si se saltó, la cámara salta
	-- al final del vuelo detrás del negro (el que llama la hace aparecer).
	local menuPlan: Plan = firstPlan
	local function fly(plan: Plan, isFull: boolean, fadeIn: boolean, autoCut: boolean): (boolean, number, boolean)
		menuPlan = plan
		ui:SetLetterbox(true, false)
		local skipped, watched, slow = runPlan(plan, {
			Skippable = true,
			Funnel = isFull and version == "Full",
			ToMenu = true,
			ToGame = false,
			FadeIn = fadeIn,
			AutoCut = autoCut,
		})
		if skipped then
			ui:SetLetterbox(false, false)
			local _, fog = applyPlan(plan, plan.Finish)
			applySky(fog)
		else
			ui:SetFade(0)
		end
		return skipped, watched, slow
	end

	-- La cámara se mece alrededor del templo mientras está el menú.
	local function startDrift(): () -> (CFrame, number, number)
		local position, look, extra = sample(menuPlan, menuPlan.Finish)
		local pivot = look
		local offset = position - pivot
		local drift = Settings.Menu
		local period = math.max(drift.DriftSeconds, 4)
		local startedAt = os.clock()
		local current = CFrame.lookAt(position, pivot)
		local function onFrame()
			local t = os.clock() - startedAt
			-- 0 → 1 → 0 con arranque y frenado suaves (empieza quieta, sin salto).
			local s = (1 - math.cos(2 * math.pi * t / period)) / 2
			local turned = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(drift.DriftDegrees) * s):VectorToWorldSpace(offset)
			current = CFrame.lookAt(pivot + turned + Vector3.yAxis * (drift.DriftUp * s), pivot)
			setCamera(current, extra.X, 0)
		end
		RunService:BindToRenderStep(DRIFT_NAME, Enum.RenderPriority.Camera.Value + 1, function()
			pcall(onFrame)
		end)
		return function()
			RunService:UnbindFromRenderStep(DRIFT_NAME)
			return current, extra.X, extra.Y
		end
	end

	-- Menú encima de la cámara que se mece; si venía de negro, aparece.
	local function openMenu(fromBlack: boolean): () -> (CFrame, number, number)
		local stop = startDrift()
		if fromBlack then
			task.spawn(function()
				task.wait(0.1)
				ui:FadeTo(0, Settings.FadeInSeconds)
			end)
		end
		menu:Show()
		return stop
	end

	local function waitMenu(): string
		local thread = coroutine.running()
		local picked = false
		local connections: { any } = {}
		local function pick(choice: string)
			if picked then
				return
			end
			picked = true
			for _, connection in connections do
				connection:Disconnect()
			end
			task.defer(thread, choice)
		end
		table.insert(
			connections,
			menu.PlayPressed:Connect(function()
				pick("Play")
			end)
		)
		table.insert(
			connections,
			menu.ReplayPressed:Connect(function()
				pick("Replay")
			end)
		)
		return coroutine.yield()
	end

	-- Solo la primera vez (Full) se corta sola si el equipo va muy lento.
	local skipped, watched, slow = fly(firstPlan, version == "Full", loading == nil, version == "Full")
	report({ Step = "Menu", Skipped = skipped, Slow = slow, Seconds = math.floor(watched * 10 + 0.5) / 10 })

	local stopDrift = openMenu(skipped)
	while true do
		local choice = waitMenu()
		if choice == "Play" then
			break
		end
		-- Ver la intro otra vez (Opciones): negro, la Full completa y de vuelta al menú.
		ui:FadeTo(1, Settings.FadeOutSeconds)
		stopDrift()
		local again = flightPlan(0)
		local skippedAgain = true
		if again then
			skippedAgain = fly(again, true, true, false)
		end
		stopDrift = openMenu(skippedAgain)
	end

	------------------------------------------------------------ Jugar

	-- Creación de personaje: la cámara se acerca al escenario y el jugador elige
	-- género, piel, rostro y rol. Al terminar, el servidor ya lo movió a su lugar
	-- y el vuelo de abajo sale de la cámara del escenario.
	local fromCf, fromFov, fromFog = stopDrift()
	if Onboarding.IsPending() then
		local cf, fov = flow:Run(fromCf, fromFov)
		if cf and fov then
			fromCf, fromFov = cf, fov
		end
	end
	-- La música sigue durante la creación de personaje y baja al entrar al juego.
	if music then
		music:FadeOut(Settings.Music.FadeOutSeconds)
	end
	local character, root = waitCharacter(25)
	local landed = false
	if character and root then
		local focus = root.Position + Vector3.new(0, 1.5, 0)
		local forward = flat(root.CFrame.LookVector)
		local landing = landingPlan(fromCf, fromFov, fromFog, character, focus, forward, endFov)
		if landing then
			local landingPlanNow: Plan = landing
			-- Si el personaje se movió mientras bajaba, se entra con fundido.
			local moved = false
			local watcher = task.spawn(function()
				while not moved do
					task.wait(0.2)
					if root.Parent == nil or (root.Position + Vector3.new(0, 1.5, 0) - focus).Magnitude > 25 then
						moved = true
					end
				end
			end)
			runPlan(landingPlanNow, {
					Skippable = false,
					Funnel = false,
					ToMenu = false,
					ToGame = true,
					FadeIn = false,
					AutoCut = false,
				})
			pcall(task.cancel, watcher)
			landed = not landingPlanNow.EndFade and not moved
		end
	end
	if not landed then
		ui:FadeTo(1, Settings.FadeOutSeconds)
	end

	------------------------------------------------------------ relevo

	-- Si hubo negro, la cámara se pone detrás del personaje donde esté ahora;
	-- si no, ya llegó sola por la curva.
	local currentRoot = (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not landed and currentRoot then
		local f = currentRoot.Position + Vector3.new(0, 1.5, 0)
		local p = gameplayPoint(0, f, flat(currentRoot.CFrame.LookVector), endFov)
		camera.CFrame = CFrame.lookAt(p.Position, f)
	end
	camera.FieldOfView = endFov
	local currentHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if currentHumanoid then
		camera.CameraSubject = currentHumanoid
	end
	camera.CameraType = Enum.CameraType.Custom

	SkyController.SetOverride(nil)
	ui:ClearCinema()
	menu:Destroy()
	flow:Destroy()
	restoreGui()
	if controls then
		pcall(function()
			controls:Enable()
		end)
	end
	table.clear(cleanups)
	playing = false
	report({ Step = "Done" })

	if not landed then
		task.wait(0.1)
		ui:FadeTo(0, Settings.FadeInSeconds)
	else
		ui:SetFade(0)
	end

	local name, info, color = roleInfo()
	ui:ShowRoleCard(name, info, color, Settings.RoleCardSeconds)
	ui:Destroy()
end

-- Ciclo de vida -------------------------------------------------------------

function IntroController.IsPlaying(): boolean
	return playing
end

-- Creación de personaje sin intro ni título (intro apagada, "Off", o si algo
-- falló antes de llegar a Jugar): solo las pantallas de elegir, con la cámara
-- del escenario, y al terminar el juego sigue normal.
local function standalone(loading: ScreenGui?)
	if not Onboarding.IsPending() then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local flow = Onboarding.new(playerGui)
	local keep: { Instance } = { flow.Gui }
	if loading and loading.Parent then
		table.insert(keep, loading)
	end
	local restoreGui = GuiHider.Hide(keep)
	local controls = getControls()
	if controls then
		pcall(function()
			controls:Disable()
		end)
	end
	if loading and loading.Parent then
		loading:SetAttribute("Release", true)
	end
	local ok, err = pcall(function()
		flow:Run(nil, nil)
	end)
	if not ok then
		warn(`[Creación] Error: {err}`)
	end
	flow:Destroy()
	local camera = Workspace.CurrentCamera
	if camera then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = DEFAULT_FOV
	end
	restoreGui()
	if controls then
		pcall(function()
			controls:Enable()
		end)
	end
end

function IntroController.Start()
	local playerGui = player:WaitForChild("PlayerGui")
	local loading = playerGui:FindFirstChild("IntroLoading") :: ScreenGui?

	local version = waitAttribute(player, "IntroVersion", Settings.MaxProfileWait)
	if version == nil then
		version = "Short"
	end
	if not Settings.Enabled or version == "Off" or (version ~= "Full" and version ~= "Short") then
		-- Sin intro ni título; si hay creación de personaje, sale sola.
		standalone(loading)
		if loading and loading.Parent then
			loading:SetAttribute("Release", true)
		end
		return
	end

	local ok, err = pcall(play, version, loading)
	if not ok then
		-- Si algo falla, el jugador no se queda atorado: cámara normal,
		-- interfaz de vuelta y sin pantalla de carga.
		warn(`[Intro] Error: {err}`)
		playing = false
		runCleanups()
		RunService:UnbindFromRenderStep(RENDER_NAME)
		RunService:UnbindFromRenderStep(DRIFT_NAME)
		SkyController.SetOverride(nil)
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
		end
		if loading and loading.Parent then
			loading:SetAttribute("Release", true)
		end
	end
	-- Si la intro no llegó a la creación de personaje (error o sin cámara), se
	-- hace aquí para que nadie se quede en el escenario sin pantallas.
	standalone(loading)
end

return IntroController
