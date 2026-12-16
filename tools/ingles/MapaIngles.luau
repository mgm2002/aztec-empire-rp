--!nocheck
-- Pasa a INGLÉS los textos en español que viven en el mapa (MALLAS.rbxl):
-- ProximityPrompt.ObjectText / ActionText de los muebles, los atributos
-- Texto / TextoFin de los Punto_1, el DisplayName de 3 NPC de muestra y los
-- textos en español escritos dentro de 3 scripts del lugar que no están en
-- Rojo (SistemaMuebles, MueblesCliente y el Script viejo de Workspace.SEMBRIO).
-- Recorre Workspace, ServerStorage y ReplicatedStorage (las plantillas de
-- muebles se clonan al amueblar). Solo cambia textos que estén en la tabla;
-- todo lo demás queda igual. Los textos que dependen de Strings (letreros de
-- locales, avisos de código) NO se tocan aquí: ya salen de StringsEn.
--
-- Uso en la barra de comandos de Studio (modo edición, con turno de Studio):
--   _G.INGLES("ensayo")   -> solo cuenta, no cambia nada
--   _G.INGLES("aplicar")  -> cambia al inglés (luego guardar MALLAS.rbxl)
--   _G.INGLES("deshacer") -> vuelve al español de antes
-- Respaldo: guardar MALLAS.rbxl antes de aplicar.

