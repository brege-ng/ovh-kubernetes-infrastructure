output "vps_service_names" {
  description = "Identifiants des services VPS chez OVH."
  value = {
    for name, node in ovh_vps.node : name => node.name
  }
}

output "vps_roles" {
  description = "Rôles prévus pour les nœuds."
  value = {
    for name, config in var.vps_nodes : name => config.role
  }
}
