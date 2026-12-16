--!strict
-- Icono 3D de un objeto del inventario: un ViewportFrame con la copia de su
-- pieza (ReplicatedStorage.ObjetosVista, la pone InventoryService) y una
-- cámara que la encuadra. Así no hacen falta imágenes subidas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemIcon = {}

export type Icon = {
	Frame: ViewportFrame,
	Set: (model: string?) -> (),
}

function ItemIcon.new(parent: GuiObject): Icon
	local frame = Instance.new("ViewportFrame")
	frame.Name = "ItemView"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.9, 0.9)
	frame.Ambient = Color3.fromRGB(200, 200, 200)
	frame.LightColor = Color3.fromRGB(255, 244, 226)
	frame.LightDirection = Vector3.new(-1, -1.5, -1)
	frame.ZIndex = 3
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent

	local current: string? = nil
	local piece: BasePart? = nil

	local function set(model: string?)
		if model == current then
			return
		end
		current = model
		if piece then
			piece:Destroy()
			piece = nil
		end
		local folder = ReplicatedStorage:FindFirstChild("ObjetosVista")
		local template = model and folder and folder:FindFirstChild(model)
		if not (template and template:IsA("BasePart")) then
			return
		end
		local copy = template:Clone()
		-- Piezas armadas con varias partes (la antorcha): en el ViewportFrame no
		-- hay física, así que las soldaduras no las mueven; se mueven a mano.
		local inner: { { part: BasePart, offset: CFrame } } = {}
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(inner, { part = d, offset = copy.CFrame:ToObjectSpace(d.CFrame) })
			end
		end
		-- Las piezas largas (la coa) se ven en diagonal para que llenen la casilla.
		local size = copy.Size
		local long = size.Y > 2.5 * math.max(size.X, size.Z)
		copy.CFrame = if long then CFrame.Angles(0, 0, math.rad(-40)) else CFrame.new()
		for _, entry in inner do
			entry.part.CFrame = copy.CFrame * entry.offset
		end
		copy.Parent = frame
		piece = copy
		-- Encuadre: de frente y un poco desde arriba, a la distancia que
		-- deja ver la pieza completa.
		local radius = copy.Size.Magnitude / 2
		local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.05
		local direction = Vector3.new(0.55, 0.45, 1).Unit
		camera.CFrame = CFrame.lookAt(direction * distance, Vector3.zero)
	end

	return { Frame = frame, Set = set }
end

return ItemIcon
