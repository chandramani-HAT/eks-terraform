module "eks" {
  source          = "terraform-aws-modules/eks/aws"
  version         = "20.8.4"
  cluster_name    = local.cluster_name
  cluster_version = var.kubernetes_version
  subnet_ids      = module.vpc.private_subnets
  cluster_endpoint_public_access       = true
  # cluster_endpoint_public_access_cidrs = [local.laptop_ip_cidr] # set via TF var or data external
  cluster_endpoint_private_access      = true
  enable_irsa = true

  tags = {
    Name           = "chandru-testing"
    Environment    = "Production"
    Owner          = "DevOpsTeam"
    Project        = "WebsiteRedesign"
    Classification = "Confidential"
  }

  vpc_id = module.vpc.vpc_id

  eks_managed_node_group_defaults = {
    ami_type               = "AL2_x86_64"
    instance_types         = ["t3.medium"]
    vpc_security_group_ids = [aws_security_group.all_worker_mgmt.id]
    tags ={
    Name           = "WebServer01"
    Environment    = "Staging"
    Owner          = "AppTeam"
    Project        = "AppUpgrade"
    Classification = "Public"
    }
  }

  eks_managed_node_groups = {

    node_group = {
      min_size     = 2
      max_size     = 6
      desired_size = 2
    }
  }
}

resource "null_resource" "post_apply" {
  provisioner "local-exec" {
    command = <<EOT
      ./post_eks_setup.sh   # Save previous bash steps in this script
    EOT
  }
  triggers = { always_run = "${timestamp()}" }
  depends_on = [module.eks]

}
