-- HacerAccesorios.lua: convierte las mallas importadas de la vestimenta en Accessory.
-- 1) Importa los .glb de la carpeta glb (Gestor de recursos o Importar 3D). Pueden quedar en Workspace.
-- 2) Pega esto en la barra de comandos con SOLO_LISTAR = true y Ctrl+Enter: dice qué encontró.
-- 3) Cámbialo a false y vuelve a correrlo. Quedan en ServerStorage.Vestimenta (las viejas van a
--    ServerStorage._Respaldo_Vestimenta). Re-ejecutable.
local SOLO_LISTAR = true

local PIEZAS = { -- nombre, punto de unión, posición del punto respecto al centro de la malla (studs), tipo
	{ "Bandera_General", "BodyBackAttachment", Vector3.new(-0.0, -2.1248, -0.1121), "Back" },
	{ "Bolsa_Copal", "LeftGripAttachment", Vector3.new(-0.0, 0.4675, 0.05), "Unknown" },
	{ "Capa_Corta_Blanca", "BodyBackAttachment", Vector3.new(-0.0, -0.2289, 0.3444), "Back" },
	{ "Capa_Elite", "BodyBackAttachment", Vector3.new(-0.0, 0.195, 0.3444), "Back" },
	{ "Capa_Emperador", "BodyBackAttachment", Vector3.new(-0.0, 0.445, 0.3444), "Back" },
	{ "Capa_Noble", "BodyBackAttachment", Vector3.new(-0.0, 0.345, 0.3444), "Back" },
	{ "Capa_Sabio", "BodyBackAttachment", Vector3.new(-0.0, 0.345, 0.3444), "Back" },
	{ "Casco_Aguila", "HatAttachment", Vector3.new(0.0031, 0.3116, 0.1143), "Hat" },
	{ "Casco_Jaguar", "HatAttachment", Vector3.new(-0.0028, 0.5534, 0.2078), "Hat" },
	{ "Codice", "LeftGripAttachment", Vector3.new(0.12, -0.3025, 0.15), "Unknown" },
	{ "Collar_Jade", "NeckAttachment", Vector3.new(-0.0, 0.5125, 0.1061), "Neck" },
	{ "Collar_Oro", "NeckAttachment", Vector3.new(-0.0, 0.395, 0.1058), "Neck" },
	{ "Cuerda_Der", "RightGripAttachment", Vector3.new(-0.0, -0.4664, 0.0514), "Unknown" },
	{ "Cuerda_Izq", "LeftGripAttachment", Vector3.new(-0.0, -0.4664, 0.0514), "Unknown" },
	{ "Escudo_General", "LeftGripAttachment", Vector3.new(0.25, -0.0515, 0.05), "Unknown" },
	{ "Escudo_Guerrero", "BodyBackAttachment", Vector3.new(0.25, 0.2988, -0.19), "Back" },
	{ "Lanza", "RightGripAttachment", Vector3.new(-0.0, -1.9875, 0.05), "Unknown" },
	{ "Macuahuitl", "BodyBackAttachment", Vector3.new(0.021, -0.1933, -0.08), "Back" },
	{ "Orejeras_Barro", "FaceCenterAttachment", Vector3.new(-0.0, 0.06, -0.04), "Face" },
	{ "Orejeras_Jade", "FaceCenterAttachment", Vector3.new(-0.0, 0.234, -0.04), "Face" },
	{ "Orejeras_Obsidiana", "FaceCenterAttachment", Vector3.new(-0.0, 0.06, -0.04), "Face" },
	{ "Orejeras_Oro", "FaceCenterAttachment", Vector3.new(-0.0, 0.234, -0.04), "Face" },
	{ "Orejeras_Simples", "FaceCenterAttachment", Vector3.new(-0.0, 0.06, -0.04), "Face" },
	{ "Tocado_Diadema", "HatAttachment", Vector3.new(-0.0, 0.5162, -0.0538), "Hat" },
	{ "Tocado_Guardia", "HatAttachment", Vector3.new(-0.0, 0.2122, -0.1686), "Hat" },
	{ "Tocado_Penacho", "HatAttachment", Vector3.new(-0.0267, -0.9381, -0.4246), "Hat" },
	{ "Tocado_Quetzal", "HatAttachment", Vector3.new(0.023, -0.5592, -0.7644), "Hat" },
}

local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

-- Giro de cada punto de unión en un R15 real (los de las manos vienen girados).
local giro = {}
local okRig, rig = pcall(function()
	return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
end)
if okRig and rig then
	for _, a in rig:GetDescendants() do
		if a:IsA("Attachment") then
			giro[a.Name] = a.CFrame.Rotation
		end
	end
	rig:Destroy()
else
	giro.RightGripAttachment = CFrame.Angles(math.rad(-90), 0, 0)
	giro.LeftGripAttachment = CFrame.Angles(math.rad(-90), 0, 0)
end

local function buscar(nombre)
	for _, raiz in { workspace, ServerStorage } do
		for _, d in raiz:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == nombre and not d:FindFirstAncestorOfClass("Accessory") then
				return d
			end
		end
	end
	return nil
end

local destino = ServerStorage:FindFirstChild("Vestimenta") or Instance.new("Folder")
destino.Name = "Vestimenta"
destino.Parent = ServerStorage
local respaldo = ServerStorage:FindFirstChild("_Respaldo_Vestimenta") or Instance.new("Folder")
respaldo.Name = "_Respaldo_Vestimenta"

local hechos, faltan = {}, {}
for _, p in PIEZAS do
	local nombre, punto, offset, tipo = p[1], p[2], p[3], p[4]
	local malla = buscar(nombre)
	if not malla then
		table.insert(faltan, nombre)
		continue
	end
	table.insert(hechos, nombre .. " (" .. malla:GetFullName() .. ")")
	if SOLO_LISTAR then
		continue
	end
	local viejo = destino:FindFirstChild(nombre)
	if viejo then
		respaldo.Parent = ServerStorage
		viejo.Parent = respaldo
	end
	local modeloImportado = malla.Parent
	local acc = Instance.new("Accessory")
	acc.Name = nombre
	pcall(function()
		acc.AccessoryType = Enum.AccessoryType[tipo]
	end)
	malla.Name = "Handle"
	malla.Anchored = false
	malla.CanCollide = false
	malla.CanTouch = false
	malla.CanQuery = false
	malla.Massless = true
	malla.Parent = acc
	local at = Instance.new("Attachment")
	at.Name = punto
	at.CFrame = CFrame.new(offset) * (giro[punto] or CFrame.identity)
	at.Parent = malla
	acc.Parent = destino
	if modeloImportado and modeloImportado:IsA("Model") and #modeloImportado:GetDescendants() == 0 then
		modeloImportado:Destroy()
	end
end

local informe = string.format("SOLO_LISTAR=%s | listas %d: %s | faltan %d: %s", tostring(SOLO_LISTAR), #hechos,
	table.concat(hechos, ", "), #faltan, table.concat(faltan, ", "))
print("[Vestimenta] " .. informe)
local m = ServerStorage:FindFirstChild("_Informe_Claude") or Instance.new("ModuleScript")
m.Name = "_Informe_Claude"
m.Source = "return [==[" .. informe .. "]==]"
m.Parent = ServerStorage
