"""Genera HacerAccesorios.lua (barra de comandos de Studio) a partir de accesorios.json.
Uso: python3 hacer_script_studio.py <accesorios.json> <salida.lua>"""
import json
import sys

info = json.load(open(sys.argv[1]))
TYPES = {"HatAttachment": "Hat", "HairAttachment": "Hair", "FaceCenterAttachment": "Face",
         "FaceFrontAttachment": "Face", "NeckAttachment": "Neck", "BodyBackAttachment": "Back",
         "BodyFrontAttachment": "Front", "WaistBackAttachment": "Waist", "LeftGripAttachment": "Unknown",
         "RightGripAttachment": "Unknown", "LeftShoulderAttachment": "Shoulder"}
# Tocados y cascos subidos para que se vean los ojos (Max, 13-dic 7:25 PM; probado en Studio).
LIFT = {"Tocado_Penacho": 0.25, "Tocado_Diadema": 0.25, "Casco_Aguila": 0.25, "Casco_Jaguar": 0.45,
        "Tocado_Quetzal": 0.25, "Tocado_Guardia": 0.25, "Tocado_Guerrero": 0.25}
# Piezas de mano adelantadas para que no queden dentro del brazo (probado en Studio, 13-dic 7:52 PM).
AHEAD = {"Coa": 0.5, "Baston": 0.5, "Abanico": 0.558}
rows = []
for name, d in sorted(info.items()):
    x, y, z = d["offset_roblox"]
    y = round(y - LIFT.get(name, 0), 4)  # subir la pieza = bajar el punto de unión en la malla
    z = round(z + AHEAD.get(name, 0), 4)  # adelantar la pieza = mover el punto de unión hacia atrás
    sx, sy, sz = d["size"]  # Blender (x, y, z) en studs -> Roblox (x, z, y)
    rows.append(f'\t{{ "{name}", "{d["attachment"]}", Vector3.new({x}, {y}, {z}), "{TYPES.get(d["attachment"], "Unknown")}", Vector3.new({sx}, {sz}, {sy}) }},')
lua = f'''-- HacerAccesorios.lua: convierte las mallas importadas de la vestimenta en Accessory.
-- 1) Importa los .glb de la carpeta glb (Gestor de recursos o Importar 3D). Pueden quedar en Workspace.
-- 2) Pega esto en la barra de comandos con SOLO_LISTAR = true y Ctrl+Enter: dice qué encontró.
-- 3) Cámbialo a false y vuelve a correrlo. Quedan en ServerStorage.Vestimenta (las viejas van a
--    ServerStorage._Respaldo_Vestimenta). Re-ejecutable.
local SOLO_LISTAR = true

local PIEZAS = {{ -- nombre, punto de unión, posición del punto respecto al centro de la malla (studs), tipo, tamaño (studs)
{chr(10).join(rows)}
}}

local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

-- Giro de cada punto de unión en un R15 real (los de las manos vienen girados).
local giro = {{}}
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
	for _, raiz in {{ workspace, ServerStorage }} do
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

local hechos, faltan = {{}}, {{}}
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
'''
open(sys.argv[2], "w").write(lua)
print("ok", len(rows), "piezas")
