# New VPC Template

The following steps will provision IBM Cloud resources (*new vpc, bastion/VPC-peering, compute and storage instances*) and configures IBM Spectrum Scale cloud solution.

1. Change working directory to `ibmcloud_scale_templates/ibmcloud_new_vpc_scale/`.

    ```cli
    cd ibm-spectrum-scale-cloud-install/ibmcloud_scale_templates/ibmcloud_new_vpc_scale/
    ```

2. Create terraform variable definitions file (`terraform.tfvars.json`) and provide infrastructure inputs.

    | Note: In case of multi availability zone, provide 3 AZ values for the `vpc_availability_zones` keyword. Ex: `"vpc_availability_zones": ["us-south-1", "us-south-2", "us-south-3"]` |
    | --- |

    **CIDR Configuration Guidelines:**

    - **Default VPC CIDR**: `10.241.0.0/18` (provides address space for all subnets)
    - **Default Subnet CIDRs**:
      - Storage cluster private subnets: `10.241.1.0/24`
      - Public subnets: `10.241.0.0/24` (if bastion is enabled)
      - Compute cluster private subnets: Use storage cluster subnets or specify custom ranges
      - Protocol private subnets: Specify custom ranges if deploying protocol nodes

    **Important**: If you need to use CIDR ranges outside the default `10.241.0.0/18` range, you **must explicitly specify ALL CIDR blocks**, including:
    - `vpc_cidr_block` - The main VPC CIDR block
    - `vpc_public_subnets_cidr_blocks` - Public subnet CIDRs (required if `enable_bastion` is true)
    - `vpc_storage_cluster_private_subnets_cidr_blocks` - Storage cluster subnet CIDRs
    - `vpc_compute_cluster_private_subnets_cidr_blocks` - Compute cluster subnet CIDRs (if applicable)
    - `vpc_protocol_private_subnets_cidr_blocks` - Protocol node subnet CIDRs (if applicable)

    All subnet CIDR blocks must fall within the VPC CIDR block range. Ensure there are no overlapping CIDR ranges between different subnet types.

    **Protocol (CES) Networking:**

    Protocol nodes have two NICs: the primary NIC (storage subnet) for GPFS traffic and the CES NIC (protocol subnet) for NFS and S3 clients.

    - `ces_ip_cidr` - Range for CES IPs, e.g. `10.250.0.0/26`. Must not overlap the VPC or any subnet. Each CES IP is routed to its protocol node in every zone.
    - `ces_ips_per_node` - CES IPs per protocol node (default 2). CES IPs x zones must not exceed 200 (routing table quota).
    - `vpc_protocol_private_subnets_cidr_blocks` - Required for protocol nodes.
    - `ces_client_cidr_blocks` - Extra NFS and S3 client ranges (VPN, Transit Gateway, Direct Link). Storage and protocol subnets are always allowed.

    NFS clients mount the `ces_dns_name` output, and S3 clients use it on port 6443 (HTTPS). The CES NIC allows IP spoofing, so the API key needs the IAM **IP Spoofing Operator** role.

    CES failover: Terraform creates the CES routes. When CES moves a CES IP, its callout on the node taking the IP over updates the next hop of that IP's routes in every zone; it does not delete them. Protocol nodes share one Trusted Profile (`ces_trusted_profile_id` output) with Editor on this VPC, which the callout uses through the instance metadata service. To create it, the API key needs Administrator on IAM Identity Service and on VPC Infrastructure Services. The profile is linked when a protocol node is created; Terraform does not change existing protocol nodes.

    Minimal Example (create storage-only cluster):

    ```jsonc
    {
        "ibmcloud_api_key": "YOUR_IBM_CLOUD_API_KEY",
        "resource_group": null,
        "resource_prefix": "ibm-storage-scale",
        "vpc_region": "us-south",
        "vpc_availability_zones": [
            "us-south-1"
        ],
        "vpc_cidr_block": "10.241.0.0/18",
        "vpc_storage_cluster_private_subnets_cidr_blocks": [
            "10.241.1.0/24"
        ],
        "vpc_storage_cluster_dns_domain": "strgscale.com",
        "enable_bastion": true,
        "bastion_public_key": "ssh-rsa AAAA...your-public-key-content...",
        "bastion_osimage_id": "r006-xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
        "bastion_vsi_profile": "cx2-2x4",
        "remote_cidr_blocks": [
            "YOUR_IP_ADDRESS/32"
        ],
        "total_storage_cluster_instances": 4,
        "storage_cluster_public_key": "ssh-rsa AAAA...your-public-key-content...",
        "storage_vsi_osimage_id": "r006-xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
        "storage_vsi_profile": "bx2d-8x32",
        "total_storage_volumes": 4,
        "cluster_type": "Storage-only",
        "enable_placement_group": true,
        "tags": ["project:storage-scale", "owner:terraform"]
    }
    ```

    Minimal Example (with VPC peering and direct connection):

    ```jsonc
    {
        "ibmcloud_api_key": "YOUR_IBM_CLOUD_API_KEY",
        "resource_group": null,
        "resource_prefix": "ibm-storage-scale",
        "vpc_region": "us-south",
        "vpc_availability_zones": [
            "us-south-1"
        ],
        "vpc_cidr_block": "10.241.0.0/18",
        "vpc_storage_cluster_private_subnets_cidr_blocks": [
            "10.241.1.0/24"
        ],
        "vpc_storage_cluster_dns_domain": "strgscale.com",
        "enable_bastion": false,
        "enable_transit_gateway": true,
        "peer_vpc_crn": "crn:v1:bluemix:public:is:REGION:a/ACCOUNT_ID::vpc:VPC_ID",
        "using_direct_connection": true,
        "client_ip_ranges": [
            "YOUR_NETWORK_CIDR"
        ],
        "total_storage_cluster_instances": 4,
        "storage_cluster_public_key": "ssh-rsa AAAA...your-public-key-content...",
        "storage_vsi_osimage_id": "r006-xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
        "storage_vsi_profile": "bx2d-8x32",
        "total_storage_volumes": 4,
        "cluster_type": "Storage-only",
        "enable_placement_group": true,
        "tags": ["project:storage-scale", "owner:terraform"]
    }
    ```

