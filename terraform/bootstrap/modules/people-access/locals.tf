locals {
  account_id        = data.aws_caller_identity.current.account_id
  state_object_arns = [for arn in var.state_bucket_arns : "${arn}/*"]
}
