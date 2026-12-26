# database-alerts

Sends database alarms to Slack. Creates an SNS topic that CloudWatch alarms can publish to, and connects it to a Slack channel through Amazon Q Developer.

The alarms themselves are in `terraform/modules/postgres`, so every service with a database gets them.
