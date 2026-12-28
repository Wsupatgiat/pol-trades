"""Daily DAG (19:00 ET, fixed -05:00): email the trades in analytics.pol_trades.notified_filings
through the notify-trades SNS topic.
The 19:00 run does not check that the 18:30 dbt_models_prod run succeeded.
"""

from airflow.sdk import dag, task
from pendulum import datetime

AWS_CONN_ID = "aws_default"
SNOWFLAKE_CONN_ID = "snowflake_default"
REGION = "us-east-1"

TABLE = "analytics.pol_trades.notified_filings"
COLUMNS = [
	"full_name",
	"transaction_date",
	"notification_date",
	"ticker",
	"asset_name",
	"transaction_type",
	"amount_range_label",
	"doc_url"
]
SEPARATOR = "\n" + "-" * 40 + "\n"
TOPIC_ARN_PARAMETER = "/pol-trades/new_trades_topic_arn"


def pull_data():
	from airflow.providers.snowflake.hooks.snowflake import SnowflakeHook

	return SnowflakeHook(snowflake_conn_id=SNOWFLAKE_CONN_ID).get_records(f"select {', '.join(COLUMNS)} from {TABLE}")


def format_data(rows):
	if not rows:
		return "No new trades"
	# one "column: value" line per column, trades separated by a dashed line
	trades = [
		"\n".join(f"{column}: {'N/A' if value is None else value}" for column, value in zip(COLUMNS, row))
		for row in rows
	]
	return SEPARATOR.join(trades)


def send_email(text):
	from airflow.providers.amazon.aws.hooks.base_aws import AwsBaseHook

	session = AwsBaseHook(aws_conn_id=AWS_CONN_ID, region_name=REGION).get_session()
	topic_arn = session.client("ssm").get_parameter(Name=TOPIC_ARN_PARAMETER)["Parameter"]["Value"]
	session.client("sns").publish(TopicArn=topic_arn, Subject="New politician trades", Message=text)


@dag(
	start_date=datetime(2026, 10, 1, tz="Etc/GMT+5"),
	schedule="0 19 * * *",
	catchup=False,
	tags=["pol_trades", "notify"],
	default_args={"retries": 2},
)
def notify_filings():
	@task
	def notify():
		text = format_data(pull_data())
		print(text)
		send_email(text)

	notify()


notify_filings()
