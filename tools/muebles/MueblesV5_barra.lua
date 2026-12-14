local __L = {}
local function __p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end table.insert(__L, table.concat(t, " ")) end
local print, warn = __p, function(...) __p("AVISO:", ...) end
local function __main()
local SOLO_LISTAR = false
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local S = 1 / 0.28
local ESC = 1.5
local D = {}
D.pos = {
{"Trono_Imperial",1507.50,273.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Dosel_Plumas",1513.60,273.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Abanicos_Plumas",1505.34,260.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Gran Salón del Trono"},
{"Abanicos_Plumas",1505.34,287.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Gran Salón del Trono"},
{"Estandarte_Imperial",1495.00,258.50,"W",0.000,63.00,"Casa_de_Aguilas",0.850,"Gran Salón del Trono"},
{"Estandarte_Imperial",1495.00,288.50,"W",0.000,63.00,"Casa_de_Aguilas",0.850,"Gran Salón del Trono"},
{"Brasero_Copal",1486.50,262.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Brasero_Copal",1486.50,285.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Alfombra_Imperial",1474.00,273.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Alfombra_Imperial",1441.00,273.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Alfombra_Imperial",1408.00,273.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Alfombra_Imperial",1375.00,273.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1467.00,263.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1467.00,284.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1439.00,263.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1439.00,284.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1410.50,263.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1410.50,284.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1382.00,263.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Pebetero_Alto",1382.00,284.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Estatua_Jaguar",1356.00,257.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Estatua_Jaguar",1356.00,289.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Disco_Solar_Pared",1467.00,236.80,"S",0.900,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Banca_Jardin",1467.00,238.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Gran Salón del Trono"},
{"Disco_Solar_Pared",1467.00,310.20,"N",0.900,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Banca_Jardin",1467.00,308.34,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Gran Salón del Trono"},
{"Disco_Solar_Pared",1382.00,236.80,"S",0.900,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Banca_Jardin",1382.00,238.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Gran Salón del Trono"},
{"Disco_Solar_Pared",1382.00,310.20,"N",0.900,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Banca_Jardin",1382.00,308.34,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Gran Salón del Trono"},
{"Escudo_Mosaico",1453.00,236.60,"S",1.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Escudo_Mosaico",1453.00,310.40,"N",1.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Escudo_Mosaico",1410.50,236.60,"S",1.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Escudo_Mosaico",1410.50,310.40,"N",1.000,63.00,"Casa_de_Aguilas",1.000,"Gran Salón del Trono"},
{"Alfombra_Azul",1432.00,221.50,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Azul"},
{"Mesa_Baja",1432.00,221.50,"S",0.000,63.00,"Casa_de_Aguilas",0.900,"Salón Azul"},
{"Icpalli_Azul",1432.00,216.50,"S",0.000,63.00,"Casa_de_Aguilas",0.700,"Salón Azul"},
{"Divan_Terraza",1432.00,226.70,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Azul"},
{"Asiento_Consejero",1422.60,221.50,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Azul"},
{"Asiento_Consejero",1441.40,221.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Azul"},
{"Tapiz_Azul",1419.50,209.32,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Azul"},
{"Tapiz_Azul",1444.50,209.32,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Azul"},
{"Lienzo_Pared",1419.50,234.22,"N",0.000,63.00,"Casa_de_Aguilas",0.850,"Salón Azul"},
{"Vasija_Palacio",1415.00,210.58,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Azul"},
{"Vasija_Palacio",1415.00,233.02,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Azul"},
{"Brasero_Copal",1448.60,211.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Azul"},
{"Vitrina_Joyas",1444.50,232.40,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Azul"},
{"Alfombra_Verde",1432.00,194.30,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Verde"},
{"Mesa_Baja",1432.00,194.30,"S",0.000,63.00,"Casa_de_Aguilas",0.900,"Salón Verde"},
{"Icpalli_Verde",1432.00,189.30,"S",0.000,63.00,"Casa_de_Aguilas",0.700,"Salón Verde"},
{"Divan_Terraza",1432.00,199.50,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Verde"},
{"Asiento_Consejero",1422.60,194.30,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Verde"},
{"Asiento_Consejero",1441.40,194.30,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Verde"},
{"Tapiz_Verde",1419.50,181.82,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Verde"},
{"Tapiz_Verde",1444.50,181.82,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Verde"},
{"Lienzo_Pared",1419.50,206.72,"N",0.000,63.00,"Casa_de_Aguilas",0.850,"Salón Verde"},
{"Vasija_Palacio",1415.00,183.08,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Verde"},
{"Vasija_Palacio",1415.00,205.52,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Verde"},
{"Brasero_Copal",1448.60,183.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Verde"},
{"Penacho_Capa",1444.50,204.90,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Verde"},
{"Alfombra_Roja",1432.00,164.00,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Rojo"},
{"Mesa_Baja",1432.00,164.00,"S",0.000,63.00,"Casa_de_Aguilas",0.900,"Salón Rojo"},
{"Icpalli_Rojo",1432.00,159.00,"S",0.000,63.00,"Casa_de_Aguilas",0.700,"Salón Rojo"},
{"Divan_Terraza",1432.00,169.20,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Rojo"},
{"Asiento_Consejero",1422.60,164.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Rojo"},
{"Asiento_Consejero",1441.40,164.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Rojo"},
{"Tapiz_Rojo",1419.50,154.32,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Rojo"},
{"Tapiz_Rojo",1444.50,154.32,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Salón Rojo"},
{"Lienzo_Pared",1419.50,179.22,"N",0.000,63.00,"Casa_de_Aguilas",0.850,"Salón Rojo"},
{"Vasija_Palacio",1415.00,155.58,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Rojo"},
{"Vasija_Palacio",1415.00,178.02,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Salón Rojo"},
{"Brasero_Copal",1448.60,156.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Rojo"},
{"Mascara_Mosaico",1444.50,179.20,"N",1.100,63.00,"Casa_de_Aguilas",1.000,"Salón Rojo"},
{"Pedestal_Ofrenda",1444.50,177.60,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Salón Rojo"},
{"Fuente_Serpiente",1485.00,205.50,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Embajadores (patio)"},
{"Banca_Jardin",1485.00,220.50,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Sala de Embajadores (patio)"},
{"Banca_Jardin",1485.00,190.50,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Sala de Embajadores (patio)"},
{"Banca_Jardin",1470.00,205.50,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Sala de Embajadores (patio)"},
{"Banca_Jardin",1500.00,205.50,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Sala de Embajadores (patio)"},
{"Vasija_Palacio",1457.00,178.50,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Sala de Embajadores (patio)"},
{"Vasija_Palacio",1513.00,178.50,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Sala de Embajadores (patio)"},
{"Vasija_Palacio",1457.00,231.00,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Sala de Embajadores (patio)"},
{"Vasija_Palacio",1513.00,231.00,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Sala de Embajadores (patio)"},
{"Divan_Terraza",1474.60,156.38,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Anexo de Embajadores"},
{"Divan_Terraza",1493.40,156.38,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Anexo de Embajadores"},
{"Mesa_Baja",1484.00,157.40,"S",0.000,63.00,"Casa_de_Aguilas",0.900,"Anexo de Embajadores"},
{"Charola_Banquete",1482.00,157.40,"S",0.531,63.00,"Casa_de_Aguilas",1.000,"Anexo de Embajadores"},
{"Jarra_Chocolate",1486.50,157.40,"S",0.531,63.00,"Casa_de_Aguilas",1.000,"Anexo de Embajadores"},
{"Vasija_Palacio",1456.00,156.08,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Anexo de Embajadores"},
{"Vasija_Palacio",1514.00,156.08,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Anexo de Embajadores"},
{"Lienzo_Pared",1468.00,172.72,"N",0.000,63.00,"Casa_de_Aguilas",0.850,"Anexo de Embajadores"},
{"Lienzo_Pared",1500.00,172.72,"N",0.000,63.00,"Casa_de_Aguilas",0.850,"Anexo de Embajadores"},
{"Fardos_Mantas",1351.60,205.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Casa de Tributos (patio)"},
{"Fardos_Mantas",1351.60,222.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Casa de Tributos (patio)"},
{"Pila_Cacao",1372.00,199.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Casa de Tributos (patio)"},
{"Pila_Cacao",1372.00,213.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Casa de Tributos (patio)"},
{"Mesa_Escribano",1381.00,156.98,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Anexo de Tributos (escribanos)"},
{"Mesa_Escribano",1401.00,156.98,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Anexo de Tributos (escribanos)"},
{"Estante_Codices",1391.00,154.90,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Anexo de Tributos (escribanos)"},
{"Cofre_Imperial",1374.80,170.50,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Anexo de Tributos (escribanos)"},
{"Atril_Codice",1407.00,170.60,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Anexo de Tributos (escribanos)"},
{"Bultos_Plumas",1340.00,156.50,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Bodega de Tributos"},
{"Bultos_Plumas",1352.00,156.50,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Bodega de Tributos"},
{"Traje_Tributo",1331.80,168.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Bodega de Tributos"},
{"Pila_Cacao",1350.00,170.59,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Bodega de Tributos"},
{"Estante_Codices",1336.00,175.70,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Archivo"},
{"Estante_Codices",1336.00,191.90,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Archivo"},
{"Estante_Codices",1330.10,183.80,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Archivo"},
{"Disco_Solar_Pared",1538.60,154.30,"S",0.900,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Estandarte_Imperial",1530.00,157.22,"S",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala del Consejo"},
{"Estandarte_Imperial",1547.00,157.22,"S",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala del Consejo"},
{"Asiento_Consejero",1538.60,172.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Brasero_Copal",1531.00,171.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Brasero_Copal",1546.20,171.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Mesa_Consejo",1538.60,205.70,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala del Consejo"},
{"Mesa_Consejo",1538.60,220.30,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala del Consejo"},
{"Mesa_Consejo",1538.60,234.90,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala del Consejo"},
{"Asiento_Consejero",1543.80,205.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1533.40,205.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1543.80,215.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1533.40,215.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1543.80,225.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1533.40,225.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1543.80,235.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1533.40,235.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1538.60,194.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Asiento_Consejero",1538.60,246.50,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Mapa_Imperio",1557.80,220.30,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Brasero_Copal",1523.00,254.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Brasero_Copal",1554.00,254.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala del Consejo"},
{"Escritorio_Noble",1524.50,279.60,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Silla_Noble",1524.50,275.00,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Estandarte_Norte",1524.50,270.60,"S",0.350,63.00,"Casa_de_Aguilas",1.000,"Antesala: oficinas de los nobles"},
{"Escritorio_Noble",1549.60,283.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Silla_Noble",1554.20,283.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Estandarte_Oriente",1558.60,283.00,"W",0.350,63.00,"Casa_de_Aguilas",1.000,"Antesala: oficinas de los nobles"},
{"Escritorio_Noble",1528.00,304.50,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Silla_Noble",1523.40,304.50,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Estandarte_Poniente",1519.00,304.50,"E",0.350,63.00,"Casa_de_Aguilas",1.000,"Antesala: oficinas de los nobles"},
{"Escritorio_Noble",1542.00,301.90,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Silla_Noble",1542.00,306.50,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Estandarte_Sur",1542.00,310.90,"N",0.350,63.00,"Casa_de_Aguilas",1.000,"Antesala: oficinas de los nobles"},
{"Alfombra_Roja",1537.00,289.00,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Antesala: oficinas de los nobles"},
{"Estante_Codices",1552.50,271.70,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Antesala: oficinas de los nobles"},
{"Estante_Codices",1553.00,309.90,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Antesala: oficinas de los nobles"},
{"Brasero_Copal",1556.00,291.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Antesala: oficinas de los nobles"},
{"Mesa_Consejo",1607.60,312.00,"N",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala de Guerra"},
{"Asiento_Consejero",1600.60,305.60,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Asiento_Consejero",1600.60,318.40,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Asiento_Consejero",1614.60,305.60,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Asiento_Consejero",1614.60,318.40,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Mapa_Imperio",1607.60,328.00,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Escudo_Mosaico",1637.80,303.00,"W",1.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Escudo_Mosaico",1637.80,318.00,"W",1.000,63.00,"Casa_de_Aguilas",1.000,"Sala de Guerra"},
{"Estandarte_Imperial",1580.50,312.00,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala de Guerra"},
{"Estandarte_Imperial",1580.50,323.50,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Sala de Guerra"},
{"Brasero_Platos",1630.00,311.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Sala de Guerra"},
{"Mesa_Banquete",1652.00,312.00,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Aposentos: sala del Emperador"},
{"Alfombra_Roja",1652.00,312.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Cojines_Banquete",1645.00,306.00,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Cojines_Banquete",1659.00,306.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Cojines_Banquete",1645.00,318.00,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Cojines_Banquete",1659.00,318.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Vajilla_Policroma",1652.00,304.00,"E",0.671,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Jarra_Chocolate",1652.00,309.50,"E",0.671,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Charola_Banquete",1652.00,315.50,"E",0.671,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Vajilla_Policroma",1652.00,320.50,"E",0.671,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Vasija_Palacio",1642.50,326.92,"N",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Brasero_Copal",1642.50,295.50,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Estrado_Musicos",1675.50,296.23,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Teponaztli",1679.00,297.00,"S",0.352,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Huehuetl_Imperial",1672.00,297.00,"S",0.352,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Brasero_Platos",1686.00,303.00,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Alfombra_Verde",1686.00,320.00,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Mesa_Baja",1686.00,320.00,"N",0.000,63.00,"Casa_de_Aguilas",0.900,"Aposentos: sala del Emperador"},
{"Jarra_Chocolate",1684.00,320.00,"N",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Charola_Banquete",1688.50,320.00,"N",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Divan_Terraza",1672.00,320.00,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Divan_Terraza",1700.00,320.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Icpalli_Verde",1686.00,327.03,"N",0.000,63.00,"Casa_de_Aguilas",0.700,"Aposentos: sala del Emperador"},
{"Estrado_Descanso",1720.00,324.48,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Mesa_Baja",1720.00,314.00,"N",0.000,63.00,"Casa_de_Aguilas",0.900,"Aposentos: sala del Emperador"},
{"Jarra_Chocolate",1720.00,314.00,"N",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Abanicos_Plumas",1730.50,300.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Pedestal_Ofrenda",1710.00,326.50,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Pedestal_Ofrenda",1730.50,326.50,"N",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Brasero_Copal",1731.50,308.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Tapiz_Verde",1660.00,328.68,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Tapiz_Verde",1700.00,328.68,"N",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposentos: sala del Emperador"},
{"Mascara_Mosaico",1686.00,328.60,"N",1.100,63.00,"Casa_de_Aguilas",1.000,"Aposentos: sala del Emperador"},
{"Lienzo_Pared",1676.00,292.88,"S",0.000,63.00,"Casa_de_Aguilas",0.850,"Aposentos: sala del Emperador"},
{"Vasija_Palacio",1707.00,295.50,"S",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposentos: sala del Emperador"},
{"Lecho_Real",1729.17,274.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 4: recámara"},
{"Petlacalli_Ropa",1731.37,261.50,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 4: recámara"},
{"Brasero_Copal",1731.00,286.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 4: recámara"},
{"Alfombra_Roja",1715.00,274.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 4: recámara"},
{"Icpalli_Rojo",1709.47,274.00,"E",0.000,63.00,"Casa_de_Aguilas",0.700,"Aposento 4: recámara"},
{"Tapiz_Rojo",1708.02,274.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 4: recámara"},
{"Espejo_Obsidiana",1709.20,263.50,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 4: recámara"},
{"Vasija_Palacio",1710.08,287.50,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 4: recámara"},
{"Alfombra_Azul",1720.00,239.60,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 3: sala de chocolate y atole"},
{"Mesa_Baja",1718.00,239.60,"E",0.000,63.00,"Casa_de_Aguilas",0.900,"Aposento 3: sala de chocolate y atole"},
{"Jarra_Chocolate",1718.00,237.50,"E",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposento 3: sala de chocolate y atole"},
{"Charola_Banquete",1718.00,241.80,"E",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposento 3: sala de chocolate y atole"},
{"Icpalli_Azul",1709.47,239.60,"E",0.000,63.00,"Casa_de_Aguilas",0.700,"Aposento 3: sala de chocolate y atole"},
{"Divan_Terraza",1732.12,239.60,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 3: sala de chocolate y atole"},
{"Tapiz_Azul",1708.02,239.60,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 3: sala de chocolate y atole"},
{"Canastos_Lujo",1710.80,229.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 3: sala de chocolate y atole"},
{"Vasija_Palacio",1731.92,226.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 3: sala de chocolate y atole"},
{"Brasero_Copal",1731.00,252.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 3: sala de chocolate y atole"},
{"Pedestal_Ofrenda",1710.50,252.50,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 3: sala de chocolate y atole"},
{"Tina_Piedra",1727.00,205.00,"W",0.000,63.00,"Casa_de_Aguilas",0.850,"Aposento 2: baño"},
{"Jicaras_Toallas",1731.00,193.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 2: baño"},
{"Divan_Terraza",1709.88,205.00,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 2: baño"},
{"Brasero_Copal",1711.00,194.00,"E",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 2: baño"},
{"Vasija_Palacio",1711.00,216.00,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 2: baño"},
{"Canastos_Lujo",1731.00,217.50,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 2: baño"},
{"Tapiz_Verde",1708.02,213.00,"E",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 2: baño"},
{"Alfombra_Roja",1721.00,161.50,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Aposento 1: estancia al jardín"},
{"Icpalli_Rojo",1721.00,155.37,"S",0.000,63.00,"Casa_de_Aguilas",0.700,"Aposento 1: estancia al jardín"},
{"Mesa_Baja",1721.00,161.50,"S",0.000,63.00,"Casa_de_Aguilas",0.900,"Aposento 1: estancia al jardín"},
{"Jarra_Chocolate",1719.00,161.50,"S",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposento 1: estancia al jardín"},
{"Charola_Banquete",1723.50,161.50,"S",0.531,63.00,"Casa_de_Aguilas",1.000,"Aposento 1: estancia al jardín"},
{"Cojines_Recepcion",1712.00,161.00,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 1: estancia al jardín"},
{"Cojines_Recepcion",1730.00,161.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 1: estancia al jardín"},
{"Divan_Terraza",1709.88,180.50,"E",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 1: estancia al jardín"},
{"Vasija_Palacio",1731.00,182.50,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Aposento 1: estancia al jardín"},
{"Brasero_Copal",1731.50,177.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Aposento 1: estancia al jardín"},
{"Lienzo_Pared",1708.08,159.00,"E",0.000,63.00,"Casa_de_Aguilas",0.850,"Aposento 1: estancia al jardín"},
{"Mascara_Mosaico",1733.50,159.50,"W",1.100,63.00,"Casa_de_Aguilas",1.000,"Aposento 1: estancia al jardín"},
{"Banca_Jardin",1704.54,183.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Galería de los aposentos"},
{"Banca_Jardin",1704.54,215.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Galería de los aposentos"},
{"Banca_Jardin",1704.54,250.00,"W",0.000,63.00,"Casa_de_Aguilas",0.800,"Galería de los aposentos"},
{"Brasero_Copal",1698.00,158.00,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Galería de los aposentos"},
{"Vasija_Palacio",1703.92,199.00,"W",0.000,63.00,"Casa_de_Aguilas",0.750,"Galería de los aposentos"},
{"Pedestal_Ofrenda",1703.50,232.50,"W",0.000,63.00,"Casa_de_Aguilas",1.000,"Galería de los aposentos"},
{"Pebetero_Alto",1585.00,230.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Patio de Ceremonias"},
{"Pebetero_Alto",1680.00,230.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Patio de Ceremonias"},
{"Pebetero_Alto",1585.00,268.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Patio de Ceremonias"},
{"Pebetero_Alto",1680.00,268.00,"S",0.000,63.00,"Casa_de_Aguilas",1.000,"Patio de Ceremonias"},
{"Banca_Jardin",1395.00,314.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Pórtico de los Pregones"},
{"Banca_Jardin",1425.00,314.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Pórtico de los Pregones"},
{"Banca_Jardin",1455.00,314.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Pórtico de los Pregones"},
{"Banca_Jardin",1525.00,314.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Pórtico de los Pregones"},
{"Banca_Jardin",1545.00,314.66,"S",0.000,63.00,"Casa_de_Aguilas",0.800,"Pórtico de los Pregones"},
{"Estrado_Descanso",1869.00,148.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Abanicos_Plumas",1869.00,135.60,"S",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Abanicos_Plumas",1869.00,160.00,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Mesa_Banquete",1905.50,140.80,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Salón de banquetes"},
{"Mesa_Banquete",1905.50,154.70,"N",0.000,61.30,"Palacio_de_Descanso",0.850,"Salón de banquetes"},
{"Cojines_Banquete",1899.50,134.48,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Cojines_Banquete",1899.50,161.02,"N",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Cojines_Banquete",1911.50,134.48,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Cojines_Banquete",1911.50,161.02,"N",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Vajilla_Policroma",1900.50,140.80,"S",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Charola_Banquete",1910.50,140.80,"S",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Vajilla_Policroma",1910.50,154.70,"N",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Jarra_Chocolate",1900.50,154.70,"N",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Alfombra_Roja",1905.50,147.70,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Mesa_Banquete",1949.00,140.80,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Salón de banquetes"},
{"Mesa_Banquete",1949.00,154.70,"N",0.000,61.30,"Palacio_de_Descanso",0.850,"Salón de banquetes"},
{"Cojines_Banquete",1943.00,134.48,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Cojines_Banquete",1943.00,161.02,"N",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Cojines_Banquete",1955.00,134.48,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Cojines_Banquete",1955.00,161.02,"N",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Vajilla_Policroma",1944.00,140.80,"S",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Charola_Banquete",1954.00,140.80,"S",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Vajilla_Policroma",1954.00,154.70,"N",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Jarra_Chocolate",1944.00,154.70,"N",0.671,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Alfombra_Roja",1949.00,147.70,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Pebetero_Alto",1886.00,135.50,"S",0.000,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Pebetero_Alto",1969.00,135.50,"S",0.000,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Estrado_Musicos",1984.00,158.00,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Teponaztli",1987.50,158.00,"N",0.352,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Huehuetl_Imperial",1980.50,158.00,"N",0.352,61.30,"Palacio_de_Descanso",1.000,"Salón de banquetes"},
{"Tapiz_Rojo",1906.00,163.08,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Tapiz_Rojo",1949.00,163.08,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Salón de banquetes"},
{"Lienzo_Pared",1887.50,132.68,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Salón de banquetes"},
{"Lienzo_Pared",1967.00,132.68,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Salón de banquetes"},
{"Vasija_Palacio",1989.50,135.50,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Salón de banquetes"},
{"Banca_Jardin",1892.50,202.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Patio-jardín y galerías"},
{"Banca_Jardin",1892.50,235.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Patio-jardín y galerías"},
{"Banca_Jardin",1892.50,266.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Patio-jardín y galerías"},
{"Banca_Jardin",1960.50,200.00,"W",0.000,61.30,"Palacio_de_Descanso",0.800,"Patio-jardín y galerías"},
{"Banca_Jardin",1960.50,235.00,"W",0.000,61.30,"Palacio_de_Descanso",0.800,"Patio-jardín y galerías"},
{"Banca_Jardin",1960.50,267.00,"W",0.000,61.30,"Palacio_de_Descanso",0.800,"Patio-jardín y galerías"},
{"Vasija_Palacio",1894.00,168.08,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Patio-jardín y galerías"},
{"Vasija_Palacio",1961.00,168.08,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Patio-jardín y galerías"},
{"Vasija_Palacio",1891.08,291.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Patio-jardín y galerías"},
{"Vasija_Palacio",1963.92,291.00,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Patio-jardín y galerías"},
{"Pedestal_Ofrenda",1902.00,292.00,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Patio-jardín y galerías"},
{"Pedestal_Ofrenda",1950.00,292.00,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Patio-jardín y galerías"},
{"Banca_Jardin",1866.00,176.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Guardias y sala de espera"},
{"Banca_Jardin",1866.00,195.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Guardias y sala de espera"},
{"Escudo_Mosaico",1862.80,186.00,"E",1.000,61.30,"Palacio_de_Descanso",1.000,"Guardias y sala de espera"},
{"Vasija_Palacio",1882.50,199.50,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Guardias y sala de espera"},
{"Estatua_Jaguar",1872.00,209.50,"W",0.000,61.30,"Palacio_de_Descanso",1.000,"Vestíbulo"},
{"Estatua_Jaguar",1872.00,229.00,"W",0.000,61.30,"Palacio_de_Descanso",1.000,"Vestíbulo"},
{"Alfombra_Roja",1874.00,219.30,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Vestíbulo"},
{"Vasija_Palacio",1883.00,207.80,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Vestíbulo"},
{"Vasija_Palacio",1883.00,230.80,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Vestíbulo"},
{"Mascara_Mosaico",1874.00,205.70,"S",1.100,61.30,"Palacio_de_Descanso",1.000,"Vestíbulo"},
{"Lienzo_Pared",1874.00,232.92,"N",0.000,61.30,"Palacio_de_Descanso",0.850,"Vestíbulo"},
{"Estante_Codices",1863.70,251.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de pintura y poesía"},
{"Atril_Pintura",1874.00,242.00,"E",0.000,61.30,"Palacio_de_Descanso",0.850,"Sala de pintura y poesía"},
{"Atril_Pintura",1874.00,260.00,"E",0.000,61.30,"Palacio_de_Descanso",0.850,"Sala de pintura y poesía"},
{"Cojines_Recepcion",1872.00,251.00,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de pintura y poesía"},
{"Alfombra_Azul",1874.00,251.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Sala de pintura y poesía"},
{"Lienzo_Pared",1874.00,236.38,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Sala de pintura y poesía"},
{"Lienzo_Pared",1874.00,265.72,"N",0.000,61.30,"Palacio_de_Descanso",0.850,"Sala de pintura y poesía"},
{"Canastos_Lujo",1863.67,263.50,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Sala de pintura y poesía"},
{"Brasero_Copal",1866.50,276.00,"E",0.000,61.30,"Palacio_de_Descanso",1.000,"Adoratorio"},
{"Brasero_Copal",1866.50,286.00,"E",0.000,61.30,"Palacio_de_Descanso",1.000,"Adoratorio"},
{"Disco_Solar_Pared",1863.00,281.00,"E",0.900,61.30,"Palacio_de_Descanso",1.000,"Adoratorio"},
{"Pedestal_Ofrenda",1872.00,271.50,"S",0.000,61.30,"Palacio_de_Descanso",1.000,"Adoratorio"},
{"Pedestal_Ofrenda",1872.00,290.50,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Adoratorio"},
{"Alfombra_Roja",1874.00,281.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Adoratorio"},
{"Cojines_Recepcion",1874.00,281.00,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Adoratorio"},
{"Fardos_Mantas",1902.00,319.09,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Despensa"},
{"Pila_Cacao",1917.00,319.09,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Despensa"},
{"Canastos_Lujo",1890.00,319.83,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Despensa"},
{"Tina_Piedra",1942.00,314.00,"N",0.000,61.30,"Palacio_de_Descanso",0.850,"Baño"},
{"Banca_Bano",1929.50,306.00,"E",0.000,61.30,"Palacio_de_Descanso",0.850,"Baño"},
{"Jicaras_Toallas",1955.50,319.00,"W",0.000,61.30,"Palacio_de_Descanso",1.000,"Baño"},
{"Brasero_Copal",1928.50,319.50,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Baño"},
{"Vasija_Palacio",1953.50,300.38,"S",0.000,61.30,"Palacio_de_Descanso",0.750,"Baño"},
{"Temazcal",1977.50,314.00,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Temazcal"},
{"Banca_Bano",1977.50,302.00,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Temazcal"},
{"Alfombra_Verde",1980.00,228.50,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Sala de estar"},
{"Mesa_Baja",1980.00,227.00,"N",0.000,61.30,"Palacio_de_Descanso",0.900,"Sala de estar"},
{"Icpalli_Verde",1980.00,234.13,"N",0.000,61.30,"Palacio_de_Descanso",0.700,"Sala de estar"},
{"Divan_Terraza",1990.12,228.00,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de estar"},
{"Divan_Terraza",1990.12,206.00,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de estar"},
{"Brasero_Copal",1972.50,203.00,"E",0.000,61.30,"Palacio_de_Descanso",1.000,"Sala de estar"},
{"Tapiz_Verde",1992.08,218.00,"W",0.000,61.30,"Palacio_de_Descanso",0.800,"Sala de estar"},
{"Vasija_Palacio",1972.00,233.50,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de estar"},
{"Vasija_Palacio",1989.50,197.50,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de estar"},
{"Alfombra_Azul",1981.50,252.30,"N",0.000,61.30,"Palacio_de_Descanso",0.800,"Sala de juegos"},
{"Patolli_Lujo",1981.50,252.30,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Sala de juegos"},
{"Taburete_Juego",1976.00,252.30,"E",0.000,61.30,"Palacio_de_Descanso",1.000,"Sala de juegos"},
{"Taburete_Juego",1987.00,252.30,"W",0.000,61.30,"Palacio_de_Descanso",1.000,"Sala de juegos"},
{"Taburete_Juego",1981.50,246.80,"S",0.000,61.30,"Palacio_de_Descanso",1.000,"Sala de juegos"},
{"Taburete_Juego",1981.50,257.80,"N",0.000,61.30,"Palacio_de_Descanso",1.000,"Sala de juegos"},
{"Icpalli_Azul",1981.50,264.23,"N",0.000,61.30,"Palacio_de_Descanso",0.700,"Sala de juegos"},
{"Cojines_Recepcion",1988.50,242.50,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de juegos"},
{"Vasija_Palacio",1972.00,241.50,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Sala de juegos"},
{"Tapiz_Azul",1992.08,252.30,"W",0.000,61.30,"Palacio_de_Descanso",0.800,"Sala de juegos"},
{"Alfombra_Roja",1982.20,281.00,"E",0.000,61.30,"Palacio_de_Descanso",0.800,"Comedor privado"},
{"Mesa_Consejo",1982.20,281.00,"E",0.000,61.30,"Palacio_de_Descanso",0.850,"Comedor privado"},
{"Cojines_Banquete",1976.50,281.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Comedor privado"},
{"Cojines_Banquete",1988.00,281.00,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Comedor privado"},
{"Vajilla_Policroma",1982.20,278.00,"E",0.459,61.30,"Palacio_de_Descanso",1.000,"Comedor privado"},
{"Jarra_Chocolate",1982.20,285.00,"E",0.459,61.30,"Palacio_de_Descanso",1.000,"Comedor privado"},
{"Brasero_Copal",1971.50,290.50,"E",0.000,61.30,"Palacio_de_Descanso",1.000,"Comedor privado"},
{"Vasija_Palacio",1989.50,290.50,"W",0.000,61.30,"Palacio_de_Descanso",0.750,"Comedor privado"},
{"Tapiz_Rojo",1992.08,281.00,"W",0.000,61.30,"Palacio_de_Descanso",0.800,"Comedor privado"},
{"Lienzo_Pared",1980.70,268.88,"S",0.000,61.30,"Palacio_de_Descanso",0.850,"Comedor privado"},
{"Divan_Terraza",2004.00,170.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Terraza al canal público"},
{"Divan_Terraza",2004.00,220.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Terraza al canal público"},
{"Divan_Terraza",2004.00,270.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Terraza al canal público"},
{"Mesa_Baja",2004.00,182.00,"E",0.000,61.30,"Palacio_de_Descanso",0.900,"Terraza al canal público"},
{"Mesa_Baja",2004.00,258.00,"E",0.000,61.30,"Palacio_de_Descanso",0.900,"Terraza al canal público"},
{"Vasija_Palacio",2004.00,195.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Terraza al canal público"},
{"Vasija_Palacio",2004.00,245.00,"E",0.000,61.30,"Palacio_de_Descanso",0.750,"Terraza al canal público"},
{"Divan_Terraza",1918.00,112.00,"N",0.000,58.20,"Palacio_de_Descanso",0.750,"Terraza al Canal Imperial"},
{"Divan_Terraza",1942.00,112.00,"N",0.000,58.20,"Palacio_de_Descanso",0.750,"Terraza al Canal Imperial"},
{"Mesa_Baja",1930.00,112.00,"N",0.000,58.20,"Palacio_de_Descanso",0.900,"Terraza al Canal Imperial"},
{"Lecho_Real",1980.70,205.43,"S",0.000,76.40,"Palacio_de_Descanso",0.750,"Planta alta: recámara"},
{"Alfombra_Roja",1980.70,222.00,"S",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: recámara"},
{"Petlacalli_Ropa",1980.70,231.87,"N",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: recámara"},
{"Espejo_Obsidiana",1972.00,232.50,"N",0.000,76.40,"Palacio_de_Descanso",1.000,"Planta alta: recámara"},
{"Brasero_Copal",1989.50,231.00,"W",0.000,76.40,"Palacio_de_Descanso",1.000,"Planta alta: recámara"},
{"Biombo_Dorado",1978.00,262.50,"N",0.000,76.40,"Palacio_de_Descanso",0.850,"Planta alta: vestidor"},
{"Petlacalli_Ropa",1973.00,239.50,"S",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: vestidor"},
{"Petlacalli_Ropa",1988.00,239.50,"S",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: vestidor"},
{"Jicaras_Toallas",1988.60,261.50,"N",0.000,76.40,"Palacio_de_Descanso",1.000,"Planta alta: vestidor"},
{"Estrado_Musicos",1980.70,290.27,"N",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: sala de música"},
{"Huehuetl_Imperial",1977.00,289.50,"N",0.352,76.40,"Palacio_de_Descanso",1.000,"Planta alta: sala de música"},
{"Teponaztli",1985.00,289.50,"N",0.352,76.40,"Palacio_de_Descanso",1.000,"Planta alta: sala de música"},
{"Banca_Jardin",1980.70,271.00,"S",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: sala de música"},
{"Alfombra_Azul",1980.70,280.50,"N",0.000,76.40,"Palacio_de_Descanso",0.800,"Planta alta: sala de música"},
{"Cojines_Recepcion",1980.70,280.50,"N",0.000,76.40,"Palacio_de_Descanso",0.750,"Planta alta: sala de música"},
{"Vasija_Palacio",1990.92,270.00,"W",0.000,76.40,"Palacio_de_Descanso",0.750,"Planta alta: sala de música"},
{"Divan_Terraza",2004.00,231.00,"E",0.000,76.40,"Palacio_de_Descanso",0.750,"Planta alta: terraza"},
{"Divan_Terraza",2004.00,266.00,"E",0.000,76.40,"Palacio_de_Descanso",0.750,"Planta alta: terraza"},
{"Mesa_Baja",2004.00,248.50,"E",0.000,76.40,"Palacio_de_Descanso",0.900,"Planta alta: terraza"},
}
D.dims = {Abanicos_Plumas={2.190,0.640,2.840,0.000},Alfombra_Azul={3.380,2.100,0.030,0.000},Alfombra_Imperial={1.600,6.160,0.020,0.000},Alfombra_Roja={3.380,2.100,0.030,0.000},Alfombra_Verde={3.380,2.100,0.030,0.000},Asiento_Consejero={0.760,0.670,1.220,0.000},Atril_Codice={1.020,0.630,0.950,0.000},Atril_Pintura={1.560,1.080,0.850,0.000},Banca_Bano={1.610,0.490,0.470,0.000},Banca_Jardin={2.040,0.640,0.440,0.000},Biombo_Dorado={2.010,0.320,1.890,0.000},Brasero_Copal={0.630,0.630,0.730,-0.000},Brasero_Platos={1.240,1.190,0.980,0.000},Bultos_Plumas={1.200,0.800,1.030,0.000},Canastos_Lujo={1.140,0.610,0.620,0.000},Charola_Banquete={1.030,0.600,0.150,0.000},Charola_Oro={0.860,0.580,0.330,0.000},Cofre_Imperial={1.180,0.760,0.660,0.000},Cojines_Banquete={1.840,0.780,0.200,0.000},Cojines_Piso={1.520,0.910,0.310,0.010},Cojines_Recepcion={1.520,0.910,0.310,0.010},Disco_Solar_Pared={1.770,0.090,1.780,0.090},Divan_Terraza={2.030,0.930,0.850,0.000},Dosel_Plumas={3.510,1.230,3.520,0.000},Escritorio_Noble={1.660,0.890,0.730,0.000},Escudo_Mosaico={0.840,0.070,1.080,0.060},Espejo_Obsidiana={1.120,0.370,1.720,-0.000},Estandarte_Imperial={1.340,0.690,4.100,0.000},Estandarte_Norte={1.810,0.110,2.430,0.170},Estandarte_Oriente={1.810,0.110,2.430,0.170},Estandarte_Poniente={1.810,0.110,2.430,0.170},Estandarte_Sur={1.810,0.110,2.430,0.170},Estante_Codices={1.660,0.450,1.700,0.000},Estatua_Jaguar={1.160,1.560,1.020,0.000},Estrado_Descanso={2.600,2.020,2.320,0.000},Estrado_Musicos={2.540,1.440,0.440,0.000},Fardos_Mantas={2.100,1.110,0.520,0.000},Fuente_Serpiente={2.000,2.000,1.550,0.000},Huehuetl_Imperial={0.680,0.640,1.030,0.000},Icpalli_Azul={2.130,0.780,1.250,0.000},Icpalli_Rojo={2.130,0.780,1.250,0.000},Icpalli_Verde={2.130,0.780,1.250,0.000},Jarra_Chocolate={0.630,0.630,0.570,0.000},Jicaras_Toallas={1.180,0.450,0.820,0.000},Lecho_Real={2.520,2.350,2.480,0.000},Lienzo_Pared={1.200,0.050,1.000,1.000},Mapa_Imperio={2.580,0.270,2.220,0.000},Mascara_Mosaico={0.720,0.070,1.000,1.110},Mesa_Baja={1.420,0.860,0.590,0.000},Mesa_Banquete={4.520,1.020,0.790,0.000},Mesa_Consejo={2.720,1.190,0.540,0.000},Mesa_Escribano={1.520,1.150,0.440,-0.020},Patolli_Lujo={1.210,1.210,0.320,0.000},Pebetero_Alto={0.860,0.860,2.300,0.000},Pedestal_Ofrenda={0.600,0.600,1.480,0.000},Penacho_Capa={1.750,0.710,2.850,0.000},Petlacalli_Ropa={1.050,0.690,0.580,0.000},Pila_Cacao={1.700,1.100,0.770,0.000},Silla_Noble={0.800,0.690,1.690,0.000},Taburete_Juego={0.560,0.560,0.360,0.000},Tapiz_Azul={1.810,0.140,2.330,0.170},Tapiz_Rojo={1.810,0.140,2.330,0.170},Tapiz_Verde={1.810,0.140,2.330,0.170},Tarima_Trono={3.640,2.820,0.630,0.000},Temazcal={3.830,2.360,2.010,0.000},Teponaztli={1.010,0.530,0.500,0.000},Tina_Piedra={2.630,1.550,1.040,0.000},Traje_Tributo={1.120,0.600,2.070,0.000},Trono_Imperial={1.910,1.060,2.990,0.000},Vajilla_Policroma={1.060,0.520,0.170,0.000},Vasija_Palacio={0.620,0.620,1.430,0.000},Vitrina_Joyas={1.420,0.710,1.180,0.000}}
local function log(s) print("[MueblesV5] " .. s) end
local function aviso(s) warn("[MueblesV5] " .. s) end
local NUEVAS = {Tapiz_Azul = 1, Tapiz_Rojo = 1, Tapiz_Verde = 1, Alfombra_Azul = 1, Alfombra_Roja = 1, Alfombra_Verde = 1,
Icpalli_Azul = 1, Icpalli_Rojo = 1, Icpalli_Verde = 1, Vasija_Palacio = 1, Mesa_Baja = 1, Cojines_Recepcion = 1,
Mascara_Mosaico = 1, Pedestal_Ofrenda = 1, Canastos_Lujo = 1, Lienzo_Pared = 1, Estatua_Jaguar = 1, Fuente_Serpiente = 1,
Brasero_Copal = 1, Banca_Jardin = 1, Escritorio_Noble = 1, Silla_Noble = 1, Estandarte_Oriente = 1, Estandarte_Norte = 1,
Estandarte_Poniente = 1, Estandarte_Sur = 1}
local PARED = {Estandarte_Oriente = true, Estandarte_Norte = true, Estandarte_Poniente = true, Estandarte_Sur = true,
Tapiz_Azul = true, Tapiz_Rojo = true, Tapiz_Verde = true, Lienzo_Pared = true, Mascara_Mosaico = true,
Disco_Solar_Pared = true, Escudo_Mosaico = true}
local SIN = {Abanicos_Plumas = true, Alfombra_Azul = true, Alfombra_Imperial = true, Alfombra_Roja = true, Alfombra_Verde = true,
Charola_Banquete = true, Charola_Oro = true, Cojines_Banquete = true, Cojines_Recepcion = true, Disco_Solar_Pared = true,
Dosel_Plumas = true, Escudo_Mosaico = true, Estandarte_Norte = true, Estandarte_Oriente = true, Estandarte_Poniente = true,
Estandarte_Sur = true, Jarra_Chocolate = true, Jicaras_Toallas = true, Lienzo_Pared = true, Mascara_Mosaico = true,
Patolli_Lujo = true, Tapiz_Azul = true, Tapiz_Rojo = true, Tapiz_Verde = true, Vajilla_Policroma = true,
Teponaztli = true, Huehuetl_Imperial = true, Canastos_Lujo = true}
local FORMA = {Estrado_Descanso = true, Estrado_Musicos = true, Lecho_Real = true, Mapa_Imperio = true, Penacho_Capa = true,
Temazcal = true, Tina_Piedra = true, Trono_Imperial = true, Fuente_Serpiente = true}
local SENTAR = {
Trono_Imperial = {0.55, 1, "silla", nil, 1.91}, Asiento_Consejero = {0.45, 1, "silla", nil, 0.76},
Silla_Noble = {0.36, 1, "silla", nil, 0.8}, Banca_Jardin = {0.44, 2, "silla", nil, 2.04}, Banca_Bano = {0.47, 2, "silla", nil, 1.61},
Divan_Terraza = {0.42, 2, "silla", nil, 2.03}, Taburete_Juego = {0.36, 1, "silla", nil, 0.56},
Icpalli_Azul = {0.4, 2, "silla", nil, 2.13}, Icpalli_Rojo = {0.4, 2, "silla", nil, 2.13}, Icpalli_Verde = {0.4, 2, "silla", nil, 2.13},
Cojines_Banquete = {0.2, 2, "pose", "cruzado", 1.84}, Cojines_Recepcion = {0.3, 2, "pose", "cruzado", 1.52},
Lecho_Real = {0.56, 1, "pose", "acostado", 2.52},
}
local NOMBRE = {Trono_Imperial = "Trono imperial", Asiento_Consejero = "Asiento de consejero", Silla_Noble = "Silla de noble",
Banca_Jardin = "Banca", Banca_Bano = "Banca", Divan_Terraza = "Diván", Taburete_Juego = "Taburete", Icpalli_Azul = "Icpalli",
Icpalli_Rojo = "Icpalli", Icpalli_Verde = "Icpalli", Cojines_Banquete = "Cojines", Cojines_Recepcion = "Cojines", Lecho_Real = "Lecho real"}
local rec = SS:FindFirstChild("Recinto")
local lujo = rec and rec:FindFirstChild("Muebles_Lujo")
if not lujo then aviso("No encontré ServerStorage.Recinto.Muebles_Lujo"); return end
local plantillas = {}
for _, m in ipairs(lujo:GetChildren()) do plantillas[(m.Name:gsub("^Mueble_", ""))] = m end
if not plantillas.Cojines_Recepcion and plantillas.Cojines_Piso then plantillas.Cojines_Recepcion = plantillas.Cojines_Piso end
local function refPos(m, tag)
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("BasePart") and (d.Name == tag or d.Name:match("^" .. tag .. "[%._]")) then return d.Position, d end
end
end
local function partesReales(m)
local c = 0
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("BasePart") and not d.Name:match("^REF_") and not d:IsA("Seat") then c += 1 end
end
return c
end
local importados, tops = {}, {}
for _, d in ipairs(workspace:GetDescendants()) do
if d:IsA("Model") and d.Name:match("^Mueble_") and NUEVAS[(d.Name:gsub("^Mueble_", ""):gsub("%d+$", ""))]
and refPos(d, "REF_A") and refPos(d, "REF_B") and refPos(d, "REF_C") and partesReales(d) > 0 then
local nombre = d.Name:gsub("^Mueble_", ""):gsub("%d+$", "")
if not importados[nombre] or partesReales(d) > partesReales(importados[nombre]) then importados[nombre] = d end
local t = d; while t.Parent ~= workspace do t = t.Parent end
if t ~= d then tops[t] = true end
end
end
local nImp = 0
for _ in pairs(importados) do nImp += 1 end
log(("Piezas nuevas importadas encontradas: %d de 26 (si es 0, se usan las plantillas de antes)"):format(nImp))
local function prepararPlantilla(m, nombre)
local A, B, C = refPos(m, "REF_A"), refPos(m, "REF_B"), refPos(m, "REF_C")
local f = -(C - A); f = Vector3.new(f.X, 0, f.Z).Unit
m.WorldPivot = CFrame.fromMatrix(A, Vector3.yAxis:Cross(f), Vector3.yAxis, f)
m:ScaleTo(m:GetScale() * (10 * S) / (B - A).Magnitude)
for _, t in ipairs({"REF_A", "REF_B", "REF_C"}) do
local _, p = refPos(m, t)
while p do
local obj = (p.Parent ~= m and p.Parent:IsA("Model") and #p.Parent:GetChildren() == 1) and p.Parent or p
obj:Destroy(); _, p = refPos(m, t)
end
end
for _, p in ipairs(m:GetDescendants()) do
if p:IsA("BasePart") then p.Anchored = true; p.CanTouch = false end
end
m.Name = "Mueble_" .. nombre
m:SetAttribute("MuebleLujo", true); m:SetAttribute("Version", "v2_detalle")
end
local function colisiones(m, nombre)
local regla = SIN[nombre] and "sin" or (FORMA[nombre] and "forma" or "envoltura")
for _, p in ipairs(m:GetDescendants()) do
if p:IsA("BasePart") and not (p.Parent and p.Parent.Name == "Interaccion") and not p.Name:match("^Punto") then
p.CanTouch = false
if p.Name:match("^Fuego") or p.Name:match("^Brasa") then p.CanCollide = false; p.CanQuery = false
elseif regla == "sin" or math.max(p.Size.X, p.Size.Y, p.Size.Z) < 1 then p.CanCollide = false
else
p.CanCollide = true
if p:IsA("MeshPart") then
pcall(function() p.CollisionFidelity = (regla == "forma") and Enum.CollisionFidelity.PreciseConvexDecomposition or Enum.CollisionFidelity.Hull end)
end
end
end
end
end
local function interaccion(m, nombre, k)
local cfg = SENTAR[nombre]
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("Seat") or (d.Name == "Interaccion" and d:IsA("Folder")) then d:Destroy() end
end
if not cfg then return 0 end
local piv = m:GetPivot()
local f, der = piv.LookVector, piv.RightVector
local fol = Instance.new("Folder"); fol.Name = "Interaccion"; fol.Parent = m
local ancho = cfg[5] * k
for i = 1, cfg[2] do
local lado = (cfg[2] == 1) and 0 or ((i - 1.5) * ancho / 2)
local base = piv.Position + Vector3.yAxis * cfg[1] * k + der * lado
local p
if cfg[3] == "silla" then
p = Instance.new("Seat"); p.Name = "Asiento_" .. i; p.Size = Vector3.new(1.8, 0.25, 1.8)
p.CFrame = CFrame.fromMatrix(base + f * 0.3 - Vector3.yAxis * 0.12, f:Cross(Vector3.yAxis), Vector3.yAxis, -f)
else
p = Instance.new("Part"); p.Name = "Punto_" .. i; p.Size = Vector3.new(1.6, 0.2, 1.6)
if cfg[4] == "acostado" then
p.CFrame = CFrame.fromMatrix(base - Vector3.yAxis * 0.1, der, Vector3.yAxis, f)
else
p.CFrame = CFrame.fromMatrix(base - Vector3.yAxis * 0.1, f:Cross(Vector3.yAxis), Vector3.yAxis, -f)
end
p:SetAttribute("Pose", cfg[4])
end
p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
p.Transparency = 1; p.CastShadow = false; p.Massless = true
p:SetAttribute("Tipo", cfg[3]); CS:AddTag(p, "MuebleInteractivo")
local at = Instance.new("Attachment"); at.Name = "Aviso"; at.Position = Vector3.new(0, 1.7, 0); at.Parent = p
local pr = Instance.new("ProximityPrompt")
pr.ActionText = (cfg[4] == "acostado") and "Acostarse" or "Sentarse"
pr.ObjectText = NOMBRE[nombre]; pr.HoldDuration = 0; pr.MaxActivationDistance = 9
pr.RequiresLineOfSight = false; pr.KeyboardKeyCode = Enum.KeyCode.E; pr.Parent = at
p.Parent = fol
if nombre == "Trono_Imperial" then CS:AddTag(p, "ThroneSpawn") end
end
m:SetAttribute("Mueble", true); m:SetAttribute("Interactivo", true)
return cfg[2]
end
local function fuego(m)
local n = 0
for _, p in ipairs(m:GetDescendants()) do
if p:IsA("BasePart") and p.Name:match("^Fuego") then
for _, e in ipairs(p:GetChildren()) do if e:IsA("ParticleEmitter") or e:IsA("Fire") or e:IsA("Smoke") then e:Destroy() end end
p.Transparency = 1; p.CastShadow = false
local tam = math.clamp(math.max(p.Size.X, p.Size.Z) * 1.1, 1.5, 6)
local fi = Instance.new("Fire"); fi.Size = tam; fi.Heat = math.clamp(tam * 2, 4, 12); fi.Parent = p
local l = p:FindFirstChildWhichIsA("PointLight")
if not l then
l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 90); l.Brightness = 0.75; l.Range = 16; l.Shadows = false; l.Parent = p
l:SetAttribute("BrilloBase", 0.75)
end
CS:AddTag(l, "LuzFuego")
local pt = Instance.new("Part"); pt.Name = "Punto_Fuego"; pt.Transparency = 1; pt.Anchored = true
pt.CanCollide = false; pt.CanTouch = false; pt.CanQuery = false; pt.Size = Vector3.new(1, 1, 1); pt.CFrame = CFrame.new(p.Position)
pt:SetAttribute("Tipo", "fuego")
local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Apagar fuego"; pr.ObjectText = "Fuego"
pr.HoldDuration = 0; pr.MaxActivationDistance = 10; pr.RequiresLineOfSight = false; pr.Parent = pt
pt.Parent = m; CS:AddTag(pt, "MuebleInteractivo")
n += 1
end
end
return n
end
local tipos, faltan = {}, {}
for _, it in ipairs(D.pos) do
tipos[it[1]] = (tipos[it[1]] or 0) + 1
if not plantillas[it[1]] and not importados[it[1]] then faltan[it[1]] = true end
end
local lf = {}
for k in pairs(faltan) do table.insert(lf, k) end
table.sort(lf)
if #lf > 0 then aviso("Faltan plantillas: " .. table.concat(lf, ", ")) end
log(("Colocaría %d muebles"):format(#D.pos))
if SOLO_LISTAR then log("SOLO_LISTAR = true: no moví nada.") return end
local RP = SS:FindFirstChild("_Respaldo_Plantillas_Lujo") or Instance.new("Folder")
RP.Name = "_Respaldo_Plantillas_Lujo"; RP.Parent = SS
local np = 0
for nombre, m in pairs(importados) do
local ok, e = pcall(prepararPlantilla, m, nombre)
if ok then
local vieja = plantillas[nombre]
if nombre == "Cojines_Recepcion" and lujo:FindFirstChild("Mueble_Cojines_Piso") then vieja = lujo.Mueble_Cojines_Piso end
if vieja and vieja ~= m then vieja.Name = vieja.Name .. "_v1"; vieja.Parent = RP end
m.Parent = lujo; plantillas[nombre] = m; np += 1
else aviso("No pude preparar " .. nombre .. ": " .. tostring(e)) end
end
for top in pairs(tops) do
if top.Parent == workspace and not top:FindFirstChildWhichIsA("BasePart", true) then top:Destroy() end
end
log(("Plantillas cambiadas por las nuevas: %d"):format(np))
local raizW = workspace:FindFirstChild("Muebles_Imperiales")
if raizW then
local R = SS:FindFirstChild("_Respaldo_Muebles_Imperiales") or Instance.new("Folder")
R.Name = "_Respaldo_Muebles_Imperiales"; R.Parent = SS
raizW.Name = "Muebles_Imperiales_v3_" .. os.time(); raizW.Parent = R
end
raizW = Instance.new("Folder"); raizW.Name = "Muebles_Imperiales"; raizW.Parent = workspace
raizW:SetAttribute("Distribucion", "v5")
local excl = {raizW}
for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do if pl.Character then table.insert(excl, pl.Character) end end
local function rayo(o, d)
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
rp.FilterDescendantsInstances = excl; rp.RespectCanCollide = true; rp.IgnoreWater = true
return workspace:Raycast(o, d, rp)
end
local FRENTE = {E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0), N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1)}
local n, nE, nF, pegados, pisoRaro = 0, 0, 0, 0, {}
for _, it in ipairs(D.pos) do
local pz, X, Z, fr, sobre, yG, ed, k, sala = table.unpack(it)
local pl = plantillas[pz]
if pl then
local fol = raizW:FindFirstChild(ed) or Instance.new("Folder"); fol.Name = ed; fol.Parent = raizW
local hit = rayo(Vector3.new(X, yG + 5, Z), Vector3.new(0, -9, 0))
local y = yG
if hit and math.abs(hit.Position.Y - yG) < 4 then y = hit.Position.Y
else table.insert(pisoRaro, ("%s (%.0f, %.0f)"):format(pz, X, Z)) end
local esc = ESC * k
local f = FRENTE[fr]
local dim = D.dims[pz]
if PARED[pz] and dim then
local z0 = ((dim[4] or 0) + sobre) * S * ESC
local h = math.max(z0, 1.5) + 0.5 * dim[3] * S * esc
local o = Vector3.new(X, y + h, Z) + f * 3
local w = rayo(o, -f * 7)
if w then
local dist = (w.Position - o):Dot(-f) - 3
local prof = dim[2] * S * esc
local mv = -f * (dist - prof / 2 - 0.05)
X += mv.X; Z += mv.Z; pegados += 1
end
end
local c = pl:Clone()
c:ScaleTo(pl:GetScale() * esc)
local pos = Vector3.new(X, y + sobre * S * ESC, Z)
c:PivotTo(CFrame.fromMatrix(pos, Vector3.yAxis:Cross(f), Vector3.yAxis, f))
c.Name = "Mueble_" .. pz
c:SetAttribute("Edificio", ed); c:SetAttribute("Sala", sala); c:SetAttribute("Escala", k)
colisiones(c, pz)
nE += interaccion(c, pz, S * esc)
nF += fuego(c)
if pz == "Trono_Imperial" then c:SetAttribute("Trono", ed) end
c.Parent = fol
n += 1
end
end
local nA = 0
for _, d in ipairs(workspace:GetDescendants()) do
if d:IsA("MeshPart") and d.Name == "Trunk" then
local p = d.Position
if p.X > 1885 and p.X < 1970 and p.Z > 165 and p.Z < 298 then
pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Hull end); nA += 1
end
end
end
if #pisoRaro > 0 then aviso(("%d piezas sin piso a la altura esperada (se dejó la del plano): %s"):format(#pisoRaro, table.concat(pisoRaro, ", "))) end
log(("LISTO: %d muebles, %d puntos [E] para sentarse/acostarse, %d fuegos (Fire de Roblox), %d piezas de pared pegadas al muro, %d troncos de árbol con colisión Hull"):format(n, nE, nF, pegados, nA))
log("Lo anterior quedó en ServerStorage._Respaldo_Muebles_Imperiales. Revisa en Play y guarda tú si te gusta.")
end
local __ok, __e = pcall(__main)
if not __ok then table.insert(__L, "ERROR: " .. tostring(__e)) end
local __s = Instance.new("Script") __s.Disabled = true __s.Name = "_Rep_MueblesV5" __s.Source = table.concat(__L, "\n") __s.Parent = game.ServerStorage
game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(__s)
