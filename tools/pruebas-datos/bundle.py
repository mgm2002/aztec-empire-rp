# Junta los .luau de src/ en un solo módulo (el luau de consola no lee archivos).
# Uso: python3 tools/pruebas-datos/bundle.py <raiz-del-repo> <salida.luau>
import os, sys
repo, out_path = sys.argv[1], sys.argv[2]
out = ["return {"]
for root, _, files in os.walk(os.path.join(repo, "src")):
    for f in files:
        if f.endswith(".luau"):
            p = os.path.join(root, f)
            key = "./" + os.path.relpath(p, repo).replace(os.sep, "/")
            src = open(p, encoding="utf-8").read()
            assert "]======]" not in src, p
            out.append(f'["{key}"] = [======[{src}]======],')
out.append("}")
open(out_path, "w", encoding="utf-8").write("\n".join(out))
