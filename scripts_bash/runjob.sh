#!/bin/bash
usage() {
  cat >&2 <<'FIN'
Usage : run [options srun] -- CIBLE [point.entree] [args...]
  run -N1 --mem=300M -t 10 -- Main.java [args...]
  run -- app.jar --input data.txt
  run -t 5 -- src monapp.Main [args...]
  run -- script.py [args...]
  run -t 5 -- projet_py main.py [args...]
FIN
  exit 1
}

set -e
OPTS=()
while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do OPTS+=("$1"); shift; done
shift
SRC="$1"; shift
[ -e "$SRC" ] || { echo "Fichier/Dossier introuvable : $SRC" >&2; exit 1; }

# Valeurs par défaut si l'utilisateur ne précise rien
[ ${#OPTS[@]} -eq 0 ] && OPTS=(-N1 -n1 --mem=300M -t 10)

JVM_OPTS="-Xmx256m -Xms32m -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1"
JOBDIR=$(mktemp -d /shared/jobs/"$USER"-XXXXXX)
if [ -d "$SRC" ]; then
  # --- Projet multi-fichiers avec packages ---
  MAIN="$1"
  [ -n "$MAIN" ] || { echo "Précisez la classe principale (ex : monapp.Main)" >&2; usage; }
  shift

  case $MAIN in 
    *.py)
      # --- Projet Python multi-fichiers ---
      cp -r "$SRC" "$JOBDIR/projet"
      [ -f "$JOBDIR/projet/$MAIN" ] || { echo "Fichier principal introuvable : $SRC/$MAIN" >&2; exit 1; }
      srun "${OPTS[@]}" python3 -u "$JOBDIR/projet/$MAIN" "$@" ;;
    *)
      mkdir -p "$JOBDIR/classes"
      find "$SRC" -name '*.java' > "$JOBDIR/sources.txt"
      [ -s "$JOBDIR/sources.txt" ] || { echo "Aucun .java dans $SRC" >&2; exit 1; }

      javac --release 17 -d "$JOBDIR/classes" @"$JOBDIR/sources.txt"
      srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR/classes" "$MAIN"
  esac
else
  cp "$SRC" "$JOBDIR/"
  NAME=$(basename "$SRC")

  case "$NAME" in
    *.java)
      javac --release 17 -d "$JOBDIR" "$JOBDIR/$NAME"
      srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR" "${NAME%.java}" "$@" ;;
    *.jar)
      srun "${OPTS[@]}" java $JVM_OPTS -jar "$JOBDIR/$NAME" "$@" ;;
    *.py)
      srun "${OPTS[@]}" python3 -u "$JOBDIR/$NAME" "$@" ;;
    *)
      echo "Extension non supportée (.java ou .jar)" >&2; exit 1 ;;
  esac
fi
