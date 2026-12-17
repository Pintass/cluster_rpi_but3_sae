# Explication du script *runjava.sh*

Le présent document a pour objectif d'expliquer le script *runjava.sh* ligne par ligne. Ce script est utilisé pour lancer des jobs d'exécution de code Java.

## Script :

```bash
#!/bin/bash
# Usage : runjava [options de srun] -- Fichier.java|app.jar [args...]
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
```

## Explications :

```bash
set -e
```

Stoppe le script dès qu'il y a une erreur.

```bash
OPTS=()
while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do OPTS+=("$1"); shift; done
shift
```

OPTS est le tableau qui contient les options de la commande `srun`. La boucle *while* remplit ce tableau avec les arguments que l'on donne jusqu'au "--" qui sert d'arrêt. Le *shift* sert à passer à l'argument suivant.

```bash
SRC="$1"; shift
```

Récupère le nom de fichier passé en argument dans la variable`$SRC`.

```bash
[ -f "$SRC" ] || { echo "Fichier introuvable : $SRC" >&2; exit 1; }
```

Teste que le fichier existe bien, sinon le script s'arrête.

```bash
JVM_OPTS="-Xmx256m -Xms32m -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1"
```

Les options pour l'exécution de la JVM :

- `-Xmx256m` :

- `-Xms32m` :

- `-Xss512k` :

- `-XX:+UseSerialGC` : le garbage collector

- `-XX:TieredStopAtLevel=1` :

```bash
JOBDIR=$(mktemp -d /shared/jobs/"$USER"-XXXXXX)
cp "$SRC" "$JOBDIR/"
NAME=$(basename "$SRC")
```

Crée un dossier temporaire `$JOBDIR`  dans le dossier partagé où sera enregistré le fichier à exécuter. Grâce au `-XXXXXX` une suite de caractères alphanumériques aléatoire sera générée, ce faisant chaque job aura son propre dossier pour ne pas qu'il y ait de conflit. Le fichier `$SRC` est copié dans ce nouveau répertoire, qui est donc accessible pour les RPi0 (voir la configuration NFS dans la documentation d'installation). On récupère ensuite le nom du fichier dans `$NAME` sans son chemin complet.
