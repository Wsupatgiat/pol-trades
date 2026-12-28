output "raw_data_bucket" {
	value = aws_s3_bucket.raw_data.bucket
}

output "airflow_instance_id" {
	value = aws_instance.airflow.id
}
