# Estacas de las chinampas en mallas

Cambia los ~17,600 Parts de las orillas de las chinampas (palos cilíndricos + muros de tablas de
`TenochtitlanDetalles.Estacas`) por mallas de Blender: estacas de 6 lados con varas tejidas entre ellas
(opción A que eligió Max el 13-dic-2026).

- `EstacasChinampa_v2.glb`: 7 módulos (10A, 10B, 6, 4, 3, 2 y 1 estacas, una cada 7 studs), 36 triángulos por
  estaca, una sola textura de 1024 (color + normal). Unidades: 1 = 1 stud.
- `EstacasMalla.luau`: script de barra de comandos (acciones `ensayo`, `aplicar`, `girar`, `deshacer`).
  Cada muro de tablas se queda como caja de colisión invisible; los palos van a
  `ServerStorage._Respaldo_Estacas`; las mallas, sin colisión, a `TenochtitlanDetalles.EstacasMalla`.
- `codigo/`: generador en Blender (`estacas.py`, bpy 5.3) y texturas (`texturas.py`).
  `python texturas.py OUT` y `python estacas.py OUT OUT glb` rehacen el glb.

Mapa completo: ~2,730 mallas + 1,316 cajas (en lugar de 17,600 Parts); ~640 mil triángulos en todo el mapa.

Pasos: 1) Importar el glb con el Importador 3D y dejar el modelo en ServerStorage. 2) Pegar
`EstacasMalla.luau` con `ACCION = "ensayo"` mirando unas chinampas. 3) Si las varas quedan del lado de la
tierra, `girar`. 4) `aplicar`.
