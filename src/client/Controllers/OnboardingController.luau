--!strict
-- OnboardingController: los demás jugadores no ven a quien todavía está
-- creando su personaje en el escenario (Max, 19-dic; OnboardingService).
--
-- Mientras otro jugador tiene el atributo Onboarding = true, su personaje se
-- vuelve invisible SOLO en tu pantalla (LocalTransparencyModifier) y sin
-- nombre encima. Al terminar, se ve normal. El propio jugador no se toca: su
-- cámara y sus pantallas las lleva Cinematic/Onboarding.

local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer

local OnboardingController = {}

local function setHidden(character: Model, hidden: boolean)
	local value = if hidden then 1 else 0
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			(descendant :: any).LocalTransparencyModifier = value
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = if hidden then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
	end
end

local function watch(other: Player)
	if other == localPlayer then
		return
	end
	local function isHidden(): boolean
		return other:GetAttribute("Onboarding") == true
	end
	local function apply()
		local character = other.Character
		if character then
			setHidden(character, isHidden())
		end
	end
	local function hookCharacter(character: Model)
		apply()
		-- La ropa y los accesorios llegan después de aparecer.
		character.DescendantAdded:Connect(function(descendant)
			if isHidden() and (descendant:IsA("BasePart") or descendant:IsA("Decal")) then
				(descendant :: any).LocalTransparencyModifier = 1
			end
		end)
	end
	other.CharacterAdded:Connect(hookCharacter)
	if other.Character then
		hookCharacter(other.Character)
	end
	other:GetAttributeChangedSignal("Onboarding"):Connect(apply)
end

function OnboardingController.Start()
	Players.PlayerAdded:Connect(watch)
	for _, other in Players:GetPlayers() do
		watch(other)
	end
end

return OnboardingController
