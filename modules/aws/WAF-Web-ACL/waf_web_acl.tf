# -------------------------------------------------------------------------------------
#
# Copyright (c) 2025, WSO2 LLC. (https://www.wso2.com) All Rights Reserved.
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

resource "aws_wafv2_web_acl" "web_acl" {
  name        = var.name
  scope       = var.scope
  description = var.description

  tags = var.tags

  visibility_config {
    cloudwatch_metrics_enabled = var.cloudwatch_metrics_enabled
    metric_name                = var.cloudwatch_metric_name
    sampled_requests_enabled   = var.sampled_requests_enabled
  }

  default_action {
    dynamic "allow" {
      for_each = var.default_action.type == "allow" ? [1] : []
      content {
        dynamic "custom_request_handling" {
          for_each = var.default_action.insert_header != null ? [1] : []
          content {
            insert_header {
              name  = var.default_action.insert_header.name
              value = var.default_action.insert_header.value
            }
          }
        }
      }
    }
    dynamic "block" {
      for_each = var.default_action.type == "block" ? [1] : []
      content {
        dynamic "custom_response" {
          for_each = var.default_action.response_header != null ? [1] : []
          content {
            custom_response_body_key = var.default_action.custom_response_body_key
            response_code            = var.default_action.response_code
            response_header {
              name  = var.default_action.response_header.name
              value = var.default_action.response_header.value
            }
          }
        }
      }
    }
  }

  dynamic "custom_response_body" {
    for_each = var.custom_response_body != null ? tomap(var.custom_response_body) : {}

    content {
      content      = custom_response_body.value.content
      content_type = custom_response_body.value.content_type
      key          = custom_response_body.value.key
    }
  }

  dynamic "rule" {
    for_each = var.rules

    content {
      name     = rule.value.name
      priority = rule.value.priority
      dynamic "action" {
        for_each = rule.value.action != null ? [rule.value.action] : []

        content {
          dynamic "allow" {
            for_each = action.value.type == "allow" ? [1] : []
            content {
              dynamic "custom_request_handling" {
                for_each = action.value.insert_header != null ? [1] : []
                content {
                  insert_header {
                    name  = action.value.insert_header.name
                    value = action.value.insert_header.value
                  }
                }
              }
            }
          }
          dynamic "block" {
            for_each = action.value.type == "block" ? [1] : []
            content {
              dynamic "custom_response" {
                for_each = action.value.response_header != null ? [1] : []
                content {
                  custom_response_body_key = action.value.custom_response_body_key
                  response_code            = action.value.response_code
                  response_header {
                    name  = action.value.response_header.name
                    value = action.value.response_header.value
                  }
                }
              }
            }
          }
          # count is non-terminating: the request is tallied and evaluation
          # continues. Used for label-generation rules (e.g. a geo_match rule
          # whose only job is to make WAF emit
          # awswaf:clientip:geo:region:<ISO-3166-2> labels for later
          # label_match_statement rules).
          dynamic "count" {
            for_each = action.value.type == "count" ? [1] : []
            content {}
          }
        }
      }

      dynamic "rule_label" {
        for_each = rule.value.rule_labels
        content {
          name = rule_label.value
        }
      }

      dynamic "override_action" {
        for_each = rule.value.override_action != null ? [rule.value.override_action] : []
        content {
          dynamic "count" {
            for_each = override_action.value.type == "count" ? [1] : []
            content {}
          }
          dynamic "none" {
            for_each = override_action.value.type == "none" ? [1] : []
            content {}
          }
        }
      }

      statement {
        dynamic "not_statement" {
          for_each = rule.value.allowed_ip_set_arn != null ? [1] : []
          content {
            statement {
              ip_set_reference_statement {
                arn = rule.value.allowed_ip_set_arn
              }
            }
          }
        }
        dynamic "ip_set_reference_statement" {
          for_each = rule.value.blocked_ip_set_arn != null ? [1] : []
          content {
            arn = rule.value.blocked_ip_set_arn
          }
        }
        dynamic "byte_match_statement" {
          for_each = rule.value.host_header != null ? [1] : []
          content {
            search_string = rule.value.host_header
            field_to_match {
              single_header {
                name = "host"
              }
            }
            text_transformation {
              priority = 0
              type     = "LOWERCASE"
            }
            positional_constraint = "EXACTLY"
          }
        }

        dynamic "managed_rule_group_statement" {
          for_each = rule.value.managed_rule_group_statement != null ? [rule.value.managed_rule_group_statement] : []
          content {
            name        = managed_rule_group_statement.value.name
            vendor_name = managed_rule_group_statement.value.vendor_name

            dynamic "rule_action_override" {
              for_each = managed_rule_group_statement.value.rule_action_overrides != null ? managed_rule_group_statement.value.rule_action_overrides : []
              content {
                name = rule_action_override.value.name
                action_to_use {
                  dynamic "count" {
                    for_each = rule_action_override.value.action == "count" ? [1] : []
                    content {}
                  }
                  dynamic "allow" {
                    for_each = rule_action_override.value.action == "allow" ? [1] : []
                    content {}
                  }
                  dynamic "block" {
                    for_each = rule_action_override.value.action == "block" ? [1] : []
                    content {}
                  }
                }
              }
            }

            dynamic "scope_down_statement" {
              for_each = try(managed_rule_group_statement.value.scope_down_statement, null) != null ? [managed_rule_group_statement.value.scope_down_statement] : []
              content {
                # Direct byte_match_statement at the top of scope_down_statement
                dynamic "byte_match_statement" {
                  for_each = scope_down_statement.value.byte_match_statement != null ? [scope_down_statement.value.byte_match_statement] : []
                  content {
                    search_string         = byte_match_statement.value.search_string
                    positional_constraint = byte_match_statement.value.positional_constraint
                    field_to_match {
                      dynamic "uri_path" {
                        for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                        content {}
                      }
                      dynamic "single_header" {
                        for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                        content {
                          name = single_header.value
                        }
                      }
                    }
                    text_transformation {
                      priority = byte_match_statement.value.text_transformation.priority
                      type     = byte_match_statement.value.text_transformation.type
                    }
                  }
                }

                # Direct ip_set_reference_statement at the top of scope_down_statement
                dynamic "ip_set_reference_statement" {
                  for_each = scope_down_statement.value.ip_set_reference_statement != null ? [scope_down_statement.value.ip_set_reference_statement] : []
                  content {
                    arn = ip_set_reference_statement.value.arn
                  }
                }

                # Direct and_statement at the top of scope_down_statement
                dynamic "and_statement" {
                  for_each = scope_down_statement.value.and_statement != null ? [scope_down_statement.value.and_statement] : []
                  content {
                    dynamic "statement" {
                      for_each = and_statement.value.statements
                      content {
                        dynamic "byte_match_statement" {
                          for_each = statement.value.byte_match_statement != null ? [statement.value.byte_match_statement] : []
                          content {
                            search_string         = byte_match_statement.value.search_string
                            positional_constraint = byte_match_statement.value.positional_constraint
                            field_to_match {
                              dynamic "uri_path" {
                                for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                                content {}
                              }
                              dynamic "single_header" {
                                for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                                content {
                                  name = single_header.value
                                }
                              }
                            }
                            text_transformation {
                              priority = byte_match_statement.value.text_transformation.priority
                              type     = byte_match_statement.value.text_transformation.type
                            }
                          }
                        }
                        dynamic "ip_set_reference_statement" {
                          for_each = statement.value.ip_set_reference_statement != null ? [statement.value.ip_set_reference_statement] : []
                          content {
                            arn = ip_set_reference_statement.value.arn
                          }
                        }
                      }
                    }
                  }
                }

                # Direct or_statement at the top of scope_down_statement
                dynamic "or_statement" {
                  for_each = scope_down_statement.value.or_statement != null ? [scope_down_statement.value.or_statement] : []
                  content {
                    dynamic "statement" {
                      for_each = or_statement.value.statements
                      content {
                        dynamic "byte_match_statement" {
                          for_each = statement.value.byte_match_statement != null ? [statement.value.byte_match_statement] : []
                          content {
                            search_string         = byte_match_statement.value.search_string
                            positional_constraint = byte_match_statement.value.positional_constraint
                            field_to_match {
                              dynamic "uri_path" {
                                for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                                content {}
                              }
                              dynamic "single_header" {
                                for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                                content {
                                  name = single_header.value
                                }
                              }
                            }
                            text_transformation {
                              priority = byte_match_statement.value.text_transformation.priority
                              type     = byte_match_statement.value.text_transformation.type
                            }
                          }
                        }
                        dynamic "ip_set_reference_statement" {
                          for_each = statement.value.ip_set_reference_statement != null ? [statement.value.ip_set_reference_statement] : []
                          content {
                            arn = ip_set_reference_statement.value.arn
                          }
                        }
                      }
                    }
                  }
                }

                # not_statement wrapping a byte_match_statement, ip_set_reference_statement,
                # and_statement, or or_statement
                dynamic "not_statement" {
                  for_each = scope_down_statement.value.not_statement != null ? [scope_down_statement.value.not_statement] : []
                  content {
                    statement {
                      dynamic "byte_match_statement" {
                        for_each = not_statement.value.byte_match_statement != null ? [not_statement.value.byte_match_statement] : []
                        content {
                          search_string         = byte_match_statement.value.search_string
                          positional_constraint = byte_match_statement.value.positional_constraint
                          field_to_match {
                            dynamic "uri_path" {
                              for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                              content {}
                            }
                            dynamic "single_header" {
                              for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                              content {
                                name = single_header.value
                              }
                            }
                          }
                          text_transformation {
                            priority = byte_match_statement.value.text_transformation.priority
                            type     = byte_match_statement.value.text_transformation.type
                          }
                        }
                      }
                      dynamic "ip_set_reference_statement" {
                        for_each = not_statement.value.ip_set_reference_statement != null ? [not_statement.value.ip_set_reference_statement] : []
                        content {
                          arn = ip_set_reference_statement.value.arn
                        }
                      }
                      dynamic "and_statement" {
                        for_each = not_statement.value.and_statement != null ? [not_statement.value.and_statement] : []
                        content {
                          dynamic "statement" {
                            for_each = and_statement.value.statements
                            content {
                              dynamic "byte_match_statement" {
                                for_each = statement.value.byte_match_statement != null ? [statement.value.byte_match_statement] : []
                                content {
                                  search_string         = byte_match_statement.value.search_string
                                  positional_constraint = byte_match_statement.value.positional_constraint
                                  field_to_match {
                                    dynamic "uri_path" {
                                      for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                                      content {}
                                    }
                                    dynamic "single_header" {
                                      for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                                      content {
                                        name = single_header.value
                                      }
                                    }
                                  }
                                  text_transformation {
                                    priority = byte_match_statement.value.text_transformation.priority
                                    type     = byte_match_statement.value.text_transformation.type
                                  }
                                }
                              }
                              dynamic "ip_set_reference_statement" {
                                for_each = statement.value.ip_set_reference_statement != null ? [statement.value.ip_set_reference_statement] : []
                                content {
                                  arn = ip_set_reference_statement.value.arn
                                }
                              }
                            }
                          }
                        }
                      }
                      dynamic "or_statement" {
                        for_each = not_statement.value.or_statement != null ? [not_statement.value.or_statement] : []
                        content {
                          dynamic "statement" {
                            for_each = or_statement.value.statements
                            content {
                              dynamic "byte_match_statement" {
                                for_each = statement.value.byte_match_statement != null ? [statement.value.byte_match_statement] : []
                                content {
                                  search_string         = byte_match_statement.value.search_string
                                  positional_constraint = byte_match_statement.value.positional_constraint
                                  field_to_match {
                                    dynamic "uri_path" {
                                      for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                                      content {}
                                    }
                                    dynamic "single_header" {
                                      for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                                      content {
                                        name = single_header.value
                                      }
                                    }
                                  }
                                  text_transformation {
                                    priority = byte_match_statement.value.text_transformation.priority
                                    type     = byte_match_statement.value.text_transformation.type
                                  }
                                }
                              }
                              dynamic "ip_set_reference_statement" {
                                for_each = statement.value.ip_set_reference_statement != null ? [statement.value.ip_set_reference_statement] : []
                                content {
                                  arn = ip_set_reference_statement.value.arn
                                }
                              }
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }

        dynamic "rate_based_statement" {
          for_each = rule.value.rate_based_statement != null ? [rule.value.rate_based_statement] : []
          content {
            limit                 = rate_based_statement.value.limit
            aggregate_key_type    = rate_based_statement.value.aggregate_key_type
            evaluation_window_sec = rate_based_statement.value.evaluation_window_sec

            dynamic "custom_key" {
              for_each = rate_based_statement.value.custom_keys
              content {
                dynamic "ip" {
                  for_each = custom_key.value.ip ? [1] : []
                  content {}
                }
                dynamic "label_namespace" {
                  for_each = custom_key.value.label_namespace != null ? [custom_key.value.label_namespace] : []
                  content {
                    namespace = label_namespace.value
                  }
                }
              }
            }

            # Optional scope-down: label_match_statement (count only labelled
            # requests), ip_set_reference_statement directly, not_statement
            # wrapping one (exempt trusted source IPs from the rate limit), or
            # uri_path_scoped_statement (rate-limit a URI path prefix).
            # Validations 9/10 enforce exactly one branch.
            dynamic "scope_down_statement" {
              for_each = rate_based_statement.value.scope_down_statement != null ? [rate_based_statement.value.scope_down_statement] : []
              content {
                dynamic "label_match_statement" {
                  for_each = scope_down_statement.value.label_match_statement != null ? [scope_down_statement.value.label_match_statement] : []
                  content {
                    scope = label_match_statement.value.scope
                    key   = label_match_statement.value.key
                  }
                }
                dynamic "ip_set_reference_statement" {
                  for_each = scope_down_statement.value.ip_set_reference_statement != null ? [scope_down_statement.value.ip_set_reference_statement] : []
                  content {
                    arn = ip_set_reference_statement.value.arn
                  }
                }
                dynamic "not_statement" {
                  for_each = scope_down_statement.value.not_statement != null ? [scope_down_statement.value.not_statement] : []
                  content {
                    statement {
                      ip_set_reference_statement {
                        arn = not_statement.value.ip_set_reference_statement.arn
                      }
                    }
                  }
                }

                # uri_path_scoped_statement with only uri_path_prefix set:
                # a bare byte_match. AWS WAF rejects an and_statement with
                # fewer than 2 nested statements, so the single-component
                # case cannot reuse the AND rendering below.
                dynamic "byte_match_statement" {
                  for_each = (
                    scope_down_statement.value.uri_path_scoped_statement != null
                    && scope_down_statement.value.uri_path_scoped_statement.host_header == null
                    && length(scope_down_statement.value.uri_path_scoped_statement.excluded_uri_path_prefixes) == 0
                    && scope_down_statement.value.uri_path_scoped_statement.exempt_ip_set_arn == null
                  ) ? [scope_down_statement.value.uri_path_scoped_statement] : []
                  content {
                    search_string         = byte_match_statement.value.uri_path_prefix
                    positional_constraint = "STARTS_WITH"
                    field_to_match {
                      uri_path {}
                    }
                    text_transformation {
                      priority = 0
                      type     = "URL_DECODE"
                    }
                    text_transformation {
                      priority = 1
                      type     = "NORMALIZE_PATH_WIN"
                    }
                    text_transformation {
                      priority = 2
                      type     = "LOWERCASE"
                    }
                  }
                }

                # uri_path_scoped_statement with at least one optional field
                # set: renders
                #   AND(byte_match uri STARTS_WITH uri_path_prefix,
                #       [byte_match host EXACTLY host_header,]
                #       [NOT(byte_match uri STARTS_WITH excluded prefix), ...]
                #       [NOT(ip_set_reference exempt_ip_set_arn)])
                # so only in-scope requests count toward (and are affected
                # by) the rate limit. Each excluded prefix is emitted as its
                # own NOT-wrapped AND-sibling (rather than NOT(OR(...))) so
                # the shape works uniformly for 0, 1, or N exclusions
                # without tripping AWS WAF's ≥2-statements-per-OR
                # requirement.
                dynamic "and_statement" {
                  for_each = (
                    scope_down_statement.value.uri_path_scoped_statement != null
                    && !(
                      scope_down_statement.value.uri_path_scoped_statement.host_header == null
                      && length(scope_down_statement.value.uri_path_scoped_statement.excluded_uri_path_prefixes) == 0
                      && scope_down_statement.value.uri_path_scoped_statement.exempt_ip_set_arn == null
                    )
                  ) ? [scope_down_statement.value.uri_path_scoped_statement] : []
                  content {
                    statement {
                      byte_match_statement {
                        search_string         = and_statement.value.uri_path_prefix
                        positional_constraint = "STARTS_WITH"
                        field_to_match {
                          uri_path {}
                        }
                        text_transformation {
                          priority = 0
                          type     = "URL_DECODE"
                        }
                        text_transformation {
                          priority = 1
                          type     = "NORMALIZE_PATH_WIN"
                        }
                        text_transformation {
                          priority = 2
                          type     = "LOWERCASE"
                        }
                      }
                    }
                    dynamic "statement" {
                      for_each = and_statement.value.host_header != null ? [and_statement.value.host_header] : []
                      content {
                        byte_match_statement {
                          search_string         = statement.value
                          positional_constraint = "EXACTLY"
                          field_to_match {
                            single_header {
                              name = "host"
                            }
                          }
                          text_transformation {
                            priority = 0
                            type     = "LOWERCASE"
                          }
                        }
                      }
                    }
                    dynamic "statement" {
                      for_each = and_statement.value.excluded_uri_path_prefixes
                      content {
                        not_statement {
                          statement {
                            byte_match_statement {
                              search_string         = statement.value
                              positional_constraint = "STARTS_WITH"
                              field_to_match {
                                uri_path {}
                              }
                              text_transformation {
                                priority = 0
                                type     = "URL_DECODE"
                              }
                              text_transformation {
                                priority = 1
                                type     = "NORMALIZE_PATH_WIN"
                              }
                              text_transformation {
                                priority = 2
                                type     = "LOWERCASE"
                              }
                            }
                          }
                        }
                      }
                    }
                    dynamic "statement" {
                      for_each = and_statement.value.exempt_ip_set_arn != null ? [and_statement.value.exempt_ip_set_arn] : []
                      content {
                        not_statement {
                          statement {
                            ip_set_reference_statement {
                              arn = statement.value
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
        dynamic "geo_match_statement" {
          for_each = rule.value.geo_match_statement != null ? [rule.value.geo_match_statement] : []
          content {
            country_codes = geo_match_statement.value.country_codes
          }
        }
        dynamic "label_match_statement" {
          for_each = rule.value.label_match_statement != null ? [rule.value.label_match_statement] : []
          content {
            scope = label_match_statement.value.scope
            key   = label_match_statement.value.key
          }
        }
        dynamic "and_statement" {
          for_each = rule.value.and_statement != null ? [rule.value.and_statement] : []
          content {
            dynamic "statement" {
              for_each = and_statement.value.statements
              content {

                # 1. Handle direct byte_match_statement
                dynamic "byte_match_statement" {
                  for_each = statement.value.byte_match_statement != null ? [statement.value.byte_match_statement] : []
                  content {
                    search_string         = byte_match_statement.value.search_string
                    positional_constraint = byte_match_statement.value.positional_constraint
                    field_to_match {
                      dynamic "uri_path" {
                        for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                        content {}
                      }
                      dynamic "single_header" {
                        for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                        content {
                          name = single_header.value
                        }
                      }
                    }
                    text_transformation {
                      priority = byte_match_statement.value.text_transformation.priority
                      type     = byte_match_statement.value.text_transformation.type
                    }
                  }
                }

                # 2. Handle nested not_statement
                dynamic "not_statement" {
                  for_each = statement.value.not_statement != null ? [statement.value.not_statement] : []
                  content {
                    statement {
                      dynamic "byte_match_statement" {
                        for_each = not_statement.value.byte_match_statement != null ? [not_statement.value.byte_match_statement] : []
                        content {
                          search_string         = byte_match_statement.value.search_string
                          positional_constraint = byte_match_statement.value.positional_constraint
                          field_to_match {
                            dynamic "uri_path" {
                              for_each = byte_match_statement.value.field_to_match.uri_path == true ? [1] : []
                              content {}
                            }
                            dynamic "single_header" {
                              for_each = byte_match_statement.value.field_to_match.single_header != null ? [byte_match_statement.value.field_to_match.single_header] : []
                              content {
                                name = single_header.value
                              }
                            }
                          }
                          text_transformation {
                            priority = byte_match_statement.value.text_transformation.priority
                            type     = byte_match_statement.value.text_transformation.type
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }

        # labeled_host_scoped_block_statement: renders
        #   AND(label_match_statement,
        #       NOT(byte_match host ENDS_WITH suffixes[0]),
        #       NOT(byte_match host ENDS_WITH suffixes[1]), ...)
        # so the rule's action only fires on requests carrying the label AND
        # whose host header matches NONE of the suffixes. Pairs with a managed
        # rule group whose sub-rule is overridden to `count` so the label is
        # emitted but the managed group itself does not block. A single
        # host_header_suffix yields AND(label, NOT(suffix)), identical to the
        # rendering before host_header_suffixes existed.
        dynamic "and_statement" {
          for_each = rule.value.labeled_host_scoped_block_statement != null ? [rule.value.labeled_host_scoped_block_statement] : []
          content {
            statement {
              label_match_statement {
                scope = "LABEL"
                key   = and_statement.value.label_name
              }
            }
            dynamic "statement" {
              for_each = and_statement.value.host_header_suffix != null ? [and_statement.value.host_header_suffix] : and_statement.value.host_header_suffixes
              iterator = host_suffix
              content {
                not_statement {
                  statement {
                    byte_match_statement {
                      search_string         = host_suffix.value
                      positional_constraint = "ENDS_WITH"
                      field_to_match {
                        single_header {
                          name = "host"
                        }
                      }
                      text_transformation {
                        priority = 0
                        type     = "LOWERCASE"
                      }
                    }
                  }
                }
              }
            }
          }
        }

        # host_scoped_ip_allowlist_block_statement: renders
        #   AND(byte_match host EXACTLY host_header,
        #       NOT(ip_set_reference allowed_ip_set_arn))
        # so the rule's action fires when the request targets a specific host
        # AND its source IP is NOT in the allowed IP set. Pair with
        # action = block to enforce a per-host IP allowlist without changing
        # the WAF's global filter mode.
        dynamic "and_statement" {
          for_each = rule.value.host_scoped_ip_allowlist_block_statement != null ? [rule.value.host_scoped_ip_allowlist_block_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.host_header
                positional_constraint = "EXACTLY"
                field_to_match {
                  single_header {
                    name = "host"
                  }
                }
                text_transformation {
                  priority = 0
                  type     = "LOWERCASE"
                }
              }
            }
            statement {
              not_statement {
                statement {
                  ip_set_reference_statement {
                    arn = and_statement.value.allowed_ip_set_arn
                  }
                }
              }
            }
          }
        }

        # host_scoped_basic_auth_block_statement: renders
        #   AND(byte_match host EXACTLY host_header,
        #       NOT(ip_set_reference allowed_ip_set_arn),
        #       NOT(byte_match authorization EXACTLY authorization_values[0]),
        #       NOT(byte_match authorization EXACTLY authorization_values[1]),
        #       ...)
        # so the rule's action fires when the request targets a specific host,
        # its source IP is NOT in the allowed IP set, and it carries none of
        # the issued Authorization header values. Pair with action = block
        # carrying response_code 401 and a WWW-Authenticate response_header to
        # put an HTTP basic-auth prompt in front of that host while allowlisted
        # source IPs are served straight through. Each credential is emitted as
        # its own NOT-wrapped AND-sibling (rather than NOT(OR(...))) so the
        # shape holds uniformly for 1 or N credentials without tripping AWS
        # WAF's >=2-statements-per-OR requirement. The Authorization match uses
        # text transformation NONE because the base64 credential is
        # case-sensitive; the host match keeps LOWERCASE as elsewhere.
        dynamic "and_statement" {
          for_each = rule.value.host_scoped_basic_auth_block_statement != null ? [rule.value.host_scoped_basic_auth_block_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.host_header
                positional_constraint = "EXACTLY"
                field_to_match {
                  single_header {
                    name = "host"
                  }
                }
                text_transformation {
                  priority = 0
                  type     = "LOWERCASE"
                }
              }
            }
            dynamic "statement" {
              for_each = and_statement.value.allowed_ip_set_arn != null ? [and_statement.value.allowed_ip_set_arn] : []
              content {
                not_statement {
                  statement {
                    ip_set_reference_statement {
                      arn = statement.value
                    }
                  }
                }
              }
            }
            dynamic "statement" {
              for_each = and_statement.value.authorization_values
              content {
                not_statement {
                  statement {
                    byte_match_statement {
                      search_string         = statement.value
                      positional_constraint = "EXACTLY"
                      field_to_match {
                        single_header {
                          name = "authorization"
                        }
                      }
                      text_transformation {
                        priority = 0
                        type     = "NONE"
                      }
                    }
                  }
                }
              }
            }
          }
        }

        # host_scoped_authorization_allow_statement: renders
        #   AND(byte_match host EXACTLY host_header,
        #       byte_match authorization EXACTLY authorization_values[0])
        # for one credential, or
        #   AND(byte_match host EXACTLY host_header,
        #       OR(byte_match authorization EXACTLY authorization_values[i]...))
        # for two or more — a lone credential stays a bare AND-sibling because
        # AWS WAF requires at least 2 statements inside an OR. Pair with
        # action = allow at a priority ahead of an IP-filter block rule so a
        # visitor who answered the basic-auth challenge is not then denied by
        # the IP filter.
        #
        # NOTE: allow terminates Web ACL evaluation, so requests admitted here
        # skip every later rule, managed rule groups included.
        dynamic "and_statement" {
          for_each = rule.value.host_scoped_authorization_allow_statement != null ? [rule.value.host_scoped_authorization_allow_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.host_header
                positional_constraint = "EXACTLY"
                field_to_match {
                  single_header {
                    name = "host"
                  }
                }
                text_transformation {
                  priority = 0
                  type     = "LOWERCASE"
                }
              }
            }
            dynamic "statement" {
              for_each = length(and_statement.value.authorization_values) == 1 ? and_statement.value.authorization_values : []
              content {
                byte_match_statement {
                  search_string         = statement.value
                  positional_constraint = "EXACTLY"
                  field_to_match {
                    single_header {
                      name = "authorization"
                    }
                  }
                  text_transformation {
                    priority = 0
                    type     = "NONE"
                  }
                }
              }
            }
            dynamic "statement" {
              for_each = length(and_statement.value.authorization_values) > 1 ? [1] : []
              content {
                or_statement {
                  dynamic "statement" {
                    iterator = cred
                    for_each = and_statement.value.authorization_values
                    content {
                      byte_match_statement {
                        search_string         = cred.value
                        positional_constraint = "EXACTLY"
                        field_to_match {
                          single_header {
                            name = "authorization"
                          }
                        }
                        text_transformation {
                          priority = 0
                          type     = "NONE"
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }

        # host_and_path_scoped_ip_allowlist_block_statement: renders
        #   AND(byte_match host EXACTLY host_header,
        #       byte_match uri STARTS_WITH uri_path_prefix,
        #       NOT(byte_match uri STARTS_WITH excluded_uri_path_prefixes[0]),
        #       NOT(byte_match uri STARTS_WITH excluded_uri_path_prefixes[1]),
        #       ...
        #       NOT(ip_set_reference allowed_ip_set_arn))
        # so the rule's action fires when the request targets a specific
        # host+path prefix, does NOT fall under any excluded sub-prefix, AND
        # its source IP is NOT in the allowed IP set. Use with action = block
        # to enforce a per-host+path IP allowlist (e.g. lock a single API
        # endpoint to an internal NAT egress range) with the option to carve
        # sub-paths back out of the restriction. Each excluded prefix is
        # emitted as its own NOT-wrapped AND-sibling (rather than NOT(OR(...)))
        # so the shape works uniformly for 0, 1, or N exclusions without
        # tripping AWS WAF's ≥2-statements-per-OR requirement.
        dynamic "and_statement" {
          for_each = rule.value.host_and_path_scoped_ip_allowlist_block_statement != null ? [rule.value.host_and_path_scoped_ip_allowlist_block_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.host_header
                positional_constraint = "EXACTLY"
                field_to_match {
                  single_header {
                    name = "host"
                  }
                }
                text_transformation {
                  priority = 0
                  type     = "LOWERCASE"
                }
              }
            }
            statement {
              byte_match_statement {
                search_string         = and_statement.value.uri_path_prefix
                positional_constraint = "STARTS_WITH"
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "URL_DECODE"
                }
                text_transformation {
                  priority = 1
                  type     = "NORMALIZE_PATH_WIN"
                }
                text_transformation {
                  priority = 2
                  type     = "LOWERCASE"
                }
              }
            }
            dynamic "statement" {
              for_each = coalesce(and_statement.value.excluded_uri_path_prefixes, [])
              content {
                not_statement {
                  statement {
                    byte_match_statement {
                      search_string         = statement.value
                      positional_constraint = "STARTS_WITH"
                      field_to_match {
                        uri_path {}
                      }
                      text_transformation {
                        priority = 0
                        type     = "URL_DECODE"
                      }
                      text_transformation {
                        priority = 1
                        type     = "NORMALIZE_PATH_WIN"
                      }
                      text_transformation {
                        priority = 2
                        type     = "LOWERCASE"
                      }
                    }
                  }
                }
              }
            }
            statement {
              not_statement {
                statement {
                  ip_set_reference_statement {
                    arn = and_statement.value.allowed_ip_set_arn
                  }
                }
              }
            }
          }
        }

        # host_and_path_scoped_statement: renders
        #   AND(byte_match host EXACTLY host_header,
        #       byte_match uri STARTS_WITH uri_path_prefix,
        #       NOT(byte_match uri STARTS_WITH excluded_uri_path_prefixes[0]),
        #       ...)
        # so the rule's action fires when the request targets a specific
        # host+path prefix and does NOT fall under any excluded sub-prefix.
        # Pair with action = allow to exempt a single endpoint on an otherwise
        # IP-restricted host from later-priority filter rules, or with
        # action = block/count for host+path-scoped rules that need no IP-set
        # condition. Each excluded prefix is emitted as its own NOT-wrapped
        # AND-sibling (rather than NOT(OR(...))) so the shape works uniformly
        # for 0, 1, or N exclusions without tripping AWS WAF's
        # >=2-statements-per-OR requirement.
        dynamic "and_statement" {
          for_each = rule.value.host_and_path_scoped_statement != null ? [rule.value.host_and_path_scoped_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.host_header
                positional_constraint = "EXACTLY"
                field_to_match {
                  single_header {
                    name = "host"
                  }
                }
                text_transformation {
                  priority = 0
                  type     = "LOWERCASE"
                }
              }
            }
            statement {
              byte_match_statement {
                search_string         = and_statement.value.uri_path_prefix
                positional_constraint = "STARTS_WITH"
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "URL_DECODE"
                }
                text_transformation {
                  priority = 1
                  type     = "NORMALIZE_PATH_WIN"
                }
                text_transformation {
                  priority = 2
                  type     = "LOWERCASE"
                }
              }
            }
            dynamic "statement" {
              for_each = coalesce(and_statement.value.excluded_uri_path_prefixes, [])
              content {
                not_statement {
                  statement {
                    byte_match_statement {
                      search_string         = statement.value
                      positional_constraint = "STARTS_WITH"
                      field_to_match {
                        uri_path {}
                      }
                      text_transformation {
                        priority = 0
                        type     = "URL_DECODE"
                      }
                      text_transformation {
                        priority = 1
                        type     = "NORMALIZE_PATH_WIN"
                      }
                      text_transformation {
                        priority = 2
                        type     = "LOWERCASE"
                      }
                    }
                  }
                }
              }
            }
          }
        }

        # labeled_request_scoped_block_statement: renders
        #   AND(label_match label_names[0],
        #       NOT(AND(<exempt condition>, <exempt condition>, ...)),
        #       NOT(AND(...)), ...)
        # with one NOT per exempt scope (De Morgan: NOT(S1 OR S2) is
        # NOT(S1) AND NOT(S2), which keeps the nesting depth of a single
        # scope), OR(label_match ...) for two or more labels and
        # NOT(<exempt condition>) when a scope carries exactly one, since
        # AWS WAF rejects an AND or OR holding fewer than 2 statements. The
        # rule's action fires on requests carrying any of the labels unless
        # they match EVERY exempt condition of ANY scope. The conditions are
        # built in locals.tf, in a fixed order (host, path, method, query
        # string, body), so adding an optional condition to a scope does not
        # reshuffle the rendering of the ones already there, and a rule using
        # the exempt_* fields (one scope) renders as before exempt_scopes
        # existed. Path matches apply URL_DECODE then NORMALIZE_PATH, so
        # neither "../" segments nor percent-encoded ones ("%2F..%2F") can
        # reach the exemption.
        dynamic "and_statement" {
          for_each = rule.value.labeled_request_scoped_block_statement != null ? [rule.value.labeled_request_scoped_block_statement] : []
          content {
            dynamic "statement" {
              for_each = length(and_statement.value.label_names) == 1 ? and_statement.value.label_names : []
              iterator = label
              content {
                label_match_statement {
                  scope = "LABEL"
                  key   = label.value
                }
              }
            }
            dynamic "statement" {
              for_each = length(and_statement.value.label_names) > 1 ? [and_statement.value.label_names] : []
              iterator = labels
              content {
                or_statement {
                  dynamic "statement" {
                    for_each = labels.value
                    iterator = label
                    content {
                      label_match_statement {
                        scope = "LABEL"
                        key   = label.value
                      }
                    }
                  }
                }
              }
            }
            dynamic "statement" {
              for_each = local.labeled_request_scoped_exempt_scopes[rule.key]
              iterator = scope
              content {
                not_statement {
                  statement {
                    dynamic "byte_match_statement" {
                      for_each = [for c in scope.value : c if length(scope.value) == 1 && c.type == "byte_match"]
                      iterator = cond
                      content {
                        search_string         = cond.value.match
                        positional_constraint = cond.value.constraint
                        field_to_match {
                          dynamic "uri_path" {
                            for_each = cond.value.field == "uri_path" ? [1] : []
                            content {}
                          }
                          dynamic "query_string" {
                            for_each = cond.value.field == "query_string" ? [1] : []
                            content {}
                          }
                          dynamic "method" {
                            for_each = cond.value.field == "method" ? [1] : []
                            content {}
                          }
                          dynamic "body" {
                            for_each = cond.value.field == "body" ? [1] : []
                            content {
                              oversize_handling = "NO_MATCH"
                            }
                          }
                          dynamic "single_header" {
                            for_each = cond.value.field == "host" ? [1] : []
                            content {
                              name = "host"
                            }
                          }
                        }
                        dynamic "text_transformation" {
                          for_each = cond.value.transformations
                          content {
                            priority = text_transformation.key
                            type     = text_transformation.value
                          }
                        }
                      }
                    }
                    dynamic "regex_match_statement" {
                      for_each = [for c in scope.value : c if length(scope.value) == 1 && c.type == "regex_match"]
                      iterator = cond
                      content {
                        regex_string = cond.value.match
                        field_to_match {
                          dynamic "uri_path" {
                            for_each = cond.value.field == "uri_path" ? [1] : []
                            content {}
                          }
                          dynamic "query_string" {
                            for_each = cond.value.field == "query_string" ? [1] : []
                            content {}
                          }
                          dynamic "method" {
                            for_each = cond.value.field == "method" ? [1] : []
                            content {}
                          }
                          dynamic "body" {
                            for_each = cond.value.field == "body" ? [1] : []
                            content {
                              oversize_handling = "NO_MATCH"
                            }
                          }
                          dynamic "single_header" {
                            for_each = cond.value.field == "host" ? [1] : []
                            content {
                              name = "host"
                            }
                          }
                        }
                        dynamic "text_transformation" {
                          for_each = cond.value.transformations
                          content {
                            priority = text_transformation.key
                            type     = text_transformation.value
                          }
                        }
                      }
                    }
                    dynamic "and_statement" {
                      for_each = length(scope.value) > 1 ? [scope.value] : []
                      iterator = conds
                      content {
                        dynamic "statement" {
                          for_each = conds.value
                          iterator = cond
                          content {
                            dynamic "byte_match_statement" {
                              for_each = cond.value.type == "byte_match" ? [cond.value] : []
                              iterator = m
                              content {
                                search_string         = m.value.match
                                positional_constraint = m.value.constraint
                                field_to_match {
                                  dynamic "uri_path" {
                                    for_each = m.value.field == "uri_path" ? [1] : []
                                    content {}
                                  }
                                  dynamic "query_string" {
                                    for_each = cond.value.field == "query_string" ? [1] : []
                                    content {}
                                  }
                                  dynamic "method" {
                                    for_each = cond.value.field == "method" ? [1] : []
                                    content {}
                                  }
                                  dynamic "body" {
                                    for_each = cond.value.field == "body" ? [1] : []
                                    content {
                                      oversize_handling = "NO_MATCH"
                                    }
                                  }
                                  dynamic "single_header" {
                                    for_each = cond.value.field == "host" ? [1] : []
                                    content {
                                      name = "host"
                                    }
                                  }
                                }
                                dynamic "text_transformation" {
                                  for_each = cond.value.transformations
                                  content {
                                    priority = text_transformation.key
                                    type     = text_transformation.value
                                  }
                                }
                              }
                            }
                            dynamic "regex_match_statement" {
                              for_each = cond.value.type == "regex_match" ? [cond.value] : []
                              iterator = m
                              content {
                                regex_string = m.value.match
                                field_to_match {
                                  dynamic "uri_path" {
                                    for_each = m.value.field == "uri_path" ? [1] : []
                                    content {}
                                  }
                                  dynamic "query_string" {
                                    for_each = cond.value.field == "query_string" ? [1] : []
                                    content {}
                                  }
                                  dynamic "method" {
                                    for_each = cond.value.field == "method" ? [1] : []
                                    content {}
                                  }
                                  dynamic "body" {
                                    for_each = cond.value.field == "body" ? [1] : []
                                    content {
                                      oversize_handling = "NO_MATCH"
                                    }
                                  }
                                  dynamic "single_header" {
                                    for_each = cond.value.field == "host" ? [1] : []
                                    content {
                                      name = "host"
                                    }
                                  }
                                }
                                dynamic "text_transformation" {
                                  for_each = cond.value.transformations
                                  content {
                                    priority = text_transformation.key
                                    type     = text_transformation.value
                                  }
                                }
                              }
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }

        # uri_path_scoped_body_regex_statement: renders
        #   AND(byte_match uri_path STARTS_WITH uri_path_prefix,
        #       regex_match body regex_string)
        # with the same path transformations as the request-scoped exemption
        # (URL_DECODE, NORMALIZE_PATH) and the body's text transformations
        # applied in list order, so the
        # rule's action fires when a request to the path prefix carries a body
        # matching the pattern.
        dynamic "and_statement" {
          for_each = rule.value.uri_path_scoped_body_regex_statement != null ? [rule.value.uri_path_scoped_body_regex_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.uri_path_prefix
                positional_constraint = "STARTS_WITH"
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "URL_DECODE"
                }
                text_transformation {
                  priority = 1
                  type     = "NORMALIZE_PATH"
                }
              }
            }
            statement {
              regex_match_statement {
                regex_string = and_statement.value.regex_string
                field_to_match {
                  body {
                    oversize_handling = and_statement.value.oversize_handling
                  }
                }
                dynamic "text_transformation" {
                  for_each = and_statement.value.text_transformations
                  content {
                    priority = text_transformation.key
                    type     = text_transformation.value
                  }
                }
              }
            }
          }
        }

        # uri_path_scoped_query_string_regex_statement: renders
        #   AND(byte_match uri_path STARTS_WITH uri_path_prefix,
        #       regex_match query_string regex_string)
        # the query-string counterpart of the body rule above, with the same
        # path transformations (URL_DECODE, NORMALIZE_PATH) and the query
        # string's own text transformations applied in list order, so the
        # rule's action fires when a request to the path prefix carries a
        # query string matching the pattern. WAF inspects the whole query
        # string, so there is no oversize handling here.
        dynamic "and_statement" {
          for_each = rule.value.uri_path_scoped_query_string_regex_statement != null ? [rule.value.uri_path_scoped_query_string_regex_statement] : []
          content {
            statement {
              byte_match_statement {
                search_string         = and_statement.value.uri_path_prefix
                positional_constraint = "STARTS_WITH"
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "URL_DECODE"
                }
                text_transformation {
                  priority = 1
                  type     = "NORMALIZE_PATH"
                }
              }
            }
            statement {
              regex_match_statement {
                regex_string = and_statement.value.regex_string
                field_to_match {
                  query_string {}
                }
                dynamic "text_transformation" {
                  for_each = and_statement.value.text_transformations
                  content {
                    priority = text_transformation.key
                    type     = text_transformation.value
                  }
                }
              }
            }
          }
        }

        # multi_field_regex_statement: renders one regex over several request
        # fields, OR-ed, optionally behind a trusted-IP skip:
        #   with exempt_ip_set_arn:    AND(NOT(ip_set_reference), OR(regex_match <field>, ...))
        #   without exempt_ip_set_arn: OR(regex_match <field>, ...)
        # One field renders its regex_match directly (inside the AND, or as
        # the rule's statement), as AWS WAF needs two or more statements in an
        # AND or OR. Field specs come from local.multi_field_regex_fields.
        dynamic "and_statement" {
          for_each = try(rule.value.multi_field_regex_statement.exempt_ip_set_arn, null) != null ? [1] : []
          content {
            statement {
              not_statement {
                statement {
                  ip_set_reference_statement {
                    arn = rule.value.multi_field_regex_statement.exempt_ip_set_arn
                  }
                }
              }
            }
            statement {
              dynamic "or_statement" {
                for_each = length(local.multi_field_regex_fields[rule.key]) > 1 ? [1] : []
                content {
                  dynamic "statement" {
                    for_each = local.multi_field_regex_fields[rule.key]
                    iterator = field
                    content {
                      regex_match_statement {
                        regex_string = rule.value.multi_field_regex_statement.regex_string
                        field_to_match {
                          dynamic "body" {
                            for_each = field.value.field == "body" ? [1] : []
                            content {
                              oversize_handling = rule.value.multi_field_regex_statement.oversize_handling
                            }
                          }
                          dynamic "query_string" {
                            for_each = field.value.field == "query_string" ? [1] : []
                            content {}
                          }
                          dynamic "uri_path" {
                            for_each = field.value.field == "uri_path" ? [1] : []
                            content {}
                          }
                        }
                        dynamic "text_transformation" {
                          for_each = field.value.transformations
                          content {
                            priority = text_transformation.key
                            type     = text_transformation.value
                          }
                        }
                      }
                    }
                  }
                }
              }
              dynamic "regex_match_statement" {
                for_each = length(local.multi_field_regex_fields[rule.key]) == 1 ? local.multi_field_regex_fields[rule.key] : []
                iterator = field
                content {
                  regex_string = rule.value.multi_field_regex_statement.regex_string
                  field_to_match {
                    dynamic "body" {
                      for_each = field.value.field == "body" ? [1] : []
                      content {
                        oversize_handling = rule.value.multi_field_regex_statement.oversize_handling
                      }
                    }
                    dynamic "query_string" {
                      for_each = field.value.field == "query_string" ? [1] : []
                      content {}
                    }
                    dynamic "uri_path" {
                      for_each = field.value.field == "uri_path" ? [1] : []
                      content {}
                    }
                  }
                  dynamic "text_transformation" {
                    for_each = field.value.transformations
                    content {
                      priority = text_transformation.key
                      type     = text_transformation.value
                    }
                  }
                }
              }
            }
          }
        }
        dynamic "or_statement" {
          for_each = try(rule.value.multi_field_regex_statement, null) != null && try(rule.value.multi_field_regex_statement.exempt_ip_set_arn, null) == null && length(try(local.multi_field_regex_fields[rule.key], [])) > 1 ? [1] : []
          content {
            dynamic "statement" {
              for_each = local.multi_field_regex_fields[rule.key]
              iterator = field
              content {
                regex_match_statement {
                  regex_string = rule.value.multi_field_regex_statement.regex_string
                  field_to_match {
                    dynamic "body" {
                      for_each = field.value.field == "body" ? [1] : []
                      content {
                        oversize_handling = rule.value.multi_field_regex_statement.oversize_handling
                      }
                    }
                    dynamic "query_string" {
                      for_each = field.value.field == "query_string" ? [1] : []
                      content {}
                    }
                    dynamic "uri_path" {
                      for_each = field.value.field == "uri_path" ? [1] : []
                      content {}
                    }
                  }
                  dynamic "text_transformation" {
                    for_each = field.value.transformations
                    content {
                      priority = text_transformation.key
                      type     = text_transformation.value
                    }
                  }
                }
              }
            }
          }
        }
        dynamic "regex_match_statement" {
          for_each = try(rule.value.multi_field_regex_statement, null) != null && try(rule.value.multi_field_regex_statement.exempt_ip_set_arn, null) == null && length(try(local.multi_field_regex_fields[rule.key], [])) == 1 ? local.multi_field_regex_fields[rule.key] : []
          iterator = field
          content {
            regex_string = rule.value.multi_field_regex_statement.regex_string
            field_to_match {
              dynamic "body" {
                for_each = field.value.field == "body" ? [1] : []
                content {
                  oversize_handling = rule.value.multi_field_regex_statement.oversize_handling
                }
              }
              dynamic "query_string" {
                for_each = field.value.field == "query_string" ? [1] : []
                content {}
              }
              dynamic "uri_path" {
                for_each = field.value.field == "uri_path" ? [1] : []
                content {}
              }
            }
            dynamic "text_transformation" {
              for_each = field.value.transformations
              content {
                priority = text_transformation.key
                type     = text_transformation.value
              }
            }
          }
        }

        # uri_path_regex_match_statement with no exclusion or IP set: the regex alone.
        dynamic "regex_match_statement" {
          for_each = try(rule.value.uri_path_regex_match_statement, null) != null && try(rule.value.uri_path_regex_match_statement.exclude_regex_string, null) == null && try(rule.value.uri_path_regex_match_statement.ip_set_arn, null) == null ? [rule.value.uri_path_regex_match_statement] : []
          content {
            regex_string = regex_match_statement.value.regex_string
            field_to_match {
              uri_path {}
            }
            text_transformation {
              priority = 0
              type     = "NONE"
            }
          }
        }

        # uri_path_regex_match_statement with an exclusion or IP set:
        #   AND(regex, [NOT(exclude regex)], [NOT] ip_set_reference)
        dynamic "and_statement" {
          for_each = try(rule.value.uri_path_regex_match_statement, null) != null && (try(rule.value.uri_path_regex_match_statement.exclude_regex_string, null) != null || try(rule.value.uri_path_regex_match_statement.ip_set_arn, null) != null) ? [rule.value.uri_path_regex_match_statement] : []
          content {
            statement {
              regex_match_statement {
                regex_string = and_statement.value.regex_string
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "NONE"
                }
              }
            }
            dynamic "statement" {
              for_each = and_statement.value.exclude_regex_string != null ? [and_statement.value.exclude_regex_string] : []
              content {
                not_statement {
                  statement {
                    regex_match_statement {
                      regex_string = statement.value
                      field_to_match {
                        uri_path {}
                      }
                      text_transformation {
                        priority = 0
                        type     = "NONE"
                      }
                    }
                  }
                }
              }
            }
            dynamic "statement" {
              for_each = and_statement.value.ip_set_arn != null && !and_statement.value.negate_ip_set ? [and_statement.value.ip_set_arn] : []
              content {
                ip_set_reference_statement {
                  arn = statement.value
                }
              }
            }
            dynamic "statement" {
              for_each = and_statement.value.ip_set_arn != null && and_statement.value.negate_ip_set ? [and_statement.value.ip_set_arn] : []
              content {
                not_statement {
                  statement {
                    ip_set_reference_statement {
                      arn = statement.value
                    }
                  }
                }
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = rule.value.cloudwatch_metrics_enabled
        metric_name                = rule.value.cloudwatch_metric_name
        sampled_requests_enabled   = rule.value.sampled_requests_enabled
      }
    }
  }
}
