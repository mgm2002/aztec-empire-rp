--!strict
-- HouseController: menú de casas (botón Casa de abajo o [E] en la puerta
-- de una casa libre), marcadores "TU CASA" y "Ver", y los muebles de las
-- casas ajenas apagados para este jugador.
--
-- Pestañas:
--   Buscar casa  todas las casas (de ReplicatedStorage.CasasInfo) con su
--                foto, clase, sembríos, precio de compra y de renta; filtros
--                por clase y "solo libres"; Ver / Comprar / Rentar.
--   Mi casa      la casa donde vives: renta, sembríos, Ir a mi casa, Sacar
--                visitantes, puerta abierta para todos, llaves, dejarla.
--                Si eres Elite, tus otras casas y su renta.
--
-- Solo pide (RequestAction "Casa"); HouseService revisa todo.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local DoorRules = require(Shared.DoorRules)
local GameState = require(Shared.GameState)
local HouseRules = require(Shared.HouseRules)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Tags = require(Shared.Tags)
local Assets = require(script.Parent.Parent.UI.Assets)
local Kit = require(script.Parent.Parent.UI.Kit)
local BaseTheme = require(script.Parent.Parent.UI.Theme)

-- Estilo de códice (papel amate, tinta negra, rojo, ocre y turquesa) solo para
-- este menú (Max eligió la maqueta "A: códice de amate" el 13-dic). El HUD y
-- los marcadores del mundo siguen con la piedra de BaseTheme.
local Theme = table.clone(BaseTheme)
Theme.Text = Color3.fromRGB(28, 20, 14) -- tinta
Theme.TextDim = Color3.fromRGB(96, 64, 38) -- tinta café
Theme.Gold = Color3.fromRGB(28, 20, 14) -- contornos de tinta
Theme.GoldDark = Color3.fromRGB(196, 140, 44) -- ocre
Theme.Track = Color3.fromRGB(228, 208, 168) -- papel claro (botones apagados)
Theme.Turquoise = Color3.fromRGB(56, 150, 140)
Theme.TurquoiseDark = Color3.fromRGB(36, 120, 112)
Theme.Good = Color3.fromRGB(30, 118, 104)
Theme.Bad = Color3.fromRGB(158, 46, 32)
Theme.StoneEdge = Color3.fromRGB(28, 20, 14)
Theme.Font = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local INK = Theme.Text
local CREAM = Color3.fromRGB(246, 234, 206)
local PAPER = Color3.fromRGB(208, 182, 138)
local SEAL_RED = Color3.fromRGB(158, 46, 32)
local SHEET_COLOR = Color3.fromRGB(238, 226, 198) -- papel amate claro

local make = Kit.make
local Houses = Config.Houses
local Needs = Config.Needs

local HouseController = {}

local WIDTH, HEIGHT = 820, 580
local ROW_HEIGHT = 92
local PHOTO = 80
-- Ventana de piedra de Max (Assets.Window, 1024x1024): el marco empieza a
-- 118 px del borde de la imagen y la piedra lisa a 165 px. Con SLICE la imagen
-- se encoge; el marco queda pegado a la orilla de la ventana y todo el
-- contenido va a INSET píxeles hacia adentro, sobre la piedra lisa.
local SLICE = 0.45
local FRAME_OUT = math.floor(118 * SLICE + 0.5)
local INSET = 36
local SHEET = 24 -- orilla de la hoja de amate dentro del marco de piedra
local HEADER = 66 -- título + greca; la lista empieza abajo
local BIG_PHOTO = 340
local FURNITURE_TAG = "MuebleInteractivo"
local RED = SEAL_RED
local MARK_SECONDS = 120

-- Tras comprar o rentar, el menú pasa solo a "Mi casa" (y así no queda otro
-- botón de Comprar bajo el ratón).
local switchToMine = false

local player = Players.LocalPlayer
local infoFolder: Instance? = nil

local gui: ScreenGui? = nil
local scale: UIScale? = nil
local body: ScrollingFrame? = nil
local viewer: Frame? = nil -- foto en grande al tocar una foto
local tabButtons: { [string]: TextButton } = {}
local tab = "buscar"
local filter = "Todas"
local onlyFree = true
local focusId: number? = nil -- casa que se abrió con [E]: va primero
local selectedId: number? = nil -- en "Mi casa", cuál de tus casas
local confirmLeave = false
local pickingKey = false
local tickers: { () -> () } = {}
local dirty = false

---------------------------------------------------------------- datos

local function infos(): { Instance }
	return if infoFolder then infoFolder:GetChildren() else {}
end

local function infoById(id: number?): Instance?
	if not id then
		return nil
	end
	for _, info in infos() do
		if info:GetAttribute("CasaId") == id then
			return info
		end
	end
	return nil
end

local function index(): number
	return GameState.Get("PriceIndex") or 1
end

local function priceOf(info: Instance): number
	local letter = HouseRules.Letter(info)
	local base = letter and Houses.Prices[letter] or 0
	return math.ceil(base * index())
end

local function cityRentOf(info: Instance): number
	local letter = HouseRules.Letter(info)
	local base = letter and Houses.Prices[letter] or 0
	return math.ceil(math.max(1, math.ceil(base * Houses.RentFraction)) * index())
end

local function roleId(): string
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

local function canHave(letter: string?): boolean
	if not letter then
		return false
	end
	local allowed = Houses.LettersByRole[roleId()]
	return allowed == nil or table.find(allowed, letter) ~= nil
end

local function className(letter: string?): string
	local class = letter and Houses.ClassOfLetter[letter]
	return Strings.Get(if class then class.Name else "HOUSE_CLASS_BAJA")
end

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function distanceTo(info: Instance): number
	local here = rootPosition()
	local there = info:GetAttribute("Posicion")
	if here and typeof(there) == "Vector3" then
		return (Vector3.new(there.X, here.Y, there.Z) - here).Magnitude
	end
	return math.huge
end

local function meters(studs: number): string
	-- 1 m = 3.5 studs en este mapa (Config.World.TerrainScale).
	if studs == math.huge then
		return "?"
	end
	return tostring(math.floor(studs / Config.World.TerrainScale + 0.5))
end

local function title(info: Instance): string
	if HouseRules.IsNobleResidence(info) then
		return Strings.Get("HOUSE_NOBLE_TITLE", { letter = HouseRules.Letter(info) or "" })
	end
	return Strings.Get("HOUSE_TITLE", {
		class = className(HouseRules.Letter(info)),
		letter = HouseRules.Letter(info) or "",
		chinampa = info:GetAttribute("Chinampa") or "-",
	})
end

local function nameOf(userId: number): string
	local other = Players:GetPlayerByUserId(userId)
	return if other then other.DisplayName else Strings.Get("HOUSE_PLAYER", { id = userId })
end

local function request(op: string, data: { [string]: any }?)
	local payload: { [string]: any } = data or {}
	payload.op = op
	Remotes.Get("RequestAction"):FireServer("Casa", payload)
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

---------------------------------------------------------------- marcadores

type Marker = { part: Part, label: TextLabel }
local markers: { [string]: Marker } = {}

local function marker(name: string): Marker
	local existing = markers[name]
	if existing then
		return existing
	end
	local part = make("Part", {
		Name = "Marcador_" .. name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
	})
	local label = Kit.label({
		BackgroundColor3 = BaseTheme.Stone,
		BackgroundTransparency = 0.15,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextColor3 = if name == "TuCasa" then BaseTheme.Gold else BaseTheme.Turquoise,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 6), Parent = label })
	make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = BaseTheme.Gold, Thickness = 1.5, Parent = label })
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = label })
	make("BillboardGui", {
		AlwaysOnTop = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(150, 30),
		Enabled = false,
		Parent = part,
	}, { label })
	part.Parent = Workspace
	local entry = { part = part, label = label }
	markers[name] = entry
	return entry
