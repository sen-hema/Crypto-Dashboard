# 📈 CryptoLens — Real-Time Crypto Analytics Dashboard
## CSCI5409 Cloud Computing — Alternative Project

---

## What it does
- Fetches live crypto prices (BTC, ETH, SOL, ADA, DOGE) every 5 minutes from CoinGecko (free, no key)
- Stores price history in DynamoDB with 7-day TTL (auto-cleanup)
- Computes analytics: moving averages, % change, highs/lows, market cap
- Serves data via API Gateway
- Shows live chart dashboard via CloudFront + S3
- Sends email alerts when a price crosses your threshold (SNS)

## AWS Requirements Met
| Category        | Service                          |
|----------------|----------------------------------|
| Compute         | AWS Lambda (×3)                  |
| Storage         | Amazon S3 (frontend)             |
| Networking      | API Gateway + CloudFront         |
| Database        | DynamoDB (×2 tables)             |
| App Integration | EventBridge + SNS (bonus)        |
| Monitoring      | CloudWatch (bonus)               |
| IaC             | Terraform — fully automated      |

---

## YOUR STEP-BY-STEP GUIDE

### ── BEFORE YOU START (one-time setup) ──────────────────────────────

**Step 1 — Install tools**
```bash
# Mac:
brew install terraform awscli

# Windows: download installers from:
# terraform: https://developer.hashicorp.com/terraform/downloads
# AWS CLI:   https://aws.amazon.com/cli/
```

**Step 2 — Paste AWS credentials**

AWS Academy → Start Lab → AWS Details → copy credentials into:
```
~/.aws/credentials   (Mac/Linux)
C:\Users\YOU\.aws\credentials   (Windows)
```
```ini
[default]
aws_access_key_id     = PASTE
aws_secret_access_key = PASTE
aws_session_token     = PASTE
region                = us-east-1
```
> ⚠️ These expire every few hours. Re-paste at the start of each session.

**Step 3 — Edit prod.tfvars**
Open `prod.tfvars` and change:
```hcl
alert_email = "your-real-email@example.com"
```
That's the only change you need to make.

**Step 4 — Create state bucket (ONE TIME ONLY)**
```bash
# Pick a unique name — S3 bucket names are global
aws s3 mb s3://crypto-dash-tf-state-YOURNAME --region us-east-1

aws dynamodb create-table \
  --table-name crypto-dash-tf-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-east-1
```
Then open `main.tf` and update the backend block:
```hcl
backend "s3" {
  bucket = "crypto-dash-tf-state-YOURNAME"   # ← your bucket
  ...
}
```

---

### ── DEPLOY ──────────────────────────────────────────────────────────

**Step 5 — Deploy everything**
```bash
cd crypto-dashboard

terraform init
terraform plan -var-file="prod.tfvars"
terraform apply -var-file="prod.tfvars"
# Type "yes" when prompted
# Takes about 4-6 minutes
```

**Step 6 — Save your URLs**
```bash
terraform output dashboard_url   # your live dashboard
terraform output api_url         # your API endpoint
```
Save these somewhere — you'll need them.

---

### ── USE THE APP ─────────────────────────────────────────────────────

**Step 7 — Open your dashboard**

Open the `dashboard_url` in your browser.
Paste the `api_url` into the input box at the top of the page.

**Step 8 — Fetch first prices**

Click the **Refresh** button in the top-right.
This calls your fetcher Lambda → CoinGecko → DynamoDB.
After ~2 seconds you'll see live prices appear.

**Step 9 — After 5 minutes**

EventBridge automatically triggers the fetcher Lambda every 5 minutes.
Come back after 5-10 minutes and the chart will have multiple data points to plot.

**Step 10 — Set a price alert**

Use the alert panel bottom-right. Enter a coin, direction, and price.
When the price crosses it, you'll get an email at the address in prod.tfvars.
> Check your spam folder — SNS emails sometimes end up there.
> You need to confirm the SNS subscription from the first email you receive.

---

### ── DESTROY (save credits) ─────────────────────────────────────────

**Do this in order:**

**Step A — Empty S3 bucket**
```bash
aws s3 rm s3://$(terraform output -raw frontend_bucket) --recursive
```

**Step B — Destroy all infrastructure**
```bash
terraform destroy -var-file="prod.tfvars"
# Type "yes"
# Takes about 3-4 minutes
```

**Step C — Delete state bucket**
```bash
aws s3 rm s3://crypto-dash-tf-state-YOURNAME --recursive
aws s3 rb s3://crypto-dash-tf-state-YOURNAME
aws dynamodb delete-table --table-name crypto-dash-tf-lock
```

**Step D — Verify nothing is left**
```bash
aws lambda list-functions --query 'Functions[?starts_with(FunctionName,`crypto-dash`)]'
aws s3 ls | grep crypto-dash
aws dynamodb list-tables --query 'TableNames[?starts_with(@,`crypto-dash`)]'
```
All should return empty.

---

## Cost Estimate

| Service                    | Cost               |
|----------------------------|--------------------|
| Lambda (3 functions)       | Free tier          |
| DynamoDB (on-demand)       | ~$0.01–0.05/day    |
| S3 (tiny HTML file)        | < $0.01/month      |
| API Gateway                | Free tier          |
| CloudFront                 | Free tier          |
| EventBridge (2 rules)      | Free tier          |
| SNS (email)                | Free tier          |
| CloudWatch logs            | ~$0.01/day         |

**Total: essentially FREE within AWS Academy credits**
No ML, no Rekognition, no expensive services.

---

## Redeploy for Demo

When you're ready to record your video demo:
1. Re-paste your AWS credentials (they expire)
2. `terraform apply -var-file="prod.tfvars"`
3. Click Refresh on the dashboard
4. Wait 5-10 minutes for chart data to populate
5. Record demo
6. `terraform destroy`

---

## What to say in your report

**Services comparison (for report section):**
- Lambda vs EC2: Lambda chosen because it's event-driven, scales to zero (no idle cost), perfect for scheduled 5-min fetch tasks
- DynamoDB vs RDS: DynamoDB chosen because price data is time-series (no joins needed), scales automatically, TTL feature saves cost
- CloudFront vs direct S3: CloudFront adds HTTPS, caching at edge, faster globally
- EventBridge vs manual cron: EventBridge is serverless, no infrastructure to manage, sub-minute accuracy
