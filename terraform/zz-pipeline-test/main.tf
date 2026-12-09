# Deliberate Checkov finding for the TEAMDELTA-65 pipeline test. Not a real resource. Removed after the test.
resource "aws_security_group" "pipeline_test" {
  name        = "pipeline-test"
  description = "pipeline test"

  ingress {
    description = "ssh from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
