--!strict
-- Antorcha personal (Maxi, 15-dic): todos los roles nacen con ella en la
-- casilla 1 de la barra y la coa va en la 2 (Config.Agriculture.StartItems).
--
-- Se arma con piezas de Roblox desde el código (no hace falta Blender):
--   * palo de madera,
--   * mango envuelto en manta de algodón con dos cintas rojas de grana cochinilla,
--   * cabeza de rajas de ocote (pino resinoso) amarradas con cordel de ixtle,
--   * brasa encendida (Neon) con el Fire de Roblox y una PointLight sin sombras.
-- Son 15 piezas simples, sin texturas ni mallas: ligero para celular.
--
--   Torch.Build() --> Part "Antorcha_Mano": raíz invisible, larga en Y, con las
--                     piezas soldadas adentro y el atributo Grip (cómo se agarra).
-- TorchService la deja en ServerStorage.Agricultura.Objetos (si ya hay una pieza
-- con ese nombre, p. ej. un modelo de Blender, se respeta) e InventoryService la
-- clona como Handle de la Tool, igual que la coa. TorchController (cliente) hace
-- la pose, el "prender" al sacarla, el titileo y la luz de noche.

local Torch = {}

Torch.ItemId = "Antorcha" -- Id en Config.Agriculture.Items
Torch.Model = "Antorcha_Mano" -- nombre de la pieza en ServerStorage.Agricultura.Objetos
Torch.EmberName = "Brasa_Viva" -- pieza con el Fire y la PointLight

-- Luz de la antorcha. De noche (Clock.AreLightsOn, 18:40 a 6:20) alumbra el
-- camino; de día casi no se nota, como un fuego de verdad bajo el sol.
Torch.Light = {
	Color = Color3.fromRGB(255, 164, 92),
	NightRange = 22,
	NightBrightness = 1.15,
	DayRange = 12,
	DayBrightness = 0.35,
	Flicker = 0.12, -- ± fracción del brillo
	FlickerSpeed = 5, -- qué tan rápido titila
}

-- Fuego de Roblox (regla de Max: antorchas con Fire, no partículas).
Torch.Fire = {
	Size = 2, -- el mínimo de Roblox
	Heat = 6,
	Color = Color3.fromRGB(255, 132, 44),
	SecondaryColor = Color3.fromRGB(255, 62, 16),
}

-- Pose del brazo derecho (R15), en grados sobre la pose normal de Roblox
-- al traer una herramienta (brazo al frente).
--   HoldAngle: negativo = brazo más abajo; la antorcha se inclina un poco
--              hacia adelante, como alumbrando el camino.
--   LiftAngle: al sacarla, el brazo la levanta este tanto y se asienta.
Torch.Pose = {
	HoldAngle = -14,
	LiftAngle = 16,
	EquipTime = 0.45, -- segundos del gesto al sacarla
	IgniteTime = 0.5, -- segundos en que la luz y la llama crecen
}

-- Para celulares: de las antorchas de OTROS jugadores solo las más cercanas
-- alumbran; muy lejos también se quita la llama. La tuya siempre alumbra.
Torch.Cull = {
	MaxOtherLights = 6,
	LightDistance = 220,
	FireDistance = 260,
	CheckEvery = 0.5,
}

---------------------------------------------------------------- modelo

-- Medidas en studs (personaje R15 ~5.5 de alto). Y = a lo largo del palo,
-- 0 = centro de la raíz. La mano agarra el centro del envoltorio de tela.
local LENGTH = 2.8
local GRIP_Y = -0.75

local WOOD = Color3.fromRGB(112, 76, 46)
local COTTON = Color3.fromRGB(226, 210, 176)
local GRANA = Color3.fromRGB(160, 36, 34)
local RESIN = Color3.fromRGB(74, 44, 22)
local OCOTE_A = Color3.fromRGB(156, 100, 48)
local OCOTE_B = Color3.fromRGB(134, 84, 38)
local IXTLE = Color3.fromRGB(190, 164, 116)
local EMBER = Color3.fromRGB(255, 116, 32)
local EMBER_HOT = Color3.fromRGB(255, 176, 70)

