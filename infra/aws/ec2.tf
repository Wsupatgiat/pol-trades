# EC2 instance for Airflow
data "aws_ami" "ubuntu" {
	most_recent = true
	owners      = ["099720109477"] # Canonical
	filter {
		name   = "name"
		values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
	}
}

resource "aws_instance" "airflow" {
	ami                  = data.aws_ami.ubuntu.id
	instance_type        = "t3.medium"
	iam_instance_profile = aws_iam_instance_profile.airflow.name
	user_data                   = file("${path.module}/user_data.sh")
	user_data_replace_on_change = true
	metadata_options {
		http_tokens                 = "required"
		http_put_response_hop_limit = 2
	}
	root_block_device {
		volume_size = 20
	}
	lifecycle {
		ignore_changes = [ami]
	}
	tags = {
		Name = "airflow"
	}
}
