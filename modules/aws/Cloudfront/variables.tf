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

variable "dns_name" {
  description = "The DNS name of the origin. For a VPC origin this is not resolved for routing; it is used only as the SNI/Host and for origin-certificate SAN validation, so it must be a host covered by the origin cert."
  type        = string
}

variable "vpc_origin_id" {
  description = "ID of an aws_cloudfront_vpc_origin. When set, the origin uses vpc_origin_config (private ALB/NLB/EC2) instead of custom_origin_config. Default null keeps the existing custom-origin behavior."
  type        = string
  default     = null
}

variable "origin_id" {
  description = "The origin ID"
  type        = string
  default     = "myOriginID"
}

variable "origin_protocol_policy" {
  description = "The origin protocol policy"
  type        = string
  default     = "https-only"
}

variable "origin_ssl_protocols" {
  description = "The SSL protocols for the origin"
  type        = list(string)
  default     = ["TLSv1.2"]
}

variable "origin_read_timeout" {
  description = "Seconds CloudFront waits for a response from the origin. AWS allows 1 to 60, or up to 180 with a quota increase."
  type        = number
  default     = 30

  validation {
    condition     = var.origin_read_timeout >= 1 && var.origin_read_timeout <= 180 && floor(var.origin_read_timeout) == var.origin_read_timeout
    error_message = "origin_read_timeout must be a whole number of seconds between 1 and 180."
  }
}

variable "origin_keepalive_timeout" {
  description = "Seconds CloudFront keeps an idle connection to the origin open. AWS allows 1 to 60, or up to 180 with a quota increase."
  type        = number
  default     = 5

  validation {
    condition     = var.origin_keepalive_timeout >= 1 && var.origin_keepalive_timeout <= 180 && floor(var.origin_keepalive_timeout) == var.origin_keepalive_timeout
    error_message = "origin_keepalive_timeout must be a whole number of seconds between 1 and 180."
  }
}

variable "price_class" {
  description = "Edge locations the distribution serves from: PriceClass_All, PriceClass_200 or PriceClass_100."
  type        = string
  default     = "PriceClass_All"

  validation {
    condition     = contains(["PriceClass_All", "PriceClass_200", "PriceClass_100"], var.price_class)
    error_message = "price_class must be PriceClass_All, PriceClass_200 or PriceClass_100."
  }
}

variable "enabled" {
  description = "Whether the distribution is enabled"
  type        = bool
  default     = true
}

variable "is_ipv6_enabled" {
  description = "Whether the distribution is IPv6 enabled"
  type        = bool
  default     = true
}

variable "comment" {
  description = "Comment for the distribution"
  type        = string
  default     = "CloudFront distribution"
}

variable "allowed_methods" {
  description = "List of allowed methods for the default cache behavior"
  type        = list(string)
  default     = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
}

variable "cached_methods" {
  description = "List of cached methods for the default cache behavior"
  type        = list(string)
  default     = ["GET", "HEAD"]
}

variable "viewer_protocol_policy" {
  description = "Viewer protocol policy for the default cache behavior"
  type        = string
  default     = "redirect-to-https"
}

variable "min_ttl" {
  description = "Minimum TTL for the default cache behavior"
  type        = number
  default     = 0
}

variable "default_ttl" {
  description = "Default TTL for the default cache behavior"
  type        = number
  default     = 3600
}

variable "max_ttl" {
  description = "Maximum TTL for the default cache behavior"
  type        = number
  default     = 86400
}

variable "geo_restriction_type" {
  description = "Type of geo restriction"
  type        = string
  default     = "none"
}

variable "geo_restriction_locations" {
  description = "List of locations for geo restriction"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags for the distribution"
  type        = map(string)
  default     = null
}

variable "web_acl_id" {
  description = "The ID of the AWS WAF web ACL associated with this distribution"
  type        = string
  default     = null
}

variable "ordered_cache_behaviors" {
  description = "List of ordered cache behaviors"
  type = list(object({
    path_pattern             = string
    allowed_methods          = list(string)
    cached_methods           = list(string)
    target_origin_id         = string
    viewer_protocol_policy   = string
    compress                 = bool
    cache_policy_id          = optional(string)
    origin_request_policy_id = optional(string)
    # Optional response headers policy for this behavior (e.g. static security headers).
    response_headers_policy_id = optional(string)
    # Optional CloudFront Function associations for this behavior. At most one per event_type
    # ("viewer-request" | "viewer-response"). Default [] keeps existing callers unchanged.
    function_associations = optional(list(object({
      event_type   = string
      function_arn = string
    })), [])
  }))
  default = []

  # CloudFront allows at most one function association per event type per behavior.
  validation {
    condition = alltrue([
      for b in var.ordered_cache_behaviors : alltrue([
        for fa in b.function_associations : contains(["viewer-request", "viewer-response"], fa.event_type)
      ])
    ])
    error_message = "ordered_cache_behaviors[*].function_associations[*].event_type must be one of: viewer-request, viewer-response."
  }
  validation {
    condition = alltrue([
      for b in var.ordered_cache_behaviors :
      length(b.function_associations) == length(distinct([for fa in b.function_associations : fa.event_type]))
    ])
    error_message = "Each event_type may appear at most once per ordered_cache_behavior (one viewer-request and/or one viewer-response)."
  }
}

