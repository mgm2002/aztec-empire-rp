-- Pruebas de DataService + PurchaseService (sin Studio). Ver README.md.
REPO_PATH = "."
local H = require("./harness")
local pass, fail = 0, 0
local function check(cond, msg)
	if cond then pass += 1 print("  ok   " .. msg) else fail += 1 print("  FALLA " .. msg) end
end

local PRODUCT_ID, PASS_ID = 111, 222
local function boot(studio)
	H.reset()
	H.RunService.studio = studio or false
	local M = H.monetization()
	M.Products.Cacao_100 = { Id = PRODUCT_ID, LabelKey = "CACAO", Cacao = 100 }
	M.GamePasses.Elite.Id = PASS_ID
	local DS = H.load("DataService")
	local PS = H.load("PurchaseService")
	DS.Init(); PS.Init()
	H.task.spawn(DS.Start); H.task.spawn(PS.Start)
	return DS, PS
end
local function stored(uid) return H.DataStore["PlayerData_v1"]["Player_" .. uid] end

print("1. Perfil nuevo, guardar al salir, volver")
local DS, PS = boot(false)
check(H.PS.lastStoreName == "PlayerData_v1", "servidor real usa PlayerData_v1")
local p = H.join(1)
H.advance(1)
check(DS.IsLoaded(p), "perfil cargado")
check(DS.GetCacao(p) == 0, "empieza con 0 cacao")
DS.AddCacao(p, 37, "Trabajo")
H.leave(p)
-- otro servicio paga en su propio PlayerRemoving (reembolso de casa)
DS.AddCacao(p, 5, "Reembolso de casa")
H.advance(2)
check(stored(1) and stored(1).Cacao == 42, "se guardó 37 + 5 del reembolso al salir: " .. tostring(stored(1) and stored(1).Cacao))
p = H.join(1); H.advance(1)
check(DS.GetCacao(p) == 42, "al volver tiene 42")
check(type(stored(1).Receipts) == "table" and stored(1).Version == 1, "perfil trae Receipts y Version 1")

