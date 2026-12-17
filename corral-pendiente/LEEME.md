Archivos nuevos del Corral que faltan en la carpeta Rojo de la laptop (src/...):
- Livestock.luau -> src/shared/Config/
- LivestockService.luau -> src/server/Services/
- CorralController.luau, LivestockController.luau -> src/client/Controllers/
Sin ellos, src/shared/Config/init.luau (que ya pide Livestock) rompe el juego.
