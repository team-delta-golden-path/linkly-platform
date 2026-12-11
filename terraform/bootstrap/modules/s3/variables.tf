variable "state_bucket_names" {
  description = "Terraform state buckets to create, as environment to bucket name."
  type        = map(string)
}
