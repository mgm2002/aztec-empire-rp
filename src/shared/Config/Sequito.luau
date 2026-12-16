--!strict
-- Séquito (Max, 14-dic, idea de Ancient Egypt RP): sirvientes y guardias NPC
-- que siguen a su dueño y trabajan para él. Lo usan SequitoService (servidor)
-- y SequitoController (ventana "Tu séquito", tecla K).
--
-- Cuántos puede tener cada rol y cuánto cuesta cada uno (Max, 14-dic):
--   Emperador         3 sirvientes y 4 guardias, gratis
--   Nobles            2 sirvientes y 1 guardia, 25 cacao por minuto cada uno
--   Sumos Sacerdotes  1 sirviente, 30 cacao por minuto
--   General           1 sirviente y 2 guardias, 15 cacao por minuto cada uno
--   Élite             2 sirvientes, 10 cacao por minuto cada uno
-- (General y Élite ya quedan listos para cuando salgan sus roles.)
-- Los demás roles no tienen séquito.
--
-- Reglas:
--   * El cobro sale del cacao del dueño: el primer minuto al contratar y luego
--     cada minuto. Precio fijo (no sube con la inflación). Si ya no le
--     alcanza, ese sirviente o guardia se va con un aviso.
--   * Al cambiar de rol (por ejemplo, el Emperador deja el trono) se va todo
--     el séquito con un aviso.
--   * No se guarda: al salir del juego se acaba.
--   * Nadie lo puede lastimar y no choca con los jugadores ni estorba puertas.

export type RoleLimits = {
	Servants: number,
	Guards: number,
	CostPerMinute: number, -- cacao por cada sirviente o guardia
}

local Sequito = {
	Enabled = true,

	-- Por Id de rol (Config.Roles). Un rol que no está aquí no tiene séquito.
	Roles = {
		Emperor = { Servants = 3, Guards = 4, CostPerMinute = 0 },
		Noble = { Servants = 2, Guards = 1, CostPerMinute = 25 },
		HighPriest = { Servants = 1, Guards = 0, CostPerMinute = 30 },
		General = { Servants = 1, Guards = 2, CostPerMinute = 15 },
		Elite = { Servants = 2, Guards = 0, CostPerMinute = 10 },
	} :: { [string]: RoleLimits },

	ChargeEverySeconds = 60,

	-- Traje de cada uno (Config.Outfits.Npcs).
	Outfit = { Servant = "Sirviente", Guard = "Guardia" },

	-- Nombres al azar (según el cuerpo de hombre o mujer que le tocó).
	Names = {
		H = { "Cuauhtli", "Ocelotl", "Mixtli", "Yaotl", "Tochtli", "Mazatl", "Coatl", "Nochtli", "Tepin", "Huitzilin", "Tenoch", "Acatl", "Itzli", "Tlacotl" },
		M = { "Citlali", "Xochitl", "Itzel", "Nayeli", "Yaretzi", "Ameyalli", "Tlaco", "Xoco", "Atzin", "Izel", "Quetzalli", "Miyotl" },
	},

	-- Lugar de cada uno alrededor del dueño (studs, según hacia donde camina
	-- él: X = derecha, Z = atrás). Sirvientes detrás; guardias a los lados.
	-- Max 15-dic: con espacio, que no anden pegados. Scale agranda (más de 1) o
	-- achica (menos de 1) toda la formación sin tocar los números.
	Formation = {
		Scale = 1,
		Servants = { Vector3.new(3.5, 0, 9), Vector3.new(-3.5, 0, 9), Vector3.new(0, 0, 13) },
		Guards = { Vector3.new(6.5, 0, -2), Vector3.new(-6.5, 0, -2), Vector3.new(7, 0, 7), Vector3.new(-7, 0, 7) },
	},

	Move = {
		WalkSpeed = 16, -- como los jugadores
		RunSpeed = 22, -- si se quedó atrás
		RunFrom = 14, -- studs de su lugar para correr
		TripSpeed = 18, -- en un encargo (ir al Granero, a los sembríos, al puesto)
		CloseEnough = 2.5, -- ya llegó a su lugar
		FollowSlack = 5, -- ya en su lugar, no se mueve hasta que el lugar se aleje esto
		HeadingSpeed = 4, -- la formación gira solo si el dueño camina más rápido que esto
		TurnRate = math.rad(150), -- grados por segundo que gira la formación
		PointReach = 3, -- en un camino: punto alcanzado
		TeleportFrom = 90, -- más lejos del dueño (reapareció, entró a otra zona): aparece junto a él
		StuckJumpSeconds = 1.2, -- sin avanzar: brinca
		StuckPathSeconds = 2.5, -- sin avanzar: busca camino (PathfindingService)
		StuckTeleportSeconds = 7, -- sin avanzar: aparece donde debía llegar
		PathMaxStuds = 400, -- camino con PathfindingService hasta esta distancia
		NetworkFrom = 80, -- más lejos que esto usa la red de caminos de los NPC de ambiente
		RouteGap = 120, -- distancia máxima a un punto de esa red
		TripSlack = 1.8, -- un encargo puede tardar esto × lo normal; luego aparece allá
		TripExtraSeconds = 20,
		ReturnMaxSeconds = 90, -- de regreso, después de esto aparece junto al dueño
		-- Agua y canales (Max, 15-dic).
		MaxClimb = 4, -- un lugar más alto que esto sobre el piso del dueño no sirve (muro, techo)
		MaxDrop = 5, -- ni uno más bajo que esto (canal, zanja): se forma detrás del dueño
		LineCheckEvery = 0.5, -- cada cuánto revisa si va derecho hacia el agua
		LineAhead = 12, -- studs que revisa hacia adelante
		WaterSeconds = 1.5, -- en el agua más que esto: sale a la orilla
		ShoreSearch = 36, -- studs a la redonda para buscar orilla
	},

	Tasks = {
		-- Traer comida del Granero (la paga el dueño al comprarla).
		Fetch = { Amount = 3, ShopSeconds = 4 },
		-- Cosechar lo que sembró el dueño (el costal va a su barra) y volver a
		-- sembrar si el dueño trae semillas de ese cultivo.
		Harvest = { MaxPlots = 12, Seconds = 3, Replant = true },
		-- Atender el puesto de comida del dueño: lleva los platillos que el dueño
		-- trae y que ese puesto vende, y cada tanto le vende 1 a la ciudad.
		Stall = { SellEverySeconds = 30 },
	},

	OrderCooldown = 0.75, -- segundos entre órdenes al mismo sirviente
}

-- Límites del rol (nil = ese rol no tiene séquito).
function Sequito.LimitsFor(roleId: string?): RoleLimits?
	if not roleId then
		return nil
	end
	local limits = Sequito.Roles[roleId]
	if limits and (limits.Servants > 0 or limits.Guards > 0) then
		return limits
	end
	return nil
end

return Sequito
