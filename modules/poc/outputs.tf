output "vpc" {
  description = "Map of outputs of a vpc."
  value       = module.vpc
}

output "db_secret_name" {
  description = "Name of the master user secret in AWS Secrets Manager (without random suffix)"
  value = try(
    join("-", slice(split("-", split("secret:", module.db.db_instance_master_user_secret[0].secret_arn)[1]), 0, length(split("-", split("secret:", module.db.db_instance_master_user_secret[0].secret_arn)[1])) - 1)),
    null
  )
}
