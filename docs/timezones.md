# Timezones
___
Timezone of each system and of every date/time column.

Everything configurable uses ET as a fixed -05:00 offset, IANA name `Etc/GMT+5` (the IANA sign is
inverted: `Etc/GMT+5` = UTC-05:00). No daylight saving: from mid-March to early November
times and dates are one hour behind wall-clock ET.
## Systems
___
 | system                  | timezone       | set by                                                                           |
 |-------------------------|----------------|----------------------------------------------------------------------------------|
 | EC2 host                | ET (-05:00)    | `timedatectl set-timezone Etc/GMT+5` in `infra/aws/user_data.sh` (first boot only) |
 | Airflow container OS    | ET (-05:00)    | `ENV TZ=Etc/GMT+5` in `Dockerfile` (tzdata is in the image, checked 2026-12-01)  |
 | Airflow                 | ET (-05:00)    | `ENV AIRFLOW__CORE__DEFAULT_TIMEZONE=Etc/GMT+5` in `Dockerfile`                  |
 | DAG `start_date`        | ET (-05:00)    | `datetime(..., tz="Etc/GMT+5")` in both DAGs                                     |
 | S3 `snapshot_date` path | ET (-05:00)    | `datetime.now()` in `dags/upload_pol_trades.py`, relies on the container `TZ`    |
 | Snowflake account       | ET (-05:00)    | `snowflake_account_parameter.timezone` in `infra/snowflake/main.tf`              |
 | dbt                     | ET (-05:00)    | `on-run-start: alter session set timezone = 'Etc/GMT+5'` in `dbt/dbt_project.yml` |
 | S3 object `LastModified`   | UTC            | not configurable (AWS); API returns ISO 8601 `Z` / HTTP-date GMT                       |
 | SSM `LastModifiedDate`     | none (epoch)   | not configurable (AWS); Unix epoch seconds, shown in the viewer's zone                 |
 | CloudWatch Logs timestamps | none (epoch)   | not configurable (AWS); ms since 1970-01-01 UTC; no log groups defined in `infra/`     |
 | CloudTrail `eventTime`     | UTC            | not configurable (AWS); account default event history; no trail defined in `infra/`    |
 | Airflow metadata DB        | UTC            | not configurable (Airflow); `default_timezone` only sets naive DAG datetimes and the UI "Server" zone |

## Tables
___
### raw.<schema>.trades
 | column            | type    | timezone | remark                                    |
 |-------------------|---------|----------|-------------------------------------------|
 | transaction_date  | varchar | none     | `YYYY-MM-DD` as filed                     |
 | notification_date | varchar | none     | `YYYY-MM-DD` as filed                     |
 | filing_date       | varchar | none     | `YYYY-MM-DD` as filed                     |
 | ingested_at       | varchar | none     | `YYYY-MM-DD HH:MM:SS` as filed, no offset |

### stg_trades
 | column            | type         | timezone     | remark                                                                                                                  |
 |-------------------|--------------|--------------|-------------------------------------------------------------------------------------------------------------------------|
 | transaction_date  | DATE         | none         | calendar day as filed                                                                                                   |
 | notification_date | DATE         | none         | calendar day as filed                                                                                                   |
 | filing_date       | DATE         | Eastern (ET) | Assumed: Senate e-filing deadline is 11:59pm ET; House and OGE guides state no timezone                                 |
 | ingested_at       | TIMESTAMP_TZ | ET (-05:00)  | Raw value assumed UTC (no zone in the source, 0 of 75,823 values after their commit time), converted with `convert_timezone` |

### dim_filers
 | column     | type         | timezone    | remark                                                                          |
 |------------|--------------|-------------|---------------------------------------------------------------------------------|
 | loaded_at  | TIMESTAMP_TZ | ET (-05:00) | `current_timestamp()::timestamp_tz`, offset from the session timezone |
 | updated_at | TIMESTAMP_TZ | ET (-05:00) | `current_timestamp()::timestamp_tz`, offset from the session timezone |

### fct_trades
 | column            | type         | timezone     | remark                                                                          |
 |-------------------|--------------|--------------|---------------------------------------------------------------------------------|
 | transaction_date  | DATE         | none         | from stg_trades                                                                 |
 | notification_date | DATE         | none         | from stg_trades                                                                 |
 | filing_date       | DATE         | Eastern (ET) | Assumed, see stg_trades                                                         |
 | ingested_at       | TIMESTAMP_TZ | ET (-05:00)  | Assumed UTC, converted, see stg_trades                                          |
 | loaded_at         | TIMESTAMP_TZ | ET (-05:00)  | `current_timestamp()::timestamp_tz`, offset from the session timezone |
 | updated_at        | TIMESTAMP_TZ | ET (-05:00)  | `current_timestamp()::timestamp_tz`, offset from the session timezone |

### notified_filings
 | column            | type         | timezone    | remark                                                            |
 |-------------------|--------------|-------------|-------------------------------------------------------------------|
 | transaction_date  | DATE         | none        | from fct_trades                                                   |
 | notification_date | DATE         | none        | from fct_trades                                                   |
 | trades_loaded_at  | TIMESTAMP_TZ | ET (-05:00) | `fct_trades.loaded_at`; filtered on the ET date (`current_date()`) |

## Sources
- Senate deadline (11:59pm ET): https://www.ethics.senate.gov/public/index.cfm/financial-disclosure-instructions
- House guide (no timezone stated): https://ethics.house.gov/wp-content/uploads/2026/07/7-8-2026-2025-Published-Instruction-Guide.pdf
- OGE 278-T guide (no timezone stated): https://www.oge.gov/web/278eGuide.nsf/Form_278-T
- S3 `LastModified` examples (`Z` / GMT): https://docs.aws.amazon.com/AmazonS3/latest/API/API_ListObjectsV2.html, https://docs.aws.amazon.com/AmazonS3/latest/API/API_HeadObject.html
- SSM `LastModifiedDate` (epoch number): https://docs.aws.amazon.com/systems-manager/latest/APIReference/API_GetParameter.html
- CloudWatch Logs timestamp (ms after 1970-01-01 UTC): https://docs.aws.amazon.com/AmazonCloudWatchLogs/latest/APIReference/API_InputLogEvent.html
- CloudTrail `eventTime` (UTC): https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-event-reference-record-contents.html
- Airflow stores datetimes in UTC: https://airflow.apache.org/docs/apache-airflow/stable/authoring-and-scheduling/timezone.html
