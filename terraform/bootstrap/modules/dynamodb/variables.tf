variable "table_name" {
  description = "Name of the DynamoDB table"
  type        = string
  default     = "linkly-orchestration"
}

variable "hash_key" {
  description = "Partition key of the DynamoDB table"
  type        = string
  default     = "request_id"
}

variable "tags" {
  description = "Tags assigned to the DynamoDB table"
  type        = map(string)
}