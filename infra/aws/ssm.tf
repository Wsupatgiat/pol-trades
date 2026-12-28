resource "aws_ssm_parameter" "raw_data_bucket" {
  name  = "/pol-trades/raw_data_bucket"
  type  = "String"
  value = aws_s3_bucket.raw_data.bucket
}

# airflow connections
resource "aws_ssm_parameter" "snowflake_default" {
	name             = "/pol-trades/airflow/connections/snowflake_default"
	type             = "SecureString"
	value_wo         = regex("AIRFLOW_CONN_SNOWFLAKE_DEFAULT='?(\\{.*\\})'?", file("${path.module}/../../.env"))[0]
	value_wo_version = 1
}

resource "aws_ssm_parameter" "aws_default" {
	name             = "/pol-trades/airflow/connections/aws_default"
	type             = "SecureString"
	value_wo         = regex("AIRFLOW_CONN_AWS_DEFAULT='?(\\{.*\\})'?", file("${path.module}/../../.env"))[0]
	value_wo_version = 1
}

resource "aws_ssm_parameter" "notify_trades_arn" {
	name  = "/pol-trades/new_trades_topic_arn"
	type  = "String"
	value = aws_sns_topic.notify_trades_topic.arn
}
