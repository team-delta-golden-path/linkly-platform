# Slack alerts

Service alerts go to `#all-linkly`. Database alerts go to `#database-alerts`.

| Alert | Comes from | Reaches Slack through |
| --- | --- | --- |
| A service has no running pods for 5 minutes | Prometheus | Alertmanager and a Slack webhook |
| A database is low on storage or close to its disk speed limit | CloudWatch | SNS and Amazon Q Developer |

## Changing the Slack webhook

The webhook is never in git. It is stored by hand in Secrets Manager, once for each environment:

- `linkly/dev/platform/alertmanager-slack-webhook`
- `linkly/prod/platform/alertmanager-slack-webhook`

Create a new webhook in the Linkly Alerts Slack app, then save it with:

```bash
read -s "SLACK_URL?Paste the webhook and press Enter: "
aws secretsmanager put-secret-value --region eu-west-2 --secret-id linkly/dev/platform/alertmanager-slack-webhook --secret-string "$SLACK_URL"
unset SLACK_URL
```

External Secrets copies it into the cluster within an hour. The secret must exist before a cluster is built, or Alertmanager will not start.