end

local function setMarker(name: string, info: Instance?, text: string?)
	local m = marker(name)
	local billboard = m.part:FindFirstChildOfClass("BillboardGui") :: BillboardGui
	local position = info and info:GetAttribute("Posicion")
	if not (info and typeof(position) == "Vector3" and text) then
		billboard.Enabled = false
		return
	end
	m.part.Position = position + Vector3.new(0, 45, 0)
	m.label.Text = text
	billboard.Enabled = true
end

local markedId: number? = nil
local markedUntil = 0

local function mark(info: Instance)
	markedId = info:GetAttribute("CasaId") :: number?
	markedUntil = os.clock() + MARK_SECONDS
end

local function myHouses(): { Instance }
	local list = {}
	for _, info in infos() do
		if HouseRules.Owner(info) == player.UserId or HouseRules.Titular(info) == player.UserId then
			table.insert(list, info)
		end
	end
	table.sort(list, function(a, b)
		-- Donde vives primero; la residencia de Noble al final.
		local aLive = HouseRules.Owner(a) == player.UserId and not HouseRules.IsNobleResidence(a)
		local bLive = HouseRules.Owner(b) == player.UserId and not HouseRules.IsNobleResidence(b)
		if aLive ~= bLive then
			return aLive
		end
		return (a:GetAttribute("CasaId") or 0) < (b:GetAttribute("CasaId") or 0)
	end)
	return list
end

local function residence(): Instance?
	local noble: Instance? = nil
	for _, info in infos() do
		if HouseRules.Owner(info) == player.UserId then
			if not HouseRules.IsNobleResidence(info) then
				return info
			end
			noble = info
		end
	end
	return noble
end

-- Etiqueta con el dueño encima de cada casa ocupada (Max 13-dic). Solo en
-- este cliente; se ve de cerca para no llenar el cielo de letreros.
local ownerTags: { [Instance]: { part: Part, label: TextLabel } } = {}
local OWNER_TAG_DISTANCE = 220

local function updateOwnerTags()
	for _, info in infos() do
		local position = info:GetAttribute("Posicion")
		local owner = HouseRules.Owner(info)
		local entry = ownerTags[info]
		if not (owner and typeof(position) == "Vector3") then
			local hidden = entry and entry.part:FindFirstChildOfClass("BillboardGui")
			if hidden then
				hidden.Enabled = false
			end
			continue
		end
		if not entry then
			local part = make("Part", {
				Name = "Dueño_" .. tostring(info:GetAttribute("CasaId") or info.Name),
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Transparency = 1,
				Size = Vector3.new(1, 1, 1),
			})
			local tag = Kit.label({
				AnchorPoint = Vector2.new(0.5, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = CREAM,
				BackgroundTransparency = 0.05,
				FontFace = Theme.Font,
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromOffset(0, 26),
				Text = "",
				TextColor3 = INK,
				TextSize = 15,
				TextStrokeTransparency = 1,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 2, Parent = tag })
			make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = tag })
			make("Frame", { -- franja roja de sello
				BackgroundColor3 = SEAL_RED,
				BorderSizePixel = 0,
				Position = UDim2.new(0, -8, 1, -3),
				Size = UDim2.new(1, 16, 0, 3),
				Parent = tag,
			})
			make("BillboardGui", {
				LightInfluence = 0,
				MaxDistance = OWNER_TAG_DISTANCE,
				Size = UDim2.fromOffset(320, 30),
				Parent = part,
			}, { tag })
			part.Parent = Workspace
			entry = { part = part, label = tag }
			ownerTags[info] = entry
		end
		local e = entry :: { part: Part, label: TextLabel }
		e.part.Position = position + Vector3.new(0, 30, 0)
		e.label.Text = Strings.Get(if HouseRules.IsNobleResidence(info) then "HOUSE_OWNER_WORLD_NOBLE" else "HOUSE_OWNER_WORLD", {
			name = info:GetAttribute("OwnerName") or nameOf(owner),
		})
		local shown = e.part:FindFirstChildOfClass("BillboardGui")
		if shown then
			shown.Enabled = true
		end
	end
end

local function updateMarkers()
	updateOwnerTags()
	local home = residence()
	local here = rootPosition()
	if home and here and distanceTo(home) > 90 then
		setMarker("TuCasa", home, Strings.Get("HOUSE_MARK_MINE", { m = meters(distanceTo(home)) }))
	else
		setMarker("TuCasa", nil, nil)
	end
	local seen = if os.clock() < markedUntil then infoById(markedId) else nil
	if seen and distanceTo(seen) > 40 then
		setMarker("Ver", seen, Strings.Get("HOUSE_MARK_SEE", {
			letter = HouseRules.Letter(seen) or "",
			m = meters(distanceTo(seen)),
		}))
	else
		setMarker("Ver", nil, nil)
	end
end

---------------------------------------------------------------- piezas

-- En el códice todo es de orillas rectas, como sellos y recuadros pintados.
local function corner(_radius: number): UICorner
	return Kit.corner(0)
end

-- Texto de tinta sobre papel: sin el contorno oscuro de los textos del HUD.
local function label(props: { [string]: any }): TextLabel
	if props.TextStrokeTransparency == nil then
		props.TextStrokeTransparency = 1
	end
	if props.FontFace == nil then
		props.FontFace = Theme.Font
	end
	if props.TextColor3 == nil then
		props.TextColor3 = INK
	end
	return Kit.label(props)
end

-- Tinta clara sobre sellos oscuros (rojo, turquesa) y tinta negra sobre los claros.
local function inkOn(fill: Color3): Color3
	local light = 0.299 * fill.R + 0.587 * fill.G + 0.114 * fill.B
	return if light < 0.5 then CREAM else INK
end

local function textButton(text: string, color: Color3, size: UDim2, onClick: () -> ()): TextButton
	local hit = make("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Size = size,
		Text = text,
		TextColor3 = inkOn(color),
		TextSize = 14,
		TextWrapped = true,
		ZIndex = 4,
	}, {
		corner(0),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 2 }),
	})
	hit.Activated:Connect(onClick)
	return hit
end

-- Renglón sin fondo ni borde (títulos de sección y filas de botones).
local function bare(row: Frame)
	row.BackgroundTransparency = 1
	local line = row:FindFirstChild("Separador")
	if line then
		line:Destroy()
	end
end

-- Separador de registro de códice: doble línea de tinta con puntos rojos.
local function separator(): Frame
	local dots = make("Frame", {
		Name = "Puntos",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, 0, 0, 4),
		ZIndex = 3,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 34),
		}),
	})
	for _ = 1, 26 do
		make("Frame", {
			BackgroundColor3 = SEAL_RED,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(4, 4),
			ZIndex = 3,
			Parent = dots,
		})
	end
	return make("Frame", {
		Name = "Separador",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 6),
		ZIndex = 3,
	}, {
		make("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), ZIndex = 3 }),
		make("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 1), ZIndex = 3 }),
		dots,
	})
end

local function rowFrame(order: number, height: number): Frame
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height),
		ZIndex = 3,
	}, { separator() })
	frame.Parent = body
	return frame
end

-- Foto en grande encima de la lista; se cierra con un toque.
local function showPhoto(letter: string, caption: string)
	local frame = viewer
	local id = Houses.Photos[letter] or ""
	if not frame or id == "" then
		return
	end
	local image = frame:FindFirstChild("Foto") :: ImageLabel?
	local label = frame:FindFirstChild("Pie") :: TextLabel?
	if image then
		image.Image = id
	end
	if label then
		label.Text = caption
	end
	frame.Visible = true
