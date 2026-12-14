-- Prepara la chía después de importar Chia.glb (Importar 3D, a Workspace).
-- Pegar en la barra de comandos y ejecutar (Ctrl+Enter). No borra nada del mapa; no guarda el lugar.
--   * Planta_Chia y Parcela_Chia -> ServerStorage.Plantas_Parcela (como las otras plantas:
--     SurfaceAppearance con transparencia, caras dobles, ancladas, sin colisión).
--   * Semillas_Chia, Costal_Chia y Chia_Remojada -> ServerStorage.Agricultura.Objetos
--     (bolsita, costal y comida del Granero; el inventario las usa en la mano y como ícono).
-- El informe sale en ServerStorage._Informe_Chia.
local SS = game:GetService("ServerStorage")
local old = SS:FindFirstChild("_Informe_Chia")
if old then old:Destroy() end
local INF = Instance.new("ModuleScript"); INF.Name = "_Informe_Chia"; INF.Parent = SS
local L = {}
local function log(s) table.insert(L, s); INF.Source = "--[[\n" .. table.concat(L, "\n") .. "\n]]" end

local plantas = SS:FindFirstChild("Plantas_Parcela") or Instance.new("Folder")
plantas.Name = "Plantas_Parcela"; plantas.Parent = SS
local agri = SS:FindFirstChild("Agricultura") or Instance.new("Folder")
agri.Name = "Agricultura"; agri.Parent = SS
local objetos = agri:FindFirstChild("Objetos") or Instance.new("Folder")
objetos.Name = "Objetos"; objetos.Parent = agri

local vacios = {}
local function buscar(nombre, destino)
	local p = destino:FindFirstChild(nombre)
	if p then return p end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name == nombre then
			if d.Parent ~= workspace then vacios[d.Parent] = true end
			return d
		end
	end
end

for _, nombre in ipairs({ "Planta_Chia", "Parcela_Chia" }) do
	local p = buscar(nombre, plantas)
	if not p then log("FALTA " .. nombre .. " (importa Chia.glb primero)") continue end
	p.Parent = plantas
	p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false; p.CastShadow = true
	local sa = p:FindFirstChildOfClass("SurfaceAppearance") or Instance.new("SurfaceAppearance")
	sa.Parent = p
	if p.TextureID ~= "" then sa.ColorMap = p.TextureID; p.TextureID = "" end
	sa.AlphaMode = Enum.AlphaMode.Transparency
	local okDS = pcall(function() p.DoubleSided = true end)
	log(("%s: %.1f x %.1f x %.1f studs, textura %s, caras dobles %s"):format(nombre, p.Size.X, p.Size.Y, p.Size.Z,
		sa.ColorMap ~= "" and "OK" or "FALTA", okDS and "OK" or "NO (ponlo a mano en Propiedades)"))
end

for _, nombre in ipairs({ "Semillas_Chia", "Costal_Chia", "Chia_Remojada" }) do
	local p = buscar(nombre, objetos)
	if not p then log("FALTA " .. nombre .. " (importa Chia.glb primero)") continue end
	p.Parent = objetos
	p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CastShadow = true
	log(("%s: %.2f x %.2f x %.2f, textura %s"):format(nombre, p.Size.X, p.Size.Y, p.Size.Z, p.TextureID ~= "" and "OK" or "FALTA"))
end

for m in pairs(vacios) do
	if m.Parent and #m:GetDescendants() == 0 then m:Destroy() end
end
log("LISTO. Prueba en Play: /dar Semilla_Chia 3, siembra y /crecer. NO guardé el lugar.")
pcall(function() game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(INF) end)
