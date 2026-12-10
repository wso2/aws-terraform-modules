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

# Read only secondary member of an Aurora Global Database that inherits the master user and database from the primary
# trivy:ignore:AVD-AWS-0077
resource "aws_rds_cluster" "rds_cluster" {
  cluster_identifier        = var.name
  global_cluster_identifier = var.global_cluster_identifier
  engine                    = var.engine
  engine_version            = var.engine_version
  engine_mode               = "provisioned"
  db_subnet_group_name      = var.db_subnet_group_name
  vpc_security_group_ids    = var.vpc_security_group_ids
  port                      = var.database_port
  # Encrypted cross region secondaries need a key from their own region
  storage_encrypted                   = true
  kms_key_id                          = var.kms_key_id
  iam_database_authentication_enabled = var.iam_database_authentication_enabled
  enabled_cloudwatch_logs_exports     = var.enabled_cloudwatch_log_exports
  engine_lifecycle_support            = var.engine_lifecycle_support
  backup_retention_period             = var.backup_retention_period
  skip_final_snapshot                 = var.skip_final_snapshot
  final_snapshot_identifier           = var.skip_final_snapshot ? null : join("-", [var.name, "final", "snapshot"])
  deletion_protection                 = var.deletion_protection

  dynamic "serverlessv2_scaling_configuration" {
    for_each = var.max_capacity == null ? [] : [1]
    content {
      min_capacity = var.min_capacity
      max_capacity = var.max_capacity
    }
  }

  # AWS sets replication_source_identifier when the cluster joins the global database
  lifecycle {
    ignore_changes = [replication_source_identifier]
  }

  tags = var.tags
}

resource "aws_rds_cluster_instance" "cluster_instances" {
  for_each           = var.cluster_instances
  identifier         = coalesce(each.value.instance_name, "${var.name}-${each.value.name}")
  cluster_identifier = aws_rds_cluster.rds_cluster.id
  instance_class     = each.value.instance_class
  engine             = aws_rds_cluster.rds_cluster.engine
  engine_version     = aws_rds_cluster.rds_cluster.engine_version
  tags               = var.tags
}
