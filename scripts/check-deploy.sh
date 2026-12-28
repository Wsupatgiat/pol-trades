#!/bin/bash
# Check whether the code on the EC2 instance matches GitHub main. Read-only: changes no
# files locally or on the instance. Compares the pulled code only, not whether Airflow was
# restarted. Exits 0 whether or not it matches, non-zero only if the check itself fails.
set -euo pipefail

repo="$(dirname "$0")/.."
instance_id="$(terraform -chdir="$repo/infra/aws" output -raw airflow_instance_id)"
command_id="$(aws ssm send-command --region us-east-1 --instance-ids "$instance_id" \
	--document-name AWS-RunShellScript \
	--parameters 'commands=["sudo -u ubuntu git -C /home/ubuntu/pol-trades rev-parse HEAD"]' \
	--query Command.CommandId --output text)"

# send-command is asynchronous: poll until it finishes
status=Pending
while [[ "$status" == Pending || "$status" == InProgress || "$status" == Delayed ]]; do
	sleep 3
	status="$(aws ssm get-command-invocation --region us-east-1 --command-id "$command_id" --instance-id "$instance_id" --query Status --output text 2>/dev/null || echo Pending)"
done

if [[ "$status" != Success ]]; then
	aws ssm get-command-invocation --region us-east-1 --command-id "$command_id" --instance-id "$instance_id" \
		--query StandardErrorContent --output text
	echo "status: $status"
	exit 1
fi

deployed="$(aws ssm get-command-invocation --region us-east-1 --command-id "$command_id" --instance-id "$instance_id" \
	--query StandardOutputContent --output text)"

latest="$(git -C "$repo" ls-remote --exit-code origin refs/heads/main | cut -f1)"

echo "deployed:    ${deployed:0:7}"
echo "github main: ${latest:0:7}"
if [[ "$deployed" == "$latest" ]]; then
	echo "up to date"
else
	echo "not up to date"
fi
