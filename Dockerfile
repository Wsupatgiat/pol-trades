FROM astrocrpublic.azurecr.io/runtime:3.3-8

# pin Airflow and the container OS to ET, fixed -05:00 (Etc/GMT+5 = UTC-05:00, IANA sign is inverted)
ENV AIRFLOW__CORE__DEFAULT_TIMEZONE=Etc/GMT+5
ENV TZ=Etc/GMT+5

# install dbt into a venv to avoid package dependency conflicts
WORKDIR "/usr/local/airflow"
COPY dbt-requirements.txt ./
RUN python -m virtualenv dbt_venv && source dbt_venv/bin/activate && \
    pip install --no-cache-dir -r dbt-requirements.txt && deactivate
