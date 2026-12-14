# tools/rendimiento

Scripts de la barra de comandos de Studio para que el mapa de MALLAS pese menos. Rojo no sincroniza esta carpeta.
Todos son reversibles: guardan lo que había antes y tienen una acción para regresarlo.

- `SombrasArboles.luau`, `SombraCopas.luau`, `DatosCopas.luau`: quitar la sombra de las hojas y dejar una copa simple que da la sombra del árbol.
- `Aligerar.luau`: columnas y muebles sin las caras que nunca se ven (`Aligerados_v1.glb`), con `ApplyMesh` y las mismas UV. Acciones: `plantillas`, `mapa`, `aplicar`, `revertir`.
- `Ligeros.luau`: cortinas y antorchas con menos polígonos (`Ligeros_v1.glb`). Acciones: `aplicar`, `revertir`.
- `Flora.luau` + `DatosFlora.luau`: flora nueva (ahuejote, capulín, ahuehuete, nopal, maguey, tule) en lugar de los árboles Beechwood. Se unen con `python3 armar.py ACCION > salida.lua` y se pega el resultado en la barra de comandos. Acciones: `plantillas`, `reemplazar`, `plantas`, `revertir_plantas`, `revertir`.

El script de streaming 512 y muebles lejanos invisibles (PR 22) no está aquí: Max no lo quiso y queda solo en la rama `claude/project-thread-wqmkdg`.