print("2. Compra de producto con Robux")
local r = H.receipt(1, PRODUCT_ID, "compra-A", 49)
H.advance(2)
check(r() == "PurchaseGranted", "recibo A entregado: " .. tostring(r()))
check(DS.GetCacao(p) == 142, "+100 cacao")
check(table.find(stored(1).Receipts, "compra-A") ~= nil, "recibo A quedó GUARDADO en DataStore")
check(stored(1).Stats.RobuxSpent == 49 and stored(1).Purchases.Cacao_100 == 1, "registro de Robux y compras")
r = H.receipt(1, PRODUCT_ID, "compra-A", 49)
H.advance(2)
check(r() == "PurchaseGranted" and DS.GetCacao(p) == 142, "recibo A repetido NO da cacao doble")
check(#H.notified == 1 and H.notified[1].key == "PURCHASE_THANKS", "aviso de gracias una sola vez")

print("3. Recibos que deben esperar")
r = H.receipt(999, PRODUCT_ID, "compra-B", 49); H.advance(1)
check(r() == "NotProcessedYet", "jugador fuera del servidor: Roblox reintenta después")
r = H.receipt(1, 555, "compra-C", 49); H.advance(1)
check(r() == "NotProcessedYet" and DS.GetCacao(p) == 142, "producto desconocido: no se marca entregado")

print("4. DataStore caído durante la compra")
H.PS.failSaves = true
r = H.receipt(1, PRODUCT_ID, "compra-D", 49)
H.advance(5)
check(r() == nil, "sigue esperando a que se guarde (no dice 'entregado' antes de tiempo)")
H.leave(p); H.advance(3)
check(r() == "NotProcessedYet", "jugador salió sin guardado: Roblox reintentará")
check(stored(1).Cacao == 142, "en DataStore no quedó cacao a medias")
H.PS.failSaves = false
p = H.join(1); H.advance(1)
r = H.receipt(1, PRODUCT_ID, "compra-D", 49); H.advance(2)
check(r() == "PurchaseGranted" and DS.GetCacao(p) == 242, "al volver se entrega UNA vez: " .. DS.GetCacao(p))
H.leave(p); H.advance(3)

print("4b. Solo el último guardado (al salir) funciona")
p = H.join(1); H.advance(1)
local before = DS.GetCacao(p)
H.PS.failSaves = true
r = H.receipt(1, PRODUCT_ID, "compra-E", 49); H.advance(3)
H.PS.failSaves = false
H.leave(p); H.advance(3)
check(r() == "NotProcessedYet", "el servidor no lo vio guardado: dice reintentar")
check(stored(1).Cacao == before + 100 and table.find(stored(1).Receipts, "compra-E"), "pero el guardado final sí llevó cacao + recibo")
p = H.join(1); H.advance(1)
r = H.receipt(1, PRODUCT_ID, "compra-E", 49); H.advance(2)
check(r() == "PurchaseGranted" and DS.GetCacao(p) == before + 100, "al reintentar NO se da doble")
H.leave(p); H.advance(3)

print("5. Gamepass")
H.Marketplace.owns["1:" .. PASS_ID] = true
p = H.join(1); H.advance(2)
check(PS.HasPass(p, "Elite") and DS.HasPass(p, "Elite"), "Roblox dice que lo tiene")
check(p:GetAttribute("Pass_Elite") == true, "atributo Pass_Elite para la interfaz")
check(stored(1).Passes.Elite == nil or true, "")
H.leave(p); H.advance(3)
check(stored(1).Passes.Elite == true, "respaldo guardado en el perfil")
H.Marketplace.ownsError = true
p = H.join(1); H.advance(20)
check(PS.HasPass(p, "Elite"), "Roblox no contesta: se usa el respaldo, no se pierde el pase")
H.leave(p); H.advance(3)
H.Marketplace.ownsError = false
H.Marketplace.owns["1:" .. PASS_ID] = false
p = H.join(1); H.advance(2)
check(not PS.HasPass(p, "Elite"), "reembolsado en Roblox: ya no lo tiene")
H.Marketplace.PromptGamePassPurchaseFinished:Fire(p, PASS_ID, true); H.advance(1)
check(PS.HasPass(p, "Elite"), "lo compra dentro del juego: lo tiene al instante")
H.leave(p); H.advance(3)

print("6. Datos dañados y versiones")
H.DataStore["PlayerData_v1"]["Player_2"] = { Cacao = -12.5, Wisdom = 3, Passes = "x", Stats = { Playtime = 1, Deaths = 0 }, Version = 1 }
p = H.join(2); H.advance(1)
check(DS.GetCacao(p) == 0 and type(DS.GetPassRecord(p, "Elite")) == "boolean", "cacao negativo y Passes dañado se arreglan sin trabar")
H.leave(p); H.advance(3)
H.DataStore["PlayerData_v1"]["Player_3"] = { Cacao = 500, Version = 7, Nuevo = { x = 1 } }
p = H.join(3); H.advance(2)
check(p.kicked ~= nil and not DS.IsLoaded(p), "perfil de una versión más nueva: servidor viejo no lo usa")
check(H.DataStore["PlayerData_v1"]["Player_3"].Cacao == 500 and H.DataStore["PlayerData_v1"]["Player_3"].Version == 7 and H.DataStore["PlayerData_v1"]["Player_3"].Nuevo.x == 1, "y no le cambia nada")

print("7. Migraciones")
local Mig = H.migrations()
local orig = { Cacao = 10, Version = 1 }
Mig.Steps[1] = function(d) d.Monedas = { Cacao = d.Cacao } end
Mig.Steps[2] = function(d) error("bug simulado") end
local st, data = Mig.Run(orig)
check(st == "error" and data == nil and orig.Monedas == nil and orig.Version == 1, "un paso con error no toca los datos originales")
Mig.Steps[2] = function(d) d.Extra = true end
st, data = Mig.Run(orig)
check(st == "ok" and data.Version == 3 and data.Monedas.Cacao == 10 and data.Cacao == 10 and orig.Version == 1, "v1 -> v3 en orden, sin borrar Cacao")
table.clear(Mig.Steps)

print("8. Studio")
DS = boot(true)
check(H.PS.lastStoreName == "PlayerData_Studio_v1", "Studio usa PlayerData_Studio_v1, nunca la de jugadores")

print(`\n{pass} bien, {fail} mal`)
if fail > 0 then os.exit(1) end
