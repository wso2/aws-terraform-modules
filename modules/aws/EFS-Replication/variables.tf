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

variable "source_file_system_id" {
  description = "ID of the EFS file system to replicate"
  type        = string
}

variable "destination_region" {
  description = "Region of the destination file system"
  type        = string
  default     = null
}

variable "destination_file_system_id" {
  description = "ID of an existing destination file system or null to let EFS create one"
  type        = string
  default     = null
}

variable "destination_availability_zone_name" {
  description = "Availability zone for a One Zone destination created by EFS, or null for a Regional (multi-AZ) destination"
  type        = string
  default     = null
}

variable "destination_kms_key_id" {
  description = "KMS key for a destination file system created by EFS"
  type        = string
  default     = null
}
