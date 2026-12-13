# Puentes de las calzadas ("puente de vigas")
- `puente.py G OUT` (bpy): arma un puente para un claro de agua G (28, 40, 44, 72, 84). Con `EXPORT=1 CTX=0` exporta glb + medidas.
- `madera.py`: texturas Tablon/Tronco; Sillares/Losas salen de tools/esculturas/piedra_sol/sillares.py (oscurecidas x0.86/0.83/0.78).
- `combinar.py`: junta los 5 en `Puentes_Calzadas.glb` (2 MB, objetos `PB<G>_<Material>`).
- `ColocarPuentes.lua`: en Studio, cambia los 17 puentes de TenochtitlanDetalles.Puentes por estos (respaldo en ServerStorage._Respaldo_Puentes; ACCION = "deshacer").
