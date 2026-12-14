variable "zone_name" {
  description = "Domain name of the hosted zone, for example delta.tm-ibrahimali.com."
  type        = string
}

variable "parent_domain_name" {
  description = "Parent domain that delegates to this zone with NS records. Used in the zone comment."
  type        = string
}

variable "tags" {
  description = "Tags added to every resource this module creates."
  type        = map(string)
  default     = {}
}