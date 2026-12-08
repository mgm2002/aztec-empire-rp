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
	EmpireBarsTab = "",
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
	-- Columna derecha: marco con Tributo/Salario/Inflación y Aprobación
	-- (assets/ui/marco_imperio.png) y barra con - y + (barra_aprobacion.png).
	DockFrame = "",
	ApprovalBar = "",
	-- Iconos de los botones de la columna derecha (assets/ui/iconos/).
	-- Vacío = emoji provisional.
	Icons = {
		House = "", -- icono_casa.png
		Shop = "", -- icono_tienda.png
		Laws = "", -- icono_leyes.png
		Map = "", -- icono_mapa.png
		Role = "", -- icono_rol.png
		Avatar = "", -- icono_avatar.png
		Rewards = "", -- icono_premios.png
		Favorite = "", -- icono_favorito.png
		Settings = "", -- icono_ajustes.png
		Help = "", -- icono_ayuda.png
	},
}
