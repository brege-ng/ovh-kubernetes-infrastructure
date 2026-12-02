# Ajouter des VPS au cluster Kubernetes

Ce guide explique comment passer de **4 VPS à 5, 6 ou davantage** en conservant le control plane et les workers déjà en place.

> Périmètre : VPS OVH Classic, Ubuntu 24.04, Terraform pour provisionner, Ansible pour configurer et kubeadm/Kubernetes pour joindre les nœuds. Le cluster actuel possède un seul control plane : il n'est donc pas hautement disponible.

## 1. Comprendre le processus

Pour ajouter un worker, il faut réaliser ces opérations dans l'ordre :

1. Déclarer le nouveau VPS dans Terraform.
2. Créer le VPS avec Terraform.
3. Récupérer son adresse IP et l'ajouter à l'inventaire Ansible.
4. Préparer le VPS avec Ansible.
5. Joindre le nouveau VPS au cluster avec kubeadm via Ansible.
6. Vérifier que le nœud est `Ready`.

Le control plane existant n'est pas réinitialisé. Les workers déjà présents ne sont pas recréés.

## 2. Déclarer le nouveau VPS dans Terraform

Ouvrir `terraform/terraform.tfvars` (fichier local non versionné) et ajouter le nouveau nœud à la map `vps_nodes`.

Exemple : ajout de `k8s-worker-04` et `k8s-worker-05`.

```hcl
vps_nodes = {
  "k8s-cp-01"     = { role = "control-plane" }
  "k8s-worker-01" = { role = "worker" }
  "k8s-worker-02" = { role = "worker" }
  "k8s-worker-03" = { role = "worker" }
  "k8s-worker-04" = { role = "worker" }
  "k8s-worker-05" = { role = "worker" }
}
```

### Adapter la validation Terraform

Dans `terraform/variables.tf`, la configuration initiale contient une validation qui impose exactement quatre VPS :

```hcl
validation {
  condition     = length(var.vps_nodes) == 4
  error_message = "Cette configuration attend exactement quatre VPS."
}
```

Cette validation doit être supprimée pour autoriser un nombre variable de VPS. Supprimer uniquement ce bloc `validation` de la variable `vps_nodes`. Conserver le type de la variable et les autres paramètres.

La map `vps_nodes` est utilisée par Terraform avec `for_each` : les noms des nœuds servent d'identifiants stables. **Ne renomme pas les clés des VPS existants** sans prévoir un déplacement d'état Terraform, car un renommage peut être interprété comme la suppression d'une ressource et la création d'une autre.

## 3. Vérifier puis créer les VPS

Depuis le dossier `terraform/` :

```bash
terraform fmt -check
terraform validate
terraform plan
```

Lis attentivement le plan : il doit annoncer la création des nouveaux VPS et ne doit pas prévoir la destruction ou le remplacement des VPS existants.

Si le plan est correct :

```bash
terraform apply
```

Confirme l'application après avoir vérifié les ressources et les coûts affichés par OVH/Terraform.

> Ne lance pas `terraform destroy` pour ajouter des machines. Ne modifie pas ou ne supprime pas le fichier d'état Terraform : il permet à Terraform de suivre les VPS déjà créés.

## 4. Ajouter les IP dans l'inventaire Ansible

Après la création, récupère les adresses IP publiques dans l'espace client OVH.

Dans `ansible/inventory/hosts.yml`, ajoute les nouveaux hôtes au groupe `workers` :

```yaml
workers:
  hosts:
    k8s-worker-01:
      ansible_host: IP_DU_WORKER_01
    k8s-worker-02:
      ansible_host: IP_DU_WORKER_02
    k8s-worker-03:
      ansible_host: IP_DU_WORKER_03
    k8s-worker-04:
      ansible_host: IP_DU_WORKER_04
    k8s-worker-05:
      ansible_host: IP_DU_WORKER_05
```

