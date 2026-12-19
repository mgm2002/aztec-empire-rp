--!strict
-- AltarService: altares de ofrenda de los dioses y la Alegría de los Dioses.
-- Reglas y números en Config.Altars.
--
-- Cada altar del mapa es un Model con la etiqueta "Altar" (Tags.Altar) y:
--   * atributo Dios = "Tlaloc" | "Huitzilopochtli" | "Quetzalcoatl" | "Lucero"
--   * una Part "Aviso" (invisible, anclada) con dos ProximityPrompt:
--       "Ofrendar" (solo los roles del dios lo ven, AltarController) y
--       "Rezar" (todos los demás)
--   * opcional: Attachment "Brasero" con Fire, Smoke y PointLight; al ofrendar
--     el fuego crece un rato.
-- Los coloca tools/arte/ColocarArte.luau; si faltan los avisos, este
-- servicio los crea.
--
-- El servidor publica:
--   GameState.GodWanting   dios que pide ofrenda ahora ("" = ninguno)
--   atributo Pide = true   en el altar de ese dios
--
-- Para probar en Studio (chat): /rol HighPriest, /dioses 40 (DevService),
-- /pide Tlaloc (este servicio) cambia el dios que pide ofrenda.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Tags = require(Shared.Tags)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local ArtesaniaService = require(script.Parent.ArtesaniaService)

local A = Config.Altars

local AltarService = {}

local lastOffering: { [Player]: { [Instance]: number } } = {}
local lastAltarOffering: { [Instance]: number } = {}
local lastPrayer: { [Player]: number } = {}
local burstToken: { [Instance]: number } = {}
local startedAt = os.clock()

local function roleIdOf(player: Player): string?
	local team = player.Team
	if not team then
		return nil
	end
	for _, role in Config.Roles.List do
		if role.Team == team.Name then
			return role.Id
		end
	end
	return nil
end

local function godOf(altar: Instance): (string?, any)
	local id = altar:GetAttribute("Dios")
	if type(id) ~= "string" then
		return nil, nil
	end
	return id, A.Gods[id]
end

local function canOffer(player: Player, god: any): boolean
	local roleId = roleIdOf(player)
	return roleId ~= nil and table.find(god.Roles, roleId) ~= nil
end

local function addJoy(amount: number)
	local joy = GameState.Get("GodsJoy")
	GameState.Set("GodsJoy", math.clamp((if type(joy) == "number" then joy else 0) + amount, 0, 100))
end

