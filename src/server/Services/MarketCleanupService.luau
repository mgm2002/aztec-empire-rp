--!strict
-- Quita del mercado viejo las columnas (y sus colisiones) que caen DENTRO de los 4 locales
-- nuevos del pórtico (Herbolaria, Minerales, Tesorería, Pescadería). Las columnas del mercado
-- original son piezas sueltas (Model.Mercado.Columnas_Nuevas y Model.Mercado.Colisiones), así que
-- se pueden quitar al iniciar el servidor sin tocar MALLAS.rbxl. Para devolverlas: poner
-- Enabled = false (o borrar este archivo).

local Workspace = game:GetService("Workspace")

local MarketCleanupService = {
	Priority = 40,
}

local Enabled = false -- apagado 19-dic: los locales y el edificio ya están puestos en MALLAS (no se arman por script)
local MARGIN = 1.6 -- studs de holgura alrededor de la huella de cada local
local WALL_MARGIN = 2.6 -- idem, para los tramos de muro viejo que bordean la huella
local MAX_WAIT = 45 -- segundos esperando a que existan los locales

local function inBox(pos: Vector3, cf: CFrame, size: Vector3): boolean
	local rel = cf:PointToObjectSpace(pos)
	return math.abs(rel.X) <= size.X / 2 + MARGIN and math.abs(rel.Z) <= size.Z / 2 + MARGIN
end

local function cleanup()
	local nuevos = Workspace:FindFirstChild("Mercado_Nuevos")
	local mercado = Workspace:FindFirstChild("Model") and Workspace.Model:FindFirstChild("Mercado")
	if not (nuevos and mercado) then
		warn("[MarketCleanup] No encontré Mercado_Nuevos o Model.Mercado")
		return
	end
	local columnas = mercado:FindFirstChild("Columnas_Nuevas")
	local colisiones = mercado:FindFirstChild("Colisiones")

	local boxes: { { cf: CFrame, size: Vector3, name: string } } = {}
	for _, m in nuevos:GetChildren() do
		if m:IsA("Model") and string.match(m.Name, "^Local_") then
			local cf, size = m:GetBoundingBox()
			-- solo el piso del local: ignora la altura
			table.insert(boxes, { cf = cf, size = size, name = m.Name })
		end
	end

	local removedCols, removedColl = 0, 0
	if columnas then
		for _, c in columnas:GetChildren() do
			if c:IsA("BasePart") and c.Name == "Columna_Mercado" then
				for _, b in boxes do
					if inBox(c.Position, b.cf, b.size) then
						c:Destroy()
						removedCols += 1
						break
					end
				end
			end
		end
	end
	if colisiones then
		for _, p in colisiones:GetChildren() do
			-- solo los topes de columna (cilindro 2x10.5x2, base 2.7x0.9x2.7, capitel 3x1.1x3), no los muros ni bordillos
			if p:IsA("BasePart") and p.Size.X <= 3.1 and p.Size.Z <= 3.1 then
				for _, b in boxes do
					if inBox(p.Position, b.cf, b.size) then
						p:Destroy()
						removedColl += 1
						break
					end
				end
			end
		end
	end
	-- Tramos de muro viejo (13 studs de ancho, 2.5 de grosor) que quedan justo en la puerta trasera de
	-- cada local: el local ya trae su propio muro con hueco de puerta, así que el viejo sobra.
	local removedWalls = 0
	if colisiones then
		for _, p in colisiones:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Colision" then
				for _, b in boxes do
					local rel = b.cf:PointToObjectSpace(p.Position)
					if math.abs(rel.X) <= b.size.X / 2 + WALL_MARGIN and math.abs(rel.Z) <= b.size.Z / 2 + WALL_MARGIN then
						p:Destroy()
						removedWalls += 1
						break
					end
				end
			end
		end
	end

	-- Entrada del encargado: el hueco de la puerta trasera de cada local existe, pero el secadero
	-- (y en Tesorería la hoja de puerta) llevan colisión sólida justo detrás y lo tapan.
	local removedBlockers = 0
	for _, m in nuevos:GetChildren() do
		if m:IsA("Model") and string.match(m.Name, "^Local_") then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and (d.Name == "Colision_Secadero" or d.Name == "Colision_Puerta") then
					d:Destroy()
					removedBlockers += 1
				end
			end
		end
	end
	-- Bordillos bajos del mercado viejo (10x2.2x3) que quedan justo en la boca de las puertas laterales
	-- de los locales, del lado del pasillo central (z 875..907): tapaban la entrada del encargado.
	local removedKerbs = 0
	if colisiones then
		for _, p in colisiones:GetChildren() do
			if
				p:IsA("BasePart")
				and p.Name == "Colision"
				and math.abs(p.Size.Y - 2.2) < 0.15
				and math.abs(p.Size.X - 10) < 0.3
				and math.abs(p.Size.Z - 3) < 0.3
				and p.Position.Z > 875
				and p.Position.Z < 907
			then
				p:Destroy()
				removedKerbs += 1
			end
		end
	end
	print(
		`[MarketCleanup] {#boxes} locales; quité {removedCols} columnas, {removedColl} colisiones de columna, {removedWalls} tramos de muro viejo, {removedBlockers} bloqueos de entrada y {removedKerbs} bordillos del pasillo`
	)
end

function MarketCleanupService.Start()
	if not Enabled then
		return
	end
	task.spawn(function()
		local nuevos = Workspace:WaitForChild("Mercado_Nuevos", MAX_WAIT)
		if not nuevos then
			warn("[MarketCleanup] Sin Mercado_Nuevos; no hay nada que limpiar")
			return
		end
		local deadline = os.clock() + MAX_WAIT
		while os.clock() < deadline do
			local count = 0
			for _, m in nuevos:GetChildren() do
				if m:IsA("Model") and string.match(m.Name, "^Local_") then
					count += 1
				end
			end
			if count >= 4 then
				break
			end
			task.wait(1)
		end
		local ok, err = pcall(cleanup)
		if not ok then
			warn("[MarketCleanup] Error: " .. tostring(err))
		end
	end)
end

return MarketCleanupService
