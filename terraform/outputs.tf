output "app_url" {
  description = "Public URL of the app."
  value       = "http://${aws_lb.app.dns_name}"
}

output "health_url" {
  description = "Health check endpoint."
  value       = "http://${aws_lb.app.dns_name}${var.health_check_path}"
}

output "ecr_repository_url" {
  description = "Push the Docker image here."
  value       = aws_ecr_repository.app.repository_url
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "ecs_service_name" {
  value = aws_ecs_service.app.name
}

output "aws_region" {
  value = var.aws_region
}