end

local function buildViewer(panel: Frame): Frame
	local frame = make("TextButton", {
		Name = "VerFoto",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Visible = false,
		ZIndex = 20,
	}, {
		corner(10),
		make("ImageLabel", {
			Name = "Foto",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = PAPER,
			BorderSizePixel = 0,
			Position = UDim2.new(0.5, 0, 0.5, -14),
			ScaleType = Enum.ScaleType.Crop,
			Size = UDim2.fromOffset(BIG_PHOTO, BIG_PHOTO),
			ZIndex = 21,
		}, {
			make("UIStroke", { Color = SEAL_RED, Thickness = 6 }),
		}),
		label({
			Name = "Pie",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, BIG_PHOTO / 2 - 6),
			Size = UDim2.fromOffset(BIG_PHOTO + 120, 24),
			FontFace = Theme.FontTitle,
			Text = "",
			TextColor3 = CREAM,
			TextSize = 22,
			TextStrokeTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 21,
		}),
		label({
			Name = "Ayuda",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, BIG_PHOTO / 2 + 18),
			Size = UDim2.fromOffset(BIG_PHOTO, 18),
			Text = Strings.Get("HOUSE_PHOTO_CLOSE"),
			TextColor3 = Color3.fromRGB(214, 198, 168),
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 21,
		}),
	} :: { any })
	;(frame :: TextButton).Activated:Connect(function()
		frame.Visible = false
	end)
	frame.Parent = panel
	return frame :: any
end

local function photo(letter: string?, size: number, caption: string?): GuiObject
	local id = letter and Houses.Photos[letter] or ""
	if letter and id ~= "" then
		-- Marco rojo con contorno de tinta, como las viñetas de los códices.
		-- Se puede tocar para verla en grande.
		local button = make("ImageButton", {
			AutoButtonColor = true,
			BackgroundColor3 = PAPER,
			BorderSizePixel = 0,
			Image = id,
			Position = UDim2.fromOffset(4, 4),
			ScaleType = Enum.ScaleType.Crop,
			Size = UDim2.new(1, -8, 1, -8),
			ZIndex = 5,
		}, {
			make("UIStroke", { Color = INK, Thickness = 1.5 }),
			label({
				AnchorPoint = Vector2.new(1, 1),
				BackgroundColor3 = CREAM,
				BackgroundTransparency = 0.1,
				Position = UDim2.new(1, -3, 1, -3),
				Size = UDim2.fromOffset(20, 20),
				Text = "🔍",
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 6,
			}),
		} :: { any })
		button.Activated:Connect(function()
			showPhoto(letter, caption or "")
		end)
		return make("Frame", {
			BackgroundColor3 = SEAL_RED,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(size, size),
			ZIndex = 4,
		}, {
			make("UIStroke", { Color = INK, Thickness = 2.5 }),
			button,
		})
	end
	-- Sin foto todavía: tarjeta con la letra y la clase.
	return make("Frame", {
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
		ZIndex = 4,
	}, {
		make("UIStroke", { Color = INK, Thickness = 2.5 }),
		label({
			FontFace = Theme.FontTitle,
			Size = UDim2.fromScale(1, 0.72),
			Text = letter or "?",
			TextColor3 = Theme.Gold,
			TextSize = math.floor(size * 0.5),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		}),
		label({
			Position = UDim2.fromScale(0, 0.66),
			Size = UDim2.fromScale(1, 0.3),
			Text = className(letter),
			TextColor3 = Theme.TextDim,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		}),
	} :: { any })
end

local function text(parent: Instance, value: string, position: UDim2, size: UDim2, props: { [string]: any }?): TextLabel
	local base: { [string]: any } = {
		Position = position,
		Size = size,
		Text = value,
		TextSize = 14,
		ZIndex = 4,
	}
	if props then
		for k, v in props do
			base[k] = v
		end
	end
	local made = label(base)
	made.Parent = parent
	return made
end

local function clearBody()
	table.clear(tickers)
	local frame = body
	if not frame then
		return
	end
	for _, child in frame:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

---------------------------------------------------------------- Buscar casa

local FILTERS = { "Todas", "Baja", "Media", "MediaAlta", "Alta", "Palacio" }

local function statusOf(info: Instance): (string, boolean, boolean)
	-- texto, ¿se puede comprar?, ¿se puede rentar?
	local owner = HouseRules.Owner(info)
	local enRenta = (info:GetAttribute("EnRenta") or 0) :: number
	if HouseRules.IsNobleResidence(info) then
		if owner then
			return Strings.Get("HOUSE_STATUS_OF", { name = info:GetAttribute("OwnerName") or "?" }), false, false
		end
		return Strings.Get("HOUSE_STATUS_NOBLES"), false, false
	end
	if not owner then
		return Strings.Get("HOUSE_STATUS_FREE"), true, true
	end
	if owner == HouseRules.Titular(info) and enRenta > 0 and owner ~= player.UserId then
		return Strings.Get("HOUSE_STATUS_ELITE_RENT", {
			name = info:GetAttribute("TitularName") or "?",
			rent = enRenta,
		}), false, true
	end
	return Strings.Get("HOUSE_STATUS_OF", { name = info:GetAttribute("OwnerName") or "?" }), false, false
end

-- Grano de cacao: imagen si ya está subida, si no un óvalo café por código.
local function cacao(size: number, position: UDim2): GuiObject
	if Assets.Cacao and Assets.Cacao ~= "" then
		return make("ImageLabel", {
			BackgroundTransparency = 1,
			Image = Assets.Cacao,
			Position = position,
			Size = UDim2.fromOffset(size, size),
			ZIndex = 5,
		})
	end
	return make("Frame", {
		BackgroundColor3 = Color3.fromRGB(122, 62, 30),
		BorderSizePixel = 0,
		Position = position + UDim2.fromOffset(math.floor(size * 0.18), 0),
		Size = UDim2.fromOffset(math.floor(size * 0.64), size),
		ZIndex = 5,
	}, {
		Kit.corner(size),
		make("UIStroke", { Color = INK, Thickness = 1 }),
	})
end