local ES_A_EN: { [string]: string } = {
	["Tea de ocote"] = "Ocote pine torch",
	["Petate para dormir"] = "Sleeping mat",
	["Banca de piedra"] = "Stone bench",
	["Diván"] = "Divan",
	["Costales de ixtle"] = "Ixtle sacks",
	["Baúl"] = "Chest",
	["Fogón"] = "Hearth",
	["Banca de tule"] = "Tule bench",
	["Cama de petates"] = "Mat bed",
	["Cántaro"] = "Clay pitcher",
	["Banco de tronco"] = "Log stool",
	["Banca de adobe"] = "Adobe bench",
	["Banco de tule"] = "Tule stool",
	["Altar doméstico"] = "Home altar",
	["Banco de carrizo"] = "Reed bench",
	["Camastro de carrizo"] = "Reed cot",
	["Hilado de algodón"] = "Cotton spinning",
	["Telar de cintura"] = "Backstrap loom",
	["Fardos de tributo"] = "Tribute bundles",
	["Sillón de tule"] = "Tule armchair",
	["Silla de carrizo"] = "Reed chair",
	["Espejo de obsidiana"] = "Obsidian mirror",
	["Asiento de consejero"] = "Advisor's seat",
	["Mesa del tlacuilo"] = "Tlacuilo's table",
	["Sillón señorial"] = "Noble's armchair",
	["Mesa de piedra"] = "Stone table",
	["Cama de madera"] = "Wooden bed",
	["Cempasúchil"] = "Cempasúchil",
	["Huéhuetl"] = "Huéhuetl",
	["Petate señorial"] = "Noble's mat",
	["Estrado señorial"] = "Noble's dais",
	["Silla de noble"] = "Noble's chair",
	["Lugar de invitado"] = "Guest seat",
	["Lugar de remero"] = "Paddler's seat",
	["Trono de la trajinera"] = "Trajinera throne",
	["Moler maíz"] = "Grind corn",
	["Orar y ofrendar"] = "Pray and offer",
	["Hilar algodón"] = "Spin cotton",
	["Mecer la cuna"] = "Rock the cradle",
	["Pintar códice"] = "Paint codex",
	["Tocar huéhuetl"] = "Play huéhuetl",
	["Subir la compuerta"] = "Raise the floodgate",
	["Guarda mantas de algodón, huipiles doblados y unos granos de cacao."] = "It holds cotton blankets, folded huipiles, and a few cacao beans.",
	["Costales de ixtle llenos de maíz, frijol y chía."] = "Ixtle sacks full of corn, beans, and chia.",
	["Sandalias, mantas finas y adornos de pluma para las fiestas."] = "Sandals, fine blankets, and feather ornaments for the festivals.",
	["Bebes agua fresca de la tinaja."] = "You drink fresh water from the clay jar.",
	["Sirves agua fresca con la jícara."] = "You serve fresh water with the gourd cup.",
	["Mueles el nixtamal en el metate..."] = "You grind the nixtamal on the metate...",
	["Martajas chile y tomate en el molcajete..."] = "You crush chili and tomato in the molcajete...",
	["Sirves agua de la olla con una jícara."] = "You serve water from the pot with a gourd cup.",
	["Bebes atole tibio."] = "You drink warm atole.",
	["Ofreces copal a los dioses de la casa..."] = "You offer copal to the household gods...",
	["Echas copal al sahumador: su humo purifica la casa."] = "You add copal to the censer: its smoke purifies the house.",
	["Barres el piso. Para los mexicas, barrer era un acto sagrado."] = "You sweep the floor. For the Mexica, sweeping was a sacred act.",
	["Mazorcas, tortillas envueltas en una servilleta y chiles secos."] = "Ears of corn, tortillas wrapped in a napkin, and dried chilies.",
	["Sirves agua de la olla de barro."] = "You serve water from the clay pot.",
	["Comes sentado en la estera, como en casa."] = "You sit on the mat and eat, just like at home.",
	["Hilas algodón con el malacate."] = "You spin cotton with the spindle.",
	["Tejes en el telar de cintura, como las mujeres mexicas."] = "You weave on the backstrap loom, like Mexica women do.",
	["Te lavas las manos y la cara en el apaxtli."] = "You wash your hands and face in the apaxtli basin.",
	["La coa: bastón plantador para sembrar maíz, frijol y calabaza en la milpa."] = "The coa: a digging stick for planting corn, beans, and squash in the milpa.",
	["Tributo de las provincias: mantas de algodón, costales de cacao, plumas finas y cuentas de jade."] = "Tribute from the provinces: cotton blankets, sacks of cacao, fine feathers, and jade beads.",
	["Tejes una manta de algodón en el telar."] = "You weave a cotton blanket on the loom.",
	["Comes tamales y fruta de temporada."] = "You eat tamales and seasonal fruit.",
	["Manta de algodón pintada con grecas: un lujo que solo la nobleza podía exhibir."] = "Painted cotton blanket with greca designs: a luxury only the nobility could display.",
	["Loza policroma estilo Cholula, para ocasiones especiales."] = "Polychrome pottery in the Cholula style, for special occasions.",
	["Tomas una guayaba madura."] = "You take a ripe guava.",
	["Tu reflejo se ve oscuro en la obsidiana. Tezcatlipoca, el Espejo Humeante, todo lo ve."] = "Your reflection looks dark in the obsidian. Tezcatlipoca, the Smoking Mirror, sees all.",
	["Chimalli: escudo de varas y plumas. Sus diseños cuentan las hazañas de su dueño."] = "Chimalli: a shield of sticks and feathers. Its designs tell the deeds of its owner.",
	["Pintas glifos en un códice de papel amate, como los tlacuiloque."] = "You paint glyphs in an amate paper codex, like the tlacuiloque.",
	["Comes zapote, guayaba y tuna."] = "You eat zapote, guava, and prickly pear.",
	["Dalias (acocoxóchitl): los nobles mexicas cultivaban flores en sus patios y jardines."] = "Dahlias (acocoxóchitl): Mexica nobles grew flowers in their patios and gardens.",
	["Pegas plumas de quetzal y guacamaya: el arte de los amantecas."] = "You glue quetzal and macaw feathers: the art of the amantecas.",
	["Cempasúchil, la flor de veinte pétalos, para ofrendas, fiestas y adornos."] = "Cempasúchil, the twenty-petal flower, for offerings, festivals, and decorations.",
	["Lanzas, macuahuitl con filos de obsidiana y lanzadardos (átlatl) listos para la guerra."] = "Spears, macuahuitl with obsidian blades, and spear-throwers (atlatl), ready for war.",
	["Comes tortillas recién salidas del comal, con frijoles y chile."] = "You eat tortillas fresh from the comal, with beans and chili.",
	["La guacamaya come fruta en su percha."] = "The macaw eats fruit on its perch.",
	["Comes tortillas, frijoles, chile y fruta."] = "You eat tortillas, beans, chili, and fruit.",
	["Bebes xocolatl espumoso, bebida de nobles y guerreros."] = "You drink frothy xocolatl, a drink of nobles and warriors.",
	["Una guacamaya roja: sus plumas valían tanto como el oro."] = "A red macaw: its feathers were worth as much as gold.",
	["Listo: masa para tortillas y tamales."] = "Ready: dough for tortillas and tamales.",
	["Listo: un buen molli de chile y tomate."] = "Ready: a good molli of chili and tomato.",
	["El humo del copal sube al cielo."] = "The copal smoke rises to the sky.",
	["Petlacalli"] = "Petlacalli",
	["Cojines"] = "Cushions",
	["Banca"] = "Bench",
	["Sahumador"] = "Censer",
	["Ollas"] = "Clay pots",
	["Tinaja"] = "Water jar",
	["Antorcha"] = "Torch",
	["Metate"] = "Metate",
	["Molcajete"] = "Molcajete",
	["Petate decorado"] = "Decorated mat",
	["Jarra"] = "Jug",
	["Escoba"] = "Broom",
	["Canastos"] = "Baskets",
	["Patolli"] = "Patolli",
	["Comida"] = "Food",
	["Apaxtli"] = "Apaxtli",
	["Mesa baja"] = "Low table",
	["Coa"] = "Coa",
	["Tlecuilli"] = "Tlecuilli",
	["Telar"] = "Loom",
	["Cuna"] = "Cradle",
	["Manta pintada"] = "Painted blanket",
	["Vasijas policromas"] = "Polychrome pottery",
	["Fuego"] = "Fire",
	["Fruta"] = "Fruit",
	["Equipal"] = "Equipal chair",
	["Icpalli"] = "Icpalli",
	["Chimalli"] = "Chimalli",
	["Pebetero"] = "Fire bowl",
	["Tarima"] = "Dais",
	["Dalias"] = "Dahlias",
	["Mesa"] = "Table",
	["Arte plumario"] = "Featherwork",
	["Guacamaya"] = "Macaw",
	["Brasero"] = "Brazier",
	["Petate"] = "Mat",
	["Teponaztli"] = "Teponaztli",
	["Fogata"] = "Campfire",
	["Icpalli real"] = "Royal icpalli",
	["Armero"] = "Weapon rack",
	["Tlecuil"] = "Tlecuil",
	["Taburete"] = "Stool",
	["Brasero ceremonial"] = "Ceremonial brazier",
	["Lecho real"] = "Royal bed",
	["Trono imperial"] = "Imperial throne",
	["Sentarse"] = "Sit",
	["Apagar fuego"] = "Put out fire",
	["Acostarse"] = "Lie down",
	["Abrir"] = "Open",
	["Beber agua"] = "Drink water",
	["Revisar"] = "Check",
	["Ver"] = "View",
	["Comer"] = "Eat",
	["Tejer"] = "Weave",
	["Hacer salsa"] = "Make salsa",
	["Beber"] = "Drink",
	["Apagar brasas"] = "Put out embers",
	["Abrir puerta"] = "Open door",
	["Echar copal"] = "Add copal",
	["Barrer"] = "Sweep",
	["Servir agua"] = "Pour water",
	["Lavarse"] = "Wash up",
	["Oler"] = "Smell",
	["Mirarse"] = "Look in the mirror",
	["Tomar fruta"] = "Take fruit",
	["Comer fruta"] = "Eat fruit",
	["Lanzar frijoles"] = "Roll the beans",
	["Trabajar plumas"] = "Craft featherwork",
	["Tocar teponaztli"] = "Play teponaztli",
	["Beber chocolate"] = "Drink chocolate",
}

