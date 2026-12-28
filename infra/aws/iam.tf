# EC2 role for Airflow
resource "aws_iam_role" "airflow" {
	name = "pol-trades-airflow"
	assume_role_policy = jsonencode({
		Version   = "2012-10-17"
		Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ec2.amazonaws.com" } }]
	})
}

resource "aws_iam_role_policy" "airflow" {
	role = aws_iam_role.airflow.id
	policy = jsonencode({
		Version   = "2012-10-17"
		Statement = [{ Effect = "Allow", Action = "ssm:GetParameter", Resource = "arn:aws:ssm:*:*:parameter/pol-trades/airflow/connections/*" }]
	})
}

resource "aws_iam_role_policy_attachment" "airflow_ssm" {
	role       = aws_iam_role.airflow.name
	policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "airflow" {
	name = "pol-trades-airflow"
	role = aws_iam_role.airflow.name
}
