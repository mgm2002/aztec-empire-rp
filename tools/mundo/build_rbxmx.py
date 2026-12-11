"""Empaqueta MejorasMundo.luau + DatosAntorchas.luau + DatosAntorchasExtra.luau + DatosAntorchasEdificios.luau en MejorasMundo.rbxmx (Insertar desde archivo en Studio)."""
import pathlib, uuid
here = pathlib.Path(__file__).parent
def ms(name, src, children=""):
    ref = "RBX" + uuid.uuid4().hex.upper()
    src = src.replace("]]>", "]]]]><![CDATA[>")
    return (f'<Item class="ModuleScript" referent="{ref}"><Properties><string name="Name">{name}</string>'
            f'<ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString></Properties>{children}</Item>')
main = (here / "MejorasMundo.luau").read_text(encoding="utf-8")
datos = (here / "DatosAntorchas.luau").read_text(encoding="utf-8")
extra = (here / "DatosAntorchasExtra.luau").read_text(encoding="utf-8")
tenues = (here / "DatosLucesTenues.luau").read_text(encoding="utf-8")
canales = (here / "DatosLucesCanales.luau").read_text(encoding="utf-8")
edif = (here / "DatosAntorchasEdificios.luau").read_text(encoding="utf-8")
xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
       'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4"><External>null</External><External>nil</External>'
       + ms("MejorasMundo", main, ms("DatosAntorchas", datos) + ms("DatosAntorchasExtra", extra) + ms("DatosAntorchasEdificios", edif) + ms("DatosLucesTenues", tenues) + ms("DatosLucesCanales", canales)) + "</roblox>")
(here / "MejorasMundo.rbxmx").write_text(xml, encoding="utf-8")
print("MejorasMundo.rbxmx listo")