-- Hilera de puntos verdes, uno por sembrío (como las cuentas de los códices).
local function plotDots(parent: Instance, count: number, position: UDim2)
	local dots = make("Frame", {
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = position,
		Size = UDim2.fromOffset(162, 9),
		ZIndex = 4,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 2),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	for _ = 1, math.min(count, 23) do
		make("Frame", {
			BackgroundColor3 = Theme.Good,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(5, 5),
			ZIndex = 4,
			Parent = dots,
		}, {
			Kit.corner(3),
			make("UIStroke", { Color = Color3.fromRGB(16, 70, 60), Thickness = 1 }),
		})
	end
	dots.Parent = parent
end

local function hexOf(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

-- "Casa Baja N · Chinampa 80": nombre grande y la chinampa en chico.
local function richTitle(info: Instance, size: number): string
	local value = title(info)
	local cut = string.find(value, " · ", 1, true)
	if not cut then
		return value
	end
	return `{string.sub(value, 1, cut - 1)}<font size="{size - 4}" color="{hexOf(Theme.TextDim)}"> {string.sub(value, cut + 1)}</font>`
end

local PRICE_W, BUTTON_W, BUTTON_GAP = 136, 68, 6

local function searchRow(order: number, info: Instance)
	local letter = HouseRules.Letter(info)
	local row = rowFrame(order, ROW_HEIGHT)
	local pic = photo(letter, PHOTO, title(info))
	pic.Position = UDim2.fromOffset(6, 4)
	pic.Parent = row

	local status, buyable, rentable = statusOf(info)
	local allowed = canHave(letter)
	if focusId ~= nil and info:GetAttribute("CasaId") == focusId then
		-- La casa que se buscó desde su puerta: papel más claro.
		row.BackgroundColor3 = CREAM
		row.BackgroundTransparency = 0.35
	end

	local buttonsW = 3 * BUTTON_W + 2 * BUTTON_GAP
	local textW = -(PHOTO + 18 + PRICE_W + buttonsW + 22)
	local left = PHOTO + 18
	text(row, richTitle(info, 18), UDim2.fromOffset(left, 6), UDim2.new(1, textW, 0, 24), {
		FontFace = Theme.FontTitle,
		RichText = true,
		TextSize = 18,
	})
	local plots = (info:GetAttribute("NumSembrios") or 0) :: number
	text(row, Strings.Get("HOUSE_PLOTS", { plots = plots }), UDim2.fromOffset(left, 34), UDim2.fromOffset(92, 18), {
		TextColor3 = Theme.TextDim,
		TextSize = 13,
	})
	plotDots(row, plots, UDim2.fromOffset(left + 94, 39))

	local blocked = (buyable or rentable) and not allowed
	if blocked then
		status = Strings.Get(if roleId() == "Criminal" then "HOUSE_BTN_NO_CRIMINAL" else "HOUSE_BTN_ONLY_LOW")
	end
	text(row, Strings.Get("HOUSE_DIST", { m = meters(distanceTo(info)) }), UDim2.fromOffset(left, 58), UDim2.fromOffset(80, 18), {
		TextColor3 = Theme.TextDim,
		TextSize = 13,
	})
	local owner = HouseRules.Owner(info)
	if owner and not (buyable or rentable) then
		-- Etiqueta con el dueño (Max 13-dic), como un sello de papel.
		local tag = text(row, Strings.Get("HOUSE_OWNER_TAG", { name = info:GetAttribute("OwnerName") or nameOf(owner) }),
			UDim2.fromOffset(left + 84, 57), UDim2.fromOffset(0, 20), {
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = CREAM,
				BackgroundTransparency = 0,
				TextSize = 13,
			})
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 1.5, Parent = tag })
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = tag })
	else
		text(row, status, UDim2.fromOffset(left + 84, 58), UDim2.new(1, textW - 84, 0, 18), {
			TextColor3 = if blocked then Theme.Bad elseif buyable or rentable then Theme.Good else Theme.TextDim,
			TextSize = 14,
		})
	end

	-- Precio: grano de cacao grande para comprar y chico para la renta.
	local price = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -(buttonsW + 14), 0.5, -2),
		Size = UDim2.fromOffset(PRICE_W, 70),
		ZIndex = 4,
	})
	price.Parent = row
	local isElite = (info:GetAttribute("EnRenta") or 0) :: number > 0 and HouseRules.Owner(info) ~= nil
	if HouseRules.IsNobleResidence(info) then
		text(price, Strings.Get("HOUSE_FREE_FOR_NOBLES"), UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), {
			TextColor3 = Theme.TurquoiseDark,
			TextSize = 14,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
		})
	else
		local rent = if isElite then info:GetAttribute("EnRenta") else cityRentOf(info)
		if not isElite then
			cacao(20, UDim2.fromOffset(0, 5)).Parent = price
			text(price, Strings.Get("HOUSE_PRICE_CACAO", { price = priceOf(info) }), UDim2.fromOffset(24, 1), UDim2.new(1, -24, 0, 26), {
				FontFace = Theme.FontTitle,
				RichText = true,
				TextSize = 22,
			})
			text(price, Strings.Get("HOUSE_PRICE_BUY"), UDim2.fromOffset(24, 25), UDim2.new(1, -24, 0, 14), {
				TextColor3 = Theme.TextDim,
				TextSize = 11,
			})
		end
		-- Cacao chico = renta.
		local y = if isElite then 18 else 42
		cacao(13, UDim2.fromOffset(4, y + 3)).Parent = price
		text(price, Strings.Get("HOUSE_PRICE_RENT", { rent = rent }), UDim2.fromOffset(24, y), UDim2.new(1, -24, 0, 17), {
			TextSize = 13,
		})
		text(price, Strings.Get("HOUSE_PRICE_PERIOD", { m = Houses.RentPeriod // 60 }), UDim2.fromOffset(24, y + 15), UDim2.new(1, -24, 0, 14), {
			TextColor3 = Theme.TextDim,
			TextSize = 11,
		})
	end

	-- Sellos: Ver, Comprar, Rentar (en ese orden, de izquierda a derecha).
	local buttons = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -6, 0.5, -2),
		Size = UDim2.fromOffset(buttonsW, 34),
		ZIndex = 4,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, BUTTON_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	buttons.Parent = row
	local id = info:GetAttribute("CasaId")
	local size = UDim2.fromOffset(BUTTON_W, 34)
	local see = textButton(Strings.Get("HOUSE_BTN_SEE"), Theme.Track, size, function()
		mark(info)
		updateMarkers()
	end)
	see.LayoutOrder = 1
	see.Parent = buttons
	if blocked then
		return
	end
	if buyable then
		local b = textButton(Strings.Get("HOUSE_BTN_BUY"), Theme.GoldDark, size, function()
			switchToMine = true
			request("comprar", { casa = id })
		end)
		b.LayoutOrder = 2
		b.Parent = buttons
	end
	if rentable then
		local r = textButton(Strings.Get("HOUSE_BTN_RENT"), Theme.TurquoiseDark, size, function()
			switchToMine = true
			request("rentar", { casa = id })
		end)
		r.LayoutOrder = 3
		r.Parent = buttons
	end
end

local function buildSearch()
	local frame = body
	if not frame then
		return
	end
	-- Filtros
	local bar = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 30),
		ZIndex = 3,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	bar.Parent = frame
	for i, id in FILTERS do
		local key = if id == "Todas" then "HOUSE_FILTER_ALL" else Houses.Classes[i - 1].Name
		local on = filter == id
		local chip = textButton(Strings.Get(key), if on then Theme.GoldDark else Theme.Track, UDim2.fromOffset(if id == "MediaAlta" then 96 else 74, 26), function()
			filter = id
			HouseController.Refresh()
		end)
		chip.TextSize = 13
		chip.LayoutOrder = i
		chip.Parent = bar
	end
	local freeChip = textButton(Strings.Get(if onlyFree then "HOUSE_FILTER_FREE_ON" else "HOUSE_FILTER_FREE_OFF"),
		if onlyFree then Theme.TurquoiseDark else Theme.Track, UDim2.fromOffset(110, 26), function()
			onlyFree = not onlyFree
			HouseController.Refresh()
		end)
	freeChip.TextSize = 13
	freeChip.LayoutOrder = 99
	freeChip.Parent = bar

	-- Casas
	local list = {}
	for _, info in infos() do
		local letter = HouseRules.Letter(info)
		local class = letter and Houses.ClassOfLetter[letter]
		if filter ~= "Todas" and not (class and class.Id == filter) then
			continue
		end
		local _, buyable, rentable = statusOf(info)
		local focused = focusId ~= nil and info:GetAttribute("CasaId") == focusId
		if onlyFree and not (buyable or rentable or focused) then
			continue
		end
		table.insert(list, { info = info, d = distanceTo(info), focus = focused })
	end
	table.sort(list, function(a, b)
		if a.focus ~= b.focus then
			return a.focus
		end
		return a.d < b.d
	end)
	if #list == 0 then
		local row = rowFrame(1, 40)
		text(row, Strings.Get("HOUSE_NONE_FOUND"), UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), { TextColor3 = Theme.TextDim })
	end
	for i, entry in list do
		searchRow(i, entry.info)
	end
	local help = rowFrame(#list + 1, 44)
	bare(help)
	text(help, Strings.Get("HOUSE_SEARCH_HELP", { m = Houses.RentPeriod // 60 }), UDim2.fromOffset(6, 0), UDim2.new(1, -12, 1, 0), {
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
	})
end

---------------------------------------------------------------- Mi casa

local function toggle(parent: Instance, on: boolean, position: UDim2, onClick: () -> ()): TextButton
	local hit = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		AutoButtonColor = true,
		BackgroundColor3 = if on then Theme.TurquoiseDark else Theme.Track,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = position,
		Size = UDim2.fromOffset(64, 24),
		Text = Strings.Get(if on then "HOUSE_ON" else "HOUSE_OFF"),
		TextColor3 = if on then CREAM else INK,
		TextSize = 13,
		ZIndex = 4,
	}, {
		corner(0),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 1.5 }),
	})
	hit.Activated:Connect(onClick)
	hit.Parent = parent
	return hit