local NOMBRES_ES_A_EN: { [string]: string } = {
	["Guerrero"] = "Warrior",
	["Guerrera"] = "Warrior",
	["Guardia"] = "Guard",
}

local EN_A_ES: { [string]: string } = {}
local TOTAL = 0
for es, en in ES_A_EN do
	EN_A_ES[en] = es
	TOTAL += 1
end

local NOMBRES_EN_A_ES: { [string]: string } = { Warrior = "Guerrero", Guard = "Guardia" }
local ATRIBUTOS = { "Texto", "TextoFin" }

-- Scripts que viven solo en MALLAS.rbxl (no en Rojo) con textos que ve el
-- jugador. Se cambia solo el texto exacto de cada par; el resto del código
-- queda igual. Revisión del 16-dic.
local SCRIPTS: { { ruta: { string }, pares: { { string } } } } = {
	{
		ruta = { "ServerScriptService", "SistemaMuebles" },
		pares = {
			{ '"Apagar fuego" or "Encender fuego"', '"Put out fire" or "Light fire"' },
			{
				'" lanzó los 5 frijoles: ninguno cayó marcado. Pierde el turno."',
				'" rolled the 5 beans: none landed marked. Loses a turn."',
			},
			{
				'" lanzó los 5 frijoles: " .. n .. " marcado" .. (n > 1 and "s" or "") ..',
				'" rolled the 5 beans: " .. n .. " marked" .. "" ..',
			},
			{
				'". Avanza " .. av .. " casilla" .. (av > 1 and "s" or "") .. "."',
				'". Moves " .. av .. " space" .. (av > 1 and "s" or "") .. "."',
			},
		},
	},
	{
		ruta = { "StarterPlayer", "StarterPlayerScripts", "MueblesCliente" },
		pares = {
			{
				'"Toca Saltar para levantarte" or "Espacio para levantarte"',
				'"Tap Jump to stand up" or "Press Space to stand up"',
			},
		},
	},
	{
		ruta = { "Workspace", "SEMBRIO", "Part", "Script" },
		pares = {
			{ '"Mantén E ("..HARVEST_HOLD.."s) para Cosechar"', '"Hold E ("..HARVEST_HOLD.."s) to harvest"' },
			{ 'Prompt.ObjectText = "Maíz"', 'Prompt.ObjectText = "Corn"' },
			{
				'"Mantén E ("..PLANT_HOLD.."s) para Sembrar (requiere \'"',
				'"Hold E ("..PLANT_HOLD.."s) to plant (needs \'"',
			},
			{ 'Prompt.ObjectText = "Parcela"', 'Prompt.ObjectText = "Plot"' },
		},
	},
}

