-- HacerAccesorios.lua: convierte las mallas importadas de la vestimenta en Accessory.
-- 1) Importa los .glb de la carpeta glb (Gestor de recursos o Importar 3D). Pueden quedar en Workspace.
-- 2) Pega esto en la barra de comandos con SOLO_LISTAR = true y Ctrl+Enter: dice qué encontró.
-- 3) Cámbialo a false y vuelve a correrlo. Quedan en ServerStorage.Vestimenta (las viejas van a
--    ServerStorage._Respaldo_Vestimenta). Re-ejecutable.
local SOLO_LISTAR = true

local PIEZAS = { -- nombre, punto de unión, posición del punto respecto al centro de la malla (studs), tipo, tamaño (studs)
	{ "Abanico", "LeftGripAttachment", Vector3.new(-0.0, -0.6658, 0.0917), "Unknown", Vector3.new(1.736, 1.612, 0.203) },
	{ "Bandera_General", "BodyBackAttachment", Vector3.new(-0.0, -2.1248, -0.1085), "Back", Vector3.new(3.099, 5.05, 0.287) },
	{ "Baston", "RightGripAttachment", Vector3.new(-0.0, -0.655, 0.05), "Unknown", Vector3.new(0.32, 4.71, 0.282) },
	{ "Bolsa_Copal", "LeftGripAttachment", Vector3.new(-0.0, 0.4675, 0.05), "Unknown", Vector3.new(0.19, 1.185, 0.52) },
	{ "Bulto", "BodyBackAttachment", Vector3.new(-0.0, -0.0499, 0.1105), "Back", Vector3.new(1.507, 1.8, 2.038) },
	{ "Cacaxtli_Mecapal", "BodyBackAttachment", Vector3.new(-0.0, 0.1175, 0.125), "Back", Vector3.new(1.48, 3.665, 2.23) },
	{ "Canasta_Maiz", "LeftGripAttachment", Vector3.new(-0.0, 0.5075, 0.05), "Unknown", Vector3.new(0.91, 0.985, 0.91) },
	{ "Capa_Corta_Blanca", "BodyBackAttachment", Vector3.new(-0.0, -0.2289, 0.3455), "Back", Vector3.new(2.642, 1.402, 1.379) },
	{ "Capa_Elite", "BodyBackAttachment", Vector3.new(-0.0, 0.195, 0.3455), "Back", Vector3.new(2.642, 2.25, 1.379) },
	{ "Capa_Emperador", "BodyBackAttachment", Vector3.new(-0.0, 0.445, 0.3455), "Back", Vector3.new(2.642, 2.75, 1.379) },
	{ "Capa_Noble", "BodyBackAttachment", Vector3.new(-0.0, 0.345, 0.3455), "Back", Vector3.new(2.642, 2.55, 1.379) },
	{ "Capa_Sabio", "BodyBackAttachment", Vector3.new(-0.0, 0.345, 0.3455), "Back", Vector3.new(2.642, 2.55, 1.379) },
	{ "Casco_Aguila", "HatAttachment", Vector3.new(-0.0, 0.0622, 0.1143), "Hat", Vector3.new(1.6, 2.026, 2.181) },
	{ "Casco_Jaguar", "HatAttachment", Vector3.new(-0.0, 0.1077, 0.2248), "Hat", Vector3.new(1.6, 1.565, 2.05) },
	{ "Coa", "RightGripAttachment", Vector3.new(-0.0, -0.26, 0.05), "Unknown", Vector3.new(0.42, 3.96, 0.16) },
	{ "Codice", "LeftGripAttachment", Vector3.new(0.12, -0.3025, 0.15), "Unknown", Vector3.new(0.48, 0.505, 0.6) },
	{ "Collar_Jade", "NeckAttachment", Vector3.new(0.0, 0.5125, 0.1068), "Neck", Vector3.new(1.526, 1.215, 1.136) },
	{ "Collar_Oro", "NeckAttachment", Vector3.new(-0.0065, 0.395, 0.1065), "Neck", Vector3.new(1.531, 0.99, 1.147) },
	{ "Cuerda_Der", "RightGripAttachment", Vector3.new(-0.0, -0.4675, 0.0525), "Unknown", Vector3.new(1.17, 0.805, 1.275) },
	{ "Cuerda_Izq", "LeftGripAttachment", Vector3.new(-0.0, -0.4675, 0.0525), "Unknown", Vector3.new(1.17, 0.805, 1.275) },
	{ "Escudo_General", "LeftGripAttachment", Vector3.new(0.25, -0.0515, 0.05), "Unknown", Vector3.new(0.26, 2.497, 2.0) },
	{ "Escudo_Guerrero", "BodyBackAttachment", Vector3.new(0.25, 0.2988, -0.19), "Back", Vector3.new(1.807, 2.198, 0.14) },
	{ "Lanza", "RightGripAttachment", Vector3.new(-0.0, -1.9875, 0.05), "Unknown", Vector3.new(0.58, 6.525, 0.2) },
	{ "Macuahuitl", "BodyBackAttachment", Vector3.new(0.026, -0.1913, -0.08), "Back", Vector3.new(1.815, 2.868, 0.219) },
	{ "Orejeras_Barro", "FaceCenterAttachment", Vector3.new(-0.0, 0.06, -0.04), "Face", Vector3.new(1.424, 0.304, 0.304) },
	{ "Orejeras_Jade", "FaceCenterAttachment", Vector3.new(-0.0, 0.234, -0.04), "Face", Vector3.new(1.475, 0.712, 0.364) },
	{ "Orejeras_Obsidiana", "FaceCenterAttachment", Vector3.new(-0.0, 0.06, -0.04), "Face", Vector3.new(1.424, 0.304, 0.304) },
	{ "Orejeras_Oro", "FaceCenterAttachment", Vector3.new(-0.0, 0.234, -0.04), "Face", Vector3.new(1.475, 0.712, 0.364) },
	{ "Orejeras_Simples", "FaceCenterAttachment", Vector3.new(-0.0, 0.06, -0.04), "Face", Vector3.new(1.424, 0.304, 0.304) },
	{ "Sahumador", "RightGripAttachment", Vector3.new(-0.0, -0.03, 0.43), "Unknown", Vector3.new(0.58, 0.46, 1.62) },
	{ "Tocado_Diadema", "HatAttachment", Vector3.new(-0.0, 0.2662, -0.055), "Hat", Vector3.new(1.426, 1.888, 1.79) },
	{ "Tocado_Guardia", "HatAttachment", Vector3.new(-0.0, -0.0402, -0.1682), "Hat", Vector3.new(1.33, 1.483, 1.716) },
	{ "Tocado_Penacho", "HatAttachment", Vector3.new(-0.03, -1.1863, -0.4243), "Hat", Vector3.new(4.573, 2.933, 2.439) },
	{ "Tocado_Quetzal", "HatAttachment", Vector3.new(0.023, -0.8086, -0.7644), "Hat", Vector3.new(1.221, 1.937, 1.523) },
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
	local nombre, punto, offset, tipo, tam = p[1], p[2], p[3], p[4], p[5]
	local malla = buscar(nombre)
	if not malla then
		table.insert(faltan, nombre)
		continue
	end
	-- El glb va en metros (1 stud = 0.28 m) y Studio lo importa sin convertir: queda x0.28. Se lleva al tamaño real.
	local escala = tam.Magnitude / malla.Size.Magnitude
	table.insert(hechos, string.format("%s x%.2f", nombre, escala))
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
	if math.abs(escala - 1) > 0.05 then
		malla.Size = malla.Size * escala
	end
	malla.Name = "Handle"
	malla.Anchored = false
	malla.CanCollide = false
	malla.CanTouch = false
	malla.CanQuery = false
	malla.Massless = true
	malla.Parent = acc
	local at = Instance.new("Attachment")
	at.Name = punto
	-- El importador de Studio deja la malla girada 180° en Y (el frente del glb queda atrás):
	-- se compensa en el punto de unión (probado en Studio el 13-dic).
	at.CFrame = CFrame.Angles(0, math.pi, 0) * CFrame.new(offset) * (giro[punto] or CFrame.identity)
	acc:SetAttribute("_Giro180", true)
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
