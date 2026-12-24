variable "ibmcloud_api_key" {
  type        = string
  nullable    = false
  sensitive   = true
  description = "The IBM Cloud platform API key."
}

variable "resource_group_id" {
  type        = string
  description = "IBM Cloud resource group ID."
}

variable "resource_prefix" {
  type        = string
  nullable    = false
  description = "Prefix is added to all resources that are created."
}

variable "tags" {
  type        = list(string)
  default     = []
  description = "List of tags to attach to resources in format key:value"
}

variable "vpc_id" {
  type        = string
  nullable    = false
  description = "VPC id were to deploy the bastion."
}

variable "vpc_region" {
  type        = string
  nullable    = false
  description = "IBM Cloud region where resources will be provisioned. Example: us-south."
}

variable "vpc_availability_zones" {
  type        = list(string)
  nullable    = false
  description = "A list of availability zones names or ids in the region."
}

variable "dns_service_instance_id" {
  type        = string
  nullable    = true
  default     = null
  description = "IBM Cloud DNS Service Instance Id"
}

variable "vpc_storage_cluster_dns_zone_id" {
  type        = string
  nullable    = true
  default     = null
  description = "DNS zone ID for storage cluster."
}

variable "vpc_storage_cluster_dns_domain" {
  type        = string
  nullable    = true
  default     = null
  description = "DNS domain name for storage cluster."
}

variable "vpc_protocol_cluster_dns_zone_id" {
  type        = string
  nullable    = true
  default     = null
  description = "DNS zone ID for protocol/CES nodes. Falls back to storage DNS zone when null."
}

variable "vpc_protocol_cluster_dns_domain" {
  type        = string
  nullable    = true
  default     = null
  description = "DNS domain for protocol/CES nodes. Falls back to storage DNS domain when null."
}

variable "vpc_compute_cluster_dns_zone_id" {
  type        = string
  nullable    = true
  default     = null
  description = "DNS zone ID for compute cluster."
}

variable "vpc_compute_cluster_dns_domain" {
  type        = string
  nullable    = true
  default     = null
  description = "DNS domain name for compute cluster."
}

variable "vpc_storage_cluster_private_subnets" {
  type        = list(string)
  nullable    = true
  default     = []
  description = "List of IDs of storage cluster private subnets."
}

variable "vpc_compute_cluster_private_subnets" {
  type        = list(string)
  nullable    = true
  default     = []
  description = "List of IDs of compute cluster private subnets."
}

variable "bastion_security_group_id" {
  type        = string
  nullable    = true
  description = "Bastion security group ID."
}

variable "client_ip_ranges" {
  type        = list(string)
  nullable    = true
  default     = null
  description = "List of client IP/CIDR ranges for direct connection access."
}

variable "client_security_group_id" {
  type        = string
  nullable    = true
  default     = null
  description = "Client security group ID for cloud connection access (same VPC or peered VPC)."
}

variable "using_cloud_connection" {
  type        = bool
  nullable    = true
  default     = false
  description = "Enable communication from a cloud VM to the VPC. Supports: (1) Same VPC with different security group, (2) Different VPC via VPC peering. Requires `client_security_group_id` - the deployment VM's security group will be added to the allowed ingress list of scale cluster security groups."
}

variable "using_direct_connection" {
  type        = bool
  nullable    = true
  default     = false
  description = "Enable communication from on-premise VM to VPC via VPN or Direct Connect. Requires `client_ip_ranges` - the on-premise client IPs/CIDRs will be added to the allowed ingress list of scale cluster security groups."
}

variable "using_jumphost_connection" {
  type        = bool
  nullable    = true
  default     = false
  description = "Enable communication from on-premise VM to VPC via bastion/jumphost. Requires `bastion_user`, `bastion_instance_public_ip`, `bastion_security_group_id`, `bastion_ssh_private_key` - the bastion security group will be added to the allowed ingress list of scale cluster security groups."
}

variable "boot_disk_type" {
  type        = string
  nullable    = true
  default     = null
  description = "Boot disk type for all cluster instances."
}

