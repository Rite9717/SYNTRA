variable "aws_region" {
  description = "AWS region to deploy Syntra into"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Name prefix for AWS resources"
  type        = string
  default     = "syntra"
}

variable "instance_type" {
  description = "EC2 instance type (t3.medium recommended for MySQL + Kafka + Spring Boot + AI + Grafana)"
  type        = string
  default     = "t3.medium"
}

variable "key_pair_name" {
  description = "Existing EC2 Key Pair name in the selected region for SSH access"
  type        = string
}

variable "ssh_allowed_cidr" {
  description = "CIDR block allowed to SSH into the instance (restrict to your IP/32 in production)"
  type        = string
  default     = "0.0.0.0/0"
}

variable "root_volume_size_gb" {
  description = "Root gp3 EBS volume size in GB"
  type        = number
  default     = 30
}
