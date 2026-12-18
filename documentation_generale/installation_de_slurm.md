# Etapes suivies pour l'installation de SLURM

### Basé sur ce tuto en partie : https://dev.to/andypiper/building-a-compact-pi-cluster-1pia 

Il faut enregistrer dans /etc/hosts les différents hats, pour se connecter plus facilement avec slurm aux différents hats. Mais aussi si un jour l'ip d'un des hats change, alors on a une config pour changer l'ip partout : 
```bash
sudo tee -a /etc/hosts << 'EOF'
172.19.181.1 p1
172.19.181.2 p2
172.19.181.4 p4
EOF
```
Pareil pour chaque hat, il faut pouvoir distinguer qui est master, alors on l'ajoute au /etc/hosts de chaque hat (p2 ne fonctionne pas en ssh actuellement alors on teste sur p1 et p4): 
```bash
for n in p1 p4; do
  ssh -t pi@$n "grep -q ' master' /etc/hosts || printf '172.19.181.254 master\n172.19.181.1 p1\n172.19.181.2 p2\n172.19.181.4 p4\n' | sudo tee -a /etc/hosts"
done
```


On doit savoir combien de coeurs ont chaque hat : 
```bash
for n in p1 p2 p4; do ssh pi@$n /usr/sbin/slurmd -C | head -1; done
```
On en obtient 1 pour chaque hat : on s'y attendait, ils sont monocoeurs.
Concernant la frontale (rpi4), on en a 4 en tout.
Il faut configurer sur la frontale slurm, voici un extrait de certains paramètres, afin de mieux les comprendre.

 ```python
ClusterName=clustersae
SlurmctldHost=master # host de slurm, là où on a installé slurmctld
SlurmUser=slurm # user par défaut de slurm

ProctrackType=proctrack/linuxproc #Comment slurm gère les jobs, ici ils sont par lien de parenté
TaskPlugin=task/none
ReturnToService=2 # les noeuds se remettent en service direct. (Principe de transparence)

SchedulerType=sched/backfill # politique de file d'attente, le backfill laisse passer en avance les petits jobs qui ne retardent pas les autres.
SelectType=select/cons_tres 
SelectTypeParameters=CR_Core # permet de dire que l'untié de réservation est le coeur, pas le noeud.

SlurmctldPidFile=/run/slurmctld.pid
SlurmdPidFile=/run/slurmd.pid
SlurmdSpoolDir=/var/lib/slurm/slurmd
StateSaveLocation=/var/lib/slurm/slurmctld
SlurmctldLogFile=/var/log/slurm/slurmctld.log
SlurmdLogFile=/var/log/slurm/slurmd.log

 # on déclare d'abord les noeuds
NodeName=master CPUs=2 State=UNKNOWN # on laisse encore 1 coeur pour munge/slurm et un autre reste libre par sécurité.
NodeName=p1 CPUs=1 # Les RPI0 sont des devices monocoeurs.
NodeName=p2 CPUs=1
NodeName=p4 CPUs=1
# Puis plusieurs partitions
PartitionName=jobs_longs Nodes=master,p1,p2,p4 Default=NO MaxTime=INFINITE State=UP
PartitionName=jobs_courts Nodes=master,p1,p2,p4 Default=YES MaxTime=10 State=UP
EOF
# MaxTime == temps max par job
# la config vient du site : https://slurm.schedmd.com/configurator.easy.html 
 ```

Puis on copie la configuration dans les hats (Pi0)
```bash
cp /etc/slurm/slurm.conf /tmp/slurm.conf
for n in p1 p2 p4; do
  scp /tmp/slurm.conf pi@$n:/tmp/
  ssh -t pi@$n "sudo install -m 644 /tmp/slurm.conf /etc/slurm/slurm.conf && sudo systemctl enable slurmd && sudo systemctl restart slurmd"
done
sudo systemctl enable slurmctld slurmd
sudo systemctl restart slurmctld
sudo systemctl restart slurmd
```
Puis on vérifie les partitions avec `sinfo`

# Comment tester slurm (partie4 du tuto) ?

```bash
srun --nodes=4 hostname                    # doit afficher master, p1, p2, p4
srun -p jobs_courts --time=15 hostname     # doit être refusé (au-delà de 10 min)
srun -p jobs_longs --time=15 hostname      # doit passer
```



