# TEAMDELTA-108: the service queue moved into the queue module.
# This tells Terraform it's the same queue, so it updates state instead of destroying and recreating it.
# Safe to delete once this has been applied to dev and prod.

moved {
  from = aws_sqs_queue.this
  to   = module.queue.aws_sqs_queue.this
}
