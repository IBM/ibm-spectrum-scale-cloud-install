locals {
  # Cluster type helpers
  compute_or_combined    = contains(["Compute-only", "Combined-compute-storage"], var.cluster_type) && var.total_compute_cluster_instances > 0
  storage_or_combined    = contains(["Storage-only", "Combined-compute-storage"], var.cluster_type) && var.total_storage_cluster_instances > 0
  storage_and_protocol   = contains(["Storage-only", "Combined-compute-storage"], var.cluster_type) && var.total_protocol_instances > 0
  ces_same_account       = local.storage_and_protocol && var.ces_network_mode == "same_account"
  storage_and_gateway    = contains(["Storage-only", "Combined-compute-storage"], var.cluster_type) && var.total_gateway_instances > 0
  create_placement_group = length(var.vpc_availability_zones) == 1 && var.enable_placement_group

  # Internode scale firewall ports
  tcp_port_scale_cluster = ["22", "1191", "47080", "4444", "4739", "9080", "9081", "80", "443", "50052"]
  udp_port_scale_cluster = ["47443", "4739"]

  # GPFS ephemeral RPC port range used for internode daemon traffic
  gpfs_ephemeral_port_range = {
    port_min = 60000
    port_max = 61000
  }

  # Internode protocol ports (CTDB traffic)
  protocol_traffic_ports = [4379]

  # NFS ports (TCP/UDP): nfsd, rpcbind, statd/mountd/rquotad/nlm
  nfs_port_ranges = [[2049, 2049], [111, 111], [32765, 32769]]

  # Subnet/zone selection helpers - get first two or all if less than two
  first_two_zones           = length(var.vpc_availability_zones) > 1 ? slice(var.vpc_availability_zones, 0, 2) : var.vpc_availability_zones
  first_two_storage_subnets = length(var.vpc_storage_cluster_private_subnets) > 1 ? slice(var.vpc_storage_cluster_private_subnets, 0, 2) : var.vpc_storage_cluster_private_subnets

  # Protocol subnets for the CES NICs
  protocol_subnets_to_use = length(var.vpc_protocol_cluster_private_subnets) > 1 ? slice(var.vpc_protocol_cluster_private_subnets, 0, 2) : var.vpc_protocol_cluster_private_subnets

  # Compute vm name list
  compute_vm_names = local.compute_or_combined ? [
    for i in range(var.total_compute_cluster_instances) : format("%s-compute-%s", var.resource_prefix, i + 1)
  ] : []

  # Storage vm name list
  storage_vm_names = local.storage_or_combined ? [
    for i in range(var.total_storage_cluster_instances) : format("%s-storage-%s", var.resource_prefix, i + 1)
  ] : []

  # Protocol vm name list
  protocol_vm_names = local.storage_and_protocol ? [
    for i in range(var.total_protocol_instances) : format("%s-protocol-%s", var.resource_prefix, i + 1)
  ] : []

  # Gateway vm name list
  gateway_vm_names = local.storage_and_gateway ? [
    for i in range(var.total_gateway_instances) : format("%s-gateway-%s", var.resource_prefix, i + 1)
  ] : []

  # Storage tie-breaker vm name
  storage_tie_vm_name = local.storage_or_combined && length(var.vpc_availability_zones) > 1 ? format("%s-storage-tie", var.resource_prefix) : ""
}


