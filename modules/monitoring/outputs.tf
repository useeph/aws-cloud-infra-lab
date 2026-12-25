output "sns_topic_arn" {
  description = "ARN of the alerts SNS topic."
  value       = aws_sns_topic.alerts.arn
}

output "alarm_names" {
  description = "Names of the CloudWatch alarms created."
  value = compact([
    try(aws_cloudwatch_metric_alarm.estimated_charges[0].alarm_name, ""),
    aws_cloudwatch_metric_alarm.cloudfront_4xx.alarm_name,
    aws_cloudwatch_metric_alarm.cloudfront_5xx.alarm_name,
  ])
}

output "budget_name" {
  description = "Name of the monthly cost budget (null when disabled)."
  value       = var.enable_budget ? aws_budgets_budget.monthly_cost[0].name : null
}
