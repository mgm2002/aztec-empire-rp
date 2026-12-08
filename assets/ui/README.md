# Imágenes de la interfaz

Imágenes de Max, recortadas y reducidas a 1024 px (el máximo de Roblox).
Se suben a mano en Studio (Ventana > Gestor de recursos > Importar) y el
ID que da Roblox se pega en `src/client/UI/Assets.luau`. Mientras un ID
esté vacío, esa pieza se dibuja por código.

| Archivo | Para qué | Estado |
|---|---|---|
| panel_jugador.png | Panel del jugador (retrato, vida en aro, 5 necesidades, edad, cacao) | En uso (Assets.PlayerPanel) |
| panel_jugador_pestana.png | Pestaña del panel plegado | En uso (Assets.PlayerPanelTab) |
| barras_imperio.png | Alegría de los Dioses y Reputación del Imperio | En uso (Assets.EmpireBars) |
| barra_objetos_6.png | Barra de objetos en celular (decisión de Max) | Assets.Hotbar6 (falta subirla) |
| barra_objetos_8.png | Barra de objetos en computadora (decisión de Max) | Assets.Hotbar8 (falta subirla) |
| ventana.png | Ventana con plumas en las 4 esquinas | Para tienda, mapa, etc. |
| ventana_plumas_izq.png | Ventana con plumas a la izquierda | Tabla de jugadores, Assets.Leaderboard (falta subirla) |
| pergamino.png | Pergamino con botón de cerrar (decretos, diálogos) | Para después |
| rotulo.png | Rótulo angosto (avisos, nombre de zona) | Para después |

Barra de objetos: 6 casillas en celular y 8 en computadora; lo de las
casillas 7 y 8 debe poder usarse en celular desde el inventario.
