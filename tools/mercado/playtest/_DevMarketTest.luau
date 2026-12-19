--!nocheck
-- TEMPORAL (Claude, 19-dic): play test automatico del mercado. Solo corre en Studio
-- y solo escribe en la consola ([MKT] ...). BORRAR este archivo (y Net.DevInvoke)
-- antes de publicar, junto con _DevSelfTest y _DevMarketScan.
-- Corre como Emperador (el tributo no se cobra a si mismo), un solo jugador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LogService = game:GetService("LogService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)

local M = { Priority = 950 }

local function out(s)
	warn("[MKT] " .. s)
end

local function run(P)
	local S = script.Parent
	local DS = require(S.DataService)
	local Inv = require(S.InventoryService)
	local Eco = require(S.EconomyService)
	local Net = require(S.Parent.Util.Net)
	local CocinaService = require(S.CocinaService)
	local CodicesService = require(S.CodicesService)
	local MNS = require(S.MarketNpcService)

	local function act(name, data)
		local ok = Net.DevInvoke(P, name, data)
		if not ok then
			out("FAIL accion no registrada: " .. name)
		end
		task.wait(0.4)
	end
	local function cac()
		return DS.GetCacao(P)
	end
	local function go(x, y, z)
		P.Character:PivotTo(CFrame.new(x, y + 3, z))
		task.wait(1.4)
	end
	local function ck(label, cond, detail)
		out((cond and "PASS " or "FAIL ") .. label .. " | " .. tostring(detail or ""))
	end
	local function delta(f)
		local a = cac()
		f()
		return cac() - a
	end
	local function T(name, f)
		local ok, e = pcall(f)
		if not ok then
			out("FAIL ERROR en " .. name .. ": " .. tostring(e))
		end
	end
	local pr = Eco.Price

	DS.AddCacao(P, 20000, "mkt")
	out(("INICIO tributo=%s salario=%s indice=%s team=%s cacao=%d"):format(tostring(GameState.Get("Tax")), tostring(GameState.Get("Wage")), tostring(GameState.Get("PriceIndex")), P.Team and P.Team.Name or "-", cac()))

	T("Granero", function()
		go(810, 65, 977)
		Inv.Clear(P)
		local d = delta(function() act("Granero", { op = "comprar", item = "Semilla_Maiz", n = 3 }) end)
		ck("Granero: comprar 3 semillas de maiz", d == -3 * pr(8) and Inv.Count(P, "Semilla_Maiz") == 3, ("delta=%d esperado=%d"):format(d, -3 * pr(8)))
		Inv.Add(P, "Costal_Maiz", 2)
		d = delta(function() act("Granero", { op = "vender", item = "Costal_Maiz", n = 2 }) end)
		ck("Granero: vender 2 costales de maiz", d == 2 * pr(29) and Inv.Count(P, "Costal_Maiz") == 0, ("delta=%d esperado=%d"):format(d, 2 * pr(29)))
		Inv.Add(P, "Costal_Chia", 1)
		d = delta(function() act("Granero", { op = "vender", item = "Costal_Chia", n = 1 }) end)
		ck("Granero: vender 1 costal de chia", d == pr(56), ("delta=%d esperado=%d"):format(d, pr(56)))
		d = delta(function() act("Granero", { op = "comprar", item = "Masa_Nixtamal", n = 1 }) end)
		out(("INFO Granero: comprar 1 masa delta=%d masa=%d (si 0, no habia existencias)"):format(d, Inv.Count(P, "Masa_Nixtamal")))
		go(700, 60, 900)
		d = delta(function() act("Granero", { op = "comprar", item = "Semilla_Maiz", n = 1 }) end)
		ck("Granero: lejos del mostrador no vende", d == 0, d)
	end)

	T("Pescaderia", function()
		go(995, 64, 947)
		Inv.Clear(P)
		Inv.Add(P, "Charales", 5)
		Inv.Add(P, "Acocil", 3)
		Inv.Add(P, "Pescado_Blanco", 4)
		local exp = 5 * pr(2) + 3 * pr(3) + 4 * pr(4)
		local d = delta(function() act("Pescaderia", { op = "vender" }) end)
		ck("Pescaderia: vender todo (5 charales, 3 acocil, 4 blanco)", math.abs(d - exp) <= 3 and Inv.Count(P, "Pescado_Blanco") == 0, ("delta=%d esperado~%d"):format(d, exp))
		d = delta(function() act("Pescaderia", { op = "comprar", item = "Pescado_Blanco", n = 1 }) end)
		ck("Pescaderia: comprar 1 pescado blanco", d == -pr(6) and Inv.Count(P, "Pescado_Blanco") == 1, ("delta=%d esperado=%d"):format(d, -pr(6)))
		d = delta(function() act("Pescaderia", { op = "permiso" }) end)
		out("INFO Pescaderia: permiso delta=" .. d)
	end)

	T("Minerales", function()
		go(695, 64, 937)
		Inv.Clear(P)
		Inv.Add(P, "Obsidiana", 2)
		Inv.Add(P, "Cobre", 2)
		Inv.Add(P, "Turquesa", 1)
		Inv.Add(P, "Oro", 3)
		Inv.Add(P, "Jade", 1)
		local exp = 2 * pr(2) + 2 * pr(4) + pr(10) + 3 * pr(6) + pr(10)
		local d = delta(function() act("Minerales", { op = "vender" }) end)
		ck("Minerales: vender todo", math.abs(d - exp) <= 3 and Inv.Count(P, "Oro") == 0, ("delta=%d esperado~%d"):format(d, exp))
		Inv.Add(P, "Oro", 2)
		d = delta(function() act("Minerales", { op = "vender", item = "Oro" }) end)
		ck("Minerales: vender 2 oro (6 c/u)", math.abs(d - 2 * pr(6)) <= 1, ("delta=%d esperado~%d"):format(d, 2 * pr(6)))
	end)

	T("Herramientas", function()
		go(782, 65, 978)
		Inv.Clear(P)
		for _, id in { "Red_Pesca", "Batea", "Pico" } do
			local d = delta(function() act("Herramientas", { op = "comprar", item = id }) end)
			ck("Herramientas: comprar " .. id, (d == -10 or d == -pr(10)) and Inv.Count(P, id) == 1, ("delta=%d"):format(d))
		end
		local slots = Inv.Slots(P)
		local d = delta(function() act("Herramientas", { op = "canasta" }) end)
		ck("Herramientas: comprar canasta (+5 casillas)", Inv.Slots(P) == slots + 5, ("delta=%d casillas %d -> %d"):format(d, slots, Inv.Slots(P)))
		d = delta(function() act("Herramientas", { op = "canasta" }) end)
		ck("Herramientas: 2a canasta rechazada", d == 0, d)
	end)

	T("Codices", function()
		go(738, 64, 855)
		Inv.Clear(P)
		local d = delta(function() act("Codices", { op = "comprar", item = "Codice_Estrellas_I" }) end)
		ck("Codices: comprar Estrellas I (30)", (d == -30 or d == -pr(30)) and Inv.Count(P, "Codice_Estrellas_I") == 1, ("delta=%d"):format(d))
		local before = CodicesService.GetSubject(P, "Estrellas")
		act("Codices", { op = "leer", subject = "Estrellas" })
		task.wait(2)
		out(("INFO Codices: leer Estrellas materia %s -> %s"):format(tostring(before), tostring(CodicesService.GetSubject(P, "Estrellas"))))
		d = delta(function() act("Codices", { op = "comprar", item = "Codice_Glifos_II" }) end)
		out("INFO Codices: comprar Glifos II delta=" .. d .. " (80 esperado)")
	end)

	T("Joyeria", function()
		go(738, 64, 926)
		Inv.Clear(P)
		Inv.Add(P, "Cobre", 3)
		act("Joyeria", { op = "fabricar", item = "Joya_Cobre" })
		task.wait(9)
		ck("Joyeria: fabricar joya de cobre (3 cobre)", Inv.Count(P, "Joya_Cobre") == 1 and Inv.Count(P, "Cobre") == 0, ("joya=%d cobre=%d"):format(Inv.Count(P, "Joya_Cobre"), Inv.Count(P, "Cobre")))
		local d = delta(function() act("Joyeria", { op = "vender", item = "Joya_Cobre" }) end)
		ck("Joyeria: vender joya de cobre (20)", math.abs(d - pr(20)) <= 1, ("delta=%d"):format(d))
		Inv.Add(P, "Oro", 4)
		act("Joyeria", { op = "fabricar", item = "Joya_Oro" })
		task.wait(13)
		ck("Joyeria: fabricar joya de oro (4 oro)", Inv.Count(P, "Joya_Oro") == 1, ("joya=%d"):format(Inv.Count(P, "Joya_Oro")))
		d = delta(function() act("Joyeria", { op = "vender", item = "Joya_Oro" }) end)
		ck("Joyeria: vender joya de oro (36)", math.abs(d - pr(36)) <= 1, ("delta=%d"):format(d))
	end)

	T("Herbolaria", function()
		go(695, 64, 844)
		Inv.Clear(P)
		local d = delta(function() act("Herbolaria", { op = "semilla", item = "Pericon", n = 1 }) end)
		ck("Herbolaria: comprar semilla de pericon (10)", math.abs(d + pr(10)) <= 1 and Inv.Count(P, "Semilla_Pericon") >= 1, ("delta=%d"):format(d))
		d = delta(function() act("Herbolaria", { op = "remedio", item = "Remedio_Pericon", n = 1 }) end)
		ck("Herbolaria: comprar remedio de pericon (12)", math.abs(d + pr(12)) <= 1 and Inv.Count(P, "Remedio_Pericon") == 1, ("delta=%d"):format(d))
		act("Herbolaria", { op = "beber", item = "Remedio_Pericon" })
		ck("Herbolaria: beber remedio", Inv.Count(P, "Remedio_Pericon") == 0, Inv.Count(P, "Remedio_Pericon"))
		Inv.Add(P, "Costal_Pericon", 2)
		d = delta(function() act("Herbolaria", { op = "vender" }) end)
		ck("Herbolaria: vender 2 costales de pericon (41 c/u)", math.abs(d - 2 * pr(41)) <= 2, ("delta=%d esperado~%d"):format(d, 2 * pr(41)))
	end)

	T("Corral", function()
		go(995, 64, 930)
		Inv.Clear(P)
		local d = delta(function() act("Corral", { op = "comprar", item = "Guajolote", n = 1 }) end)
		ck("Corral: comprar 1 cria de guajolote (45)", math.abs(d + pr(45)) <= 1, ("delta=%d"):format(d))
		Inv.Add(P, "Carne_Pato", 2)
		d = delta(function() act("Corral", { op = "vender" }) end)
		ck("Corral: NO compra carne (animales solo adorno)", d == 0 and Inv.Count(P, "Carne_Pato") == 2, ("delta=%d carne=%d"):format(d, Inv.Count(P, "Carne_Pato")))
	end)

	T("Artesania", function()
		Inv.Clear(P)
		go(871, 65, 978)
		Inv.Add(P, "Ayate", 2)
		local d = delta(function() act("Artesania", { op = "vender", shop = "Textiles", item = "Ayate" }) end)
		ck("Textiles: vender 2 ayates (4 c/u)", math.abs(d - pr(8)) <= 1 and Inv.Count(P, "Ayate") == 0, ("delta=%d esperado~%d"):format(d, pr(8)))
		d = delta(function() act("Artesania", { op = "comprar", shop = "Textiles", item = "Hilo" }) end)
		ck("Textiles: comprar 1 hilo (1)", math.abs(d + pr(1)) <= 1 and Inv.Count(P, "Hilo") == 1, ("delta=%d"):format(d))
		d = delta(function() act("Artesania", { op = "comprar", shop = "Textiles", item = "Huipil" }) end)
		out(("INFO Textiles: comprar huipil delta=%d (existencias iniciales)"):format(d))
		go(907, 65, 978)
		Inv.Add(P, "Escombro", 8)
		d = delta(function() act("Artesania", { op = "vender", shop = "Ceramica", item = "Escombro" }) end)
		ck("Ceramica: vender 8 escombro (4 por 1)", math.abs(d - pr(2)) <= 1 and Inv.Count(P, "Escombro") == 0, ("delta=%d esperado~%d"):format(d, pr(2)))
		d = delta(function() act("Artesania", { op = "comprar", shop = "Ceramica", item = "Cuenco" }) end)
		out(("INFO Ceramica: comprar cuenco delta=%d (esperado -7 si hay existencias)"):format(d))
		go(953, 64, 855)
		Inv.Add(P, "Plumas", 10)
		d = delta(function() act("Artesania", { op = "vender", shop = "Plumeria", item = "Plumas" }) end)
		ck("Plumeria: vender 10 plumas (2 c/u)", math.abs(d - pr(20)) <= 1 and Inv.Count(P, "Plumas") == 0, ("delta=%d esperado~%d"):format(d, pr(20)))
		d = delta(function() act("Artesania", { op = "comprar", shop = "Plumeria", item = "Abanico" }) end)
		out(("INFO Plumeria: comprar abanico delta=%d (esperado -14 si hay)"):format(d))
		go(953, 64, 926)
		d = delta(function() act("Artesania", { op = "comprar", shop = "Copal", item = "Copal" }) end)
		out(("INFO Copal: comprar 1 copal delta=%d copal=%d (Max pidio copal ilimitado a precio fijo 2)"):format(d, Inv.Count(P, "Copal")))
	end)

	T("PuestosComida", function()
		local Kinds = Config.Agriculture.Stalls.Kinds
		local Prices = Config.Agriculture.Stalls.Prices
		local list = CocinaService.NpcStalls()
		table.sort(list, function(a, b)
			return a.number < b.number
		end)
		out("INFO puestos de comida registrados: " .. #list)
		for _, st in list do
			Inv.Clear(P)
			local tipo = st.model and st.model:GetAttribute("Tipo")
			local kind
			for _, k in Kinds do
				if k.Id == tipo then
					kind = k
				end
			end
			local p = st.part.Position
			go(p.X, p.Y, p.Z)
			act("Puesto", { puesto = st.number, op = "atender" })
			local mine = CocinaService.StallOf(P)
			if not kind then
				out(("FAIL Puesto %d: sin Tipo valido (%s)"):format(st.number, tostring(tipo)))
			elseif kind.Soon then
				out(("INFO Puesto %d (%s): Proximamente (dueno=%s)"):format(st.number, kind.Id, tostring(mine == st.number)))
			else
				ck(("Puesto %d (%s): atender"):format(st.number, kind.Id), mine == st.number, tostring(mine))
				for _, dish in kind.Sells do
					Inv.Add(P, dish, 3)
					act("Puesto", { puesto = st.number, op = "surtir", item = dish, n = 3 })
					ck(("Puesto %d: surtir 3 %s"):format(st.number, dish), Inv.Count(P, dish) == 0, "en barra=" .. Inv.Count(P, dish))
				end
				Inv.Add(P, "Tortillas", 2)
				act("Puesto", { puesto = st.number, op = "surtir", item = "Tortillas", n = 2 })
				ck(("Puesto %d: rechaza plato ajeno"):format(st.number), Inv.Count(P, "Tortillas") == 2, Inv.Count(P, "Tortillas"))
				ck(("Puesto %d: NpcActive"):format(st.number), CocinaService.NpcActive(st.number), "")
				local d = delta(function()
					CocinaService.NpcBuy(st.number)
				end)
				local okp = false
				for _, dish in kind.Sells do
					if d == Prices[dish] or math.abs(d - pr(Prices[dish])) <= 1 then
						okp = true
					end
				end
				ck(("Puesto %d: cliente NPC compra 1 plato"):format(st.number), okp, "cobro=" .. d)
				local first = kind.Sells[1]
				act("Puesto", { puesto = st.number, op = "retirar", item = first, n = 1 })
				ck(("Puesto %d: retirar 1 %s"):format(st.number, first), Inv.Count(P, first) >= 1, Inv.Count(P, first))
				act("Puesto", { puesto = st.number, op = "dejar" })
				ck(("Puesto %d: dejar el puesto"):format(st.number), CocinaService.StallOf(P) == nil, "")
			end
			if mine == st.number then
				act("Puesto", { puesto = st.number, op = "dejar" })
			end
		end
		-- lejos
		go(700, 60, 900)
		local first = list[1]
		act("Puesto", { puesto = first.number, op = "atender" })
		ck("Puesto: atender desde lejos se rechaza", CocinaService.StallOf(P) == nil, "")
	end)

	T("Cocinar", function()
		local fogon = Workspace:FindFirstChild("Puestos_Comida") and Workspace.Puestos_Comida:FindFirstChild("Puesto_1")
		local anchor = fogon and fogon:FindFirstChild("CocinarAncla", true)
		local p = anchor and anchor.WorldPosition or Vector3.new(798, 65, 944)
		go(p.X, p.Y, p.Z)
		Inv.Clear(P)
		Inv.Add(P, "Masa_Nixtamal", 1)
		act("Cocina", { op = "cocinar", receta = "Tortillas" })
		task.wait(8)
		ck("Cocina: tortillas (1 masa -> 4)", Inv.Count(P, "Tortillas") == 4, Inv.Count(P, "Tortillas"))
		Inv.Add(P, "Tuna", 3)
		act("Cocina", { op = "cocinar", receta = "Agua_Tuna" })
		task.wait(8)
		ck("Cocina: agua de tuna (3 tunas -> 4)", Inv.Count(P, "Agua_Tuna") == 4, Inv.Count(P, "Agua_Tuna"))
		Inv.Add(P, "Pescado_Blanco", 1)
		Inv.Add(P, "Chile_Molido", 1)
		act("Cocina", { op = "cocinar", receta = "Caldo_Pescado" })
		task.wait(12)
		out("INFO Cocina: caldo de pescado ->" .. Inv.Count(P, "Caldo_Pescado"))
		Inv.Add(P, "Calabaza_Picada", 1)
		Inv.Add(P, "Chile_Molido", 1)
		act("Cocina", { op = "cocinar", receta = "Calabaza_Guisada" })
		task.wait(12)
		ck("Cocina: calabaza guisada (1+1 -> 3)", Inv.Count(P, "Calabaza_Guisada") == 3, Inv.Count(P, "Calabaza_Guisada"))
	end)

	T("MercadoNPC", function()
		local stalls = MNS.Stalls()
		out("INFO mostradores de clientes NPC: " .. #stalls)
		local names = {}
		for _, s in stalls do
			table.insert(names, s.id)
		end
		out("INFO ids: " .. table.concat(names, ","))
		for _, s in stalls do
			local okb = MNS.Trade(s.id, "buy")
			local okd = MNS.Trade(s.id, "deliver")
			out(("INFO NPC %s: buy=%s deliver=%s"):format(s.id, tostring(okb), tostring(okd)))
		end
		out(MNS.Stats())
	end)

	T("Tributo", function()
		local oldTax = GameState.Get("Tax")
		for _, t in { 0.1, 0.2, 0.3 } do
			Eco.SetTax(t)
			local a = cac()
			local net, tax = Eco.ApplyTax({}, 100)
			ck(("Tributo %d%%: venta 100 -> vendedor %d, Emperador %d"):format(t * 100, net, tax), net + tax == 100 and tax == math.floor(100 * t) and cac() - a == tax, ("emperador +%d"):format(cac() - a))
		end
		local net, tax = Eco.ApplyTax(P, 100)
		ck("Tributo: el Emperador no se cobra a si mismo", net == 100 and tax == 0, ("net=%d tax=%d"):format(net, tax))
		Eco.SetTax(oldTax)
	end)

	out("FIN del play test del mercado")
end

function M.Start()
	-- Apagado por defecto: para correrlo, en la barra de comandos del servidor:
	-- workspace:SetAttribute("RunMarketTest", true) y luego Play (antes de Play, en edicion).
	if not RunService:IsStudio() or not Workspace:GetAttribute("RunMarketTest") then
		return
	end
	local S = script.Parent
	local DS = require(S.DataService)
	local P
	local deadline = os.clock() + 180
	while os.clock() < deadline do
		local f = Players:GetPlayers()[1]
		if f and DS.IsLoaded(f) and f.Character and f.Character:FindFirstChildOfClass("Humanoid") then
			P = f
			break
		end
		task.wait(1)
	end
	if not P then
		out("sin jugador")
		return
	end
	-- Espera a que _DevSelfTest termine (mata al personaje en su prueba de muerte).
	local done = false
	local t0 = os.clock()
	while os.clock() - t0 < 120 and not done do
		for _, e in ipairs(LogService:GetLogHistory()) do
			if string.find(e.message, "FIN de las pruebas", 1, true) then
				done = true
				break
			end
		end
		task.wait(2)
	end
	task.wait(6)
	local ok, err = pcall(run, P)
	if not ok then
		out("FAIL ERROR general: " .. tostring(err))
	end
end

return M
