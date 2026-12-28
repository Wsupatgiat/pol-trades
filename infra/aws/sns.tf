variable "alert_email" {
	type = string
}

resource "aws_sns_topic" "notify_trades_topic" {
	name = "notify-trades-topic"
}

resource "aws_sns_topic_subscription" "notify_trades_subscription" {
	topic_arn = aws_sns_topic.notify_trades_topic.arn
	protocol = "email"
	endpoint = var.alert_email
}