variable "storage_cluster_image_id" {
  type        = string
  nullable    = true
  description = "Image ID to use for provisioning the storage cluster instances."
}

variable "storage_cluster_instance_type" {
  type        = string
  nullable    = true
  description = "Instance type to use for provisioning the storage cluster instances."
}

variable "storage_cluster_public_key" {
  type        = string
  default     = null
  description = "SSH public key content for the storage cluster. Required when total_storage_cluster_instances > 0."
}

variable "storage_cluster_tiebreaker_instance_type" {
  type        = string
  nullable    = true
  default     = null
  description = "Instance type to use for the tie breaker instance (will be provisioned only in Multi-AZ configuration)."
}

variable "total_storage_cluster_instances" {
  type        = number
  nullable    = true
  description = "Number of virtual server instances to be launched for storage cluster."
}

variable "total_storage_volumes" {
  type        = number
  default     = 0
  description = "Number of storage volumes to provision. The operator attaches them. Can be raised but not lowered, and does not depend on the node count."
}

variable "storage_volume_size" {
  type        = number
  default     = 100
  description = "Size of each storage volume in GB."
}

variable "storage_volume_profile" {
  type        = string
  default     = "general-purpose"
  description = "IBM Cloud volume profile for storage volumes."
}

variable "storage_volume_iops" {
  type        = number
  default     = null
  description = "IOPS for storage volumes."
}

variable "storage_volume_mbps" {
  type        = number
  nullable    = true
  default     = null
  description = "Throughput (Mbps) per attached storage volume. Used to compute storage_vol_bandwidth when not explicitly set: storage_vol_bandwidth = (vols_per_vsi * storage_volume_mbps) + 393. Leave null to use IBM Cloud's default bandwidth allocation."

  validation {
    condition     = var.storage_volume_mbps == null || var.storage_volume_mbps >= 1
    error_message = "storage_volume_mbps must be a positive integer or null."
  }
}

variable "storage_vol_bandwidth" {
  type        = number
  nullable    = true
  default     = null
  description = <<-EOT
    Bandwidth (Mbps) reserved for volume I/O on each NSD VSI.
    Default when null: (vols_per_vsi * storage_volume_mbps) + 393.
    When set explicitly, overrides the formula.
  EOT
}

variable "storage_vol_bandwidth_qos_mode" {
  type        = string
  nullable    = true
  default     = null
  description = "Volume bandwidth allocation mode for the storage VSIs: 'pooled' (data volumes share the volume bandwidth) or 'weighted' (bandwidth divided per volume). Leave null to use the instance profile's default. Applied only when a VSI is created: changing it does not update existing nodes."

  validation {
    condition     = var.storage_vol_bandwidth_qos_mode == null || contains(["pooled", "weighted"], coalesce(var.storage_vol_bandwidth_qos_mode, "weighted"))
    error_message = "storage_vol_bandwidth_qos_mode must be null, \"pooled\" or \"weighted\"."
  }
}

variable "protocol_vol_bandwidth" {
  type        = number
  nullable    = true
  default     = 800
  description = "Bandwidth (Mbps) reserved for volume I/O on each protocol/CES VSI. Default 800 Mbps."
}

variable "compute_cluster_image_id" {
  type        = string
  default     = "ibm-redhat-8-3-minimal-amd64-3"
  description = "Image ID to use for provisioning the compute cluster instances."
}

variable "compute_cluster_instance_type" {
  type        = string
  default     = "cx2-2x4"
  description = "Instance type to use for provisioning the compute cluster instances."
}

variable "compute_cluster_public_key" {
  type        = string
  default     = null
  description = "SSH public key content for the compute cluster. Required when total_compute_cluster_instances > 0."
}

variable "total_compute_cluster_instances" {
  type        = number
  default     = 0
  description = "Number of virtual server instances to be launched for compute cluster."
}

variable "vpc_protocol_cluster_private_subnets" {
  type        = list(string)
  default     = []
  description = "Protocol subnet IDs (one per AZ) for the CES NICs."
}

