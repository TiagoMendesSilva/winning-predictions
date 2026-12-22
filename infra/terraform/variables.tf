variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "sa-east-1"
}

variable "project_name" {
  description = "Project name used as resource prefix"
  type        = string
  default     = "winning-predictions"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR for the EC2 instance"
  type        = string
  default     = "10.20.1.0/24"
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs for RDS (at least two AZs)"
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.11.0/24"]
}

variable "availability_zones" {
  description = "Optional explicit AZs; empty uses the first two available AZs"
  type        = list(string)
  default     = []
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "key_name" {
  description = "EC2 key pair name (null to use SSM only)"
  type        = string
  default     = null
  nullable    = true
}

variable "ssh_cidr" {
  description = "CIDR allowed to SSH into EC2 (restrict to your IP/32)"
  type        = string
  default     = "0.0.0.0/0"
}

variable "allowed_http_cidr" {
  description = "CIDR allowed to reach HTTP/HTTPS on EC2"
  type        = string
  default     = "0.0.0.0/0"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.small"
}

variable "db_engine_version" {
  description = "RDS PostgreSQL engine version"
  type        = string
  default     = "16.4"
}

variable "db_allocated_storage" {
  description = "RDS allocated storage in GB"
  type        = number
  default     = 50
}

variable "db_max_allocated_storage" {
  description = "RDS maximum autoscaling storage in GB"
  type        = number
  default     = 200
}

variable "db_name" {
  description = "Application database name"
  type        = string
  default     = "winning_predictions"
}

variable "db_username" {
  description = "RDS master username (used by the application)"
  type        = string
  default     = "winning_predictions_app"
}

variable "db_password" {
  description = "RDS master password (use TF_VAR_db_password or a secret manager)"
  type        = string
  sensitive   = true
}

variable "db_multi_az" {
  description = "Enable RDS Multi-AZ"
  type        = bool
  default     = true
}

variable "db_backup_retention_period" {
  description = "RDS automated backup retention in days"
  type        = number
  default     = 14
}

variable "domain_name" {
  description = "API domain (used only in outputs)"
  type        = string
  default     = ""
}
