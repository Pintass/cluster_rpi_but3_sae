# Installation de Slurm

Slurm est un système open source proposant des outils de gestion des ressources d'un cluster et d'ordonnancement de tâches.

## Installation d’un outil d’authentification : Munge

Afin de pouvoir s’authentifier aux différents RPI, Slurm a besoin d’un outil d’authentification, nous choisissons Munge car il est recommandé par la documentation de Slurm.

Pour cela, nous avons besoin de créer un utilisateur propre à Munge sur chaque RPI. Cela nous permet de mieux contrôler les droits d’accès et d'exécutions et donc de nous préserver de potentielles failles de sécurité.

Cette utilisateur nommé “munge” aura le moins de droit possible et pourra donc se connecter automatiquement sans logins.

```console
groupe3@master:~ $ sudo useradd -r -s /usr/sbin/nologin munge
groupe3@master:~ $ groups munge
munge : munge
```

*Figure 1 : Création de l'utilisateur munge sans login*

Dans cette commande, `-r` permet de créer un utilisateur sans accès au terminal et sans répertoire personnel. Afin de bloquer l’utilisation du terminal pour cet utilisateur, nous définissons comme interpréteur par défaut `nologin` avec `-s`.

Munge ne se connecte pas via login mais par son UID et GID, il est donc crucial de configurer le même UID et GID pour chaque RPI, dans ce cas, notre UID et GID sera 992. Qui est notre UID proposé par défaut lors de la création. On spécifie le même UID et GID par soucis de facilité.

```console
groupe3@master:~ $ cat /etc/group | grep munge
munge:x:992:
groupe3@master:~ $ sudo usermod -u 992 munge
```

*Figure 2 : Ajustement du UID et du GID de l'utilisateur munge*

On a repris l’ID du groupe pour mettre le même UID à munge (`-u` change l’UID).

Ensuite, on effectue ces commandes sur l’ensemble des RPI0.

Maintenant que tout est configuré, nous installons Munge sur chaque machine.

```console
groupe3@master:/usr/sbin $ sudo apt install munge libmunge-dev
```

*Figure 3 : Commande d'installation de munge*

Puis nous vérifions que le service est bien actif avec `sudo systemctl status munge`.

Nous envoyons la clé de notre RPI principale aux RPI0 de façon à ce qu’ils possèdent chacun la même clef :

```console
groupe3@master:/usr/sbin $ sudo scp /etc/munge/munge.key pi@172.19.181.2:~/
```

et sur chacun des RPI 0 :

```bash
mv munge.key /etc/munge
```

Pour chaque clef, on configure son propriétaire à munge `sudo chown munge:munge /etc/munge/munge.key`. Puis, on accorde les droits d’écriture et de lecture à munge avec `sudo chmod 0600 /etc/munge/munge.key`. Enfin on redémarre le service (`sudo systemctl restart munge`).

Puis on test :

```console
groupe3@master:/usr/sbin $ munge -n | ssh pi@172.19.181.1 unmunge
STATUS:           Success (0)
ENCODE_HOST:      p1 (127.0.1.1)
ENCODE_TIME:      2026-12-16 15:55:54 +0100 (1797432954)
DECODE_TIME:      2026-12-16 15:55:59 +0100 (1797432959)
TTL:              300
CIPHER:           aes128 (4)
MAC:              sha256 (5)
ZIP:              none (0)
UID:              p1 (1000)
GID:              p1 (1000)
LENGTH:           0
```

*Figure 4 : Test de connexion Munge via ssh à la première RPI 0*

## Configuration de la prise en compte des fichiers Python

## Annexes

- Documentation de Slurm : <https://slurm.schedmd.com/quickstart_admin.html#overview>
- Installation et configuration de Munge : <https://github.com/dun/munge/wiki/Installation-Guide>
