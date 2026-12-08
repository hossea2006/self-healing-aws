variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix for all resources."
  type        = string
  default     = "self-healing"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "container_port" {
  description = "Port Gunicorn listens on inside the container."
  type        = number
  default     = 8000
}

variable "image_tag" {
  description = "Tag of the image in ECR to run."
  type        = string
  default     = "latest"
}

variable "cpu_architecture" {
  description = "Fargate CPU architecture. ARM64 matches images built on Apple Silicon and is cheaper; use X86_64 for amd64 images."
  type        = string
  default     = "ARM64"

  validation {
    condition     = contains(["ARM64", "X86_64"], var.cpu_architecture)
    error_message = "cpu_architecture must be ARM64 or X86_64."
  }
}

variable "task_cpu" {
  description = "Fargate task CPU units (256 = 0.25 vCPU)."
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Fargate task memory in MiB."
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Number of tasks to keep running. 2+ spreads them across AZs so one failure never takes the app down."
  type        = number
  default     = 2
}

variable "health_check_path" {
  description = "Path the load balancer and container health checks call."
  type        = string
  default     = "/health"
}

variable "alert_email" {
  description = "Email that gets alarm notifications. Leave empty to skip the subscription."
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "How long to keep container logs in CloudWatch."
  type        = number
  default     = 14
}
