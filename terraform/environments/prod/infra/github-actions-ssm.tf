# Enable Systems Manager on the existing bastion.
resource "aws_iam_role_policy_attachment" "github_actions_bastion_ssm" {
  count = var.enable_github_actions ? 1 : 0

  role       = module.bastion_cloudwatch_iam.role_name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Allow the bastion to access the private EKS API.
resource "aws_vpc_security_group_ingress_rule" "github_actions_bastion_eks" {
  count = var.enable_github_actions ? 1 : 0

  security_group_id            = module.eks.cluster_security_group_id
  referenced_security_group_id = module.bastion.security_group_id

  description = "Allow bastion to access private EKS API"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
}

# Fixed destination and ports. No caller-supplied host parameter.
resource "aws_ssm_document" "github_actions_eks_tunnel" {
  count = var.enable_github_actions ? 1 : 0

  name            = "prod-eks-deploy-port-forward"
  document_type   = "Session"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "1.0"
    description   = "Restricted port forwarding to Mumbai EKS"
    sessionType   = "Port"

    properties = {
      host            = trimsuffix(trimprefix(module.eks.cluster_endpoint, "https://"), "/")
      portNumber      = "443"
      localPortNumber = "8443"
      type            = "LocalPortForwarding"
    }
  })

  tags = local.common_tags
}

output "github_actions_ssm_target" {
  value = var.enable_github_actions ? module.bastion.instance_id : null
}

output "github_actions_ssm_document" {
  value = try(aws_ssm_document.github_actions_eks_tunnel[0].name, null)
}
