-- PuestosStudio: reacomoda los puestos de comida y las nopaleras de la plaza del
-- mercado (Max, 15-dic: "los de comida están muy pegados uno enfrente de otro y
-- muy recargados al lado del puerto; céntralos más y aléjalos más"). Max eligió el plan B.
--
-- Se corre en la barra de comandos de Studio, en modo edición (no en Play).
-- Solo mueve los modelos que ya existen (Workspace.Puestos_Comida.Puesto_1..8 y
-- Workspace.Nopaleras.Nopalera_1..4) con PivotTo: los asientos, el fogón y todo
-- lo de adentro se mueve con ellos. No borra nada.
--
--   _G.PUESTOS_PLAN = "B"   -- "B" (2 filas de 3, la que eligió Max) o "A" (calle de la escalinata al puerto)
--   _G.PUESTOS("ensayo")    -- pone cajas verdes transparentes donde quedarían (no mueve nada)
--   _G.PUESTOS("aplicar")   -- los mueve; guarda dónde estaban en el atributo _PivoteAntes
--   _G.PUESTOS("deshacer")  -- los regresa a donde estaban antes de "aplicar"
--   _G.PUESTOS("limpiar")   -- quita las cajas del ensayo
--
-- Plaza: piso y 60, x 705-987, z 815-967; eje del mercado x 845.6 (escalinata
-- norte y paso al embarcadero del sur). Medidas tomadas de MALLAS.rbxl (15-dic).

local Workspace = game:GetService("Workspace")

local C = 845.6
local ZN, ZS, ZSS = 844.9, 937.1, 920.7 -- fila norte (mira al sur), fila sur (mira al norte), chicos de la fila sur
local XI, XO = 33.6, 78.6 -- A: puestos junto al paso central y de las puntas
local XB = 45.0 -- B: distancia entre puestos de una fila

-- [número del puesto] = { x, z, giro en grados } (giro 0 = el comedor mira al norte)
local PLANES = {
	A = {
		[1] = { C - XO, ZN, 180 }, -- Tamales
		[2] = { C - XI, ZN, 180 }, -- Atole
		[5] = { C + XI, ZN, 180 }, -- Tacos
		[3] = { C + XO, ZN, 180 }, -- Caldo
		[7] = { C - XO, ZSS, 0 }, -- Agua de chía
		[4] = { C - XI, ZS, 0 }, -- Guisado
		[6] = { C + XI, ZS, 0 }, -- Elotes
		[8] = { C + XO, ZSS, 0 }, -- Agua de tuna
	},
	B = {
		[4] = { C - XB, ZN, 180 }, -- Guisado
		[5] = { C, ZN, 180 }, -- Tacos
		[6] = { C + XB, ZN, 180 }, -- Elotes
		[1] = { C - XB, ZS, 0 }, -- Tamales
		[2] = { C, ZS, 0 }, -- Atole
		[3] = { C + XB, ZS, 0 }, -- Caldo
		[7] = { C - 75.6, 891, -90 }, -- Agua de chía, mira al centro
		[8] = { C + 75.6, 891, 90 }, -- Agua de tuna, mira al centro
	},
}
-- Nopaleras a las esquinas de la plaza (conservan su giro).
local NOPALERAS = {
	[1] = { 729, 840 },
	[2] = { 962, 840 },
	[3] = { 962, 942 },
	[4] = { 729, 942 },
}
-- Tamaño de cada puesto para las cajas del ensayo: ancho, fondo, y cuánto
-- sale el comedor hacia el frente desde el pivote.
local BIG = { 27.2, 28.0, 21.1 }
local SMALL = { 12.0, 9.3, 4.7 }
local ATTR = "_PivoteAntes"

local function stall(n: number): Model?
	local folder = Workspace:FindFirstChild("Puestos_Comida")
	if not folder then
		return nil
	end
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and (model:GetAttribute("Puesto") == n or model.Name == "Puesto_" .. n) then
			return model
		end
	end
	return nil
end

local function nopalera(n: number): Model?
	local folder = Workspace:FindFirstChild("Nopaleras")
	local model = folder and folder:FindFirstChild("Nopalera_" .. n)
	return if model and model:IsA("Model") then model else nil
end

local function target(model: Model, x: number, z: number, giro: number?): CFrame
	local pivot = model:GetPivot()
	if giro then
		return CFrame.new(x, pivot.Position.Y, z) * CFrame.Angles(0, math.rad(giro), 0)
	end
	return CFrame.new(x, pivot.Position.Y, z) * pivot.Rotation
end

local function each(fn: (Model, CFrame, string) -> ())
	local plan = PLANES[_G.PUESTOS_PLAN or "B"]
	assert(plan, "PUESTOS_PLAN debe ser \"A\" o \"B\"")
	for n, spot in plan do
		local model = stall(n)
		if model then
			fn(model, target(model, spot[1], spot[2], spot[3]), if n >= 7 then "chico" else "grande")
		else
			warn("[Puestos] no encontré el puesto " .. n)
		end
	end
	for n, spot in NOPALERAS do
		local model = nopalera(n)
		if model then
			fn(model, target(model, spot[1], spot[2], nil), "nopal")
		else
			warn("[Puestos] no encontré Nopalera_" .. n)
		end
	end
end

local function clean()
	local old = Workspace:FindFirstChild("_Ensayo_Puestos")
	if old then
		old:Destroy()
	end
end

_G.PUESTOS = function(action: string)
	if action == "ensayo" then
		clean()
		local folder = Instance.new("Folder")
		folder.Name = "_Ensayo_Puestos"
		each(function(model, cf, kind)
			local box = Instance.new("Part")
			box.Name = model.Name
			box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = true, false, false, false
			box.Material = Enum.Material.ForceField
			box.Color = if kind == "nopal" then Color3.fromRGB(60, 200, 90) else Color3.fromRGB(80, 230, 120)
			if kind == "nopal" then
				box.Size = Vector3.new(7, 6, 7)
				box.CFrame = cf * CFrame.new(0, 3, 0)
			else
				local size = if kind == "chico" then SMALL else BIG
				box.Size = Vector3.new(size[1], 12, size[2])
				-- el comedor (frente) sale hacia -Z del pivote
				box.CFrame = cf * CFrame.new(0, 6, -(size[3] - size[2] / 2))
			end
			box.Parent = folder
		end)
		folder.Parent = Workspace
		print("[Puestos] ensayo del plan " .. (_G.PUESTOS_PLAN or "B") .. ": cajas en Workspace._Ensayo_Puestos")
	elseif action == "aplicar" then
		clean()
		local moved = 0
		each(function(model, cf)
			if model:GetAttribute(ATTR) == nil then
				model:SetAttribute(ATTR, model:GetPivot())
			end
			model:PivotTo(cf)
			moved += 1
		end)
		print("[Puestos] movidos " .. moved .. " modelos (plan " .. (_G.PUESTOS_PLAN or "B") .. "). Guarda el lugar si te gusta.")
	elseif action == "deshacer" then
		local back = 0
		for _, name in { "Puestos_Comida", "Nopaleras" } do
			local folder = Workspace:FindFirstChild(name)
			for _, model in (if folder then folder:GetChildren() else {}) do
				local before = model:GetAttribute(ATTR)
				if model:IsA("Model") and typeof(before) == "CFrame" then
					model:PivotTo(before)
					model:SetAttribute(ATTR, nil)
					back += 1
				end
			end
		end
		print("[Puestos] regresados " .. back .. " modelos a donde estaban")
	elseif action == "limpiar" then
		clean()
	else
		warn("[Puestos] usa _G.PUESTOS(\"ensayo\" | \"aplicar\" | \"deshacer\" | \"limpiar\")")
	end
end

print("[Puestos] listo: _G.PUESTOS_PLAN = \"A\" o \"B\"; luego _G.PUESTOS(\"ensayo\"), (\"aplicar\") o (\"deshacer\")")
