locals {
  state_bucket_arns = [
    for bucket in aws_s3_bucket.terraform_state : bucket.arn
  ]
}