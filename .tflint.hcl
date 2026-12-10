# TFLint config for the infra PR pipeline (TEAMDELTA-19).
# TFLint catches mistakes and bad practice that "terraform validate" misses.
# "all" enforces docs/terraform-standards.md: standard module files, typed and
# documented variables and outputs, snake_case names, no unused declarations.

plugin "terraform" {
  enabled = true
  preset  = "all"
}

plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