end

local function sectionTitle(order: number, value: string)
	local row = rowFrame(order, 26)
	bare(row)
	text(row, value, UDim2.fromOffset(4, 0), UDim2.new(1, -8, 1, 0), {
		FontFace = Theme.FontTitle,
		TextColor3 = SEAL_RED,
		TextSize = 18,
	})
end

local function buttonRow(order: number, items: { { key: string, color: Color3, onClick: () -> () } }): { TextButton }
	local row = rowFrame(order, 38)
	bare(row)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	local made = {}
	for i, item in items do
		local b = textButton(item.key, item.color, UDim2.new(1 / #items, -6, 1, 0), item.onClick)
		b.LayoutOrder = i
		b.Parent = row
		table.insert(made, b)
	end
	return made
end

local function textBox(parent: Instance, placeholder: string, position: UDim2, size: UDim2): TextBox
	local box = make("TextBox", {
		BackgroundColor3 = CREAM,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = Theme.Font,
		PlaceholderColor3 = Theme.TextDim,
		PlaceholderText = placeholder,
		Position = position,
		Size = size,
		Text = "",
		TextColor3 = Theme.Text,
		TextSize = 14,
		ZIndex = 4,
	}, {
		corner(0),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 1.5 }),
	})
	box.Parent = parent
	return box
end

