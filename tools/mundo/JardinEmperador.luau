--!nocheck
-- Jardín del Emperador v2 (entre la Casa de Águilas y el Palacio Privado, X 1785..1860, Z 104..325).
-- Se corre en la barra de comandos de Studio (ver README). Paso 1 = Agua:
--   estanques N y S y fuente central con agua de Terrain, 1 m más hondos, fondo y paredes de piedra.
-- Los bordes de piedra viejos son parte de mallas unidas de Recinto_Exterior y se quedan;
-- el agua de terreno va en celdas de 4 studs, así que donde la celda no llega al borde se pone
-- una "cornisa" de piedra por dentro (mismo ancho en los 4 lados para que se vea pareja).
-- Respaldo: ServerStorage._Respaldo_Jardin_Emperador (agua de vidrio vieja + copia del terreno).

local M = {}

local SUELO = 57.1 -- pasto del jardín
local FONDO = 52 -- fondo de piedra (celda 48..52)
local AGUA = 58.4 -- superficie del agua
local CORNISA = 58.65 -- tope de las cornisas interiores
local PIEDRA = Color3.fromRGB(214, 205, 186)

-- borde = caja exterior del borde viejo; agua = celdas de 4 alineadas, dentro del borde exterior;
-- vis = hueco de agua visible (dentro de las cornisas)
M.Pilas = {
	{ nombre = "Estanque_N", borde = { 1813, 1832, 146, 198 }, agua = { 1816, 1832, 148, 196 }, vis = { 1816, 1829, 149, 195 } },
	{ nombre = "Estanque_S", borde = { 1813, 1832, 241, 293 }, agua = { 1816, 1832, 244, 292 }, vis = { 1816, 1829, 244, 290 } },
	{ nombre = "Fuente", borde = { 1811.43, 1833.57, 208.43, 230.57 }, agua = { 1812, 1832, 212, 228 }, vis = { 1815.03, 1829.97, 212.03, 226.97 } },
}

local function caja(padre, nombre, xa, xb, ya, yb, za, zb, props)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored = true
	p.Size = Vector3.new(xb - xa, yb - ya, zb - za)
	p.CFrame = CFrame.new((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2)
	p.Material = Enum.Material.Limestone
	p.Color = PIEDRA
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = padre
	return p
end

local function carpeta(padre, nombre, clase)
	local c = padre:FindFirstChild(nombre)
	if not c then
		c = Instance.new(clase or "Folder")
		c.Name = nombre
		c.Parent = padre
	end
	return c
end

function M.Raiz()
	local ri = workspace:FindFirstChild("Recinto_Imperial") or workspace
	local m = ri:FindFirstChild("Jardin_Emperador_v2")
	if not m then
		m = Instance.new("Model")
		m.Name = "Jardin_Emperador_v2"
		m.Parent = ri
	end
	return m
end

function M.Agua(opciones)
	opciones = opciones or {}
	local T = workspace.Terrain
	local SS = game:GetService("ServerStorage")
	local resp = carpeta(SS, "_Respaldo_Jardin_Emperador")
	local raiz = M.Raiz()
	local L = {}

	-- 1) agua de vidrio vieja al respaldo
	local f8 = workspace:FindFirstChild("Fuentes_v8", true)
	if f8 then
		for _, d in f8:GetChildren() do
			if d:IsA("BasePart") and d.Name:match("^Agua") then
				local p = d.Position
				if p.X > 1785 and p.X < 1860 and p.Z > 104 and p.Z < 325 then
					d:SetAttribute("RutaOriginal", d:GetFullName())
					d.Parent = resp
					table.insert(L, "vidrio al respaldo: " .. d.Name .. " Z " .. math.floor(p.Z))
				end
			end
		end
	end

	-- 2) copia del terreno (una sola vez)
	if not resp:FindFirstChild("Terreno_Jardin") then
		-- en celdas de 4 studs: X 1804..1840, Y 44..64, Z 140..300
		local reg = Region3int16.new(Vector3int16.new(451, 11, 35), Vector3int16.new(459, 15, 74))
		local copia = T:CopyRegion(reg)
		copia.Name = "Terreno_Jardin"
		copia:SetAttribute("Esquina", Vector3.new(451, 11, 35))
		copia.Parent = resp
		table.insert(L, "terreno copiado")
	end

	local agua = carpeta(raiz, "Agua")
	agua:ClearAllChildren()
	for _, pila in M.Pilas do
		local a, b, v = pila.agua, pila.borde, pila.vis
		local cx, cz = (a[1] + a[2]) / 2, (a[3] + a[4]) / 2
		local sx, sz = a[2] - a[1], a[4] - a[3]
		-- vaciar, fondo de piedra y agua
		T:FillBlock(CFrame.new(cx, 56, cz), Vector3.new(sx, 16, sz), Enum.Material.Air)
		T:FillBlock(CFrame.new(cx, 46, cz), Vector3.new(sx, 4, sz), Enum.Material.Limestone)
		T:FillBlock(CFrame.new(cx, 50, cz), Vector3.new(sx, 4, sz), Enum.Material.Limestone)
		T:FillBlock(CFrame.new(cx, (FONDO + AGUA) / 2, cz), Vector3.new(sx, AGUA - FONDO, sz), Enum.Material.Water)
		-- paredes: de la orilla exterior del borde viejo al hueco visible, del fondo a la cornisa
		local g = carpeta(agua, pila.nombre)
		caja(g, "Pared_O", b[1], v[1], FONDO, CORNISA, b[3], b[4]) -- lado de X baja (poniente)
		caja(g, "Pared_E", v[2], b[2], FONDO, CORNISA, b[3], b[4])
		caja(g, "Pared_N", v[1], v[2], FONDO, CORNISA, b[3], v[3])
		caja(g, "Pared_S", v[1], v[2], FONDO, CORNISA, v[4], b[4])
		table.insert(L, string.format("%s: agua X %g..%g Z %g..%g, visible %gx%g", pila.nombre, a[1], a[2], a[3], a[4], v[2] - v[1], v[4] - v[3]))
	end
	raiz:SetAttribute("Agua", true)
	return table.concat(L, "\n")
end

-- Regresa todo como estaba antes de M.Agua.
function M.QuitarAgua()
	local SS = game:GetService("ServerStorage")
	local resp = SS:FindFirstChild("_Respaldo_Jardin_Emperador")
	local raiz = M.Raiz()
	if raiz:FindFirstChild("Agua") then
		raiz.Agua:Destroy()
	end
	if resp then
		local copia = resp:FindFirstChild("Terreno_Jardin")
		if copia then
			local e = copia:GetAttribute("Esquina")
			workspace.Terrain:PasteRegion(copia, Vector3int16.new(e.X, e.Y, e.Z), true)
		end
		local f8 = workspace:FindFirstChild("Fuentes_v8", true)
		for _, d in resp:GetChildren() do
			if d:IsA("BasePart") and f8 then
				d.Parent = f8
			end
		end
	end
	raiz:SetAttribute("Agua", nil)
	return "agua vieja restaurada"
end

return M
