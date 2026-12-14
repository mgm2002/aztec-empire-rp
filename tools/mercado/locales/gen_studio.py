# Escribe tools/mercado/LocalesStudio.luau con las colisiones y puntos de locales_datos.json.
# Uso: python3 gen_studio.py locales_datos.json salida.luau
import sys, json
d = json.load(open(sys.argv[1]))
def local_de(x):
    if x < 803.7: return 'Herramientas'
    if x < 845.6: return 'Granero'
    if x < 887.5: return 'Textiles'
    return 'Ceramica'
NOMBRE = {'herramientas': 'Herramientas', 'granero': 'Granero', 'textiles': 'Textiles', 'ceramica': 'Ceramica'}
def num(v): return ('%.3f' % v).rstrip('0').rstrip('.')
L = []
L.append('local COLISIONES = { -- {local, nombre, centro x, y, z, tamaño x, y, z}')
for n, cx, cy, cz, sx, sy, sz in d['colisiones']:
    L.append('\t{ "%s", "%s", %s, %s, %s, %s, %s, %s },' % (local_de(cx), n, num(cx), num(cy), num(cz), num(sx), num(sy), num(sz)))
L.append('}')
P = d['puntos']
L.append('local LETREROS = { -- {local, clave de Strings, x, y, z, ancho, alto}')
for p in P['letrero']: L.append('\t{ "%s", "%s", %s, %s, %s, %s, %s },' % (NOMBRE[p['local']], p['texto'], num(p['x']), num(p['y']), num(p['z']), num(p['ancho']), num(p['alto'])))
L.append('}')
L.append('local VENDEDORES = { -- {local, x, y (pies), z, tipo}')
for p in P['vendedor']: L.append('\t{ "%s", %s, %s, %s, "%s" },' % (NOMBRE[p['local']], num(p['x']), num(p['y']), num(p['z']), p['tipo']))
L.append('}')
L.append('local PROXIMAMENTE = { -- {local, x, y (tabla del mostrador), z}')
for p in P['proximamente']: L.append('\t{ "%s", %s, %s, %s },' % (NOMBRE[p['local']], num(p['x']), num(p['y']), num(p['z'])))
L.append('}')
L.append('local PIEZAS = { -- Granero: {objeto de ServerStorage.Agricultura.Objetos, x, y (abajo), z, giro}')
for p in P['pieza']: L.append('\t{ "%s", %s, %s, %s, %s },' % (p['item'], num(p['x']), num(p['y']), num(p['z']), num(p.get('giro', 0))))
L.append('}')
L.append('local FUEGOS = { -- {nombre, x, y, z, tamaño}')
for p in P['fuego']: L.append('\t{ "%s", %s, %s, %s, %s },' % (p['nombre'], num(p['x']), num(p['y']), num(p['z']), num(p['tam'])))
L.append('}')
L.append('local TRABAJO = { -- puestos de trabajo de los talleres (para la actualización): {local, nombre, x, y, z}')
for p in P['trabajo']: L.append('\t{ "%s", "%s", %s, %s, %s },' % (NOMBRE[p['local']], p['nombre'], num(p['x']), num(p['y']), num(p['z'])))
L.append('}')
pa = P['pantalla'][0]; me = P['metate'][0]; mo = P['mostrador'][0]
L.append('local PANTALLA = { x = %s, y = %s, z = %s, ancho = %s, alto = %s }' % (num(pa['x']), num(pa['y']), num(pa['z']), num(pa['ancho']), num(pa['alto'])))
L.append('local METATE = Vector3.new(%s, %s, %s)' % (num(me['x']), num(me['y']), num(me['z'])))
L.append('local MOSTRADOR = Vector3.new(%s, %s, %s)' % (num(mo['x']), num(mo['y']), num(mo['z'])))
datos = '\n'.join(L)
plantilla = open(sys.argv[2] + '.plantilla').read()
open(sys.argv[2], 'w').write(plantilla.replace('--@@DATOS@@', datos))
print('ok', len(d['colisiones']), 'colisiones')
