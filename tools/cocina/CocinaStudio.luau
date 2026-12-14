-- Cocina y puestos de comida (Max, 14-dic). Barra de comandos de Studio.
--
-- 1) Max importa (Importar 3D) Cocina_Objetos.glb, Puesto_Comida.glb y Nopalera.glb (carpeta cocina/v4).
-- 2) _G.COCINA("armar")
--      ServerStorage.Agricultura.Objetos  <- los platillos en la mano (Tortillas, Tamales, Atole, Calabaza_Guisada,
--                                            Tacos_Frijol, Elote_Asado, Agua_Tuna, Caldo_Pescado, Tuna)
--      ServerStorage.Cocina.Piezas        <- Comal, Olla_Atole (adorno para casas)
--      ServerStorage.Cocina.Puesto_Comida <- Model armado: fogón y loza comunes; por tipo Estructura_, Mostrador_,
--                                            Letrero_ y Comida_<Tipo>; colisiones invisibles, 2 fuegos y la pieza Base
--      ServerStorage.Cocina.Nopalera      <- Model: Nopal + Tunas + Base + colisión del tronco
-- 3) _G.COCINA("ensayo" | "aplicar" | "deshacer")
--      Pone Workspace.Puestos_Comida con un puesto por cada lugar de _G.COCINA_POS
--      ({ x, z, giro en grados, tipo }; el frente del puesto mira a -Z con giro 0; tipo = "Tamales",
--      "Atole", "Caldo", "Guisado", "Tacos" o "Elotes"; sin tipo va en ese orden).
--      Cada puesto lleva la etiqueta PuestoComida, el atributo Puesto = 1, 2... y Tipo; solo se queda
--      con su letrero y su comida. Su fogón (Puesto_Fogon) lleva la etiqueta FogonComunal.
--      "ensayo" solo revisa el piso y lo que estorba.
-- 4) _G.COCINA("nopal_ensayo" | "nopal_aplicar" | "nopal_deshacer")
--      Igual con _G.NOPAL_POS = { { x, z, giro }, ... } -> Workspace.Nopaleras (etiqueta Nopalera).
-- El informe sale en pantalla (StarterGui._InformeCocina) y en workspace:GetAttribute("_InformeCocina").
-- No guarda el lugar.

