variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "magiclink"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "resource_group_name_prefix" {
  description = "Prefix for resource group name"
  type        = string
  default     = "magiclink"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "jwt_secret" {
  description = "JWT secret for token signing"
  type        = string
  sensitive   = true
  default     = "dummy-secret-for-destroy"
}

variable "jwt_expiry" {
  description = "JWT token expiry time"
  type        = string
  default     = "7d"
}

variable "noreply_email" {
  description = "Noreply email address for sending magic codes (optional - defaults to noreply@magiclink.local)"
  type        = string
  default     = "noreply@magiclink.local"
}