local function nearAltar(player: Player, aviso: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and (root.Position - aviso.Position).Magnitude <= A.MaxDistance + 4
end

-- Fuego del brasero más grande un rato
local function burst(altar: Instance)
	local brasero = altar:FindFirstChild("Brasero", true)
	if not brasero then
		return
	end
	local fire = brasero:FindFirstChildOfClass("Fire")
	local light = brasero:FindFirstChildOfClass("PointLight")
	local smoke = brasero:FindFirstChildOfClass("Smoke")
	local token = (burstToken[altar] or 0) + 1
	burstToken[altar] = token
	local old = {
		size = fire and fire.Size,
		brightness = light and light.Brightness,
		smoke = smoke and smoke.Enabled,
	}
	if fire then
		fire.Size = A.BurstFireSize
	end
	if light then
		light.Brightness = (old.brightness or 1) * 2
	end
	if smoke then
		smoke.Enabled = true
	end
	task.delay(A.BurstSeconds, function()
		if burstToken[altar] ~= token then
			return
		end
		if fire and old.size then
			fire.Size = old.size
		end
		if light and old.brightness then
			light.Brightness = old.brightness
		end
		if smoke and old.smoke ~= nil then
			smoke.Enabled = old.smoke
		end
	end)
end

local function onOffer(altar: Instance, aviso: BasePart, player: Player)
	local godId, god = godOf(altar)
	if not (godId and god) or not nearAltar(player, aviso) then
		return
	end
	if not canOffer(player, god) then
		Net.Fire(player, "Notify", "ALTAR_ONLY_PRIESTS", { god = Strings.Ref(god.Name) })
		return
	end
	local now = os.clock()
	local mine = lastOffering[player]
	if not mine then
		mine = {}
		lastOffering[player] = mine
	end
	if now - (mine[altar] or -math.huge) < A.Offering.PlayerCooldown then
		local left = math.ceil(A.Offering.PlayerCooldown - (now - mine[altar]))
		Net.Fire(player, "Notify", "ALTAR_WAIT", { seconds = left })
		return
	end
	if now - (lastAltarOffering[altar] or -math.huge) < A.Offering.AltarCooldown then
		Net.Fire(player, "Notify", "ALTAR_BUSY")
		return
	end
	-- Cada ofrenda gasta 1 copal; las de los altares grandes piden además una joya
	-- en la mano o una pieza de cerámica (Maxi, 17-dic; Config.Crafts). Se revisa
	-- antes de marcar las esperas para que no se gasten sin ofrendar.
	local okOffer, whyNot = ArtesaniaService.OfferCheck(player, god.Main)
	if not okOffer then
		Net.Fire(player, "Notify", whyNot or "ALTAR_NEED_COPAL")
		return
	end
	mine[altar] = now
	lastAltarOffering[altar] = now

	local gain = if god.Main then A.Offering.MainGain else A.Offering.OtherGain
	local wanted = GameState.Get("GodWanting") == godId
	if wanted then
		gain *= A.Offering.WantedMultiplier
	end
	-- Cobra el copal y la pieza (joya en la mano o cerámica) y suma su Alegría extra
	-- (Maxi, 17-dic; Config.Jewelry y Config.Crafts).
	local jewelJoy, jewelName, offeredKind = ArtesaniaService.OfferTake(player, god.Main)
	gain += jewelJoy
	addJoy(gain)
	burst(altar)
	Net.Fire(player, "Notify", if wanted then "ALTAR_OFFERED_WANTED" else "ALTAR_OFFERED", {
		god = Strings.Ref(god.Name),
		amount = gain,
	})
	if jewelJoy > 0 and jewelName then
		Net.Fire(player, "Notify", if offeredKind == "Craft" then "ALTAR_PIECE_OFFERED" else "JEWEL_OFFERED", { item = jewelName, amount = jewelJoy })
	end

	-- El Emperador paga al sacerdote
	local emperor = EconomyService.GetEmperor()
	if emperor and emperor ~= player and DataService.IsLoaded(player) then
		DataService.TransferCacao(emperor, player, A.Offering.Reward, "Ofrenda")
	end

	if wanted then
		AltarService.RotateWanted(godId)
	end
end

local function onPray(altar: Instance, aviso: BasePart, player: Player)
	local _, god = godOf(altar)
	if not god or not nearAltar(player, aviso) then
		return
	end
	local roleId = roleIdOf(player)
	if roleId and table.find(A.Prayer.ExcludedRoles, roleId) then
		return
	end
	local now = os.clock()
	if now - (lastPrayer[player] or -math.huge) < A.Prayer.PlayerCooldown then
		local left = math.ceil(A.Prayer.PlayerCooldown - (now - lastPrayer[player]))
		Net.Fire(player, "Notify", "ALTAR_PRAY_WAIT", { minutes = math.ceil(left / 60) })
		return
	end
	lastPrayer[player] = now
	addJoy(A.Prayer.Gain)
	Net.Fire(player, "Notify", "ALTAR_PRAYED", { god = Strings.Ref(god.Name) })
end

local function ensurePrompt(aviso: BasePart, name: string, actionKey: string, hold: number): ProximityPrompt
	local prompt = aviso:FindFirstChild(name)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		local p = Instance.new("ProximityPrompt")
		p.Name = name
		p.Parent = aviso
		prompt = p
	end
	local pp = prompt :: ProximityPrompt
	Strings.Bind(pp, "ActionText", actionKey)
	pp.HoldDuration = hold
	pp.MaxActivationDistance = A.MaxDistance
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	return pp
end

local function setupAltar(altar: Instance)
	local godId, god = godOf(altar)
	if not (godId and god) then
		warn(`[Altares] {altar:GetFullName()} no tiene un atributo Dios válido`)
		return
	end
	local aviso = altar:FindFirstChild("Aviso")
	if not (aviso and aviso:IsA("BasePart")) then
		warn(`[Altares] {altar:GetFullName()} no tiene la Part Aviso`)
		return
	end
	local offer = ensurePrompt(aviso, "Ofrendar", "ALTAR_OFFER", A.Offering.HoldDuration)
	local pray = ensurePrompt(aviso, "Rezar", "ALTAR_PRAY", A.Prayer.HoldDuration)
	Strings.Bind(offer, "ObjectText", god.Name)
	Strings.Bind(pray, "ObjectText", god.Name)
	offer.Triggered:Connect(function(player)
		onOffer(altar, aviso, player)
	end)
	pray.Triggered:Connect(function(player)
		onPray(altar, aviso, player)
	end)
	altar:SetAttribute("Pide", GameState.Get("GodWanting") == godId)
end

-- Cambia el dios que pide ofrenda (a uno distinto de except, si se puede).
function AltarService.RotateWanted(except: string?, forced: string?)
	local present: { string } = {}
	for _, altar in Tagged.Get(Tags.Altar) do
		local id = godOf(altar)
		if id and id ~= except and not table.find(present, id) then
			table.insert(present, id)
		end
	end
	local pick = forced or (if #present > 0 then present[math.random(#present)] else "")
	GameState.Set("GodWanting", pick)
	for _, altar in Tagged.Get(Tags.Altar) do
		altar:SetAttribute("Pide", godOf(altar) == pick)
	end
	local god = A.Gods[pick]
	if god then
		for _, player in Players:GetPlayers() do
			if canOffer(player, god) then
				Net.Fire(player, "Notify", "ALTAR_GOD_WANTS", { god = Strings.Ref(god.Name) })
			end
		end
	end
end

local function decayLoop()
	while true do
		task.wait(60)
		if A.Decay.Enabled and os.clock() - startedAt >= A.Decay.GraceSeconds then
			local loss = A.Decay.PerMinute + math.floor(#Players:GetPlayers() / A.Decay.ExtraPerPlayers)
			addJoy(-loss)
		end
	end
end

local function wantedLoop()
	while true do
		task.wait(A.Wanted.RotateSeconds)
		AltarService.RotateWanted(GameState.Get("GodWanting"))
	end
end

function AltarService.Start()
	Tagged.Each(Tags.Altar, setupAltar)
	AltarService.RotateWanted()
	task.spawn(decayLoop)
	task.spawn(wantedLoop)

	Players.PlayerRemoving:Connect(function(player)
		lastOffering[player] = nil
		lastPrayer[player] = nil
	end)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				local id = string.match(message, "^/pide%s+(%a+)$")
				if id and A.Gods[id] then
					AltarService.RotateWanted(nil, id)
					print(`[Dev] /pide: ahora pide {id}`)
				end
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end
	print(`[Altares] {#Tagged.Get(Tags.Altar)} altares listos`)
end

return AltarService
