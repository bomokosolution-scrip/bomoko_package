#!/usr/bin/env python3
"""Force namespace + applicationId = com.bomoko.package dans le Gradle généré
(fonctionne avec build.gradle et build.gradle.kts) et vérifie le résultat."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP_ID = "com.bomoko.package"
APP_DIR = os.path.join(ROOT, "android", "app")

path = None
for name in ("build.gradle.kts", "build.gradle"):
    p = os.path.join(APP_DIR, name)
    if os.path.exists(p):
        path = p
        break
if path is None:
    sys.exit("build.gradle(.kts) introuvable : exécutez d'abord `flutter create --platforms=android .`")

src = open(path, encoding="utf-8").read()
kts = path.endswith(".kts")
q = lambda v: f'"{v}"' if kts else f"'{v}'"
eq = " = " if kts else " "

src = re.sub(r'(namespace\s*=?\s*)["\'][^"\']*["\']', lambda m: f'namespace{eq}{q(APP_ID)}', src, count=1)
src = re.sub(r'(applicationId\s*=?\s*)["\'][^"\']*["\']', lambda m: f'applicationId{eq}{q(APP_ID)}', src, count=1)
open(path, "w", encoding="utf-8").write(src)

check = open(path, encoding="utf-8").read()
if check.count(APP_ID) < 2:
    sys.exit(f"Échec : namespace/applicationId non forcés dans {path}")
print(f"OK : {APP_ID} appliqué dans {os.path.relpath(path, ROOT)}")

# Les fichiers Kotlin doivent vivre dans le bon package ; supprime le MainActivity
# éventuellement généré ailleurs pour éviter les doublons.
kotlin_root = os.path.join(APP_DIR, "src", "main", "kotlin")
ours = os.path.join(kotlin_root, "com", "bomoko", "package", "MainActivity.kt")
for dirpath, _, files in os.walk(kotlin_root):
    for f in files:
        full = os.path.join(dirpath, f)
        if f == "MainActivity.kt" and os.path.abspath(full) != os.path.abspath(ours):
            os.remove(full)
            print("Supprimé doublon :", os.path.relpath(full, ROOT))
