--!strict
-- OrderController: lo que ve el jugador de las leyes de orden.
--
--   * Aviso arriba al centro (uno a la vez, el más importante primero):
--       - "En prisión por … : sales en 1:23" con el botón "Pedir revisión"
--         (ley PrisonerAppeal) — desde el 1 ene;
--       - "Te buscan por … (8:12)" — desde el 1 ene;
--       - "Toque de queda: ponte bajo techo (15 s)" (CurfewService).
--   * Desde el 1 ene (Config.Features.Crime):
--       - Golpear: tecla F o el botón "Golpear" en celular; le pega al jugador
--         más cercano que tengas enfrente. El servidor revisa todo (CrimeService).
--       - Arrestar: si tu rol puede (General; Águila con la ley EagleArrests),
--         a cada buscado cercano le sale el aviso "Arrestar" (mantener la tecla).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CrimeRules = require(Shared.CrimeRules)
local LawState = require(Shared.LawState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)
local Device = require(script.Parent.Parent.UI.Device)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make
local Crime = Config.Crime

local OrderController = {}

local player = Players.LocalPlayer
local PROMPT_NAME = "Prompt_Arrestar"
local HIT_ACTION = "AztecGolpear"

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function formatTime(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function myRoleId(): string
	local team = player.Team
	if team then
		for _, role in Config.Roles.List do
			if role.Team == team.Name then
				return role.Id
			end
		end
	end
	return Config.Roles.StartingRole
end

local function rootOf(character: Model?): BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function crimeText(key: any): string
	return if type(key) == "string" and Strings.Has(key) then Strings.Get(key) else Strings.Get("CRIME_SENTENCED")
end

---------------------------------------------------------------- aviso

local banner: TextLabel? = nil
local appealButton: TextButton? = nil

local function buildBanner()
	local screen = make("ScreenGui", {
		Name = "AvisoOrden",
		DisplayOrder = 8,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, 118),
		Size = UDim2.fromOffset(0, 40),
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	local label = Kit.label({
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Stone,
		BackgroundTransparency = 0.1,
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, 36),
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Visible = false,
	})
	Kit.corner(6).Parent = label
	make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1.5, Parent = label })
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), Parent = label })
	label.Parent = holder
	local appeal = Codex.button(Strings.Get("JUSTICE_APPEAL_BUTTON"), Theme.TurquoiseDark, UDim2.fromOffset(150, if Device.isTouch() then 40 else 34), function()
		Remotes.Get("RequestAction"):FireServer("Apelar", {})
	end)
	appeal.LayoutOrder = 2
	appeal.Visible = false
	appeal.Parent = holder
	holder.Parent = screen
	screen.Parent = player:WaitForChild("PlayerGui")
	banner = label
	appealButton = appeal
end

local function updateBanner()
	local label, appeal = banner, appealButton
	if not (label and appeal) then
		return
	end
	local t = now()
	local text, color = "", Theme.Text
	local showAppeal = false
	local prisonUntil = player:GetAttribute("PrisionHasta")
	local wantedUntil = player:GetAttribute("BuscadoHasta")
	local curfewUntil = player:GetAttribute("CurfewDeadline")
	if type(prisonUntil) == "number" and prisonUntil > t then
		text = Strings.Get("CRIME_PRISON_BANNER", {
			crime = crimeText(player:GetAttribute("PrisionCrimen")),
			time = formatTime(prisonUntil - t),
		})
		color = Theme.TextDim
		showAppeal = LawState.IsOn("PrisonerAppeal") and player:GetAttribute("Apelo") ~= true
	elseif player:GetAttribute("Buscado") == true and type(wantedUntil) == "number" then
		text = Strings.Get("CRIME_WANTED_BANNER", {
			crime = crimeText(player:GetAttribute("BuscadoCrimen")),
			time = formatTime(wantedUntil - t),
		})
		color = Theme.Bad
	elseif type(curfewUntil) == "number" and curfewUntil > t then
		text = Strings.Get("CURFEW_BANNER", { seconds = math.ceil(curfewUntil - t) })
		color = Theme.Gold
	end
	label.Text = text
	label.TextColor3 = color
	label.Visible = text ~= ""
	appeal.Visible = showAppeal
end

---------------------------------------------------------------- golpes y arrestos

-- El jugador más cercano que esté enfrente y a la distancia de un golpe.
local function targetInFront(): Player?
	local mine = rootOf(player.Character)
	if not mine then
		return nil
	end
	local best: Player? = nil
	local bestDistance = Crime.Hit.Range
	for _, other in Players:GetPlayers() do
		local theirs = if other ~= player then rootOf(other.Character) else nil
		if theirs then
			local offset = theirs.Position - mine.Position
			local d = offset.Magnitude
			if d <= bestDistance and (d < 2 or mine.CFrame.LookVector:Dot(offset.Unit) > 0.2) then
				best, bestDistance = other, d
			end
		end
	end
	return best
end

local function onHitAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local target = targetInFront()
	if target then
		Remotes.Get("RequestAction"):FireServer("Golpe", { userId = target.UserId })
	end
	return Enum.ContextActionResult.Sink
end

local function setArrestPrompt(other: Player, wanted: boolean)
	local root = rootOf(other.Character)
	if not root then
		return
	end
	local prompt = root:FindFirstChild(PROMPT_NAME)
	if not wanted then
		if prompt then
			prompt:Destroy()
		end
		return
	end
	if prompt then
		return
	end
	local newPrompt = Instance.new("ProximityPrompt")
	newPrompt.Name = PROMPT_NAME
	newPrompt.ActionText = Strings.Get("CRIME_ARREST_ACTION")
	newPrompt.ObjectText = other.DisplayName
	newPrompt.HoldDuration = Crime.Arrest.HoldSeconds
	newPrompt.MaxActivationDistance = Crime.Arrest.Range - 1
	newPrompt.RequiresLineOfSight = false
	newPrompt.Triggered:Connect(function()
		Remotes.Get("RequestAction"):FireServer("Arrestar", { userId = other.UserId })
	end)
	newPrompt.Parent = root
end

local function updateArrestPrompts()
	local canArrest = CrimeRules.CanArrest(myRoleId())
	for _, other in Players:GetPlayers() do
		if other ~= player then
			setArrestPrompt(other, canArrest and other:GetAttribute("Buscado") == true)
		end
	end
end

function OrderController.Start()
	buildBanner()
	task.spawn(function()
		while true do
			updateBanner()
			task.wait(0.25)
		end
	end)

	if not CrimeRules.Enabled() then
		return
	end
	ContextActionService:BindAction(HIT_ACTION, onHitAction, true, Enum.KeyCode.F, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle(HIT_ACTION, Strings.Get("CRIME_HIT_ACTION"))
	ContextActionService:SetPosition(HIT_ACTION, UDim2.new(1, -170, 1, -150))
	task.spawn(function()
		while true do
			updateArrestPrompts()
			task.wait(0.5)
		end
	end)
end

return OrderController
