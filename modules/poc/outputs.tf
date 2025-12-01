output "vpc" {
  description = "Map of outputs of a vpc."
  value       = module.vpc
}

output "db_secret_arn" {
  description = "ARN of the master user secret in AWS Secrets Manager"
  value       = try(module.db.db_instance_master_user_secret_arn, null)
}

output "alb_dns_name" {
  description = "DNS name of the ALB"
  value       = try(module.alb.dns_name, null)
}

output "alb_arn" {
  description = "ARN of the ALB"
  value       = try(module.alb.arn, null)
}

output "alb_zone_id" {
  description = "Zone ID of the ALB"
  value       = try(module.alb.zone_id, null)
}

output "target_group_arn" {
  description = "ARN of the target group"
  value       = try(module.alb.target_groups["app-instances"].arn, null)
}
