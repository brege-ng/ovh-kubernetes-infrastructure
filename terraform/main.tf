data "ovh_me" "current" {}

locals {
  ovh_subsidiary = coalesce(
    var.ovh_subsidiary_override,
    data.ovh_me.current.ovh_subsidiary
  )
}

resource "ovh_vps" "node" {
  for_each = var.vps_nodes

  display_name         = each.key
  ovh_subsidiary       = local.ovh_subsidiary
  image_id             = var.vps_image_id
  public_ssh_key       = var.ssh_public_key
  do_not_send_password = true

  plan = [
    {
      duration     = var.subscription_duration
      plan_code    = var.vps_plan_code
      pricing_mode = var.pricing_mode

      configuration = [
        {
          label = "vps_datacenter"
          value = var.vps_datacenter
        },
        {
          label = "vps_os"
          value = var.vps_os
        }
      ]
    }
  ]
}
