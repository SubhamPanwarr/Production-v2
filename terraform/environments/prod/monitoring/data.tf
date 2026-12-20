data "terraform_remote_state" "infra" {
  count   = var.enable_alb_monitoring ? 1 : 0
  backend = "s3"

  config = {
    bucket       = var.state_bucket
    key          = var.infra_state_key
    region       = var.aws_region
    use_lockfile = true
  }
}

data "aws_lb" "application" {
  count = var.enable_alb_monitoring ? 1 : 0

  name = var.alb_name

  lifecycle {
    postcondition {
      condition = (
        self.vpc_id ==
        data.terraform_remote_state.infra[0].outputs.vpc_a_id
      )
      error_message = "The selected ALB does not belong to the production VPC."
    }
  }
}

data "aws_lb_target_group" "application" {
  count = var.enable_alb_monitoring ? 1 : 0

  arn = var.target_group_arn
  # For the current single-service Ingress, the controller's ownership tags
  # identify the target group. If more groups are added, pass an exact ARN.
  tags = var.target_group_arn == null ? {
    "elbv2.k8s.aws/cluster" = data.terraform_remote_state.infra[0].outputs.eks_cluster_name
    "ingress.k8s.aws/stack" = "production/production-app-ingress"
  } : null

  lifecycle {
    postcondition {
      condition = contains(
        self.load_balancer_arns,
        data.aws_lb.application[0].arn
      )
      error_message = "The selected target group is not associated with the production ALB."
    }
  }
}