_G.COCINA = function(ACCION)
	local TIPOS = { "Tamales", "Atole", "Caldo", "Guisado", "Tacos", "Elotes" }
	local CS = game:GetService("CollectionService")
	local SS = game:GetService("ServerStorage")
	local SG = game:GetService("StarterGui")
	local rep, problemas = {}, 0
	local function log(s)
		table.insert(rep, s)
	end
	local function problema(s)
		problemas += 1
		log("PROBLEMA: " .. s)
	end
	local function informe()
		local texto = table.concat(rep, "\n")
		workspace:SetAttribute("_InformeCocina", texto)
		local old = SG:FindFirstChild("_InformeCocina")
		if old then
			old:Destroy()
		end
		local g = Instance.new("ScreenGui")
		g.Name = "_InformeCocina"
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(0.7, 0.6)
		l.Position = UDim2.fromScale(0.02, 0.2)
		l.BackgroundColor3 = Color3.new(1, 1, 1)
		l.TextColor3 = Color3.new(0, 0, 0)
		l.TextSize = 16
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.Text = texto
		l.Parent = g
		g.Parent = SG
	end
	-- Blender (x, y, z) -> Roblox (-x, z, y) (el importador gira 180°)
	local function R(x, y, z)
		return Vector3.new(-x, z, y)
	end
	local function carpeta(padre, nombre)
		local f = padre:FindFirstChild(nombre)
		if not f then
			f = Instance.new("Folder")
			f.Name = nombre
			f.Parent = padre
		end
		return f
	end
	local vacios = {}
	local function buscar(nombre, destino)
		local p = destino and destino:FindFirstChild(nombre)
		if p then
			return p
		end
		for _, d in workspace:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == nombre then
				if d.Parent ~= workspace then
					vacios[d.Parent] = true
				end
				return d
			end
		end
		return nil
	end

	if ACCION == "armar" then
		local agri = carpeta(SS, "Agricultura")
		local objetos = carpeta(agri, "Objetos")
		local cocina = carpeta(SS, "Cocina")
		local piezas = carpeta(cocina, "Piezas")
		for _, nombre in { "Tortillas", "Tamales", "Atole", "Calabaza_Guisada", "Tacos_Frijol", "Elote_Asado", "Agua_Tuna", "Caldo_Pescado", "Tuna", "Comal", "Olla_Atole" } do
			local destino = if nombre == "Comal" or nombre == "Olla_Atole" then piezas else objetos
			local p = buscar(nombre, destino)
			if not p then
				problema("falta " .. nombre)
				continue
			end
			p.Parent = destino
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CastShadow = true
			log(("%s: %.2f x %.2f x %.2f"):format(nombre, p.Size.X, p.Size.Y, p.Size.Z))
		end

		local viejo = cocina:FindFirstChild("Puesto_Comida")
		local M = Instance.new("Model")
		M.Name = "Puesto_Comida"
		local partes = {}
		local nombres = { "Puesto_Fogon", "Puesto_Loza", "Puesto_Origen" }
		for _, t in TIPOS do
			for _, pre in { "Estructura_", "Mostrador_", "Letrero_", "Comida_" } do
				table.insert(nombres, pre .. t)
			end
		end
		for _, nombre in nombres do
			local p = buscar(nombre, viejo)
			if not p then
				problema("falta " .. nombre)
				continue
			end
			p.Parent = M
			p.Anchored = true
			p.CastShadow = true
			p.CanCollide = false
			p.CanTouch = false
			partes[nombre] = p
		end
		if viejo then
			viejo:Destroy()
		end
		local origen = partes.Puesto_Origen
		if not origen then
			informe()
			return
		end
		-- Origen = centro del piso (la marca Puesto_Origen está centrada en Blender (0, 0, 0.5)).
		local O = origen.Position - R(0, 0, 0.5)
		origen:Destroy()
		local base = Instance.new("Part")
		base.Name = "Base"
		base.Anchored = true
		base.CanCollide = false
		base.CanQuery = false
		base.CanTouch = false
		base.Transparency = 1
		base.Size = Vector3.new(16, 0.2, 10)
		base.CFrame = CFrame.new(O)
		base.Parent = M
		M.PrimaryPart = base
		-- Colisiones invisibles (medidas de cocina.py puesto2, en Blender: x ancho, y fondo con frente -Y, z alto).
		local function caja(nombre, x, y, z, sx, sy, sz)
			local c = Instance.new("Part")
			c.Name = nombre
			c.Anchored = true
			c.CanCollide = true
			c.CanTouch = false
			c.Transparency = 1
			c.Size = Vector3.new(sx, sz, sy)
			c.CFrame = CFrame.new(O + R(x, y, z))
			c.Parent = M
		end
		caja("Colision_Tarima", 0, 0, 0.275, 16.4, 10.4, 0.55)
		caja("Colision_Escalon", 0, -5.6, 0.13, 7, 1, 0.26)
		for _, p in { { -7.6, -4.6, 8.6 }, { 7.6, -4.6, 8.6 }, { -7.6, 4.6, 10.2 }, { 0, 4.6, 10.2 }, { 7.6, 4.6, 10.2 } } do
			caja("Colision_Poste", p[1], p[2], 0.55 + p[3] / 2, 0.6, 0.6, p[3])
		end
		caja("Colision_Mostrador", 0, -2.9, 0.55 + 1.5, 12.4, 2, 3)
		caja("Colision_Lateral", 6.6, 0.6, 0.55 + 1.35, 1.6, 3.6, 2.7)
		caja("Colision_Pared", 0, 4.55, 0.55 + 2.5, 15.2, 0.3, 5)
		for _, sx in { -1, 1 } do
			caja("Colision_Media_Pared", sx * 7.55, 2.55, 0.55 + 1.6, 0.3, 4.1, 3.2)
		end
		caja("Colision_Fogon", 3.4, 2.8, 0.55 + 0.7, 3.6, 2.2, 1.4)
		caja("Colision_Banca", 0, -7.2, 0.7, 6, 1.1, 1.4)
		-- Fuegos: en la boca del fogón grande y bajo la olla de las 3 piedras.
		for i, p in { { 3.4, 1.65, 1.0, 1.5 }, { -1.2, 3.0, 0.9, 2 } } do
			local a = Instance.new("Part")
			a.Name = "Fuego_" .. i
			a.Anchored = true
			a.CanCollide = false
			a.CanQuery = false
			a.CanTouch = false
			a.Transparency = 1
			a.Size = Vector3.new(1, 1, 1)
			a.CFrame = CFrame.new(O + R(p[1], p[2], p[3]))
			a.Parent = M
			local f = Instance.new("Fire")
			f.Size = p[4]
			f.Heat = 3
			f.Parent = a
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 150, 80)
			l.Range = 12
			l.Brightness = 1
			l.Parent = a
		end
		M.Parent = cocina

		-- Nopalera: Nopal + Tunas; la Base va abajo al centro.
		local viejoN = cocina:FindFirstChild("Nopalera")
		local nopal, tunas = buscar("Nopal", viejoN), buscar("Tunas", viejoN)
		if nopal and tunas then
			local N = Instance.new("Model")
			N.Name = "Nopalera"
			for _, p in { nopal, tunas } do
				p.Parent = N
				p.Anchored = true
				p.CanCollide = false
				p.CanTouch = false
				p.CastShadow = true
			end
			if viejoN then
				viejoN:Destroy()
			end
			local abajo = Vector3.new(nopal.Position.X, nopal.Position.Y - nopal.Size.Y / 2, nopal.Position.Z)
			local nb = Instance.new("Part")
			nb.Name = "Base"
			nb.Anchored = true
			nb.CanCollide = false
			nb.CanQuery = false
			nb.CanTouch = false
			nb.Transparency = 1
			nb.Size = Vector3.new(2, 0.2, 2)
			nb.CFrame = CFrame.new(abajo)
			nb.Parent = N
			N.PrimaryPart = nb
			local tronco = Instance.new("Part")
			tronco.Name = "Colision_Tronco"
			tronco.Anchored = true
			tronco.CanTouch = false
			tronco.Transparency = 1
			tronco.Size = Vector3.new(1.6, 3, 1.6)
			tronco.CFrame = CFrame.new(abajo + Vector3.new(0, 1.5, 0))
			tronco.Parent = N
			N.Parent = cocina
			log(("Nopalera armada: %.1f de alto, %.1f x %.1f"):format(nopal.Size.Y, nopal.Size.X, nopal.Size.Z))
		else
			problema("falta Nopal o Tunas (importa Nopalera.glb)")
		end
		for m in vacios do
			if m.Parent and #m:GetDescendants() == 0 then
				m:Destroy()
			end
		end
		log("Puesto_Comida armado en ServerStorage.Cocina (" .. #M:GetChildren() .. " piezas).")
		informe()
		return
	end

	local NOPAL = string.sub(ACCION, 1, 6) == "nopal_"
	local accion = if NOPAL then string.sub(ACCION, 7) else ACCION
	local CARPETA = if NOPAL then "Nopaleras" else "Puestos_Comida"
	if accion == "deshacer" then
		local f = workspace:FindFirstChild(CARPETA)
		if f then
			f:Destroy()
		end
		log("Quitado Workspace." .. CARPETA .. ".")
		informe()
		return
	end

	local plantilla = SS:FindFirstChild("Cocina") and SS.Cocina:FindFirstChild(if NOPAL then "Nopalera" else "Puesto_Comida")
	if not plantilla then
		problema("primero _G.COCINA(\"armar\")")
		informe()
		return
	end
	local POS = (if NOPAL then _G.NOPAL_POS else _G.COCINA_POS) or {}
	if #POS == 0 then
		problema(if NOPAL then "pon los lugares en _G.NOPAL_POS = { { x, z, giro }, ... }" else "pon los lugares en _G.COCINA_POS = { { x, z, giro, tipo }, ... }")
		informe()
		return
	end
	local destino = workspace:FindFirstChild(CARPETA)
	if accion == "aplicar" then
		if destino then
			destino:Destroy()
		end
		destino = Instance.new("Folder")
		destino.Name = CARPETA
		destino.Parent = workspace
	end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { destino or plantilla }
	for i, p in POS do
		local x, z, giro = p[1], p[2], p[3] or 0
		local tipo = p[4] or TIPOS[(i - 1) % #TIPOS + 1]
		if not NOPAL and not table.find(TIPOS, tipo) then
			problema(("puesto %d: tipo '%s' no existe"):format(i, tostring(tipo)))
			continue
		end
		local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -300, 0), params)
		-- ignora las cajas gigantes (p. ej. la del Coatepantli)
		while hit and hit.Instance:IsA("BasePart") and hit.Instance.Size.Magnitude > 600 do
			local lista = params.FilterDescendantsInstances
			table.insert(lista, hit.Instance)
			params.FilterDescendantsInstances = lista
			hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -300, 0), params)
		end
		if not hit then
			problema(("puesto %d: no hay piso en x %d z %d"):format(i, x, z))
			continue
		end
		local y = hit.Position.Y
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(giro), 0)
		-- estorbos: lo que haya dentro del volumen del puesto (16 x 10, de 0.6 a 11 de alto, más la banca al frente)
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = { destino or plantilla, workspace.Terrain }
		local estorbos = {}
		local caja = if NOPAL then { CFrame.new(0, 3, 0), Vector3.new(6, 5, 6) } else { CFrame.new(0, 5.8, -1), Vector3.new(16.4, 10.4, 12.4) }
		for _, parte in workspace:GetPartBoundsInBox(cf * caja[1], caja[2], op) do
			if parte.Size.Magnitude < 600 and parte.Transparency < 1 then
				estorbos[parte:GetFullName()] = true
			end
		end
		local n = 0
		for nombre in estorbos do
			n += 1
			if n <= 4 then
				log(("  puesto %d estorba: %s"):format(i, nombre))
			end
		end
		log(("%s %d: x %d z %d piso y %.1f (%s), %d estorbos"):format(if NOPAL then "nopalera" else "puesto " .. tipo, i, x, z, y, hit.Instance.Name, n))
		if accion == "aplicar" and NOPAL then
			local c = plantilla:Clone()
			c.Name = "Nopalera_" .. i
			c:PivotTo(cf)
			CS:AddTag(c, "Nopalera")
			c.Parent = destino
		elseif accion == "aplicar" then
			local c = plantilla:Clone()
			c.Name = "Puesto_" .. i
			c:SetAttribute("Puesto", i)
			c:SetAttribute("Tipo", tipo)
			-- Max (14-dic): cada puesto es un poco distinto; se queda solo con sus piezas.
			for _, hijo in c:GetChildren() do
				local pre, t = string.match(hijo.Name, "^(%a+)_(%a+)$")
				if pre and table.find({ "Estructura", "Mostrador", "Letrero", "Comida" }, pre) then
					if t ~= tipo then
						hijo:Destroy()
					elseif pre == "Estructura" or pre == "Mostrador" then
						hijo.Name = "Puesto_" .. pre -- CocinaService busca Puesto_Mostrador
					end
				end
			end
			c:PivotTo(cf)
			CS:AddTag(c, "PuestoComida")
			local fogon = c:FindFirstChild("Puesto_Fogon")
			if fogon then
				CS:AddTag(fogon, "FogonComunal")
			end
			c.Parent = destino
		end
	end
	log(if accion == "aplicar" then "Colocados en Workspace." .. CARPETA .. ". NO se guardó el lugar." else "Ensayo: no se movió nada.")
	informe()
end
