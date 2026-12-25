variable "name_prefix" {
  description = "Prefix used for resource names, e.g. cloudlab-dev."
  type        = string
}

variable "bucket_name" {
  description = "Globally unique name for the private site bucket."
  type        = string
}

variable "domain_name" {
  description = "Optional custom domain (e.g. www.example.com). Leave empty to use the default *.cloudfront.net certificate."
  type        = string
  default     = ""
}

variable "hosted_zone_name" {
  description = "Route53 public hosted zone that owns domain_name (e.g. example.com). Required when domain_name is set."
  type        = string
  default     = ""
}

variable "default_root_object" {
  description = "Object CloudFront returns for requests to the root URL."
  type        = string
  default     = "index.html"
}

variable "price_class" {
  description = "CloudFront price class. PriceClass_100 (North America + Europe edges) is the cheapest."
  type        = string
  default     = "PriceClass_100"

  validation {
    condition     = contains(["PriceClass_100", "PriceClass_200", "PriceClass_All"], var.price_class)
    error_message = "The price_class must be PriceClass_100, PriceClass_200 or PriceClass_All."
  }
}

variable "force_destroy" {
  description = "Allow terraform destroy to delete the bucket even if it still contains objects (convenient for a lab)."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to taggable resources."
  type        = map(string)
  default     = {}
}
