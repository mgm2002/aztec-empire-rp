# Imágenes de la interfaz

Imágenes de Max, recortadas y reducidas a 1024 px (el máximo de Roblox).
Se suben a mano en Studio (Ventana > Gestor de recursos > Importar) y el
ID que da Roblox se pega en `src/client/UI/Assets.luau`. Mientras un ID
esté vacío, esa pieza se dibuja por código.

| Archivo | Para qué | Estado |
|---|---|---|
| panel_jugador.png | Panel del jugador (retrato, vida en aro, 5 necesidades, edad, cacao) | En uso (Assets.PlayerPanel) |
| panel_jugador_pestana.png | Pestaña del panel plegado | En uso (Assets.PlayerPanelTab) |
| barras_imperio.png | Felicidad de los Dioses y Reputación del Imperio | En uso (Assets.EmpireBars) |
| barras_imperio_medallon.png | Barras del imperio contraídas (medallón con plumas para reabrirlas) | Assets.EmpireBarsTab |
| barra_objetos_6.png | Barra de objetos en celular (decisión de Max) | Assets.Hotbar6 |
| barra_objetos_8.png | Barra de objetos en computadora (decisión de Max) | Assets.Hotbar8 |
| ventana.png | Ventana con plumas en las 4 esquinas | Menú de casas (Assets.Window, falta subirla); luego tienda, mapa, etc. |
| ventana_plumas_izq.png | Ventana con plumas a la izquierda | Tabla de jugadores, Assets.Leaderboard |
| pergamino.png | Pergamino con botón de cerrar: historia de los dioses junto a los ídolos (y luego decretos, diálogos) | Assets.Scroll (83056824339894) |
| rotulo.png | Aviso de interacción "[E] Hablar con ..." | En uso (Assets.ActionPrompt) |

Barra de objetos: 6 casillas en celular y 8 en computadora; lo de las
casillas 7 y 8 debe poder usarse en celular desde el inventario.
