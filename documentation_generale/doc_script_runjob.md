# Explication du script *runjob.sh*

Le présent document a pour objectif d'expliquer le script *runjob.sh* ligne par ligne. Ce script est utilisé pour lancer des jobs d'exécution de code Java ou Python.

## Script :

```bash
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
```

## Explications :

```bash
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
```

Décrit l'usage de la commande, avec des exemples.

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

Récupère le nom du fichier ou du dossier passé en argument dans la variable `$SRC`.

```bash
[ -f "$SRC" ] || { echo "Fichier introuvable : $SRC" >&2; exit 1; }
```

Teste que le fichier existe bien, sinon le script s'arrête.

```bash
[ ${#OPTS[@]} -eq 0 ] && OPTS=(-N1 -n1 --mem=300M -t 10)
```
S'il n'y a aucun argument donné pour `srun`, alors on donne des arguments par défaut.

```bash
JVM_OPTS="-Xmx256m -Xms32m -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1"
```

Les options pour l'exécution de la JVM :

- `-Xmx256m` : Tas maximal de 256 Mo

- `-Xms32m` : Tas initial de 32 Mo

- `-Xss512k` : Pile de 512 Ko pour chaque thread

- `-XX:+UseSerialGC` : le garbage collector

- `-XX:TieredStopAtLevel=1` : Le compilateur JIT, qui fait une compilation rapide

```bash
JOBDIR=$(mktemp -d /shared/jobs/"$USER"-XXXXXX)
trap 'rm -rf "$JOBDIR"' EXIT
```

Crée un dossier temporaire `$JOBDIR` dans le dossier partagé où sera enregistré le fichier à exécuter. Grâce au `-XXXXXX` une suite de caractères alphanumériques aléatoires sera générée, ce faisant, chaque job aura son propre dossier pour qu'il n'y ait pas de conflit. Ce dossier sera supprimé une fois le job fini avec `trap`.

```bash
if [ -d "$SRC" ]; then
  # Ensemble de fichiers contenu dans un dossier
  MAIN="$1"
  [ -n "$MAIN" ] || { echo "Précisez la classe principale (ex : monapp.Main)" >&2; usage; }
  shift
```

Cas où l'on donne tout un package à exécuter.
La classe Main est récupérée par dans la variable `$MAIN`. Puis, on regarde l'extension du fichier pour déterminer si ce sont des fichiers Python ou autre. 

```bash
  case $MAIN in 
    *.py)
      # Si les fichiers sont en Python
      cp -r "$SRC" "$JOBDIR/projet"
      [ -f "$JOBDIR/projet/$MAIN" ] || { echo "Fichier principal introuvable : $SRC/$MAIN" >&2; exit 1; }
      srun "${OPTS[@]}" python3 -u "$JOBDIR/projet/$MAIN" "$@" ;;
```

Cas où les fichiers contenus dans le package sont en Python.
Tous les fichiers Python sont ensuite copiés dans le repertoire du cluster, puis on vérifie que le fichier principal n'est pas absent. 
Le job est ensuite lancé par `srun`. On passe dans cette commande les options srun `${OPTS[@]}`. Puis, on passe directement par l'interpréteur python3, ce qui fait que notre code est interprété et exécuté dans notre cluster. L'argument `-u` permet d'afficher progressivement les résultats du script. Enfin, on spécifie le fichier Python main en lui faisant passer les arguments Python.

```bash
    *)
      mkdir -p "$JOBDIR/classes"
      find "$SRC" -name '*.java' > "$JOBDIR/sources.txt"
      [ -s "$JOBDIR/sources.txt" ] || { echo "Aucun .java dans $SRC" >&2; exit 1; }

      javac --release 17 -d "$JOBDIR/classes" @"$JOBDIR/sources.txt"
      srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR/classes" "$MAIN"
  esac
```
  Cas où les fichiers sont en Java.
  Tous les chemins des fichiers Java sont ensuite copiés dans un fichier texte dans le dossier partagé, puis on vérifie que le fichier n'est pas vide et qu'il y a bien des classes à compiler.  
  `javac` compile les fichiers .java qu'il trouve dans le fichier `sources.txt` et les place dans le dossier `classes` dans le dossier partagé.  
  Le job est ensuite lancé par `srun` avec les options de `srun`, les options de la JVM, les classes à exécuter et la classe Main.


```bash
else
  cp "$SRC" "$JOBDIR/"
  NAME=$(basename "$SRC")
  case "$NAME" in
```

Cas où l'on donne un fichier unique.
On copit le fichier au sein du répertoire utilisé par le cluster.
Ensuite, on récupère le nom du fichier.
Puis on vérifie son extension.

```bash
    *.java)
      javac --release 17 -d "$JOBDIR" "$JOBDIR/$NAME"
      srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR" "${NAME%.java}" "$@" ;;
```

Cas où on donne un fichier .java à exécuter.  
Le fichier est compilé, puis envoyé dans le job, de manière similaire au cas précédent.

```bash
    *.jar)
      srun "${OPTS[@]}" java $JVM_OPTS -jar "$JOBDIR/$NAME" "$@" ;;
```

Cas où on donne un fichier .jar à exécuter.  
Le fichier est déjà compilé, il ne reste qu'à lancer le job comme dans les cas précédents.

```bash
    *.py)
      srun "${OPTS[@]}" python3 -u "$JOBDIR/$NAME" "$@" ;;
```

Cas où on donne un fichier .py à exécuter.
Le fichier est directement interprété et lancé.

```bash
    *)
      echo "Extension non supportée (.java, .jar ou .py)" >&2; exit 1 ;;
```

Cas où le type de fichier n'est pas reconnu.
On renvoie un message d'erreur.

