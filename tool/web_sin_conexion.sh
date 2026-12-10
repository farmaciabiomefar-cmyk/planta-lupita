#!/usr/bin/env bash
# Prepara la versión web para abrir sin internet: registra en index.html el
# trabajador que guarda la app en el equipo y lo genera con la lista de
# archivos de esta versión.
# Uso: bash tool/web_sin_conexion.sh build/web <versión>
set -e
python3 - "$1" "$2" "$(dirname "$0")/web" <<'PY'
import hashlib, json, os, sys
d, version, plantillas = sys.argv[1], sys.argv[2], sys.argv[3]

# 1. Registrar el trabajador en index.html.
reg = open(os.path.join(plantillas, 'registrar.html')).read()
reg = reg.replace('__VERSION__', version)
idx_path = os.path.join(d, 'index.html')
idx = open(idx_path).read()
assert '</body>' in idx, 'index.html sin </body>'
open(idx_path, 'w').write(idx.replace('</body>', reg + '</body>', 1))

# 2. Huella de cada archivo de la app.
excluir = {'app_version.txt', 'flutter_service_worker.js', '.last_build_id'}
archivos = {}
for raiz, _, nombres in os.walk(d):
    for n in nombres:
        ruta = os.path.relpath(os.path.join(raiz, n), d).replace(os.sep, '/')
        if ruta in excluir or ruta.endswith('.map'):
            continue
        with open(os.path.join(raiz, n), 'rb') as f:
            archivos[ruta] = hashlib.md5(f.read()).hexdigest()[:12]

# 3. Al instalar se descarga todo menos las variantes del motor gráfico
#    (pesan mucho); de esas se guarda la que el equipo usa.
precarga = sorted(r for r in archivos if not r.startswith('canvaskit/'))
sw = open(os.path.join(plantillas, 'sw.js')).read()
sw = (sw.replace('__VERSION__', version)
        .replace('__ARCHIVOS__', json.dumps(archivos, sort_keys=True))
        .replace('__PRECARGA__', json.dumps(precarga)))
open(os.path.join(d, 'flutter_service_worker.js'), 'w').write(sw)
peso = sum(os.path.getsize(os.path.join(d, r)) for r in precarga)
print(f'Sin conexión listo: {len(archivos)} archivos; al instalar se '
      f'guardan {len(precarga)} ({peso / 1e6:.1f} MB)')
PY
