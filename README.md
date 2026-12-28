# pol-trades

Tracks US politician stock trades, loads them into Snowflake, and emails new disclosures daily.

## Setup

Airflow runs on an EC2 instance. Terraform creates the AWS and Snowflake resources from
your machine. The EC2 instance and Snowflake warehouse cost money while they run.

### 1. Prerequisites

- An AWS account with a default VPC in `us-east-1`
- A Snowflake account where you can use the `ACCOUNTADMIN` role.
  Terraform sets the timezone of the whole account to `Etc/GMT+5`.
- [Terraform](https://developer.hashicorp.com/terraform/install) 1.11 or later
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)
- Git, OpenSSL and Bash

### 2. Clone the repo

```bash
git clone https://github.com/Wsupatgiat/pol-trades.git
cd pol-trades
```

To deploy your own changes, use a public fork. Before step 6, change the clone URL in
`infra/aws/user_data.sh` to your fork and push, because the instance clones from GitHub.

### 3. Create the Snowflake user

Generate a key pair in the repo root (`*.p8` is gitignored):

```bash
openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out rsa_key.p8 -nocrypt
openssl rsa -in rsa_key.p8 -pubout -out rsa_key.pub
```

Run this in Snowflake. Paste the contents of `rsa_key.pub` as one line, without the
`BEGIN` and `END` lines:

```sql
use role accountadmin;
create user pol_trades_airflow
	type = service
	default_role = accountadmin
	rsa_public_key = '<public key>';
grant role accountadmin to user pol_trades_airflow;
```

### 4. Set up AWS access

1. Run `aws configure` with credentials that can create EC2, IAM, S3, SNS and SSM
   resources. Terraform and the scripts use these.
2. Create a separate IAM user for Airflow, attach this policy, and create an access key:

```json
{
	"Version": "2012-10-17",
	"Statement": [
		{
			"Effect": "Allow",
			"Action": ["s3:PutObject", "s3:GetObject", "s3:GetObjectVersion", "s3:ListBucket", "s3:GetBucketLocation"],
			"Resource": ["arn:aws:s3:::raw-data-*", "arn:aws:s3:::raw-data-*/*"]
		},
		{
			"Effect": "Allow",
			"Action": "ssm:GetParameter",
			"Resource": "arn:aws:ssm:us-east-1:*:parameter/pol-trades/*"
		},
		{
			"Effect": "Allow",
			"Action": "sns:Publish",
			"Resource": "arn:aws:sns:us-east-1:*:notify-trades-topic"
		}
	]
}
```

### 5. Create the config files

Create `.env` in the repo root. Keep each connection on one line:

```
AIRFLOW_CONN_SNOWFLAKE_DEFAULT={"conn_type": "snowflake", "login": "pol_trades_airflow", "extra": {"account": "<orgname>-<accountname>", "warehouse": "data_wh", "database": "raw", "private_key_content": "<base64 private key>", "authenticator": "SNOWFLAKE_JWT"}}
AIRFLOW_CONN_AWS_DEFAULT={"conn_type": "aws", "login": "<access key id>", "password": "<secret access key>", "extra": {"region_name": "us-east-1"}}
```

Get the value for `<base64 private key>` with:

```bash
base64 < rsa_key.p8 | tr -d '\n'
```

Create `infra/aws/terraform.tfvars` with the address that receives the alerts:

```hcl
alert_email = "you@example.com"
```

Both files are gitignored. Do not commit them.

### 6. Create the infrastructure

Create the Snowflake resources first, because Airflow starts as soon as the instance boots:

```bash
terraform -chdir=infra/snowflake init
terraform -chdir=infra/snowflake apply
terraform -chdir=infra/aws init
terraform -chdir=infra/aws apply
```

Then open the AWS confirmation email and confirm the subscription. No alerts arrive until you do.

### 7. Open Airflow

The first boot installs Docker and the Astro CLI, then builds the image. Check progress with:

```bash
bash scripts/status.sh
```

When the health check responds, open a tunnel and go to http://localhost:8080:

```bash
bash scripts/airflow-ui.sh
```

### 8. Run the first load

In the Airflow UI, turn on each DAG if it is paused

 | time  | DAG                 | what it does                            |
 |-------|---------------------|-----------------------------------------|
 | 18:00 | `upload_pol_trades` | loads the latest data                   |
 | 18:30 | `dbt_models_prod`   | builds the staging and analytics tables |
 | 19:00 | `notify_filings`    | emails new trades                       |

## Deploy code changes

Push your changes to GitHub `main`, then pull them on the instance:

```bash
bash scripts/deploy.sh
```

If you changed the `Dockerfile`, `requirements.txt`, `dbt-requirements.txt` or `packages.txt`,
also restart Airflow to rebuild the image:

```bash
bash scripts/restart.sh
```

## Scripts

Run these from your machine. They need the AWS CLI, the Terraform state in `infra/aws/`
and, for `airflow-ui.sh`, the Session Manager plugin.

 | script            | what it does                                                                  |
 |-------------------|-------------------------------------------------------------------------------|
 | `airflow-ui.sh`   | opens a tunnel to the Airflow UI at http://localhost:8080, Ctrl+C closes it   |
 | `deploy.sh`       | pulls the latest pushed code on the instance                                  |
 | `check-deploy.sh` | checks whether the instance's code matches GitHub `main`, changes nothing     |
 | `restart.sh`      | restarts Airflow and rebuilds the image                                       |
 | `status.sh`       | shows the state of the instance, Airflow service, containers and health check |