local function buscarRuta(ruta: { string }): Instance?
	local ok, actual = pcall(function()
		return game:GetService(ruta[1])
	end)
	if not ok then
		return nil
	end
	for i = 2, #ruta do
		actual = actual and actual:FindFirstChild(ruta[i])
	end
	return actual
end

-- Reemplazo de texto exacto (sin patrones de string.gsub).
local function reemplazar(texto: string, de: string, a: string): (string, number)
	local n, inicio = 0, 1
	while true do
		local i, j = string.find(texto, de, inicio, true)
		if not i then
			break
		end
		texto = string.sub(texto, 1, i - 1) .. a .. string.sub(texto, j + 1)
		inicio = i + #a
		n += 1
	end
	return texto, n
end

local function scripts(modo: string): number
	local ScriptEditorService = game:GetService("ScriptEditorService")
	local total = 0
	for _, s in SCRIPTS do
		local obj = buscarRuta(s.ruta)
		local nombre = table.concat(s.ruta, ".")
		if not (obj and obj:IsA("LuaSourceContainer")) then
			warn(`[INGLES] no encontré el script {nombre}`)
			continue
		end
		local fuente = (obj :: any).Source
		local cuenta = 0
		for _, par in s.pares do
			local de, a = par[1], par[2]
			if modo == "deshacer" then
				de, a = a, de
			end
			local n
			fuente, n = reemplazar(fuente, de, a)
			cuenta += n
		end
		total += cuenta
		print(`[INGLES] {nombre}: {cuenta} textos {if modo == "ensayo" then "por cambiar" else "cambiados"}`)
		if modo ~= "ensayo" and cuenta > 0 then
			local nueva = fuente
			local ok = pcall(function()
				ScriptEditorService:UpdateSourceAsync(obj, function()
					return nueva
				end)
			end)
			if not ok then
				(obj :: any).Source = nueva
			end
		end
	end
	return total
end

_G.INGLES = function(modo: string?)
	modo = modo or "ensayo"
	local deshacer = modo == "deshacer"
	local mapa = if deshacer then EN_A_ES else ES_A_EN
	local nombres = if deshacer then NOMBRES_EN_A_ES else NOMBRES_ES_A_EN
	local cambios, recorridos = 0, 0
	local porTexto: { [string]: number } = {}
	local function cambia(texto: string)
		porTexto[texto] = (porTexto[texto] or 0) + 1
		cambios += 1
	end
	for _, raiz in { workspace, game:GetService("ServerStorage"), game:GetService("ReplicatedStorage") } do
		for _, d in raiz:GetDescendants() do
			recorridos += 1
			if d:IsA("ProximityPrompt") then
				local objeto = mapa[d.ObjectText]
				if objeto then
					cambia(d.ObjectText)
					if modo ~= "ensayo" then
						d.ObjectText = objeto
					end
				end
				local accion = mapa[d.ActionText]
				if accion then
					cambia(d.ActionText)
					if modo ~= "ensayo" then
						d.ActionText = accion
					end
				end
			elseif d:IsA("Humanoid") then
				local nombre = nombres[d.DisplayName]
				if nombre then
					cambia(d.DisplayName)
					if modo ~= "ensayo" then
						d.DisplayName = nombre
					end
				end
			end
			for _, atributo in ATRIBUTOS do
				local valor = d:GetAttribute(atributo)
				if type(valor) == "string" and mapa[valor] then
					cambia(valor)
					if modo ~= "ensayo" then
						d:SetAttribute(atributo, mapa[valor])
					end
				end
			end
		end
	end
	cambios += scripts(modo)
	print(
		`[INGLES] {modo}: {recorridos} objetos recorridos, {cambios} textos {if modo == "ensayo"
			then "por cambiar"
			else "cambiados"}, {TOTAL} frases en la tabla`
	)
	return porTexto
end

print("[INGLES] listo: _G.INGLES('ensayo' | 'aplicar' | 'deshacer')")
