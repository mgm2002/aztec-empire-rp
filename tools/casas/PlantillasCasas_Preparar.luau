-- PlantillasCasas_Preparar: deja CASA_A..CASA_N listas para guardarse en
-- ServerStorage y copiarse desde ahí. NO mueve ni una pieza de las casas.
--
--   1) Mete los 4 tapices nobles (Workspace.Arte_de_los_Dioses.Tapices) a su
--      palacio, en una carpeta "Tapices": Oriente -> A, Norte -> B,
--      Poniente -> C, Sur -> D. Antes revisa que cada tapiz esté dentro de la
--      caja de su casa.
--   2) Gira solo el PIVOTE de cada casa para que su frente (LookVector) salga
--      por la puerta principal (contrario al atributo Interior de la puerta).
--      Así el clonador solo tiene que apuntar cada copia hacia su canal o su
--      calzada con PivotTo.
--
-- Guarda lo de antes en atributos (PivotOriginal en la casa, PadreOriginal en
-- cada tapiz). Deshacer: PlantillasCasas_Deshacer.luau.
--
-- Cómo correrlo (barra de comandos de Studio, pegar y Ctrl+Enter):
--   Ensayo sin cambiar nada:  _G.CASAS_SOLO_LISTAR = true  y luego este script.
--   De verdad:                _G.CASAS_SOLO_LISTAR = false y luego este script.
-- Si encuentra cualquier problema no cambia nada. Se puede correr 2 veces: lo
-- que ya está hecho se salta.

local ensayo = _G.CASAS_SOLO_LISTAR ~= false

local casas = workspace:FindFirstChild("Casas")
assert(casas, "No encontré Workspace.Casas")

-- Hacia dónde sale cada puerta, medido en MALLAS.rbxl (12-dic 07:20 UTC).
local ESPERADO = {
	A = "+X", B = "-Z", C = "+Z", D = "+X", E = "+X", F = "-X", G = "-X",
	H = "-Z", I = "-Z", J = "+X", K = "+X", L = "+X", M = "+X", N = "+X",
}
local LETRAS = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N" }
local TAPIZ = {
	A = "Tapiz_Noble_Oriente",
	B = "Tapiz_Noble_Norte",
	C = "Tapiz_Noble_Poniente",
	D = "Tapiz_Noble_Sur",
}

local lineas = {}
local problemas = 0
local function log(texto)
	table.insert(lineas, texto)
	print(texto)
end
local function problema(texto)
	problemas += 1
	log("PROBLEMA: " .. texto)
end

-- Eje cardinal más cercano (en el plano XZ).
local function cardinal(v: Vector3): (Vector3, string)
	if math.abs(v.X) >= math.abs(v.Z) then
		if v.X > 0 then
			return Vector3.xAxis, "+X"
		end
		return -Vector3.xAxis, "-X"
	end
	if v.Z > 0 then
		return Vector3.zAxis, "+Z"
	end
	return -Vector3.zAxis, "-Z"
end

local function dentroDeCaja(casa: Model, punto: Vector3, margen: number): boolean
	local cf, tam = casa:GetBoundingBox()
	local p = cf:PointToObjectSpace(punto)
	return math.abs(p.X) <= tam.X / 2 + margen
		and math.abs(p.Y) <= tam.Y / 2 + margen
		and math.abs(p.Z) <= tam.Z / 2 + margen
end

-- 1) Revisión (no cambia nada) --------------------------------------------

local plan = {}
local carpetaTapices = workspace:FindFirstChild("Arte_de_los_Dioses")
carpetaTapices = carpetaTapices and carpetaTapices:FindFirstChild("Tapices")

for _, letra in LETRAS do
	local casa = casas:FindFirstChild("CASA_" .. letra)
	if not (casa and casa:IsA("Model")) then
		problema("falta el modelo CASA_" .. letra)
		continue
	end
	local puerta = casa:FindFirstChild("Puerta_Principal")
	local interior = puerta and puerta:GetAttribute("Interior")
	local aviso = puerta and puerta:FindFirstChild("Aviso")
	if typeof(interior) ~= "Vector3" or not (aviso and aviso:IsA("BasePart")) then
		problema("CASA_" .. letra .. ": su Puerta_Principal no tiene atributo Interior o Aviso")
		continue
	end
	local frente, nombre = cardinal(-interior)
	if nombre ~= ESPERADO[letra] then
		problema(`CASA_{letra}: la puerta sale hacia {nombre}, esperaba {ESPERADO[letra]}`)
		continue
	end
	local pivote = casa:GetPivot()
	if (aviso.Position - pivote.Position):Dot(frente) <= 0 then
		problema(`CASA_{letra}: la puerta no está del lado {nombre} del pivote`)
		continue
	end

	local paso = { casa = casa, letra = letra, frente = frente, nombre = nombre }
	if typeof(casa:GetAttribute("PivotOriginal")) == "CFrame" then
		paso.pivoteHecho = true
	end

	local nombreTapiz = TAPIZ[letra]
	if nombreTapiz then
		local dentro = casa:FindFirstChild("Tapices")
		local yaDentro = dentro and dentro:FindFirstChild(nombreTapiz)
		local suelto = carpetaTapices and carpetaTapices:FindFirstChild(nombreTapiz)
		if yaDentro then
			paso.tapizHecho = true
		elseif not (suelto and suelto:IsA("BasePart")) then
			problema(`CASA_{letra}: no encontré {nombreTapiz} en Workspace.Arte_de_los_Dioses.Tapices`)
			continue
		elseif not dentroDeCaja(casa, suelto.Position, 3) then
			problema(`CASA_{letra}: {nombreTapiz} no está dentro de la casa`)
			continue
		else
			paso.tapiz = suelto
		end
	end
	table.insert(plan, paso)
end

-- 2) Aplicar ----------------------------------------------------------------

if problemas > 0 then
	log(`\nNo cambié nada: {problemas} problema(s).`)
elseif ensayo then
	for _, paso in plan do
		local tapiz = if paso.tapiz then " + meter " .. paso.tapiz.Name elseif paso.tapizHecho then " (tapiz ya estaba)" else ""
		local piv = if paso.pivoteHecho then "pivote ya girado" else "girar pivote hacia " .. paso.nombre
		log(`CASA_{paso.letra}: {piv}{tapiz}`)
	end
	log("\nENSAYO: no cambié nada. Para aplicar: _G.CASAS_SOLO_LISTAR = false y vuelve a correrlo.")
else
	local giradas, tapices = 0, 0
	for _, paso in plan do
		local casa = paso.casa
		if not paso.pivoteHecho then
			local antes = casa:GetPivot()
			local pos = antes.Position
			casa:SetAttribute("PivotOriginal", antes)
			casa.WorldPivot = CFrame.lookAt(pos, pos + paso.frente)
			casa:SetAttribute("Frente", "Puerta_Principal")
			giradas += 1
		end
		if paso.tapiz then
			local carpeta = casa:FindFirstChild("Tapices")
			if not carpeta then
				carpeta = Instance.new("Folder")
				carpeta.Name = "Tapices"
				carpeta.Parent = casa
			end
			paso.tapiz:SetAttribute("PadreOriginal", paso.tapiz.Parent:GetFullName())
			paso.tapiz.Parent = carpeta
			tapices += 1
		end
		log(`CASA_{paso.letra}: frente {paso.nombre}`)
	end
	log(`\nLISTO: {giradas} pivotes girados, {tapices} tapices metidos. Las piezas no se movieron. Guarda tú el lugar cuando lo revises.`)
end
