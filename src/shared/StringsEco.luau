--!strict
-- Textos de la economía v2 (Maxi, 17-dic): tributo por ley, Tesorería y reserva,
-- canasta e inventario. Van en un archivo aparte para no chocar con StringsEn y
-- StringsEs, que editan varios hilos a la vez; Shared.Strings los suma a las
-- dos tablas al cargar. Mismas claves y marcadores {name} en en y es.

local en: { [string]: string } = {
	-- Tributo por ley (pestaña Leyes de Gobierno y ventana Leyes)
	LAW_TAX_RATE = "Tribute rate on sales",
	LAW_TAX_RATE_DESC = "The share of every sale that goes to the Emperor, for the roles that pay tribute. It can be set between 10% and 30%.",
	LAW_TIP_TRIBUTE_RATE = "{percent}% of every taxed sale goes to the Emperor.",
	GOV_TAX_BY_LAW = "Rate: {percent}%. The Emperor sets it by law, in the Laws tab (10% to 30%).",

	-- Tesorería y reserva (el banco de los jugadores)
	SHOP_TESORERIA = "Treasury",
	TREASURY_ACTION = "Open the Treasury",
	TREASURY_SIGN = "Treasury and Reserve",
	TREASURY_TITLE = "Treasury and Reserve",
	TREASURY_SUB = "Your cacao kept safe",
	TREASURY_POCKET = "In your pocket",
	TREASURY_BANK = "Kept in the Treasury",
	TREASURY_DEPOSIT = "Deposit",
	TREASURY_WITHDRAW = "Withdraw",
	TREASURY_ALL = "All",
	TREASURY_AMOUNT = "{amount}",
	TREASURY_HELP = "The Treasury keeps your cacao safe at no charge. What you leave here stays yours: it is not lost when you die or leave the game.",
	TREASURY_DEPOSITED = "You deposited {amount} cacao. Treasury: {bank}.",
	TREASURY_WITHDRAWN = "You withdrew {amount} cacao. Treasury: {bank}.",
	TREASURY_FAR = "Get closer to the Treasury counter",
	TREASURY_NO_POCKET = "You have no cacao to deposit",
	TREASURY_NO_BANK = "You have nothing in the Treasury",
	TREASURY_FULL = "The Treasury can't hold any more of your cacao",

	-- Canasta (local de Herramientas)
	BASKET_NAME = "Basket",
	BASKET_DESC = "A woven basket on your back: +{extra} inventory slots until you die.",
	BASKET_BUY = "Buy ({price})",
	BASKET_HAVE_BUTTON = "You already have it",
	BASKET_HAVE = "You already carry a basket",
	BASKET_BOUGHT = "You bought a basket for {price} cacao: +{extra} slots",

	-- Ventana del inventario (casilla "+", botón Inventario y tecla 8)
	INVENTORY_TITLE = "Inventory",
	INVENTORY_SLOT_EMPTY = "Empty",
	INVENTORY_BASKET_TITLE = "Basket slots",
	INVENTORY_HELP = "Click a slot to hold it in your hand; click it again to put it away. A basket from the Tools shop adds {extra} slots.",
}

local es: { [string]: string } = {
	LAW_TAX_RATE = "Tributo sobre las ventas",
	LAW_TAX_RATE_DESC = "La parte de cada venta que se lleva el Emperador, de los roles que pagan tributo. Se puede fijar entre 10 % y 30 %.",
	LAW_TIP_TRIBUTE_RATE = "El {percent} % de cada venta con tributo va al Emperador.",
	GOV_TAX_BY_LAW = "Tasa: {percent} %. El Emperador la fija por ley, en la pestaña Leyes (10 % a 30 %).",

	SHOP_TESORERIA = "Tesorería",
	TREASURY_ACTION = "Abrir la Tesorería",
	TREASURY_SIGN = "Tesorería y Reserva",
	TREASURY_TITLE = "Tesorería y Reserva",
	TREASURY_SUB = "Tu cacao bien guardado",
	TREASURY_POCKET = "En tu bolsillo",
	TREASURY_BANK = "Guardado en la Tesorería",
	TREASURY_DEPOSIT = "Depositar",
	TREASURY_WITHDRAW = "Retirar",
	TREASURY_ALL = "Todo",
	TREASURY_AMOUNT = "{amount}",
	TREASURY_HELP = "La Tesorería guarda tu cacao sin cobrarte. Lo que dejes aquí sigue siendo tuyo: no se pierde al morir ni al salir del juego.",
	TREASURY_DEPOSITED = "Depositaste {amount} de cacao. Tesorería: {bank}.",
	TREASURY_WITHDRAWN = "Retiraste {amount} de cacao. Tesorería: {bank}.",
	TREASURY_FAR = "Acércate al mostrador de la Tesorería",
	TREASURY_NO_POCKET = "No tienes cacao para depositar",
	TREASURY_NO_BANK = "No tienes nada en la Tesorería",
	TREASURY_FULL = "La Tesorería ya no puede guardar más cacao tuyo",

	BASKET_NAME = "Canasta",
	BASKET_DESC = "Una canasta tejida en la espalda: +{extra} casillas de inventario hasta que mueras.",
	BASKET_BUY = "Comprar ({price})",
	BASKET_HAVE_BUTTON = "Ya la tienes",
	BASKET_HAVE = "Ya llevas una canasta",
	BASKET_BOUGHT = "Compraste una canasta por {price} de cacao: +{extra} casillas",

	INVENTORY_TITLE = "Inventario",
	INVENTORY_SLOT_EMPTY = "Vacía",
	INVENTORY_BASKET_TITLE = "Casillas de la canasta",
	INVENTORY_HELP = "Haz clic en una casilla para tenerla en la mano; otro clic la guarda. Una canasta del local de Herramientas suma {extra} casillas.",
}

return { en = en, es = es }