local function buildMine()
	local mine = myHouses()
	if #mine == 0 then
		local row = rowFrame(1, 90)
		text(row, Strings.Get("HOUSE_NO_HOUSE"), UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 40), {
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
		})
		local go = textButton(Strings.Get("HOUSE_TAB_SEARCH"), Theme.TurquoiseDark, UDim2.fromOffset(180, 30), function()
			tab = "buscar"
			HouseController.Refresh()
		end)
		go.Position = UDim2.fromOffset(14, 52)
		go.Parent = row
		return
	end
	local selected = infoById(selectedId)
	if not selected or not table.find(mine, selected) then
		selected = mine[1]
		selectedId = mine[1]:GetAttribute("CasaId") :: number?
	end
	local info = selected :: Instance
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- Varias casas (Elite o Noble con casa): elegir cuál ver.
	if #mine > 1 then
		local bar = rowFrame(nextOrder(), 30)
		bare(bar)
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			Parent = bar,
		})
		for _, other in mine do
			local on = other == info
			local chip = textButton(`{HouseRules.Letter(other) or "?"}{other:GetAttribute("CasaId")}`,
				if on then Theme.GoldDark else Theme.Track, UDim2.fromOffset(70, 26), function()
					selectedId = other:GetAttribute("CasaId") :: number?
					confirmLeave = false
					HouseController.Refresh()
				end)
			chip.Parent = bar
		end
	end

	local id = info:GetAttribute("CasaId")
	local letter = HouseRules.Letter(info)
	local livesHere = HouseRules.Owner(info) == player.UserId
	local mode = info:GetAttribute("Modo")

	-- Tarjeta principal
	local card = rowFrame(nextOrder(), 128)
	local pic = photo(letter, 112, title(info))
	pic.Position = UDim2.fromOffset(8, 8)
	pic.Parent = card
	text(card, if livesHere
		then Strings.Get("HOUSE_OF", { name = player.DisplayName, title = title(info) })
		else title(info),
		UDim2.fromOffset(134, 12), UDim2.new(1, -144, 0, 24), { TextSize = 19 })
	local modeLabel = text(card, "", UDim2.fromOffset(134, 40), UDim2.new(1, -144, 0, 18), { TextColor3 = Theme.TextDim, TextSize = 14 })
	local plotsLabel = text(card, "", UDim2.fromOffset(134, 64), UDim2.new(1, -144, 0, 18), { TextSize = 14 })
	local plotBar = Kit.bar(Theme.Good, 11)
	plotBar.Track.Position = UDim2.fromOffset(134, 92)
	plotBar.Track.Size = UDim2.new(1, -150, 0, 14)
	plotBar.Track.ZIndex = 4
	plotBar.Track.BackgroundColor3 = Theme.Track
	make("UIStroke", { Color = INK, Thickness = 1.5, Parent = plotBar.Track })
	plotBar.Track.Parent = card
	table.insert(tickers, function()
		local t = Workspace:GetServerTimeNow()
		local due = info:GetAttribute("ProximoCobro")
		local left = if type(due) == "number" then due - t else 0
		local debt = info:GetAttribute("Deuda")
		if mode == "noble" then
			modeLabel.Text = Strings.Get("HOUSE_MODE_NOBLE")
		elseif mode == "renta" then
			modeLabel.Text = Strings.Get("HOUSE_MODE_CITY", { time = clock(left), rent = cityRentOf(info) })
		elseif mode == "rentaElite" then
			modeLabel.Text = Strings.Get("HOUSE_MODE_ELITE", {
				name = info:GetAttribute("TitularName") or "?",
				time = clock(left),
				rent = info:GetAttribute("RentaElite") or 0,
			})
		elseif not livesHere then
			modeLabel.Text = Strings.Get("HOUSE_MODE_TENANT", {
				name = info:GetAttribute("OwnerName") or "?",
				rent = info:GetAttribute("RentaElite") or 0,
			})
		else
			modeLabel.Text = Strings.Get("HOUSE_MODE_OWNED")
		end
		if type(debt) == "number" then
			modeLabel.Text = Strings.Get("HOUSE_MODE_DEBT", { rent = debt })
			modeLabel.TextColor3 = Theme.Bad
		else
			modeLabel.TextColor3 = Theme.TextDim
		end
		local total = (info:GetAttribute("NumSembrios") or 0) :: number
		local ready = (info:GetAttribute("SembriosListos") or 0) :: number
		local grow = (info:GetAttribute("SembriosCreciendo") or 0) :: number
		local empty = (info:GetAttribute("SembriosVacios") or total) :: number
		plotsLabel.Text = if total > 0
			then Strings.Get("HOUSE_PLOTS_LINE", { total = total, grow = grow, ready = ready, empty = empty })
			else Strings.Get("HOUSE_PLOTS_NONE")
		Kit.setFill(plotBar, if total > 0 then (grow + ready) / total else 0)
		plotBar.Text.Text = ""
	end)

	if livesHere then
		-- Acciones
		local items: { { key: string, color: Color3, onClick: () -> () } } = {
			{ key = Strings.Get("HOUSE_BTN_GO"), color = Theme.TurquoiseDark, onClick = function()
				request("ir")
			end },
			{ key = Strings.Get("HOUSE_BTN_MARK"), color = Theme.TurquoiseDark, onClick = function()
				mark(info)
				updateMarkers()
			end },
			{ key = Strings.Get("HOUSE_BTN_KICK"), color = Theme.TurquoiseDark, onClick = function()
				request("sacar", { casa = id })
			end },
		}
		if mode == "renta" then
			table.insert(items, { key = Strings.Get("HOUSE_BTN_BUY_IT", { price = priceOf(info) }), color = Theme.GoldDark, onClick = function()
				switchToMine = true
			request("comprar", { casa = id })
			end })
		end
		local made = buttonRow(nextOrder(), items)
		local goButton = made[1]
		table.insert(tickers, function()
			local ready = player:GetAttribute("CasaTpListo")
			local wait = if type(ready) == "number" then ready - Workspace:GetServerTimeNow() else 0
			goButton.Text = if wait > 0
				then Strings.Get("HOUSE_BTN_GO_WAIT", { time = clock(wait) })
				else Strings.Get("HOUSE_BTN_GO")
		end)

		-- Proponer compra al Elite
		if mode == "rentaElite" then
			local offerRow = rowFrame(nextOrder(), 40)
			text(offerRow, Strings.Get("HOUSE_OFFER_LABEL", { name = info:GetAttribute("TitularName") or "?" }),
				UDim2.fromOffset(10, 0), UDim2.new(0.5, -10, 1, 0), { TextSize = 13 })
			local box = textBox(offerRow, Strings.Get("HOUSE_OFFER_PLACEHOLDER", { price = priceOf(info) }),
				UDim2.new(0.5, 4, 0.5, -13), UDim2.new(0.25, -8, 0, 26))
			local send = textButton(Strings.Get("HOUSE_BTN_OFFER"), Theme.GoldDark, UDim2.new(0.25, -10, 0, 26), function()
				local amount = tonumber(box.Text) or priceOf(info)
				request("proponer", { casa = id, cantidad = math.floor(amount) })
			end)
			send.Position = UDim2.new(0.75, 2, 0.5, -13)
			send.Parent = offerRow
		end

		-- Puerta
		sectionTitle(nextOrder(), Strings.Get("HOUSE_DOOR"))
		local doorRow = rowFrame(nextOrder(), 36)
		text(doorRow, Strings.Get("HOUSE_OPEN_ALL"), UDim2.fromOffset(12, 0), UDim2.new(1, -90, 1, 0), { TextSize = 14 })
		local open = info:GetAttribute("AbiertaTodos") == true
		toggle(doorRow, open, UDim2.new(1, -10, 0.5, 0), function()
			request("abierta", { casa = id, on = not open })
		end)

		-- Llaves
		local keys = HouseRules.ParseIds(info:GetAttribute("Llaves"))
		sectionTitle(nextOrder(), Strings.Get("HOUSE_KEYS", { n = #keys, max = Houses.MaxKeys }))
		for _, userId in keys do
			local keyRow = rowFrame(nextOrder(), 34)
			text(keyRow, nameOf(userId), UDim2.fromOffset(12, 0), UDim2.new(0.28, -12, 1, 0), { TextSize = 14 })
			-- Permisos de la llave: sembrar en los sembríos y comer de la casa.
			local function permission(labelKey: string, x: number, on: boolean, op: string)
				text(keyRow, Strings.Get(labelKey), UDim2.new(x - 0.12, 0, 0, 0), UDim2.new(0.12, -6, 1, 0), {
					TextColor3 = Theme.TextDim,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Right,
				})
				toggle(keyRow, on, UDim2.new(x, 70, 0.5, 0), function()
					request(op, { casa = id, userId = userId, on = not on })
				end)
			end
			permission("HOUSE_KEY_FARM", 0.4, HouseRules.KeyCanFarm(info, userId), "llaveSiembra")
			permission("HOUSE_KEY_EAT", 0.62, HouseRules.KeyCanEat(info, userId), "llaveComida")
			local remove = textButton(Strings.Get("HOUSE_BTN_REMOVE_KEY"), RED, UDim2.new(0.15, -10, 0, 24), function()
				request("quitarLlave", { casa = id, userId = userId })
			end)
			remove.AnchorPoint = Vector2.new(1, 0.5)
			remove.Position = UDim2.new(1, -8, 0.5, 0)
			remove.TextSize = 12
			remove.Parent = keyRow
		end
		if #keys < Houses.MaxKeys then
			if pickingKey then
				local others = {}
				for _, other in Players:GetPlayers() do
					if other ~= player and not table.find(keys, other.UserId) then
						table.insert(others, other)
					end
				end
				table.sort(others, function(a, b)
					return a.DisplayName < b.DisplayName
				end)
				if #others == 0 then
					local row = rowFrame(nextOrder(), 30)
					text(row, Strings.Get("HOUSE_KEY_NOBODY"), UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), { TextColor3 = Theme.TextDim, TextSize = 13 })
				end
				for _, other in others do
					local row = rowFrame(nextOrder(), 32)
					text(row, other.DisplayName, UDim2.fromOffset(12, 0), UDim2.new(0.6, 0, 1, 0), { TextSize = 14 })
					local give = textButton(Strings.Get("HOUSE_BTN_GIVE_KEY"), Theme.TurquoiseDark, UDim2.new(0.3, 0, 0, 24), function()
						pickingKey = false
						request("llave", { casa = id, userId = other.UserId })
						HouseController.Refresh()
					end)
					give.AnchorPoint = Vector2.new(1, 0.5)
					give.Position = UDim2.new(1, -8, 0.5, 0)
					give.TextSize = 13
					give.Parent = row
				end
			end
			buttonRow(nextOrder(), {
				{ key = Strings.Get(if pickingKey then "HOUSE_BTN_KEY_CANCEL" else "HOUSE_BTN_ADD_KEY"), color = Theme.TurquoiseDark, onClick = function()
					pickingKey = not pickingKey
					HouseController.Refresh()
				end },
			})
		end
	end

	-- Elite: rentar esta casa a otros
	if HouseRules.Titular(info) == player.UserId and roleId() == "Elite" and mode ~= "noble" then
		sectionTitle(nextOrder(), Strings.Get("HOUSE_ELITE_SECTION"))
		local row = rowFrame(nextOrder(), 40)
		if livesHere then
			local listed = (info:GetAttribute("EnRenta") or 0) :: number
			text(row, if listed > 0
				then Strings.Get("HOUSE_ELITE_LISTED", { rent = listed })
				else Strings.Get("HOUSE_ELITE_NOT_LISTED"),
				UDim2.fromOffset(10, 0), UDim2.new(0.5, -10, 1, 0), { TextSize = 13, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
			local box = textBox(row, Strings.Get("HOUSE_ELITE_PLACEHOLDER", { rent = cityRentOf(info) }),
				UDim2.new(0.5, 4, 0.5, -13), UDim2.new(0.2, -8, 0, 26))
			local put = textButton(Strings.Get("HOUSE_BTN_LIST"), Theme.GoldDark, UDim2.new(0.15, -6, 0, 26), function()
				request("enRenta", { casa = id, precio = tonumber(box.Text) or cityRentOf(info) })
			end)
			put.Position = UDim2.new(0.7, 2, 0.5, -13)
			put.TextSize = 12
			put.Parent = row
			local stop = textButton(Strings.Get("HOUSE_BTN_UNLIST"), Theme.Track, UDim2.new(0.15, -10, 0, 26), function()
				request("enRenta", { casa = id, precio = 0 })
			end)
			stop.Position = UDim2.new(0.85, 2, 0.5, -13)
			stop.TextSize = 12
			stop.Parent = row
		else
			text(row, Strings.Get("HOUSE_MODE_TENANT", {
				name = info:GetAttribute("OwnerName") or "?",
				rent = info:GetAttribute("RentaElite") or 0,
			}), UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), { TextSize = 13 })
		end
	end

	-- Dejar la casa
	if mode ~= "noble" then
		buttonRow(nextOrder(), {
			{ key = Strings.Get(if confirmLeave then "HOUSE_BTN_LEAVE_SURE" else "HOUSE_BTN_LEAVE"), color = RED, onClick = function()
				if confirmLeave then
					confirmLeave = false
					request("dejar", { casa = id })
				else
					confirmLeave = true
					HouseController.Refresh()
				end
			end },
		})
	end
	for _, tick in tickers do
		tick()
	end
end

---------------------------------------------------------------- ventana

local function close()
	if gui then
		gui.Enabled = false
	end
	if viewer then
		viewer.Visible = false
	end
	focusId = nil
	pickingKey = false
	confirmLeave = false
end

local function fit()
	local screen = gui
	if not (screen and scale) then
		return
	end
	local view = screen.AbsoluteSize
	if view.X < 1 then
		local camera = Workspace.CurrentCamera
		view = if camera then camera.ViewportSize else Vector2.new(WIDTH, HEIGHT)
	end
	scale.Scale = math.clamp(math.min(view.X * 0.95 / WIDTH, view.Y * 0.92 / HEIGHT), 0.4, 1.15)
end

local function setTabLook()
	for id, b in tabButtons do
		local on = id == tab
		-- Pestaña activa = sello rojo; la otra, papel claro.
		b.BackgroundColor3 = if on then SEAL_RED else Theme.Track
		b.TextColor3 = if on then CREAM else INK
	end
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "Casas",
		DisplayOrder = 20,
		Enabled = false,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local uiScale = make("UIScale", {})
	scale = uiScale
	local panel = Kit.panel({
		Name = "Ventana",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- Un poco a la izquierda: en Studio el aviso de Rojo tapa los clics del lado derecho.
		Position = UDim2.fromScale(0.45, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
	})
	uiScale.Parent = panel
	-- Fondo de piedra de Max (assets/casas/Ventana_piedra.png) si ya está subido.
	local hasStone = Assets.Window ~= nil and Assets.Window ~= ""
	local inset = if hasStone then INSET else 18
	if hasStone then
		panel.BackgroundTransparency = 1
		for _, child in panel:GetChildren() do
			if child:IsA("UIStroke") or child.Name == "GoldLine" or child.Name == "Gem" then
				child:Destroy()
			end
		end
		make("ImageLabel", {
			Name = "Piedra",
			BackgroundTransparency = 1,
			Image = Assets.Window,
			Position = UDim2.fromOffset(-FRAME_OUT, -FRAME_OUT),
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(210, 210, 814, 814), -- Ventana_piedra 1024x1024
			SliceScale = SLICE,
			Size = UDim2.new(1, FRAME_OUT * 2, 1, FRAME_OUT * 2),
			ZIndex = 0,
			Parent = panel,
		})
	end
	-- Hoja de papel amate dentro del marco (assets/casas/Amate.png, se repite).
	-- Sin imagen subida queda como papel liso.
	local hasAmate = Assets.Amate ~= nil and Assets.Amate ~= ""
	local sheet = if hasStone then SHEET else 0
	-- Max (13-dic): papel claro y apenas con fibras para que no distraiga.
	make("ImageLabel", {
		Name = "Hoja",
		BackgroundColor3 = SHEET_COLOR,
		BorderSizePixel = 0,
		Image = if hasAmate then Assets.Amate else "",
		ImageTransparency = 0.78,
		Position = UDim2.fromOffset(sheet, sheet),
		ScaleType = Enum.ScaleType.Tile,
		Size = UDim2.new(1, -sheet * 2, 1, -sheet * 2),
		TileSize = UDim2.fromOffset(512, 512),
		ZIndex = 1,
		Parent = panel,
	}, {
		make("UIStroke", { Color = INK, Thickness = 2 }),
	})
	panel.Parent = screen

	-- Encabezado: título, pestañas y X en una franja de 36 px.
	-- Título en tinta y el glifo calli ("casa") de los códices junto a él.
	local heading = make("Frame", {
		Name = "Titulo",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(inset + 2, inset - 4),
		Size = UDim2.fromOffset(200, 40),
		ZIndex = 3,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	local titleLabel = label({
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Theme.FontTitle,
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, 40),
		Text = Strings.Get("HOUSE_MENU_TITLE"),
		TextSize = 34,
		ZIndex = 3,
	})
	titleLabel.Parent = heading
	if Assets.Calli ~= nil and Assets.Calli ~= "" then
		make("ImageLabel", {
			Name = "Calli",
			BackgroundTransparency = 1,
			Image = Assets.Calli,
			LayoutOrder = 2,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(38, 38),
			ZIndex = 3,
			Parent = heading,
		})
	end
	heading.Parent = panel
	local closeButton = make("TextButton", {
		Name = "Cerrar",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = SEAL_RED,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(1, -inset, 0, inset - 1),
		Size = UDim2.fromOffset(34, 34),
		Text = "X", -- las fuentes de Roblox no traen "✕"
		TextColor3 = CREAM,
		TextSize = 17,
		ZIndex = 3,
	}, { Kit.corner(17), make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 2 }) })
	closeButton.Activated:Connect(close)
	closeButton.Parent = panel

	local tabs = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, inset + 1),
		Size = UDim2.fromOffset(370, 32),
		ZIndex = 3,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
	})
	tabs.Parent = panel
	for _, entry in { { "buscar", "HOUSE_TAB_SEARCH" }, { "mia", "HOUSE_TAB_MINE" } } do
		local id, key = entry[1], entry[2]
		local b = textButton(Strings.Get(key), Theme.Track, UDim2.fromOffset(170, 32), function()
			tab = id
			confirmLeave = false
			HouseController.Refresh()
		end)
		b.TextSize = 15
		b.Parent = tabs
		tabButtons[id] = b
	end

	local scroll = make("ScrollingFrame", {
		Name = "Cuerpo",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(inset, inset + HEADER),
		ScrollBarImageColor3 = SEAL_RED,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Size = UDim2.new(1, -inset * 2, 1, -(inset * 2 + HEADER)),
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = 2,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 4) }),
	})
	scroll.Parent = panel
	body = scroll
	-- Greca escalonada roja bajo el encabezado (assets/casas/Greca.png, se
	-- repite) y una línea de tinta; sin imagen queda una franja roja.
	local hasGreca = Assets.Greca ~= nil and Assets.Greca ~= ""
	make("ImageLabel", {
		Name = "Greca",
		BackgroundColor3 = SEAL_RED,
		BackgroundTransparency = if hasGreca then 1 else 0,
		BorderSizePixel = 0,
		Image = if hasGreca then Assets.Greca else "",
		Position = UDim2.fromOffset(inset, inset + 40 + (if hasGreca then 0 else 7)),
		ScaleType = Enum.ScaleType.Tile,
		Size = UDim2.new(1, -inset * 2, 0, if hasGreca then 18 else 4),
		TileSize = UDim2.fromOffset(24, 18),
		ZIndex = 3,
		Parent = panel,
	})
	make("Frame", {
		Name = "Linea",
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(inset, inset + 60),
		Size = UDim2.new(1, -inset * 2, 0, 2),
		ZIndex = 3,
		Parent = panel,
	})
	viewer = buildViewer(panel)

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local shownTab = ""

