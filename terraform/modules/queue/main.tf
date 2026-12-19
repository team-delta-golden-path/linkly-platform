resource "aws_sqs_queue" "dlq" {
  name                      = "${local.queue_name}-dlq${local.suffix}"
  fifo_queue                = var.fifo_queue
  message_retention_seconds = 1209600 # 14 days, the maximum. Longer than the source queue's default of 4 days
  sqs_managed_sse_enabled   = true

  tags = var.tags
}

resource "aws_sqs_queue" "this" {
  name                        = "${local.queue_name}${local.suffix}"
  fifo_queue                  = var.fifo_queue
  content_based_deduplication = var.fifo_queue
  sqs_managed_sse_enabled     = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = var.tags
}

resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  queue_url = aws_sqs_queue.dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.this.arn]
  })
}
