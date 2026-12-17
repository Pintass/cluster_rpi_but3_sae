#!/bin/bash
# Usage : runjava [options srun] -- Fichier.java|app.jar [args...]
set -e
OPTS=()
while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do OPTS+=("$1"); shift; done
shift
SRC="$1"; shift
[ -f "$SRC" ] || { echo "Fichier introuvable : $SRC" >&2; exit 1; }

# Valeurs par défaut si l'utilisateur ne précise rien
[ ${#OPTS[@]} -eq 0 ] && OPTS=(-N1 -n1 --mem=300M -t 10)

JVM_OPTS="-Xmx256m -Xms32m -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1"
JOBDIR=$(mktemp -d /shared/jobs/"$USER"-XXXXXX)
cp "$SRC" "$JOBDIR/"
NAME=$(basename "$SRC")

case "$NAME" in
  *.java)
    javac --release 17 -d "$JOBDIR" "$JOBDIR/$NAME"
    srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR" "${NAME%.java}" "$@" ;;
  *.jar)
    srun "${OPTS[@]}" java $JVM_OPTS -jar "$JOBDIR/$NAME" "$@" ;;
  *)
    echo "Extension non supportée (.java ou .jar)" >&2; exit 1 ;;
esac
