output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Endpoint for the EKS cluster API"
  value       = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "Base64-encoded certificate data for cluster authentication"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "db_host" {
  description = "RDS PostgreSQL hostname (use as DB_HOST in k8s secret)"
  value       = aws_db_instance.this.address
}

output "db_port" {
  description = "RDS PostgreSQL port"
  value       = aws_db_instance.this.port
}

output "db_name" {
  description = "RDS PostgreSQL database name"
  value       = aws_db_instance.this.db_name
}

output "db_final_snapshot_identifier" {
  description = "Name of the snapshot that will be saved when this RDS instance is destroyed"
  value       = local.final_snapshot_id
}

output "db_restored_from_snapshot" {
  description = "Snapshot ID that the RDS instance was restored from (null if created fresh)"
  value       = local.restored_snapshot_id
}