3. Run `terraform init` and `terraform apply -auto-approve` to provision resources.

<!-- BEGIN_TF_DOCS -->
#### Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_ibm"></a> [ibm](#requirement_ibm) | 2.3.0 |

#### Inputs

| Name | Description | Type |
| ---- | ----------- | ---- |
| <a name="input_ibmcloud_api_key"></a> [ibmcloud_api_key](#input_ibmcloud_api_key) | IBM Cloud API key for authentication. | `string` |
| <a name="input_orchestrator_port"></a> [orchestrator_port](#input_orchestrator_port) | NodePort the scale-agent connects to on the orchestrator (the workload Service NodePort). | `number` |
| <a name="input_orchestrator_server"></a> [orchestrator_server](#input_orchestrator_server) | Private IP or hostname of the scale-orchestrator workload API — any cluster worker's private IP works, e.g. 10.x.x.x: the orchestrator's certificate covers every worker address, and agents switch to another advertised address if this one goes away. | `string` |
| <a name="input_orchestrator_workload_secret"></a> [orchestrator_workload_secret](#input_orchestrator_workload_secret) | Shared secret the agent presents to the orchestrator's workload API (X-Scale-Workload-Secret header). | `string` |
| <a name="input_remote_cluster_cidr_blocks"></a> [remote_cluster_cidr_blocks](#input_remote_cluster_cidr_blocks) | CIDR blocks of other clusters that mount this cluster's file systems, or whose file systems this cluster mounts or caches over the cluster protocol. Each may reach the daemon port (1191), the command port range (60000-61000) and the administration port (50052), both ways when the other cluster allows the same. | `list(string)` |
| <a name="input_vpc_availability_zones"></a> [vpc_availability_zones](#input_vpc_availability_zones) | List of availability zone names or IDs within the selected region for multi-zone deployment. | `list(string)` |
| <a name="input_vpc_region"></a> [vpc_region](#input_vpc_region) | IBM Cloud region where VPC and all resources will be deployed (e.g., us-east, us-south, eu-de). | `string` |
| <a name="input_bastion_osimage_id"></a> [bastion_osimage_id](#input_bastion_osimage_id) | IBM Cloud OS image ID for bastion virtual server instance. Use 'ibmcloud is images' to find available image IDs in your region. | `string` |
| <a name="input_bastion_public_key"></a> [bastion_public_key](#input_bastion_public_key) | SSH public key content for the bastion host. Required when enable_bastion is true. | `string` |
| <a name="input_bastion_vsi_profile"></a> [bastion_vsi_profile](#input_bastion_vsi_profile) | IBM Cloud VSI profile (instance type) for bastion host. | `string` |
| <a name="input_boot_disk_type"></a> [boot_disk_type](#input_boot_disk_type) | Boot disk profile/type for all cluster instances (e.g., general-purpose, 5iops-tier, 10iops-tier). | `string` |
| <a name="input_ces_client_cidr_blocks"></a> [ces_client_cidr_blocks](#input_ces_client_cidr_blocks) | Extra NFS and S3 client CIDR blocks (e.g. VPN, Transit Gateway). Storage and protocol subnets are always allowed. | `list(string)` |
| <a name="input_ces_ip_cidr"></a> [ces_ip_cidr](#input_ces_ip_cidr) | IPv4 range for CES (Cluster Export Services) IPs, e.g. 10.250.0.0/26. Must not overlap vpc_cidr_block or any subnet. Required when ces_network_mode is 'same_account' and total_protocol_instances is greater than 0. | `string` |
| <a name="input_ces_ips_per_node"></a> [ces_ips_per_node](#input_ces_ips_per_node) | Number of CES IPs per protocol node, taken from ces_ip_cidr. | `number` |
| <a name="input_ces_network_mode"></a> [ces_network_mode](#input_ces_network_mode) | CES network deployment mode. 'same_account': CES NICs in the protocol subnets, with CES IPs routed to them in every zone. 'cross_account': protocol nodes with a single NIC and no CES network setup. | `string` |
| <a name="input_client_ip_ranges"></a> [client_ip_ranges](#input_client_ip_ranges) | List of client IP/CIDR ranges for direct connection access via VPN or direct connection. | `list(string)` |
| <a name="input_client_security_group_id"></a> [client_security_group_id](#input_client_security_group_id) | Client security group ID for cloud connection access from another VPC. | `string` |
| <a name="input_cluster_type"></a> [cluster_type](#input_cluster_type) | Cluster type to provision. Options: 'Storage-only', 'Compute-only', 'Combined-compute-storage'. | `string` |
| <a name="input_compute_cluster_public_key"></a> [compute_cluster_public_key](#input_compute_cluster_public_key) | SSH public key content for the compute cluster. Required when total_compute_cluster_instances > 0. | `string` |
| <a name="input_compute_vsi_osimage_id"></a> [compute_vsi_osimage_id](#input_compute_vsi_osimage_id) | IBM Cloud OS image ID for compute cluster virtual server instances. Format: r006-xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx. Use 'ibmcloud is images' to find available image IDs in your region. | `string` |
| <a name="input_compute_vsi_profile"></a> [compute_vsi_profile](#input_compute_vsi_profile) | IBM Cloud VSI profile (instance type) for compute cluster nodes. | `string` |
| <a name="input_create_dns_zone"></a> [create_dns_zone](#input_create_dns_zone) | Flag to create new private DNS zones. Set to false to reuse existing DNS zones. | `bool` |
| <a name="input_dns_service_instance_id"></a> [dns_service_instance_id](#input_dns_service_instance_id) | GUID of the IBM Cloud DNS Services instance for DNS record management. If not provided, a new DNS service instance will be created. | `string` |
| <a name="input_enable_bastion"></a> [enable_bastion](#input_enable_bastion) | Deploy a bastion host. When true, bastion_public_key and bastion_osimage_id are required. | `bool` |
| <a name="input_enable_placement_group"></a> [enable_placement_group](#input_enable_placement_group) | Enable IBM Cloud placement group to distribute instances in single-AZ deployments. | `bool` |
| <a name="input_enable_transit_gateway"></a> [enable_transit_gateway](#input_enable_transit_gateway) | Flag to enable Transit Gateway connection between the newly created VPC and an existing user-provided VPC. Transit Gateway enables connectivity across VPCs in the same or different regions. | `bool` |
| <a name="input_gateway_vsi_profile"></a> [gateway_vsi_profile](#input_gateway_vsi_profile) | IBM Cloud VSI profile (instance type) for gateway cluster nodes. | `string` |
| <a name="input_peer_security_group_id"></a> [peer_security_group_id](#input_peer_security_group_id) | ID of the security group in the peer VPC to attach connectivity rules to. | `string` |
| <a name="input_peer_vpc_crn"></a> [peer_vpc_crn](#input_peer_vpc_crn) | CRN of the existing VPC to connect via Transit Gateway. Required only if enable_transit_gateway is true and creating a new Transit Gateway. | `string` |
| <a name="input_placement_group_strategy"></a> [placement_group_strategy](#input_placement_group_strategy) | Placement group strategy. Options: 'host_spread' (place on different compute hosts), 'power_spread' (place on compute hosts that use different power sources). Note: Strategy is required and forces new resource if changed. | `string` |
| <a name="input_protocol_vol_bandwidth"></a> [protocol_vol_bandwidth](#input_protocol_vol_bandwidth) | Bandwidth (Mbps) reserved for volume I/O on each protocol/CES VSI. Default 800 Mbps. | `number` |
| <a name="input_protocol_vsi_profile"></a> [protocol_vsi_profile](#input_protocol_vsi_profile) | IBM Cloud VSI profile (instance type) for protocol cluster nodes. | `string` |
| <a name="input_remote_cidr_blocks"></a> [remote_cidr_blocks](#input_remote_cidr_blocks) | List of CIDR blocks allowed to access the bastion host via SSH. | `list(string)` |
| <a name="input_resource_group"></a> [resource_group](#input_resource_group) | Name of an existing IBM Cloud resource group. If not provided, a new resource group will be created using the resource_prefix. | `string` |
| <a name="input_resource_prefix"></a> [resource_prefix](#input_resource_prefix) | Prefix added to all resource names for identification and organization. | `string` |
| <a name="input_root_device_kms_key_id"></a> [root_device_kms_key_id](#input_root_device_kms_key_id) | GUID of the IBM Key Protect or Hyper Protect Crypto Services (HPCS) instance for encrypting root volumes. If not provided, root volumes will not be encrypted. | `string` |
| <a name="input_root_device_kms_key_name"></a> [root_device_kms_key_name](#input_root_device_kms_key_name) | Name of the root key or standard key in Key Protect/HPCS to use for root volume encryption. Required only if root_device_kms_key_id is provided. | `string` |
| <a name="input_storage_cluster_public_key"></a> [storage_cluster_public_key](#input_storage_cluster_public_key) | SSH public key content for the storage cluster. Required when total_storage_cluster_instances > 0. | `string` |
| <a name="input_storage_cluster_tiebreaker_instance_type"></a> [storage_cluster_tiebreaker_instance_type](#input_storage_cluster_tiebreaker_instance_type) | IBM Cloud VSI profile (instance type) for tie-breaker instance in Multi-AZ deployments. Set to null for single-zone deployments or to use the same profile as storage nodes. | `string` |
| <a name="input_storage_vol_bandwidth"></a> [storage_vol_bandwidth](#input_storage_vol_bandwidth) | Bandwidth (Mbps) reserved for volume I/O on each NSD VSI.<br/>Default when null: (vols_per_vsi * storage_volume_mbps) + 393.<br/>When set explicitly, overrides the formula. | `number` |
| <a name="input_storage_vol_bandwidth_qos_mode"></a> [storage_vol_bandwidth_qos_mode](#input_storage_vol_bandwidth_qos_mode) | Volume bandwidth allocation mode for the storage VSIs: 'pooled' (data volumes share the volume bandwidth) or 'weighted' (bandwidth divided per volume). Leave null to use the instance profile's default. Applied only when a VSI is created: changing it does not update existing nodes. | `string` |
| <a name="input_storage_volume_iops"></a> [storage_volume_iops](#input_storage_volume_iops) | IOPS for storage volumes. Only applicable for custom IOPS profiles. | `number` |
| <a name="input_storage_volume_mbps"></a> [storage_volume_mbps](#input_storage_volume_mbps) | Throughput (Mbps) per attached storage volume. Used to compute storage_vol_bandwidth when not explicitly set: storage_vol_bandwidth = (vols_per_vsi * storage_volume_mbps) + 393. Leave null to use IBM Cloud's default bandwidth allocation. | `number` |
| <a name="input_storage_volume_profile"></a> [storage_volume_profile](#input_storage_volume_profile) | IBM Cloud volume profile for storage volumes (e.g., general-purpose, 5iops-tier, 10iops-tier, custom). | `string` |
| <a name="input_storage_volume_size"></a> [storage_volume_size](#input_storage_volume_size) | Size of each storage volume in GB. | `number` |
| <a name="input_storage_vsi_osimage_id"></a> [storage_vsi_osimage_id](#input_storage_vsi_osimage_id) | IBM Cloud OS image ID for storage cluster virtual server instances. Format: r006-xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx. Use 'ibmcloud is images' to find available image IDs in your region. | `string` |
| <a name="input_storage_vsi_profile"></a> [storage_vsi_profile](#input_storage_vsi_profile) | IBM Cloud VSI profile (instance type) for storage cluster nodes. | `string` |
| <a name="input_tags"></a> [tags](#input_tags) | List of tags to be attached to all resources created by this module. | `list(string)` |
| <a name="input_total_compute_cluster_instances"></a> [total_compute_cluster_instances](#input_total_compute_cluster_instances) | Total number of virtual server instances to deploy for the compute cluster. Set to 0 for storage-only deployments. | `number` |
| <a name="input_total_gateway_instances"></a> [total_gateway_instances](#input_total_gateway_instances) | Total number of virtual server instances to deploy for gateway nodes. Set to 0 to skip gateway node deployment. | `number` |
| <a name="input_total_protocol_instances"></a> [total_protocol_instances](#input_total_protocol_instances) | Total number of virtual server instances to deploy for protocol nodes (CES/NFS). Set to 0 to skip protocol node deployment. | `number` |
| <a name="input_total_storage_cluster_instances"></a> [total_storage_cluster_instances](#input_total_storage_cluster_instances) | Total number of virtual server instances to deploy for the storage cluster. Set to 0 to skip storage cluster deployment. | `number` |
| <a name="input_total_storage_volumes"></a> [total_storage_volumes](#input_total_storage_volumes) | Number of storage volumes to provision. The operator attaches them. Can be raised but not lowered, and does not depend on the node count. | `number` |
| <a name="input_transit_gateway_global_routing"></a> [transit_gateway_global_routing](#input_transit_gateway_global_routing) | Enable global routing for Transit Gateway to allow connections across different regions. Set to true if peer VPC is in a different region. | `bool` |
| <a name="input_transit_gateway_name"></a> [transit_gateway_name](#input_transit_gateway_name) | Name of an existing Transit Gateway to use. If not provided, a new Transit Gateway will be created and Defaults to '<resource_prefix>-tgw' if not provided. | `string` |
| <a name="input_using_cloud_connection"></a> [using_cloud_connection](#input_using_cloud_connection) | Enable communication from a cloud VM to the VPC. Supports: (1) Same VPC with different security group, (2) Different VPC via VPC peering. Requires client_security_group_id. | `bool` |
| <a name="input_using_direct_connection"></a> [using_direct_connection](#input_using_direct_connection) | Enable communication from on-premise VM to VPC via VPN or Direct Connect. Requires client_ip_ranges. | `bool` |
| <a name="input_using_jumphost_connection"></a> [using_jumphost_connection](#input_using_jumphost_connection) | Enable communication from on-premise VM to VPC via bastion/jumphost. When enable_bastion=true, this is automatically enabled unless explicitly set to false. Requires bastion_security_group_id (either from module.bastion or external). | `bool` |
| <a name="input_vpc_cidr_block"></a> [vpc_cidr_block](#input_vpc_cidr_block) | CIDR block for VPC that will be automatically subdivided into address prefixes for each availability zone. | `string` |
| <a name="input_vpc_compute_cluster_dns_domain"></a> [vpc_compute_cluster_dns_domain](#input_vpc_compute_cluster_dns_domain) | DNS domain name for compute cluster nodes. Required only if deploying compute nodes. | `string` |
| <a name="input_vpc_compute_cluster_private_subnets_cidr_blocks"></a> [vpc_compute_cluster_private_subnets_cidr_blocks](#input_vpc_compute_cluster_private_subnets_cidr_blocks) | List of CIDR blocks for compute cluster private subnets. Set to empty array [] to use storage cluster subnets or skip compute subnet creation. | `list(string)` |
| <a name="input_vpc_protocol_cluster_dns_domain"></a> [vpc_protocol_cluster_dns_domain](#input_vpc_protocol_cluster_dns_domain) | DNS domain name for protocol cluster nodes. Required only if deploying protocol nodes. | `string` |
| <a name="input_vpc_protocol_private_subnets_cidr_blocks"></a> [vpc_protocol_private_subnets_cidr_blocks](#input_vpc_protocol_private_subnets_cidr_blocks) | List of CIDR blocks for protocol node private subnets, one per availability zone. Required only if deploying protocol nodes. Set to empty array [] to skip protocol subnet creation. | `list(string)` |
| <a name="input_vpc_public_subnets_cidr_blocks"></a> [vpc_public_subnets_cidr_blocks](#input_vpc_public_subnets_cidr_blocks) | List of CIDR blocks for public subnets, one per availability zone. Leave null (default) when no bastion host is deployed — skips public subnet and public gateway creation entirely. | `list(string)` |
| <a name="input_vpc_storage_cluster_dns_domain"></a> [vpc_storage_cluster_dns_domain](#input_vpc_storage_cluster_dns_domain) | DNS domain name for storage cluster nodes. Required when deploying storage nodes. | `string` |
| <a name="input_vpc_storage_cluster_private_subnets_cidr_blocks"></a> [vpc_storage_cluster_private_subnets_cidr_blocks](#input_vpc_storage_cluster_private_subnets_cidr_blocks) | List of CIDR blocks for storage cluster private subnets, one per availability zone. | `list(string)` |

#### Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_bastion_instance_crn"></a> [bastion_instance_crn](#output_bastion_instance_crn) | Bastion instance autoscaling group CRN. |
| <a name="output_bastion_instance_id"></a> [bastion_instance_id](#output_bastion_instance_id) | Bastion instance autoscaling group ID. |
| <a name="output_bastion_public_ip_addresses"></a> [bastion_public_ip_addresses](#output_bastion_public_ip_addresses) | List of public IP addresses for bastion instances. Use these IPs to SSH into the bastion. |
| <a name="output_bastion_security_group_id"></a> [bastion_security_group_id](#output_bastion_security_group_id) | Bastion security group ID. |
| <a name="output_ces_dns_name"></a> [ces_dns_name](#output_ces_dns_name) | Round-robin DNS name for all CES IPs. |
| <a name="output_ces_ip_cidr"></a> [ces_ip_cidr](#output_ces_ip_cidr) | IPv4 range the CES IPs come from. |
| <a name="output_ces_private_ips"></a> [ces_private_ips](#output_ces_private_ips) | CES IP addresses. |
| <a name="output_ces_routes"></a> [ces_routes](#output_ces_routes) | VPC routes for the CES IPs, one per CES IP and zone. |
| <a name="output_ces_trusted_profile_id"></a> [ces_trusted_profile_id](#output_ces_trusted_profile_id) | Trusted Profile linked to the protocol nodes for CES route management. |
| <a name="output_compute_cluster_instance_ids"></a> [compute_cluster_instance_ids](#output_compute_cluster_instance_ids) | Compute cluster instance ids. |
| <a name="output_compute_cluster_instance_private_ips"></a> [compute_cluster_instance_private_ips](#output_compute_cluster_instance_private_ips) | Private IP address of compute cluster instances. |
| <a name="output_dns_service_instance_crn"></a> [dns_service_instance_crn](#output_dns_service_instance_crn) | IBM Cloud DNS Service Instance CRN (only available if newly created). |
| <a name="output_dns_service_instance_id"></a> [dns_service_instance_id](#output_dns_service_instance_id) | IBM Cloud DNS Service Instance ID. |
| <a name="output_new_vpc_connection_id"></a> [new_vpc_connection_id](#output_new_vpc_connection_id) | ID of the Transit Gateway connection for the newly created VPC. |
| <a name="output_nodes"></a> [nodes](#output_nodes) | Node inventory for the scale-operator cluster controller. |
| <a name="output_peer_vpc_connection_id"></a> [peer_vpc_connection_id](#output_peer_vpc_connection_id) | ID of the Transit Gateway connection for the peer VPC. |
| <a name="output_placement_group_id"></a> [placement_group_id](#output_placement_group_id) | IBM Cloud placement group id for single-AZ deployments. |
| <a name="output_protocol_cluster_instance_id_name_map"></a> [protocol_cluster_instance_id_name_map](#output_protocol_cluster_instance_id_name_map) | Map of protocol cluster instance ID to DNS hostname. |
| <a name="output_protocol_cluster_instance_ids"></a> [protocol_cluster_instance_ids](#output_protocol_cluster_instance_ids) | Protocol cluster instance ids. |
| <a name="output_protocol_cluster_instance_private_ips"></a> [protocol_cluster_instance_private_ips](#output_protocol_cluster_instance_private_ips) | Private IP address of protocol cluster instances. |
| <a name="output_resource_group_id"></a> [resource_group_id](#output_resource_group_id) | The ID of the resource group used for VPC resources. |
| <a name="output_storage_cluster_desc_instance_ids"></a> [storage_cluster_desc_instance_ids](#output_storage_cluster_desc_instance_ids) | Storage cluster desc instance id. |
| <a name="output_storage_cluster_desc_instance_private_ips"></a> [storage_cluster_desc_instance_private_ips](#output_storage_cluster_desc_instance_private_ips) | Private IP address of storage cluster desc instance. |
| <a name="output_storage_cluster_desc_volume_ids"></a> [storage_cluster_desc_volume_ids](#output_storage_cluster_desc_volume_ids) | Always empty: the tiebreaker holds no data volumes. |
| <a name="output_storage_cluster_instance_id_name_map"></a> [storage_cluster_instance_id_name_map](#output_storage_cluster_instance_id_name_map) | Map of storage cluster instance ID to DNS hostname. |
| <a name="output_storage_cluster_instance_ids"></a> [storage_cluster_instance_ids](#output_storage_cluster_instance_ids) | Storage cluster instance ids. |
| <a name="output_storage_cluster_instance_private_ips"></a> [storage_cluster_instance_private_ips](#output_storage_cluster_instance_private_ips) | Private IP address of storage cluster instances. |
| <a name="output_storage_cluster_volume_ids"></a> [storage_cluster_volume_ids](#output_storage_cluster_volume_ids) | Map of volume name to volume ID for all storage cluster data volumes. |
| <a name="output_transit_gateway_crn"></a> [transit_gateway_crn](#output_transit_gateway_crn) | CRN of the Transit Gateway used for VPC connectivity. |
| <a name="output_transit_gateway_id"></a> [transit_gateway_id](#output_transit_gateway_id) | ID of the Transit Gateway used for VPC connectivity. |
| <a name="output_transit_gateway_name"></a> [transit_gateway_name](#output_transit_gateway_name) | Name of the Transit Gateway. |
| <a name="output_transit_gateway_status"></a> [transit_gateway_status](#output_transit_gateway_status) | Status of the Transit Gateway. |
| <a name="output_vpc_compute_cluster_private_subnets"></a> [vpc_compute_cluster_private_subnets](#output_vpc_compute_cluster_private_subnets) | List of IDs of compute cluster private subnets. |
| <a name="output_vpc_compute_cluster_private_subnets_crn"></a> [vpc_compute_cluster_private_subnets_crn](#output_vpc_compute_cluster_private_subnets_crn) | List of CRNs of compute cluster private subnets. |
| <a name="output_vpc_compute_cluster_private_subnets_name"></a> [vpc_compute_cluster_private_subnets_name](#output_vpc_compute_cluster_private_subnets_name) | List of names of compute cluster private subnets. |
| <a name="output_vpc_compute_dns_zone_id"></a> [vpc_compute_dns_zone_id](#output_vpc_compute_dns_zone_id) | IBM Cloud DNS compute cluster zone ID. |
| <a name="output_vpc_crn"></a> [vpc_crn](#output_vpc_crn) | The CRN of the VPC. |
| <a name="output_vpc_id"></a> [vpc_id](#output_vpc_id) | The ID of the VPC. |
| <a name="output_vpc_name"></a> [vpc_name](#output_vpc_name) | The name of the VPC. |
| <a name="output_vpc_protocol_dns_zone_id"></a> [vpc_protocol_dns_zone_id](#output_vpc_protocol_dns_zone_id) | IBM Cloud DNS protocol cluster zone ID. |
| <a name="output_vpc_protocol_private_subnets"></a> [vpc_protocol_private_subnets](#output_vpc_protocol_private_subnets) | List of IDs of protocol cluster private subnets. |
| <a name="output_vpc_protocol_private_subnets_crn"></a> [vpc_protocol_private_subnets_crn](#output_vpc_protocol_private_subnets_crn) | List of CRNs of protocol cluster private subnets. |
| <a name="output_vpc_protocol_private_subnets_name"></a> [vpc_protocol_private_subnets_name](#output_vpc_protocol_private_subnets_name) | List of names of protocol cluster private subnets. |
| <a name="output_vpc_public_gateway_ids"></a> [vpc_public_gateway_ids](#output_vpc_public_gateway_ids) | List of IDs of public gateways. |
| <a name="output_vpc_public_subnets"></a> [vpc_public_subnets](#output_vpc_public_subnets) | List of IDs of public subnets. |
| <a name="output_vpc_public_subnets_crn"></a> [vpc_public_subnets_crn](#output_vpc_public_subnets_crn) | List of CRNs of public subnets. |
| <a name="output_vpc_public_subnets_name"></a> [vpc_public_subnets_name](#output_vpc_public_subnets_name) | List of names of public subnets. |
| <a name="output_vpc_storage_cluster_private_subnets"></a> [vpc_storage_cluster_private_subnets](#output_vpc_storage_cluster_private_subnets) | List of IDs of storage cluster private subnets. |
| <a name="output_vpc_storage_cluster_private_subnets_crn"></a> [vpc_storage_cluster_private_subnets_crn](#output_vpc_storage_cluster_private_subnets_crn) | List of CRNs of storage cluster private subnets. |
| <a name="output_vpc_storage_cluster_private_subnets_name"></a> [vpc_storage_cluster_private_subnets_name](#output_vpc_storage_cluster_private_subnets_name) | List of names of storage cluster private subnets. |
| <a name="output_vpc_storage_dns_zone_id"></a> [vpc_storage_dns_zone_id](#output_vpc_storage_dns_zone_id) | IBM Cloud DNS storage cluster zone ID. |
<!-- END_TF_DOCS -->
