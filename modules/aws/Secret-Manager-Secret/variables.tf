# -------------------------------------------------------------------------------------
#
# Copyright (c) 2023, WSO2 LLC. (http://www.wso2.com). All Rights Reserved.
#
# This software is the property of WSO2 LLC. and its suppliers, if any.
# Dissemination of any information or reproduction of any material contained
# herein in any form is strictly forbidden, unless permitted by WSO2 expressly.
# You may not alter or remove any copyright or other notice from copies of this content.
#
# --------------------------------------------------------------------------------------

variable "secret_string" {
  type        = string
  description = "String value for string"
}
variable "secret_name" {
  type        = string
  description = "Secret name for string"
  default     = null
}
variable "tags" {
  type        = map(string)
  description = "Tags for string"
  default     = {}
}
variable "create_secret_reader_iam_policy" {
  type        = bool
  description = "Create IAM policy for secret reader"
  default     = true
}
variable "access_principals" {
  type        = list(string)
  description = "Access principals for secret"
  default     = []
}
variable "recovery_window_in_days" {
  type        = number
  description = "Recovery window in days for secret"
  default     = 7
}
variable "kms_key_id" {
  type        = string
  description = "KMS key id for secret"
  default     = null
}
variable "replica_regions" {
  type        = list(string)
  description = "Replica regions for secret"
  default     = []
}

variable "ignore_secret_string_changes" {
  description = "Set the secret value on creation only and ignore later changes for values managed outside Terraform"
  type        = bool
  default     = false
}

variable "existing_secret_id" {
  description = "ID or ARN of an existing secret to write a new version to instead of creating a secret"
  type        = string
  default     = null

  validation {
    condition     = (var.existing_secret_id == null) != (var.secret_name == null)
    error_message = "Set exactly one of secret_name or existing_secret_id."
  }
}
