"""Run the dbt project in dbt/ with Cosmos, one DAG per target: dbt_models_dev (manual trigger)
builds the testing schemas, dbt_models_prod (daily, 18:30 ET, fixed -05:00) the pol_trades schemas.
The 18:30 run does not check that the 18:00 upload_pol_trades load succeeded.
Cosmos turns each dbt model into an Airflow task (run + test). The dbt profile is built
from the snowflake_default Airflow connection, so there is no profiles.yml."""

from cosmos import DbtDag, ExecutionConfig, ProfileConfig, ProjectConfig
from cosmos.profiles import SnowflakePrivateKeyPemProfileMapping
from pendulum import datetime

SNOWFLAKE_CONN_ID = "snowflake_default"

# paths inside the Astro containers (see Dockerfile and docker-compose.override.yml)
DBT_PROJECT_PATH = "/usr/local/airflow/dbt"
DBT_EXECUTABLE_PATH = "/usr/local/airflow/dbt_venv/bin/dbt"

target_schema = {
	"dev": "testing",
	"prod": "pol_trades"
}

# None = manual trigger only
target_schedule = {
	"dev": None,
	"prod": "30 18 * * *",
}

for target, schema in target_schema.items():
	profile_config = ProfileConfig(
		profile_name="pol-trades",
		target_name=target,
		profile_mapping=SnowflakePrivateKeyPemProfileMapping(
			conn_id=SNOWFLAKE_CONN_ID,
			profile_args={"schema": schema},
		),
	)

	globals()[f"dbt_models_{target}"] = DbtDag(
		dag_id=f"dbt_models_{target}",
		project_config=ProjectConfig(DBT_PROJECT_PATH),
		profile_config=profile_config,
		execution_config=ExecutionConfig(dbt_executable_path=DBT_EXECUTABLE_PATH),
		start_date=datetime(2026, 10, 1, tz="Etc/GMT+5"),
		schedule=target_schedule[target],
		catchup=False,
		tags=["pol_trades", "dbt"],
		default_args={"retries": 2},
	)