local function piece(root: BasePart, name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = root
	return part
end

-- Cilindro parado (los cilindros de Roblox van a lo largo de X).
local function upright(y: number): CFrame
	return CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
end

local function cylinder(root: BasePart, name: string, y: number, length: number, diameter: number, color: Color3, material: Enum.Material): Part
	return piece(root, name, Enum.PartType.Cylinder, Vector3.new(length, diameter, diameter), upright(y), color, material)
end

function Torch.Build(): Part
	local root = Instance.new("Part")
	root.Name = Torch.Model
	root.Size = Vector3.new(0.45, LENGTH, 0.45)
	root.CFrame = CFrame.new()
	root.Transparency = 1
	root.Anchored = false
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.CastShadow = false
	-- Handle.CFrame = mano * Grip⁻¹: la mano queda en el envoltorio y la
	-- cabeza arriba (con giro 0 la pieza larga en Y sale parada, como la coa).
	root:SetAttribute("Grip", CFrame.new(0, GRIP_Y, 0))

	-- Palo
	cylinder(root, "Palo", -0.15, 2.5, 0.2, WOOD, Enum.Material.Wood)
	-- Mango: manta de algodón y cintas de grana
	cylinder(root, "Envoltorio", GRIP_Y, 0.62, 0.25, COTTON, Enum.Material.Fabric)
	cylinder(root, "Cinta_Abajo", GRIP_Y - 0.31, 0.07, 0.275, GRANA, Enum.Material.Fabric)
	cylinder(root, "Cinta_Arriba", GRIP_Y + 0.31, 0.07, 0.275, GRANA, Enum.Material.Fabric)
	-- Cabeza: núcleo de resina, rajas de ocote alrededor y dos amarres de ixtle
	cylinder(root, "Resina", 1.05, 0.62, 0.34, RESIN, Enum.Material.Wood)
	local splinters = 5
	for index = 1, splinters do
		local angle = (index - 0.5) / splinters * math.pi * 2
		local position = Vector3.new(math.cos(angle) * 0.16, 1.04, math.sin(angle) * 0.16)
		-- Ry(-angle) apunta X hacia afuera; Rz negativo abre la punta hacia afuera.
		local cframe = CFrame.new(position) * CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, math.rad(-7))
		piece(
			root,
			"Ocote_" .. index,
			Enum.PartType.Block,
			Vector3.new(0.1, 0.84, 0.13),
			cframe,
			if index % 2 == 0 then OCOTE_B else OCOTE_A,
			Enum.Material.Wood
		)
	end
	cylinder(root, "Amarre_Abajo", 0.8, 0.06, 0.42, IXTLE, Enum.Material.Fabric)
	cylinder(root, "Amarre_Arriba", 1.12, 0.06, 0.44, IXTLE, Enum.Material.Fabric)
	-- Brasa: la punta encendida (Neon brilla aunque sea de día)
	local ember = cylinder(root, "Brasa", 1.36, 0.1, 0.34, EMBER, Enum.Material.Neon)
	ember.Transparency = 0.05
	-- El fuego y la luz van en esta pieza (solo girada en Y): así la llama
	-- sale hacia arriba del palo; en el disco girado saldría de lado.
	local hot = piece(
		root,
		Torch.EmberName,
		Enum.PartType.Block,
		Vector3.new(0.2, 0.12, 0.2),
		CFrame.new(0, 1.42, 0) * CFrame.Angles(0, math.rad(45), 0),
		EMBER_HOT,
		Enum.Material.Neon
	)
	hot.Transparency = 0.1

	local fire = Instance.new("Fire")
	fire.Name = "Llama"
	fire.Size = Torch.Fire.Size
	fire.Heat = Torch.Fire.Heat
	fire.Color = Torch.Fire.Color
	fire.SecondaryColor = Torch.Fire.SecondaryColor
	fire.Parent = hot

	local light = Instance.new("PointLight")
	light.Name = "Luz"
	light.Color = Torch.Light.Color
	light.Range = Torch.Light.NightRange
	light.Brightness = Torch.Light.NightBrightness
	light.Shadows = false
	light.Parent = hot

	return root
end

return Torch
