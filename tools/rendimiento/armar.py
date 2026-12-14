# Une DatosFlora + Flora en un solo bloque para la barra de comandos: python3 armar.py ACCION > salida.lua
import sys, os
d = os.path.dirname(os.path.abspath(__file__))
datos = open(os.path.join(d, 'DatosFlora.luau')).read()
cuerpo = open(os.path.join(d, 'Flora.luau')).read().replace('--!nocheck\n', '')
print('local ACCION = "%s"\nlocal DATOS = (function()\n%s\nend)()\n%s' % (sys.argv[1], datos, cuerpo))
