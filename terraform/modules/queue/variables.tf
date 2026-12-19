variable "service" {
  description = "Service name. The queue is named <service>-<environment>."
  type        = string
}

variable "environment" {
  description = "Environment the service runs in, dev or prod."
  type        = string
}

variable "fifo_queue" {
  description = "Make the queue and its dead letter queue FIFO, which keeps messages in order."
  type        = bool
  default     = false
}

variable "max_receive_count" {
  description = "How many times a message can fail before it moves to the dead letter queue."
  type        = number
  default     = 5
}

variable "tags" {
  description = "Tags for every resource. Should include Team, Service, CostCentre and Environment."
  type        = map(string)
}
