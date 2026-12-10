# -------------------------------------------------------------------------------------
#
# Copyright (c) 2026, WSO2 LLC. (https://www.wso2.com) All Rights Reserved.
#
# WSO2 LLC. licenses this file to you under the Apache License,
# Version 2.0 (the "License"); you may not use this file except
# in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the
# specific language governing permissions and limitations
# under the License.
#
# --------------------------------------------------------------------------------------

variable "name" {
  description = "Identifier of the DB Cluster, also the prefix of the instance identifiers"
  type        = string
}

variable "global_cluster_identifier" {
  description = "Identifier of the Aurora Global Database to join"
  type        = string
}

variable "engine" {
  description = "Engine of the global database"
  type        = string
}

variable "engine_version" {
  description = "Engine version of the global database"
  type        = string
}

variable "db_subnet_group_name" {
  description = "DB subnet group in the secondary region"
  type        = string
}

variable "vpc_security_group_ids" {
  description = "Security groups for the DB Cluster"
  type        = list(string)
  default     = []
}

variable "database_port" {
  description = "Port of the DB Cluster"
  type        = number
  default     = null
}

variable "kms_key_id" {
  description = "ARN of the KMS key in the secondary region used for storage encryption"
  type        = string
}

variable "iam_database_authentication_enabled" {
  description = "Enable IAM database authentication"
  type        = bool
  default     = false
}

variable "enabled_cloudwatch_log_exports" {
  description = "Log types to export to CloudWatch"
  type        = list(string)
  default     = []
}

variable "engine_lifecycle_support" {
  description = "Engine lifecycle support setting"
  type        = string
  default     = null
}

variable "backup_retention_period" {
  description = "Backup retention period in days, null keeps the AWS default"
  type        = number
  default     = null
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on deletion"
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Enable deletion protection for the DB Cluster"
  type        = bool
  default     = true
}

variable "min_capacity" {
  description = "Serverless v2 minimum capacity"
  type        = number
  default     = 0.5
}

variable "max_capacity" {
  description = "Serverless v2 maximum capacity or null to skip the serverless v2 scaling configuration"
  type        = number
  default     = null
}

variable "cluster_instances" {
  description = "Cluster instances"
  type = map(object({
    name           = string
    instance_class = string
    instance_name  = optional(string)
  }))
  default = {}
}

variable "tags" {
  description = "Tags for the DB Cluster and instances"
  type        = map(string)
  default     = {}
}
