-- Coloca la trajinera del emperador (malla importada de Trajinera_Emperador.glb) con colisión simple y 11 asientos [E].
-- Uso: importa el glb (queda como Workspace.Scene o una MeshPart "Trajinera_Emperador"), ajusta CENTRO/GIRO y pega en la barra.
local CENTRO = _G.TRAJ_CENTRO or Vector3.new(1930, 57.77, 80)   -- centro de la caja; agua del canal en Y 48 (el casco cala 0.36 m)
local GIRO = _G.TRAJ_GIRO or 0                                  -- giro (rad) alrededor de Y; 0 = proa hacia +X
local FLIP = _G.TRAJ_FLIP or 0                                  -- 0 o math.pi si el importador voltea la malla
local CS = game:GetService("CollectionService")
local TAM = Vector3.new(57.14, 24.55, 22.18)
local function buscar()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name:find("Trajinera") and not d:FindFirstAncestor("Trajinera_Emperador_Barca") then return d end
	end
end
local mp = buscar()
assert(mp, "No encuentro la malla importada (MeshPart con 'Trajinera' en el nombre)")
local destino = workspace:FindFirstChild("Recinto_Imperial") or workspace
local vieja = destino:FindFirstChild("Trajinera_Emperador_Barca")
if vieja then vieja.Parent = game.ServerStorage; vieja.Name = "_Respaldo_Trajinera_" .. os.time() end
local escena = mp.Parent ~= workspace and mp.Parent or nil
local M = Instance.new("Model"); M.Name = "Trajinera_Emperador_Barca"
M:SetAttribute("Mueble", true); M:SetAttribute("Interactivo", true); M:SetAttribute("Nota", "Decorativa: 1 trono, 6 pasajeros, 4 remeros con [E]")
local BASE = CFrame.new(CENTRO) * CFrame.Angles(0, GIRO, 0)
mp.Name = "Trajinera_Emperador"; mp.Size = TAM; mp.Anchored = true; mp.CanCollide = false; mp.CanQuery = true; mp.CanTouch = false
mp.CFrame = BASE * CFrame.Angles(0, FLIP, 0); mp.Parent = M
if escena and escena.Name == "Scene" and #escena:GetDescendants() == 0 then escena:Destroy() end
M.PrimaryPart = mp
local function caja(n, c, s)
	local p = Instance.new("Part"); p.Name = n; p.Anchored = true; p.Transparency = 1; p.CanCollide = true; p.CastShadow = false
	p.Size = s; p.CFrame = BASE * CFrame.new(c); p.Parent = M; return p
end
caja("Col_Piso", Vector3.new(-2.5, -9.25, 0), Vector3.new(36.5, 1, 11.8))
for _, s in ipairs({-1, 1}) do caja("Col_Borda", Vector3.new(-2.5, -7.2, s * 6.9), Vector3.new(36.5, 3.5, 0.6)) end
caja("Col_Trono", Vector3.new(-17.2, -7.6, 0), Vector3.new(6.5, 2.0, 7.5))
local fol = Instance.new("Folder"); fol.Name = "Interaccion"; fol.Parent = M
local n = 0
local function asiento(nombre, pos, frente, quien)
	n += 1
	local f = (BASE - BASE.Position):VectorToWorldSpace(frente).Unit
	local w = BASE:PointToWorldSpace(pos)
	local p = Instance.new("Seat"); p.Name = "Asiento_" .. n; p.Size = Vector3.new(1.8, 0.25, 1.8)
	p.CFrame = CFrame.fromMatrix(w, f:Cross(Vector3.yAxis), Vector3.yAxis, -f)
	p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
	p.Transparency = 1; p.CastShadow = false; p.Massless = true
	p:SetAttribute("Tipo", "silla"); CS:AddTag(p, "MuebleInteractivo")
	local at = Instance.new("Attachment"); at.Name = "Aviso"; at.Position = Vector3.new(0, 1.7, 0); at.Parent = p
	local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Sentarse"; pr.ObjectText = quien
	pr.HoldDuration = 0; pr.MaxActivationDistance = 7; pr.RequiresLineOfSight = false; pr.KeyboardKeyCode = Enum.KeyCode.E; pr.Parent = at
	p.Parent = fol
end
asiento("Trono", Vector3.new(-16.4, -4.95, 0), Vector3.xAxis, "Trono de la trajinera")
for _, x in ipairs({-10.83, -6.01, -1.19}) do
	for _, s in ipairs({-1, 1}) do asiento("Pasajero", Vector3.new(x, -6.6, s * 4.56), Vector3.new(0, 0, -s), "Lugar de invitado") end
end
for _, x in ipairs({6.59, 11.68}) do
	for _, s in ipairs({-1, 1}) do asiento("Remero", Vector3.new(x, -7.1, s * 3.22), Vector3.xAxis, "Lugar de remero") end
end
M.Parent = destino
print(("[Trajinera] colocada en %s con %d asientos [E]"):format(tostring(CENTRO), n))
