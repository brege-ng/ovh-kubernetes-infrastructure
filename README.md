# OVH Kubernetes Infrastructure

Projet IaC pour 4 VPS OVHcloud Classic sous Ubuntu 24.04 LTS.

## Architecture

- VPS 1 : k8s-cp-01 — Kubernetes control plane
- VPS 2 : k8s-worker-01 — worker
- VPS 3 : k8s-worker-02 — worker
- VPS 4 : k8s-worker-03 — worker

Le control plane unique est un point de défaillance. Pour une haute disponibilité du control plane, il faudra trois control planes et un endpoint API stable (load balancer).

## Responsabilités

1. Terraform provisionne les 4 VPS chez OVH.
2. Ansible configure Ubuntu, le réseau, containerd, kubelet, kubeadm et kubectl.
3. Ansible initialise Kubernetes avec kubeadm, installe Flannel et joint les workers.

## Prérequis

- Compte OVHcloud avec moyen de paiement par défaut et autorisation de commande de VPS.
- Terraform >= 1.9, Ansible Core, collections ansible.posix et community.general.
- Clé SSH : seule la clé publique est fournie à Terraform. La clé privée reste sur ton poste.
- Plan VPS, datacenter et image Ubuntu 24.04 valides dans le catalogue OVH.

## 1. Terraform

Définis les identifiants OVH dans l'environnement du terminal, jamais dans les fichiers du dépôt :

    export OVH_ENDPOINT="ovh-eu"
    export OVH_APPLICATION_KEY="..."
    export OVH_APPLICATION_SECRET="..."
    export OVH_CONSUMER_KEY="..."

Puis :

    cd terraform
    cp terraform.tfvars.example terraform.tfvars
    # Renseigner le plan, le datacenter, l'image UUID et la clé SSH publique.
    terraform init
    terraform fmt -recursive
    terraform validate
    terraform plan -out=tfplan
    # Vérifier attentivement le plan et les coûts récurrents.
    terraform apply tfplan

La ressource OVH VPS suit un workflow de commande. Un moyen de paiement par défaut est requis. La suppression d'une ressource gérée déclenche la procédure de résiliation OVH : ne jamais lancer destroy sans vérification.

## 2. Ansible

Récupère les IP publiques depuis l'espace client OVH, puis complète l'inventaire :

    cp ansible/inventory/hosts.yml.example ansible/inventory/hosts.yml
    # Remplacer les IP et adapter l'utilisateur SSH / chemin de clé.
    ansible-galaxy collection install -r ansible/requirements.yml
    ansible-inventory --graph
    ansible all -m ping
    ansible-playbook playbooks/site.yml --syntax-check
    ansible-playbook playbooks/site.yml --check --diff
    ansible-playbook playbooks/site.yml

Lance les commandes Ansible depuis le dossier ansible.

## 3. Kubernetes

Après vérification des quatre nœuds et des règles réseau :

    ansible-playbook playbooks/kubernetes-init.yml
    ansible-playbook playbooks/kubernetes-join.yml

Le playbook init ne s'exécute que sur le control plane et utilise un marqueur pour éviter une réinitialisation accidentelle. Le playbook join ne rejoint que les workers qui ne sont pas déjà configurés.

## Sécurité et exploitation

- Ne jamais committer terraform.tfvars, les états/plans Terraform, les inventaires réels, les clés privées, kubeconfig ou tokens kubeadm.
- L'état Terraform contient des informations d'infrastructure. Pour un usage en équipe, configure un backend distant chiffré et verrouillé avant le premier apply.
- Restreindre SSH et l'API Kubernetes aux IP d'administration et aux nœuds nécessaires.
- Ne pas exposer etcd sur Internet.
- Sauvegarder etcd et tester la restauration.
- Kubernetes ne crée pas automatiquement un nouveau VPS OVH lorsqu'un worker tombe. Le remplacement automatique nécessite une orchestration supplémentaire, volontairement hors périmètre de cette première version.
