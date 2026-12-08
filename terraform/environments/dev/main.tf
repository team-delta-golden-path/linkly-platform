# SMOKE TEST - do not merge.
# A free, harmless resource to prove the Terraform PR pipeline end to end:
# fmt, validate, TFLint, Checkov, and a plan with one change posted on the PR.
resource "aws_resourcegroups_group" "smoke_test" {
  name        = "linkly-dev-smoke-test"
  description = "Smoke test for the Terraform PR pipeline. Safe to delete."

  resource_query {
    query = jsonencode({
      ResourceTypeFilters = ["AWS::AllSupported"]
      TagFilters = [{
        Key    = "Environment"
        Values = ["dev"]
      }]
    })
  }
}
