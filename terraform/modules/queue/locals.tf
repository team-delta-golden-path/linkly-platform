locals {
  queue_name = "${var.service}-${var.environment}"
  suffix     = var.fifo_queue ? ".fifo" : ""
}
