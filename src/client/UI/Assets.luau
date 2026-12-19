--!strict
-- Imágenes subidas a Roblox que usan las interfaces. Cada valor es
-- "rbxassetid://NÚMERO". Si un valor está vacío (""), esa pieza se dibuja
-- con marcos por código (UI/Kit), así el juego nunca se queda sin interfaz.

return {
	-- Panel del jugador de Max: serpiente emplumada, medallón, 5 barras,
	-- casillas de estrella y cacao y flecha para plegarlo.
	-- Archivo: assets/ui/panel_jugador.png
	PlayerPanel = "rbxassetid://96913296561749",
	-- Pestaña con serpiente y flecha que aparece con el panel plegado.
	-- Archivo: assets/ui/panel_jugador_pestana.png
	PlayerPanelTab = "rbxassetid://82713184877632",
	-- Marco doble de Alegría de los Dioses y Reputación del Imperio.
	-- Archivo: assets/ui/barras_imperio.png
	EmpireBars = "rbxassetid://79286858769006",
	-- Medallón con plumas que baja cuando se contraen las barras del imperio;
	-- clic para reabrirlas. Archivo: assets/ui/barras_imperio_medallon.png
	EmpireBarsTab = "rbxassetid://122137938259393",
	-- Barra de objetos de 8 casillas (computadora) y de 6 (celular).
	-- Archivos: assets/ui/barra_objetos_8.png y barra_objetos_6.png
	Hotbar8 = "rbxassetid://131756367064641",
	Hotbar6 = "rbxassetid://86793485728666",
	-- Ventana de piedra con plumas solo del lado izquierdo: tabla de jugadores.
	-- Archivo: assets/ui/ventana_plumas_izq.png
	Leaderboard = "rbxassetid://91363842915978",
	-- Barra angosta con esquinas turquesa y plumas: aviso de interacción
	-- "[E] Hablar con el Sacerdote". Archivo: assets/ui/rotulo.png
	ActionPrompt = "rbxassetid://81363201111159",
	-- Pergamino con botón de cerrar: historia de cada dios junto a los
	-- ídolos (UI/GodScroll). Archivo: assets/ui/pergamino.png
	-- Vacío = panel de piedra dibujado por código.
	Scroll = "rbxassetid://83056824339894",
	-- Ventana de piedra con plumas en las 4 esquinas (assets/casas/Ventana_piedra.png,
	-- 1024x1024, subida por Max el 13-dic): fondo del menú de casas y de otras
	-- ventanas. Vacío = panel por código.
	Window = "rbxassetid://116331183558021",
	-- Estilo códice del menú de casas (assets/casas/): papel amate que se repite
	-- (Amate.png 512), greca escalonada roja (Greca.png 96x72), grano de cacao
	-- (Cacao.png) y glifo calli "casa" (Calli.png). Subidas por Max el 13-dic.
	-- Vacío = versión por código.
	Amate = "rbxassetid://71312748674098",
	Greca = "rbxassetid://138452457596030",
	Cacao = "rbxassetid://114517371607519",
	Calli = "rbxassetid://116232525129543",
	-- Glifos de las tiendas del mercado en medallón rojo, junto al título de su
	-- menú (assets/tiendas/Glifo_*.png, 256x256). Vacío = medallón sin dibujo.
	Glyphs = {
		Herbolaria = "", -- Glifo_herbolaria.png (flor)
		Minerales = "", -- Glifo_minerales.png (jade)
		Tesoreria = "", -- Glifo_tesoreria.png (cacao)
		Pescaderia = "", -- Glifo_pescaderia.png (pez)
		Corral = "", -- Glifo_corral.png (guajolote)
	} :: { [string]: string },
	-- Columna derecha: marco con Tributo/Salario/Inflación y Aprobación
	-- (assets/ui/marco_imperio.png) y barra con - y + (barra_aprobacion.png).
	DockFrame = "rbxassetid://90398613785817",
	ApprovalBar = "rbxassetid://74395790637327",
	-- Iconos de los botones de la columna derecha (assets/ui/iconos/).
	-- Vacío = emoji provisional. Subidos por Max el 2026-12-08.
	Icons = {
		House = "rbxassetid://110423368236176", -- icono_casa.png
		Shop = "rbxassetid://119467437806623", -- icono_tienda.png
		Laws = "rbxassetid://134132457295990", -- icono_leyes.png
		Map = "rbxassetid://93245939056914", -- icono_mapa.png
		Role = "rbxassetid://123795743222290", -- icono_rol.png
		Avatar = "rbxassetid://110896161153441", -- icono_avatar.png
		Rewards = "rbxassetid://88259795849031", -- icono_premios.png
		Favorite = "rbxassetid://96623207782983", -- icono_favorito.png
		Settings = "rbxassetid://70446749920906", -- icono_ajustes.png
		Help = "rbxassetid://139558373151020", -- icono_ayuda.png
		Inventory = "rbxassetid://131290598963965", -- icono_inventario.png
		Report = "rbxassetid://129641779531820", -- icono_problema.png
	},
}