Conserve les autres sections de l'inventaire, notamment `all.vars` et `control_plane`. Remplace les valeurs d'exemple par les vraies IP.

Vérifie que les nouveaux VPS sont accessibles en SSH et que la clé privée configurée dans l'inventaire correspond à la clé publique installée sur les VPS :

```bash
ansible workers -i inventory/hosts.yml -m ping
```

## 5. Préparer les nouveaux VPS

Le playbook `site.yml` cible le groupe `kubernetes`, qui contient le control plane et tous les workers. Il est idempotent : il peut être relancé pour appliquer la configuration aux nouveaux hôtes et vérifier la configuration des hôtes existants.

Depuis le dossier `ansible/` :

```bash
ansible-playbook -i inventory/hosts.yml playbooks/site.yml --limit k8s-worker-04,k8s-worker-05
```

Le paramètre `--limit` limite cette exécution aux deux nouveaux workers. Les rôles préparent notamment le système, installent/configurent containerd et installent les composants Kubernetes nécessaires.

## 6. Joindre les nouveaux workers au cluster

Exécute ensuite :

```bash
ansible-playbook -i inventory/hosts.yml playbooks/kubernetes-join.yml --limit k8s-worker-04,k8s-worker-05
```

Le playbook récupère une commande de jonction temporaire depuis le control plane, puis l'exécute sur les workers ciblés. Il ne réinitialise pas le control plane.

Le playbook utilise un token kubeadm temporaire. Comme pour toute opération de cluster, protège les accès SSH et l'accès à l'API Kubernetes. N'expose pas les ports internes du cluster à Internet.

## 7. Vérifier le résultat

Depuis le control plane, ou depuis une machine disposant d'un kubeconfig autorisé :

```bash
kubectl get nodes -o wide
```

Les nouveaux workers doivent apparaître avec le statut `Ready`.

Si un worker n'apparaît pas ou reste `NotReady`, vérifie notamment :
- la connectivité réseau entre le worker et l'API Kubernetes ;
- les règles de pare-feu OVH et Ubuntu nécessaires à Kubernetes et au CNI ;
- l'état de containerd et de kubelet sur le worker ;
- les événements du nœud avec `kubectl describe node NOM_DU_NOEUD`.

## 8. Bonnes pratiques et limites

- **Toujours lire `terraform plan`** avant `terraform apply`. Vérifie que les machines existantes ne sont ni détruites ni remplacées.
- Garde les clés privées, `terraform.tfvars`, le state Terraform et l'inventaire réel hors du dépôt Git.
- Utilise des noms uniques et stables pour les VPS.
- Vérifie la capacité CPU/RAM, le réseau et les limites de ton offre OVH avant d'ajouter des workers.
- Configure les règles réseau pour autoriser uniquement les communications nécessaires entre les nœuds. L'API Kubernetes ne doit pas être ouverte sans restriction.
- Le playbook de jonction cible le groupe `workers`. Utilise `--limit` pour ne joindre que les nouveaux workers lors d'une extension.
- Cette procédure ajoute des workers **à la demande**. Elle ne détecte pas automatiquement une panne et ne commande pas automatiquement de nouveaux VPS.
- Avec un seul control plane, une panne de celui-ci affecte la gestion du cluster. Ajouter des workers ne rend pas le control plane hautement disponible.

## Récapitulatif des commandes

```bash
# 1. Depuis terraform/
terraform fmt -check
terraform validate
terraform plan
terraform apply

# 2. Depuis ansible/
ansible workers -i inventory/hosts.yml -m ping

ansible-playbook -i inventory/hosts.yml playbooks/site.yml \
  --limit k8s-worker-04,k8s-worker-05

ansible-playbook -i inventory/hosts.yml playbooks/kubernetes-join.yml \
  --limit k8s-worker-04,k8s-worker-05

# 3. Vérifier dans Kubernetes
kubectl get nodes -o wide
```