locals {
  # Compute VM subnet mapping
  compute_vm_subnet_map = {
    for idx, vm_name in local.compute_vm_names :
    vm_name => {
      subnet = element(var.vpc_compute_cluster_private_subnets, idx)
    }
  }

  # Protocol VM subnet mapping
  protocol_vm_subnet_map = {
    for idx, vm_name in local.protocol_vm_names :
    vm_name => {
      base_subnet = element(local.first_two_storage_subnets, idx)
      ces_subnet  = local.ces_same_account ? element(local.protocol_subnets_to_use, idx) : null
      zone        = element(local.first_two_zones, idx)
    }
  }

  ces_dns_name = local.storage_and_protocol ? format("%s-ces.%s", var.resource_prefix, coalesce(var.vpc_protocol_cluster_dns_domain, var.vpc_storage_cluster_dns_domain)) : null

  # CES IPs: the first hosts of ces_ip_cidr
  ces_ips = local.ces_same_account ? [
    for idx in range(var.total_protocol_instances * var.ces_ips_per_node) : cidrhost(var.ces_ip_cidr, idx + 1)
  ] : []

  # One route per CES IP per zone; CES IPs are spread round-robin over protocol nodes
  ces_routes = merge([
    for idx, ip in local.ces_ips : {
      for zone in var.vpc_availability_zones :
      format("%s-ces-%d-%s", var.resource_prefix, idx + 1, zone) => {
        ip      = ip
        zone    = zone
        vm_name = local.protocol_vm_names[idx % var.total_protocol_instances]
      }
    }
  ]...)

  # Storage volume pool. A volume's name and zone depend only on its position,
  # so changing the node count leaves every volume alone.
  storage_volume_count = local.storage_or_combined && var.total_storage_volumes != null ? var.total_storage_volumes : 0
  storage_volumes = {
    for idx in range(local.storage_volume_count) :
    format("%s-storage-volume-%d", var.resource_prefix, idx + 1) => element(local.first_two_zones, idx)
  }
  disks_per_vm = local.storage_volume_count > 0 ? floor(local.storage_volume_count / var.total_storage_cluster_instances) : 0

  # What the guard in main.tf reads. Volume names are unique within a region.
  existing_volume_names = [for volume in data.ibm_is_volumes.existing.volumes : volume.name]
  node_tied_volumes     = [for name in local.existing_volume_names : name if can(regex(format("^%s-storage-[0-9]+-disk-[0-9]+$", var.resource_prefix), name))]
  pool_volumes_to_lose = [
    for name in local.existing_volume_names : name
    if can(regex(format("^%s-storage-volume-[0-9]+$", var.resource_prefix), name)) && !contains(keys(local.storage_volumes), name)
  ]

  # Storage VM zone mapping
  storage_vm_zone_map = {
    for idx, vm_name in local.storage_vm_names :
    vm_name => {
      zone   = element(local.first_two_zones, idx)
      subnet = element(local.first_two_storage_subnets, idx)
    }
  }

  # Tag marking the storage volumes scale-operator owns. Scoped by
  # resource_prefix and VPC: the prefix is only unique within one VPC, while
  # volumes and tag search are not. The VPC ID's last segment keeps the tag
  # short and colon-free.
  scale_volume_tag = format("scale-operator:%s-%s", var.resource_prefix, element(split("-", var.vpc_id), length(split("-", var.vpc_id)) - 1))

  storage_volume_tags = concat(var.tags, [local.scale_volume_tag])

  # Storage tie-breaker VM zone mapping
  storage_tie_vm_zone_map = local.storage_tie_vm_name != "" ? {
    (local.storage_tie_vm_name) = {
      zone   = var.vpc_availability_zones[2]
      subnet = var.vpc_storage_cluster_private_subnets[2]
    }
  } : {}

  # Gateway VM subnet mapping
  gateway_vm_subnet_map = {
    for idx, vm_name in local.gateway_vm_names :
    vm_name => {
      subnet = element(local.first_two_storage_subnets, idx)
    }
  }
}

locals {
  # Effective storage volume bandwidth passed to each NSD VSI.
  # Priority: explicit user input (storage_vol_bandwidth) > formula > null (50/50 profile default in vsi_multiple_vol.tf).
  # Formula: (vols_per_vsi * storage_volume_mbps) + 393
  effective_storage_vol_bandwidth = (
    var.storage_vol_bandwidth != null
    ? var.storage_vol_bandwidth
    : (
      var.storage_volume_mbps != null && local.disks_per_vm > 0
      ? (local.disks_per_vm * var.storage_volume_mbps) + 393
      : null
    )
  )

  # Protocol nodes: user input or default 800 Mbps.
  effective_protocol_vol_bandwidth = var.protocol_vol_bandwidth

  # Instance profiles that receive volume_bandwidth_qos_mode: storage, tie-breaker
  # (Multi-AZ only) and protocol. Empty when the mode is not set.
  volume_bandwidth_qos_profiles = var.volume_bandwidth_qos_mode == null ? [] : distinct(concat(
    length(local.storage_vm_zone_map) > 0 ? [var.storage_cluster_instance_type] : [],
    length(local.storage_tie_vm_zone_map) > 0 ? [var.storage_cluster_tiebreaker_instance_type] : [],
    length(local.protocol_vm_subnet_map) > 0 ? [var.protocol_instance_type] : [],
  ))

  # Profiles that do not list the requested mode among their supported modes.
  volume_bandwidth_qos_unsupported = [
    for name, profile in data.ibm_is_instance_profile.volume_bandwidth_qos :
    name if !contains(try(profile.volume_bandwidth_qos_modes[0].values, []), coalesce(var.volume_bandwidth_qos_mode, "weighted"))
  ]
}
