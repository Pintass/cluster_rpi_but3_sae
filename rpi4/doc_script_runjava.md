# Explication du script *runjava.sh*

Le présent document a pour objectif d'expliquer le script *runjava.sh* ligne par ligne. Ce script est utilisé pour lancer des jobs d'exécution de code Java.

## Script :

```bash
#!/bin/bash
usage() {
  cat >&2 <<'EOF'
Usage : runjava [options srun] -- CIBLE [classe.principale] [args...]
  runjava -N1 --mem=300M -t 10 -- Main.java [args...]
  runjava -- app.jar --input data.txt
  runjava -t 5 -- src monapp.Main [args...]
EOF
  exit 1
}
set -e
OPTS=()
while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do OPTS+=("$1"); shift; done
shift
SRC="$1"; shift
[ -f "$SRC" ] || { echo "Fichier introuvable : $SRC" >&2; exit 1; }

[ ${#OPTS[@]} -eq 0 ] && OPTS=(-N1 -n1 --mem=300M -t 10)

JVM_OPTS="-Xmx256m -Xms32m -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1"
JOBDIR=$(mktemp -d /shared/jobs/"$USER"-XXXXXX)
trap 'rm -rf "$JOBDIR"' EXIT
if [ -d "$SRC" ]; then
  # --- Projet multi-fichiers avec packages ---
  MAIN="$1"
  [ -n "$MAIN" ] || { echo "Précisez la classe principale (ex : monapp.Main)" >&2; usage; }
  shift

  mkdir -p "$JOBDIR/classes"
  find "$SRC" -name '*.java' > "$JOBDIR/sources.txt"
  [ -s "$JOBDIR/sources.txt" ] || { echo "Aucun .java dans $SRC" >&2; exit 1; }

  javac --release 17 -d "$JOBDIR/classes" @"$JOBDIR/sources.txt"
  srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR/classes" "$MAIN"
else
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
fi
```

## Explications :

```bash
usage() {
  cat >&2 <<'EOF'
Usage : runjava [options srun] -- CIBLE [classe.principale] [args...]
  runjava -N1 --mem=300M -t 10 -- Main.java [args...]
  runjava -- app.jar --input data.txt
  runjava -t 5 -- src monapp.Main [args...]
EOF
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

Récupère le nom de fichier ou du dossier passé en argument dans la variable `$SRC`.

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

Crée un dossier temporaire `$JOBDIR`  dans le dossier partagé où sera enregistré le fichier à exécuter. Grâce au `-XXXXXX` une suite de caractères alphanumériques aléatoire sera générée, ce faisant chaque job aura son propre dossier pour ne pas qu'il y ait de conflit. Ce dossier sera supprimé une fois le job fini avec `trap`.

```bash
if [ -d "$SRC" ]; then
  # --- Projet multi-fichiers avec packages ---
  MAIN="$1"
  [ -n "$MAIN" ] || { echo "Précisez la classe principale (ex : monapp.Main)" >&2; usage; }
  shift

  mkdir -p "$JOBDIR/classes"
  find "$SRC" -name '*.java' > "$JOBDIR/sources.txt"
  [ -s "$JOBDIR/sources.txt" ] || { echo "Aucun .java dans $SRC" >&2; exit 1; }

  javac --release 17 -d "$JOBDIR/classes" @"$JOBDIR/sources.txt"
  srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR/classes" "$MAIN"
```

Cas où on donne tout un package à exécuter. La classe Main est récupérée par dans la variable `$MAIN`. Tous les chemins des fichiers java sont ensuite copiés dans un fichier texte dans le dossier partagé, puis il vérifie que le fichier n'est pas vide et qu'il y a bien des classes à compiler.  
`javac` compile les fichiers .java qu'il trouve dans le fichier `sources.txt` et les place dans le dossier `classes` dans le dossier partagé.  
Le job est ensuite lanc" par `srun` avec les options de `srun`, les options de la JVM, les classes à exécuter et la classe Main.


```bash
else
 cp "$SRC" "$JOBDIR/"
 NAME=$(basename "$SRC")
 case "$NAME" in
   *.java)
     javac --release 17 -d "$JOBDIR" "$JOBDIR/$NAME"
     srun "${OPTS[@]}" java $JVM_OPTS -cp "$JOBDIR" "${NAME%.java}" "$@" ;;
```
Cas où on donne un fichier .java à exécuter.  
Le fichier `$SRC` est copié dans le répertoire partagé, qui est donc accessible pour les RPi0 (voir la configuration NFS dans la documentation d'installation). On récupère ensuite le nom du fichier dans `$NAME` sans son chemin complet. Le fichier est ensuite compilé, puis envoyé dans le job, de manière similaire au cas précédent.  

```bash
   *.jar)
     srun "${OPTS[@]}" java $JVM_OPTS -jar "$JOBDIR/$NAME" "$@" ;;
```

Cas où on donne un fichier .jar à exécuter.  
Le fichier est déjà compilé, il ne reste qu'à lancer le job comme dans les cas précédents.

```bash
   *)
     echo "Extension non supportée (.java ou .jar)" >&2; exit 1 ;;
 esac
fi
```
Cas où l'extension ne correspond ni à .java, ni à .jar.  
On retourne un message d'erreur.

