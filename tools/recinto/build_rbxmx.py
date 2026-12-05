"""
Empaqueta RecintoSagrado.luau como RecintoSagrado.rbxmx (un ModuleScript)
para arrastrarlo a Studio.

Uso:  python3 tools/recinto/build_rbxmx.py
"""
import os
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))

src = open(os.path.join(HERE, "RecintoSagrado.luau"), encoding="utf-8").read()
rbxmx = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
    '<Item class="ModuleScript" referent="RBX0">\n<Properties>\n'
    '<string name="Name">RecintoSagrado</string>\n'
    f'<ProtectedString name="Source">{escape(src)}</ProtectedString>\n'
    '</Properties>\n</Item>\n</roblox>\n'
)
with open(os.path.join(HERE, "RecintoSagrado.rbxmx"), "w", encoding="utf-8") as f:
    f.write(rbxmx)
print("RecintoSagrado.rbxmx:", len(rbxmx), "bytes")
