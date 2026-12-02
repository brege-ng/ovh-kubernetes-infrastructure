variable "ovh_endpoint" {
  description = "Endpoint OVHcloud : ovh-eu, ovh-ca ou ovh-us."
  type        = string
  default     = "ovh-eu"
}

variable "vps_plan_code" {
  description = "Code exact d'une offre VPS Classic disponible."
  type        = string
}

variable "vps_datacenter" {
  description = "Code du datacenter compatible avec l'offre choisie."
  type        = string
}

variable "vps_os" {
  description = "Libellé OS accepté par le catalogue OVH."
  type        = string
  default     = "Ubuntu 24.04"
}

variable "vps_image_id" {
  description = "UUID de l'image Ubuntu 24.04. Requis avec public_ssh_key à la commande."
  type        = string
}

variable "ssh_public_key" {
  description = "Contenu de la clé SSH publique, jamais la clé privée."
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256) ", var.ssh_public_key))
    error_message = "Fournir une clé publique SSH supportée."
  }
}

variable "subscription_duration" {
  description = "Durée de souscription OVH, par exemple P1M ou P1Y."
  type        = string
  default     = "P1M"
}

variable "pricing_mode" {
  description = "Mode tarifaire correspondant à l'offre et à la durée."
  type        = string
  default     = "default"
}

variable "ovh_subsidiary_override" {
  description = "Filiale de facturation OVH facultative. Null utilise celle du compte."
  type        = string
  default     = null
}

variable "vps_nodes" {
  description = "Les quatre VPS et leur rôle Kubernetes."
  type = map(object({
    role = string
  }))

  default = {
    "k8s-cp-01"     = { role = "control-plane" }
    "k8s-worker-01" = { role = "worker" }
    "k8s-worker-02" = { role = "worker" }
    "k8s-worker-03" = { role = "worker" }
  }

  validation {
    condition     = length(var.vps_nodes) == 4
    error_message = "Cette configuration attend exactement quatre VPS."
  }
}