function HouseController.Refresh()
	local frame = body
	if not (gui and gui.Enabled and frame) then
		return
	end
	-- Al redibujar la misma pestaña se queda donde ibas en la lista.
	if switchToMine and tab == "buscar" and residence() then
		switchToMine = false
		tab = "mia"
	end
	local keep = if shownTab == tab then frame.CanvasPosition else Vector2.zero
	shownTab = tab
	setTabLook()
	clearBody()
	if tab == "buscar" then
		buildSearch()
	else
		buildMine()
	end
	task.defer(function()
		frame.CanvasPosition = keep
	end)
end

function HouseController.Open(whichTab: string?, focus: number?)
	if not gui then
		gui = build()
	end
	tab = whichTab or (if residence() then "mia" else "buscar")
	focusId = focus
	shownTab = ""
	fit()
	;(gui :: ScreenGui).Enabled = true
	HouseController.Refresh()
end

function HouseController.Toggle()
	if gui and gui.Enabled then
		close()
	else
		HouseController.Open()
	end
end

-- Algo cambió en las casas: se redibuja en un momento (no a cada atributo),
-- y no mientras escribes en una caja de texto.
local function markDirty()
	dirty = true
end

---------------------------------------------------------------- muebles

-- Muebles y petates de casas ajenas: se apagan solo para este jugador.
local disabledByUs: { [ProximityPrompt]: boolean } = {}