variable "default_function_associations" {
  description = "CloudFront Function associations for the default cache behavior. At most one per event_type (viewer-request | viewer-response)."
  type = list(object({
    event_type   = string
    function_arn = string
  }))
  default = []

  validation {
    condition     = alltrue([for fa in var.default_function_associations : contains(["viewer-request", "viewer-response"], fa.event_type)])
    error_message = "default_function_associations[*].event_type must be one of: viewer-request, viewer-response."
  }
  validation {
    condition     = length(var.default_function_associations) == length(distinct([for fa in var.default_function_associations : fa.event_type]))
    error_message = "Each event_type may appear at most once in default_function_associations."
  }
}

variable "enable_logging_config" {
  description = "Whether to enable logging configuration for the CloudFront distribution"
  type        = bool
  default     = true
}

variable "log_bucket_name" {
  description = "The S3 bucket domain for CloudFront access logs. Must be in the form '<bucket-name>.s3.amazonaws.com'"
  type        = string
  default     = null

  validation {
    condition     = var.log_bucket_name == null || can(regex("^[a-z0-9][a-z0-9.-]*\\.s3\\.amazonaws\\.com$", var.log_bucket_name))
    error_message = "log_bucket_name must be in the form '<bucket-name>.s3.amazonaws.com' (e.g., mybucket.s3.amazonaws.com)."
  }
}

variable "log_include_cookies" {
  description = "Specifies whether you want CloudFront to include cookies in access logs"
  type        = bool
  default     = false
}

variable "log_prefix" {
  description = "An optional string that you want CloudFront to prefix to the access log filenames for this distribution"
  type        = string
  default     = null
}

variable "aliases" {
  description = "List of aliases for the CloudFront distribution"
  type        = list(string)
  default     = null
}

variable "cloudfront_default_certificate" {
  description = "Specifies whether to use the default CloudFront certificate"
  type        = bool
  default     = true
}

variable "cloudfront_acm_certificate_arn" {
  description = "The ARN of the ACM certificate for the CloudFront distribution"
  type        = string
  default     = null
}

variable "cloudfront_ssl_support_method" {
  description = "The SSL support method for the CloudFront distribution"
  type        = string
  default     = "sni-only"
}

variable "response_headers_policy_id" {
  description = "The ID of the response headers policy to associate with the default cache behavior"
  type        = string
  default     = null
}

variable "cache_policy_id" {
  description = "The ID of the cache policy to associate with the default cache behavior"
  type        = string
  default     = null
}

variable "origin_request_policy_id" {
  description = "The ID of the origin request policy for the default cache behavior"
  type        = string
  default     = null
}

variable "origin_shield_enabled" {
  description = "Specifies whether Origin Shield is enabled for the CloudFront distribution"
  type        = bool
  default     = false
}

variable "origin_shield_region" {
  description = "The AWS region for Origin Shield"
  type        = string
  default     = null
}

variable "minimum_protocol_version" {
  description = "The minimum SSL/TLS protocol version for the CloudFront distribution"
  type        = string
  default     = "TLSv1.2_2021"

  validation {
    condition = contains([
      "SSLv3",
      "TLSv1",
      "TLSv1_2016",
      "TLSv1.1_2016",
      "TLSv1.2_2018",
      "TLSv1.2_2019",
      "TLSv1.2_2021",
      "TLSv1.2_2025",
      "TLSv1.3_2025",
    ], var.minimum_protocol_version)
    error_message = "minimum_protocol_version must be one of: SSLv3, TLSv1, TLSv1_2016, TLSv1.1_2016, TLSv1.2_2018, TLSv1.2_2019, TLSv1.2_2021, TLSv1.2_2025, TLSv1.3_2025."
  }
}

variable "origin_custom_headers" {
  description = <<-EOT
    Custom headers CloudFront adds to every origin request (Eg: an
    origin-verify secret the origin requires, so only this distribution can
    reach it). List of { name, value } objects. Not declared sensitive: the
    dynamic origin block iterates over it (for_each rejects sensitive
    values), and the provider stores header values in plain state anyway —
    callers passing a derived-sensitive value (Eg: random_password.result)
    must wrap it in nonsensitive().
  EOT
  type = list(object({
    name  = string
    value = string
  }))
  default = []
}

variable "lambda_function_associations" {
  description = <<-EOT
    Lambda@Edge functions attached to the default cache behavior. List of
    { event_type, lambda_arn, include_body } objects. event_type is one of
    viewer-request, origin-request, origin-response, viewer-response (at
    most one function per event type); lambda_arn must be a published
    function version ARN (not $LATEST) of a function in us-east-1.
  EOT
  type = list(object({
    event_type   = string
    lambda_arn   = string
    include_body = optional(bool, false)
  }))
  default = []

  validation {
    condition = alltrue([
      for a in var.lambda_function_associations :
      contains(["viewer-request", "origin-request", "origin-response", "viewer-response"], a.event_type)
    ])
    error_message = "event_type must be one of viewer-request, origin-request, origin-response, viewer-response."
  }
}
