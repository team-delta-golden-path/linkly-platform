locals {
  queue_name = "${var.service}-${var.environment}"
  suffix     = var.fifo_queue ? ".fifo" : ""
}

resource "aws_sqs_queue" "dlq" {
  name                    = "${local.queue_name}-dlq${local.suffix}"
  fifo_queue              = var.fifo_queue
  sqs_managed_sse_enabled = true

  tags = var.tags
}

resource "aws_sqs_queue" "this" {
  name                    = "${local.queue_name}${local.suffix}"
  fifo_queue              = var.fifo_queue
  sqs_managed_sse_enabled = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = var.tags
}
