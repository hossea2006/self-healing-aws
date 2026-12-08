# self-healing-aws

A Flask app with a `/health` endpoint, running in Docker on AWS ECS Fargate. When a container crashes, hangs or fails its health check, AWS replaces it on its own, with no one stepping in.

## How the self-healing works

```
Internet ──► Application Load Balancer ──► ECS service (2 Fargate tasks, 2 AZs)
                 │  checks GET /health            │  container also checks itself
                 ▼  every 10s                     ▼  every 15s
          unhealthy 3x in a row ───────► ECS stops the task and starts a new one
                                                  │
                         CloudWatch alarm ──► SNS ──► email
```

| Layer | What it catches | Where |
|---|---|---|
| ALB target group health check | App not answering `/health` with 200 | `terraform/alb.tf` |
| Container health check | Hung process, even with no traffic | `terraform/ecs.tf` |
| ECS service `desired_count = 2` | Crashed or stopped tasks; one AZ going down | `terraform/ecs.tf` |
| Deployment circuit breaker | A bad release that never gets healthy (rolls back) | `terraform/ecs.tf` |
| CloudWatch alarms + SNS | Tells you healing happened | `terraform/monitoring.tf` |

## Run locally

```bash
docker build -t self-healing .
docker run -p 8000:8000 self-healing
curl localhost:8000/health   # {"status":"ok"}
```

## Deploy to AWS

You need the [AWS CLI](https://aws.amazon.com/cli/) (configured with `aws configure`), [Terraform](https://developer.hashicorp.com/terraform/install) 1.5+ and Docker.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # edit region / alert_email
terraform init

# 1. Create the image repository first (ECS needs an image to start)
terraform apply -target=aws_ecr_repository.app

# 2. Build and push the image
REPO=$(terraform output -raw ecr_repository_url)
REGION=$(terraform output -raw aws_region)
aws ecr get-login-password --region $REGION | docker login --username AWS --password-stdin ${REPO%/*}
docker build --platform linux/arm64 -t $REPO:latest ..
docker push $REPO:latest

# 3. Create everything else
terraform apply

curl $(terraform output -raw health_url)
```

The load balancer can take 2 to 3 minutes before it answers.

The tasks run on ARM64 (Graviton), which matches images built on Apple Silicon. If you build on an Intel/amd64 machine, set `cpu_architecture = "X86_64"` and build with `--platform linux/amd64`.

### Deploying a new version

```bash
docker build --platform linux/arm64 -t $REPO:latest .. && docker push $REPO:latest
aws ecs update-service --cluster $(terraform output -raw ecs_cluster_name) \
  --service $(terraform output -raw ecs_service_name) --force-new-deployment --region $REGION
```

## Watch it heal

Kill a running task and watch ECS replace it:

```bash
CLUSTER=$(terraform output -raw ecs_cluster_name)
SERVICE=$(terraform output -raw ecs_service_name)

TASK=$(aws ecs list-tasks --cluster $CLUSTER --service-name $SERVICE --region $REGION --query 'taskArns[0]' --output text)
aws ecs stop-task --cluster $CLUSTER --task $TASK --reason "chaos test" --region $REGION

# Keep running this: the count drops to 1, then a new task appears within about a minute
aws ecs describe-services --cluster $CLUSTER --services $SERVICE --region $REGION \
  --query 'services[0].{running:runningCount,desired:desiredCount}'
```

Meanwhile `curl $(terraform output -raw health_url)` keeps returning OK, because the other task carries the traffic.

## Cost and teardown

At the defaults this costs roughly **$25 to $30/month** if left running: about $16 for the ALB, about $8 for two small ARM Fargate tasks, plus public IPv4 addresses and CloudWatch. The VPC skips a NAT gateway on purpose to save about $32/month.

Tear it all down when you're done:

```bash
terraform destroy
```

Terraform state is stored locally in `terraform/terraform.tfstate`. Don't lose it and don't commit it. For team use, move it to an S3 backend.
