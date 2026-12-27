# Installation d'un outil d'authentification : Munge
 
Afin de sécuriser et d'authentifier les communications entre les différents composants de Slurm, nous avons besoin d'un outil d'authentification. Nous choisissons **Munge**, car il est recommandé dans la documentation de Slurm.
 
Munge repose sur l'utilisation d'une **clé secrète commune** à l'ensemble des Raspberry Pi du cluster, permettant de générer et de vérifier les informations d'authentification.
 
## Création de l'utilisateur munge
 
Pour cela, nous créons un utilisateur propre à Munge sur chaque Raspberry Pi. Cela nous permet de mieux contrôler les droits d'accès et d'exécution du service, afin de limiter les risques liés à d'éventuelles failles de sécurité.
 
Cet utilisateur, nommé `munge`, est un compte système disposant uniquement des droits nécessaires au fonctionnement du service. Il ne permet pas d'ouvrir une session interactive, ce qui respecte le principe du moindre privilège.
 
```bash
sudo useradd -r -s /usr/sbin/nologin munge
```
 
*Figure 1 : Création de l'utilisateur munge sans login*
 
Dans cette commande :
 
- l'option `-r` permet de créer un compte système, qui ne dispose pas par défaut d'un répertoire personnel créé automatiquement ;
- l'option `-s` définit l'interpréteur de commandes sur `/usr/sbin/nologin`, afin d'empêcher l'ouverture d'une session interactive avec cet utilisateur.
 
## Harmonisation de l'UID et du GID
 
Munge utilise les identifiants Unix (UID et GID) dans son mécanisme d'authentification.
 
Afin d'harmoniser la configuration de notre cluster, nous choisissons d'attribuer le même UID et le même GID au compte système Munge sur l'ensemble des Raspberry Pi.
 
Dans notre cas, nous retenons la valeur **992**, correspondant à l'identifiant initialement attribué au groupe Munge. Nous utilisons cette même valeur pour l'UID par souci de simplicité.
 
```bash
getent group munge
sudo usermod -u 992 munge
id munge
```
 
*Figure 2 : Ajustement de l'UID et du GID de l'utilisateur munge*
 
On a repris l'ID du groupe pour mettre le même UID à `munge` (`-u` change l'UID).
 
Ensuite, on effectue ces commandes sur l'ensemble des RPi 0.
 
## Installation de Munge
 
Maintenant que tout est configuré, nous installons Munge sur chaque machine.
 
```bash
sudo apt install munge
```
 
*Figure 3 : Commande d'installation de Munge*
 
Puis nous vérifions que le service est bien actif :
 
```bash
sudo systemctl status munge
```
 
## Distribution de la clé
 
Nous envoyons la clé de notre RPi principal aux RPi 0, de façon à ce qu'ils possèdent chacun la même clé.
 
Sur le RPi principal :
 
```bash
groupe3@master:/usr/sbin $ sudo scp /etc/munge/munge.key pi@172.19.181.2:~/
```
 
Puis, sur chacun des RPi 0 :
 
```bash
sudo mv ~/munge.key /etc/munge/
```
 
Pour chaque clé, on définit `munge` comme propriétaire, puis on accorde les droits de lecture et d'écriture à `munge` uniquement. Enfin, on redémarre le service :
 
```bash
sudo chown munge:munge /etc/munge/munge.key
sudo chmod 0600 /etc/munge/munge.key
sudo systemctl restart munge
```
 
## Test
 
Puis on teste :
 
```bash
munge -n | ssh pi@172.19.181.2 unmunge
```
 
*Figure 4 : Commande de test d'authentification, doit renvoyer STATUS: Success (0)*
 
## Configuration de la prise en compte des fichiers Python
 
## Conclusion
 
L'installation et la configuration de Munge permettent de mettre en place un mécanisme d'authentification commun aux différentes machines de notre cluster.
 
La distribution d'une clé secrète commune, la configuration des droits d'accès et la synchronisation des horloges permettent d'assurer le bon fonctionnement de ce mécanisme.
 
Cette installation constitue un prérequis à la mise en place de Slurm. L'installation et la configuration de ce dernier sont détaillées dans la documentation disponible sur le dépôt GitHub de notre projet.
 
## Annexes
 
- [Documentation de Slurm](https://slurm.schedmd.com/quickstart_admin.html#overview)
- [Installation et configuration de Munge](https://github.com/dun/munge/wiki/Installation-Guide)
 