-- Muebles con comida o bebida (Config.Needs): piden permiso de comer.
local function isFood(point: Instance): boolean
	local model = point:FindFirstAncestorOfClass("Model")
	local kind = point:GetAttribute("Tipo")
	local effects = (model and Needs.Furniture.ByModel[model.Name])
		or (type(kind) == "string" and Needs.Furniture.ByType[kind])
		or nil
	return effects ~= nil and (effects.Hunger ~= nil or effects.Thirst ~= nil)
end

local function applyFurniture(point: Instance)
	local house = HouseRules.HouseOf(point)
	if not house then
		return
	end
	local allowed = HouseRules.CanEnter(house, player.UserId)
		and (not isFood(point) or HouseRules.CanEat(house, player.UserId))
	for _, prompt in point:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then
			if not allowed and prompt.Enabled then
				prompt.Enabled = false
				disabledByUs[prompt] = true
			elseif allowed and disabledByUs[prompt] then
				disabledByUs[prompt] = nil
				prompt.Enabled = true
			end
		end
	end
	if point:IsA("ProximityPrompt") then
		if not allowed and point.Enabled then
			point.Enabled = false
			disabledByUs[point] = true
		elseif allowed and disabledByUs[point] then
			disabledByUs[point] = nil
			point.Enabled = true
		end
	end
end

local function applyHouseFurniture(house: Instance)
	for _, point in CollectionService:GetTagged(FURNITURE_TAG) do
		if point:IsDescendantOf(house) then
			applyFurniture(point)
		end
	end
end

local function watchHouse(house: Instance)
	for _, name in { "OwnerUserId", "Llaves", "LlavesComida", "AbiertaTodos" } do
		house:GetAttributeChangedSignal(name):Connect(function()
			applyHouseFurniture(house)
		end)
	end
end

---------------------------------------------------------------- fotos (Studio)

-- /foto <letra> (solo Studio, HouseService) pone el atributo FotoCasa: la
-- cámara se queda fija viendo esa casa y se esconde el HUD para tomar la foto
-- del menú. /foto solo lo regresa todo.
local photoHidden: { ScreenGui } = {}

local function photoCamera()
	local camera = Workspace.CurrentCamera
	local id = player:GetAttribute("FotoCasa")
	if type(id) ~= "number" then
		camera.CameraType = Enum.CameraType.Custom
		for _, screen in photoHidden do
			screen.Enabled = true
		end
		table.clear(photoHidden)
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
		end)
		return
	end
	local casas = Workspace:FindFirstChild("Casas")
	local house: Instance? = nil
	for _ = 1, 20 do
		for _, child in (if casas then casas:GetChildren() else {}) do
			if child:GetAttribute("CasaId") == id then
				house = child
			end
		end
		if house then
			break
		end
		task.wait(0.25)
	end
	if not (house and house:IsA("Model")) then
		return
	end
	for _, screen in player:WaitForChild("PlayerGui"):GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			screen.Enabled = false
			table.insert(photoHidden, screen)
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true) -- para pedir la siguiente
	end)
	local box, size = house:GetBoundingBox()
	local pivot = house:GetPivot()
	local d = math.max(size.X, size.Z) * 0.95
	local from = box.Position + pivot.LookVector * d + pivot.RightVector * d * 0.55 + Vector3.new(0, d * 0.55, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(from, box.Position - Vector3.new(0, size.Y * 0.15, 0))
end

---------------------------------------------------------------- arranque

function HouseController.Start()
	player:GetAttributeChangedSignal("FotoCasa"):Connect(function()
		task.spawn(photoCamera)
	end)
	infoFolder = ReplicatedStorage:WaitForChild("CasasInfo", 60)
	if infoFolder then
		local function watchInfo(info: Instance)
			info.AttributeChanged:Connect(function(name)
				-- Sembríos y cobro de renta se actualizan solos (tickers).
				if string.sub(name, 1, 8) ~= "Sembrios" and name ~= "ProximoCobro" then
					markDirty()
				end
			end)
		end
		for _, info in infoFolder:GetChildren() do
			watchInfo(info)
		end
		infoFolder.ChildAdded:Connect(function(info)
			watchInfo(info)
			markDirty()
		end)
	end
	GameState.Changed("PriceIndex"):Connect(markDirty)
	player:GetPropertyChangedSignal("Team"):Connect(markDirty)
	Players.PlayerAdded:Connect(markDirty)
	Players.PlayerRemoving:Connect(markDirty)

	-- /menucasa (solo Studio) abre el menú desde el chat.
	player:GetAttributeChangedSignal("AbrirMenuCasa"):Connect(function()
		HouseController.Open()
	end)

	-- [E] en la puerta de una casa libre abre el menú en esa casa.
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local aviso = prompt.Parent
		local door = aviso and aviso.Parent
		if door and CollectionService:HasTag(door, Tags.HouseDoor) and DoorRules.IsForSale(door) then
			local house = door.Parent
			local id = house and house:GetAttribute("CasaId")
			HouseController.Open("buscar", if type(id) == "number" then id else nil)
		end
	end)

	-- Muebles de las casas (con StreamingEnabled van llegando al acercarse).
	for _, point in CollectionService:GetTagged(FURNITURE_TAG) do
		applyFurniture(point)
	end
	CollectionService:GetInstanceAddedSignal(FURNITURE_TAG):Connect(function(point)
		task.defer(applyFurniture, point)
	end)
	local casas = Workspace:WaitForChild("Casas", 60)
	if casas then
		for _, house in casas:GetChildren() do
			watchHouse(house)
		end
		casas.ChildAdded:Connect(watchHouse)
	end

	local lastMarkers = 0
	while true do
		task.wait(0.25)
		local open = gui ~= nil and gui.Enabled
		if open then
			fit()
			if dirty and not UserInputService:GetFocusedTextBox() then
				dirty = false
				HouseController.Refresh()
			end
			for _, tick in tickers do
				tick()
			end
		end
		if os.clock() - lastMarkers > 1 then
			lastMarkers = os.clock()
			updateMarkers()
		end
	end
end

return HouseController
