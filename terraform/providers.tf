provider "ovh" {
  endpoint = var.ovh_endpoint
  # Les identifiants sont lus depuis les variables d'environnement OVH_*.
}
