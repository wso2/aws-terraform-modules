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

output "secret_id" {
  value      = local.create_secret ? aws_secretsmanager_secret.secretsmanager_secret[0].id : var.existing_secret_id
  depends_on = [aws_secretsmanager_secret.secretsmanager_secret]
}
output "secret_arn" {
  value      = one(aws_secretsmanager_secret.secretsmanager_secret[*].arn)
  depends_on = [aws_secretsmanager_secret.secretsmanager_secret]
}
output "secret_version" {
  value      = one(concat(aws_secretsmanager_secret_version.secretsmanager_secret_version[*].version_id, aws_secretsmanager_secret_version.secretsmanager_secret_version_unmanaged[*].version_id, aws_secretsmanager_secret_version.existing_secret_version[*].version_id))
  depends_on = [aws_secretsmanager_secret.secretsmanager_secret]
}
output "secret_name" {
  value      = one(aws_secretsmanager_secret.secretsmanager_secret[*].name)
  depends_on = [aws_secretsmanager_secret.secretsmanager_secret]
}
