# Deliberate TFLint error for the TEAMDELTA-65 pipeline test. Not a real resource. Reverted after the test.
resource "aws_instance" "pipeline_test" {
  # checkov:skip=CKV_AWS_79:pipeline test file
  # checkov:skip=CKV_AWS_135:pipeline test file
  # checkov:skip=CKV_AWS_8:pipeline test file
  # checkov:skip=CKV_AWS_126:pipeline test file
  # checkov:skip=CKV2_AWS_41:pipeline test file
  ami           = "ami-12345678"
  instance_type = "t2.nonexistent"
}