variable "ces_ip_cidr" {
  type        = string
  default     = null
  description = "IPv4 range for CES IPs. Must not overlap the VPC address prefixes."

  validation {
    condition     = var.ces_ip_cidr == null ? true : can(cidrhost(var.ces_ip_cidr, 0))
    error_message = "ces_ip_cidr must be an IPv4 CIDR block, for example 10.250.0.0/26."
  }
}

variable "ces_ips_per_node" {
  type        = number
  default     = 2
  description = "Number of CES IPs per protocol node, taken from ces_ip_cidr."

  validation {
    condition     = var.ces_ips_per_node >= 1
    error_message = "ces_ips_per_node must be at least 1."
  }
}

variable "ces_network_mode" {
  type        = string
  default     = "same_account"
  description = "CES network deployment mode. 'same_account': CES NICs in the protocol subnets, with CES IPs routed to them in every zone. 'cross_account': protocol nodes with a single NIC and no CES network setup."

  validation {
    condition     = contains(["same_account", "cross_account"], var.ces_network_mode)
    error_message = "ces_network_mode must be either 'same_account' or 'cross_account'."
  }
}

variable "ces_client_cidr_blocks" {
  type        = list(string)
  default     = []
  description = "CIDR blocks of NFS and S3 clients allowed to reach the CES IPs."
}

variable "remote_cluster_cidr_blocks" {
  type        = list(string)
  default     = []
  description = "CIDR blocks of other clusters allowed to reach the daemon port, the command port range and the administration port."
}

variable "protocol_instance_type" {
  type        = string
  default     = "cx2-2x4"
  description = "Instance type to use for provisioning the protocol instances."
}

variable "total_protocol_instances" {
  type        = number
  default     = 0
  description = "Number of virtual server instances to be launched for protocol nodes."
}

variable "gateway_instance_type" {
  type        = string
  default     = "cx2-2x4"
  description = "Instance type to use for provisioning the gateway instances."
}

variable "total_gateway_instances" {
  type        = number
  default     = 0
  description = "Number of virtual server instances to be launched for gateway nodes."
}

variable "airgap" {
  type        = bool
  nullable    = true
  description = "If true, instance iam profile, git utils which need internet access will be skipped."
}

variable "cluster_type" {
  type        = string
  nullable    = false
  description = "Cluster type to provision. Examples: Storage-only, Compute-only, Combined-compute-storage."
}

variable "root_device_kms_key_id" {
  type        = string
  nullable    = true
  default     = null
  description = "GUID of the Key Protect/HPCS instance to be used when encrypting the root volume."
}

variable "root_device_kms_key_name" {
  type        = string
  nullable    = true
  default     = null
  description = "Name of the root/standard key to be used when encrypting the root volume."
}

variable "orchestrator_server" {
  type        = string
  description = "Private IP or hostname of the scale-orchestrator workload API — any cluster worker's private IP works, e.g. 10.x.x.x: the orchestrator's certificate covers every worker address, and agents switch to another advertised address if this one goes away."
}

variable "orchestrator_port" {
  type        = number
  nullable    = false
  description = "TCP port the scale-agent connects to on the orchestrator server (the workload Service NodePort)."
}

variable "orchestrator_workload_secret" {
  type        = string
  sensitive   = true
  description = "Shared secret the agent presents to the orchestrator's workload API (X-Scale-Workload-Secret header)."
}

variable "enable_placement_group" {
  type        = bool
  default     = true
  description = "If true, an IBM Cloud placement group will be created for single-AZ deployments and attached to storage instances."
}

variable "placement_group_strategy" {
  type        = string
  nullable    = true
  default     = "host_spread"
  description = "Placement group strategy. Options: 'host_spread' (place on different compute hosts), 'power_spread' (place on compute hosts that use different power sources)."

  validation {
    condition     = contains(["host_spread", "power_spread"], var.placement_group_strategy)
    error_message = "placement_group_strategy must be either 'host_spread' or 'power_spread'."
  }
}
