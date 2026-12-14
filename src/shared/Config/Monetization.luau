--!strict
-- Compras con Robux (las usa PurchaseService en el servidor).
--
-- Cómo agregar algo nuevo:
--   1. Crear el gamepass o el producto en el Creator Hub
--      (Monetización > Pases / Productos de desarrollador).
--   2. Copiar su Id aquí. Con Id = 0 el juego lo ignora (aún no existe).
--   3. Publicar.
--
-- Reglas para no perder compras:
--   * NUNCA cambiar el nombre (la clave) de un pase o producto que ya se
--     vendió: el perfil guarda el respaldo y la cuenta con ese nombre.
--   * Si un producto deja de venderse, NO borrarlo de aquí: ponerle
--     Retired = true. Roblox puede mandar recibos viejos pendientes y el
--     juego tiene que saber qué entregar.
--   * Los gamepasses no se "guardan": Roblox sabe quién los compró y el
--     juego le pregunta cada vez que alguien entra.

export type GamePass = {
	Id: number,
	LabelKey: string, -- clave de Strings con el nombre visible
	Feature: string?, -- interruptor de Config.Features: apagado = no se ofrece
}

export type Product = {
	Id: number,
	LabelKey: string,
	Cacao: number?, -- cacao que entrega (si es un paquete de cacao)
	Retired: boolean?, -- ya no se vende, pero se siguen entregando recibos viejos
}

local Monetization = {
	GamePasses = {
		-- Ciudadanos de Élite (actualización del 15 de enero). Poner el Id
		-- real cuando Max cree el pase.
		Elite = { Id = 0, LabelKey = "ROLE_ELITE", Feature = "EliteCitizens" },
	} :: { [string]: GamePass },

	Products = {
		-- Ejemplo de paquete de cacao (Id = 0: todavía no existe):
		-- Cacao_100 = { Id = 123456789, LabelKey = "PRODUCT_CACAO_100", Cacao = 100 },
	} :: { [string]: Product },
}

return Monetization
