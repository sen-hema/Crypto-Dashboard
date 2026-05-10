terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }

  # ---------- CHANGE THIS BUCKET NAME TO SOMETHING UNIQUE ----------
backend "s3" {
  bucket  = "crypto-dash-tf-state-hema"
  key     = "crypto-dashboard/terraform.tfstate"
  region  = "us-east-1"
  encrypt = true
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Project     = "CryptoDashboard"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

# ── Storage ──────────────────────────────────────────────────────────
module "s3" {
  source      = "./modules/s3"
  project     = var.project
  environment = var.environment
}

# ── Database ─────────────────────────────────────────────────────────
module "dynamodb" {
  source      = "./modules/dynamodb"
  project     = var.project
  environment = var.environment
}

# ── Compute (Lambda) ─────────────────────────────────────────────────
module "lambda" {
  source               = "./modules/lambda"
  project              = var.project
  environment          = var.environment
  prices_table_name    = module.dynamodb.prices_table_name
  prices_table_arn     = module.dynamodb.prices_table_arn
  alerts_table_name    = module.dynamodb.alerts_table_name
  alerts_table_arn     = module.dynamodb.alerts_table_arn
  sns_topic_arn        = module.sns_cloudwatch.alerts_topic_arn
  coins                = var.coins
}

# ── Networking ───────────────────────────────────────────────────────
module "api_gateway" {
  source               = "./modules/api_gateway"
  project              = var.project
  environment          = var.environment
  fetcher_lambda_arn   = module.lambda.fetcher_arn
  fetcher_lambda_name  = module.lambda.fetcher_name
  analytics_lambda_arn = module.lambda.analytics_arn
  analytics_lambda_name = module.lambda.analytics_name
  alerts_lambda_arn    = module.lambda.alerts_arn
  alerts_lambda_name   = module.lambda.alerts_name
}

module "cloudfront" {
  source           = "./modules/cloudfront"
  project          = var.project
  environment      = var.environment
  s3_bucket_id     = module.s3.frontend_bucket_id
  s3_bucket_domain = module.s3.frontend_bucket_domain
  api_gateway_url  = module.api_gateway.api_url
}

# ── Scheduling & Alerting ────────────────────────────────────────────
module "eventbridge" {
  source               = "./modules/eventbridge"
  project              = var.project
  environment          = var.environment
  fetcher_lambda_arn   = module.lambda.fetcher_arn
  fetcher_lambda_name  = module.lambda.fetcher_name
  alerts_lambda_arn    = module.lambda.alerts_arn
  alerts_lambda_name   = module.lambda.alerts_name
}

module "sns_cloudwatch" {
  source       = "./modules/sns_cloudwatch"
  project      = var.project
  environment  = var.environment
  alert_email  = var.alert_email
  lambda_names = [module.lambda.fetcher_name, module.lambda.analytics_name, module.lambda.alerts_name]
}

# ── Upload frontend to S3 ────────────────────────────────────────────
resource "aws_s3_object" "frontend" {
  bucket       = module.s3.frontend_bucket_id
  key          = "index.html"
  source       = "${path.module}/frontend/index.html"
  content_type = "text/html"
  etag         = filemd5("${path.module}/frontend/index.html")
}
