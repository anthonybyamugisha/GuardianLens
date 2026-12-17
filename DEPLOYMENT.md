# GuardianLens Backend Deployment (AWS)

Architecture: **Elastic Beanstalk (native Python 3.15 platform, no Docker)**
+ **Application Load Balancer (internal)** + **CloudFront (VPC origin)** +
**RDS for PostgreSQL** + **CodePipeline / CodeBuild** for automatic deploys.
Region: **eu-north-1**. No custom domain: the apps use the CloudFront HTTPS URL.

```
GitHub main ─► CodePipeline ─► CodeBuild ─► Elastic Beanstalk (EC2 + internal ALB) ─► RDS PostgreSQL
                                                   ▲
                                                   │ private VPC origin (HTTP:80)
                                        CloudFront (HTTPS, *.cloudfront.net default cert)
                                                   │
                          https://d1u0od8csdmwjs.cloudfront.net
```

- Environment: `GuardianLens-Backend-env-1` (load balanced, min 1 / max 4, t3.micro + t3.small)
- The ALB is **internal** and has an HTTP:80 listener only; public traffic reaches
  it only through CloudFront via a VPC origin (`guardianlens-origin`).
- CloudFront: CachingDisabled, AllViewerExceptHostHeader, all HTTP methods,
  redirect HTTP → HTTPS, default `*.cloudfront.net` certificate.
- AWS does not issue ACM certificates for `*.elasticbeanstalk.com`; CloudFront's
  default certificate is what provides trusted HTTPS without a custom domain.
- Old single-instance environment `GuardianLens-Backend-env` can be deleted once
  the CloudFront URL is verified.

Files that make this work (already in the repo):

- `Procfile` – starts Django with Gunicorn (`config.wsgi:application`)
- `.ebextensions/01_django.config` – health check path, WSGI settings, and
  container commands `00_ensure_database`, `01_migrate`, `02_collectstatic`
- `backend/ensure_database.py` – creates the `guardianlens` database on RDS if missing
- `buildspec.yml` – CodeBuild installs `requirements.txt` and runs checks
- `scripts/package_backend.py` – builds `dist/guardianlens-backend.zip` for
  manual console uploads

---

## Step 1 – Create the RDS PostgreSQL database

1. Open **RDS → Databases → Create database**.
2. Engine: **PostgreSQL** (latest default version). Template: **Free tier**
   if offered, otherwise **Dev/Test**.
3. Settings:
   - DB instance identifier: `guardianlens-db`
   - Master username: `guardianlens`
   - Credentials: set a strong password (save it in a password manager)
   - Initial database name (`Additional configuration`): `guardianlens`
4. Instance: **Burstable classes → db.t4g.micro** (or `db.t3.micro`),
   storage 20 GB gp3, storage autoscaling off.
5. Connectivity:
   - VPC: default VPC
   - Public access: **No**
   - VPC security group: **Create new** → name `guardianlens-rds-sg`
   - Availability Zone: no preference; Multi-AZ: **No**
6. Additional configuration: backup retention 7 days (or 1 for dev).
7. **Create database** (takes ~5 minutes).
8. Copy the **Endpoint** (e.g. `guardianlens-db.xxxx.eu-north-1.rds.amazonaws.com`).

Connection string for Django:

```
postgres://guardianlens:<URL-encoded-password>@<endpoint>:5432/guardianlens
```

If your password contains `@ : / ? # %`, URL-encode it first:

```powershell
python -c "import urllib.parse; print(urllib.parse.quote('YOUR_PASSWORD', safe=''))"
```

---

## Step 2 – Create the Elastic Beanstalk environment

1. Open **Elastic Beanstalk → Create application**.
   - Application name: `GuardianLens-Backend`
2. Environment tier: **Web server environment**.
3. Environment information:
   - Environment name: `GuardianLens-Backend-env`
   - Domain: leave generated (e.g. `GuardianLens-Backend-env.eu-north-1.elasticbeanstalk.com`)
4. Platform:
   - Platform: **Python**
   - Platform branch: **Python 3.13 running on 64bit Amazon Linux 2023**
   - Platform version: recommended/default
5. Application code: **Sample application** (we deploy our code in Step 6).
6. Presets: choose **General purpose / Load balanced** (needed for HTTPS/ALB).
   - Instance type: `t3.micro` (or `t4g.small` if offered and cheaper)
   - Capacity: min 1, max 1 (set max 2 later if you need availability)
   - Service role and EC2 instance profile: leave **Create new**
7. VPC/network: default VPC, default subnets, **Public IP enabled**.
8. Under Load balancer (if shown): health check path `/api/health/`,
   protocol HTTP, port 80.
9. **Create environment** and wait until health is **Ok**. Note the URL:
   `https://GuardianLens-Backend-env.eu-north-1.elasticbeanstalk.com`
   (HTTPS is enabled in Step 5).

---

## Step 3 – Let Elastic Beanstalk reach RDS

1. Open **EC2 → Security groups** and find:
   - `guardianlens-rds-sg` (created with RDS)
   - the Beanstalk instance security group, named like
     `awseb-e-xxxxxxxx-stack-AWSEBSecurityGroup-xxxxxxxx`
2. Edit **`guardianlens-rds-sg`** inbound rules → **Edit inbound rules** →
   **Add rule**:
   - Type: **PostgreSQL** (TCP 5432)
   - Source: **Custom** → select the Beanstalk security group
3. Save. Only your Beanstalk instances can reach the database now.

---

## Step 4 – Set environment variables in Elastic Beanstalk

**Elastic Beanstalk → GuardianLens-Backend-env → Configuration → Software →
Edit → Environment properties** and add:

| Name | Value |
|---|---|
| `DJANGO_SECRET_KEY` | long random string (see command below) |
| `DATABASE_URL` | `postgres://guardianlens:...@<rds-endpoint>:5432/guardianlens` |
| `DJANGO_CSRF_TRUSTED_ORIGINS` | `https://GuardianLens-Backend-env.eu-north-1.elasticbeanstalk.com` |
| `DJANGO_ALLOWED_HOSTS` | leave unset (defaults to `*` so ALB health checks work) |
| `DJANGO_DEBUG` | `0` (already set by `.ebextensions`) |
| `DISABLE_AUTH` | `0` (already set by `.ebextensions`) |

Generate a secret key:

```powershell
.\venv\Scripts\python.exe -c "from django.core.management.utils import get_random_secret_key; print(get_random_secret_key())"
```

Optional email settings (password reset + weekly summaries):

| Name | Value |
|---|---|
| `EMAIL_BACKEND` | `django.core.mail.backends.smtp.EmailBackend` |
| `EMAIL_HOST` | `email-smtp.eu-north-1.amazonaws.com` (SES) |
| `EMAIL_PORT` | `587` |
| `EMAIL_USE_TLS` | `1` |
| `EMAIL_HOST_USER` | SES SMTP username |
| `EMAIL_HOST_PASSWORD` | SES SMTP password |
| `DEFAULT_FROM_EMAIL` | `GuardianLens <no-reply@your-verified-sender>` |

Apply changes and wait for the environment to update.

---

## Step 5 – HTTPS via CloudFront VPC origin

AWS does not issue ACM certificates for `*.elasticbeanstalk.com`, and the
environment's ALB is internal. Public HTTPS is provided by CloudFront:

1. **CloudFront → VPC origins → Create VPC origin**:
   - Name: `guardianlens-origin`
   - Origin ARN: the environment's ALB ARN
   - Protocol: **HTTP only**, port 80
   - Wait for status **Deployed**.
2. **CloudFront → Distributions → Create distribution**:
   - Origin domain: select the VPC origin `guardianlens-origin`
   - Viewer protocol policy: **Redirect HTTP to HTTPS**
   - Allowed HTTP methods: GET, HEAD, OPTIONS, PUT, POST, PATCH, DELETE
   - Cache policy: **Managed-CachingDisabled** (`4135ea2d-6df8-44a3-9df3-4b5a84be39ad`)
   - Origin request policy: **Managed-AllViewerExceptHostHeader** (`b689b0a8-53d0-40ab-baf2-68738e2966ac`)
   - WAF: disabled; no alternate domain/custom certificate needed
   - Price class: All
3. Set `DJANGO_CSRF_TRUSTED_ORIGINS` on the environment to
   `https://<distribution-domain>.cloudfront.net`.
4. Verify: `https://<distribution-domain>.cloudfront.net/api/health/` returns
   `{"status": "ok"}` (and HTTP:80 redirects to HTTPS).

---

## Step 6 – Deploy the code

### Option A – First deploy from the console (fastest)

```powershell
.\venv\Scripts\python.exe scripts\package_backend.py
```

Then in **Elastic Beanstalk → GuardianLens-Backend-env → Upload and deploy**:

1. Choose `dist/guardianlens-backend.zip`
2. Version label: `v1`
3. **Deploy**

Wait for health **Ok** and check `https://<env-url>/api/health/`.
`.ebextensions` runs `migrate` and `collectstatic` automatically during deploy.
Check **Logs** (Environment → Logs → Request logs) if deployment fails.

### Option B – Automatic deploys with CodePipeline (then every push to `main` deploys)

1. Push this repo (with the deployment files) to GitHub `main`.
2. **Developer Tools → Connections → Create connection**:
   - Provider: GitHub
   - Name: `guardianlens-github`
   - Authorize and install the AWS Connector for GitHub on the
     `anthonybyamugisha/GuardianLens` repository
3. **CodePipeline → Create pipeline**:
   - Pipeline name: `guardianlens-backend-pipeline`
   - Service role: new role
   - Source: GitHub (via connection) → repo `anthonybyamugisha/GuardianLens`,
     branch `main`, change detection **GitHub webhooks**
   - Build provider: **AWS CodeBuild** → Create project:
     - Name: `guardianlens-backend-build`
     - Environment: managed image, Amazon Linux, runtime Python 3.13
     - Use buildspec from source root (`buildspec.yml`)
   - Deploy provider: **AWS Elastic Beanstalk**
     - Application: `GuardianLens-Backend`
     - Environment: `GuardianLens-Backend-env`
4. **Create pipeline**. It runs source → build → deploy once automatically.

---

## Step 7 – Point the Flutter apps at AWS

Both apps already read `API_BASE_URL` at build/run time.

```powershell
# Parent app
cd apps\parent_app
flutter run --dart-define=API_BASE_URL=https://d1u0od8csdmwjs.cloudfront.net

# Child agent
cd apps\child_agent
flutter run --dart-define=API_BASE_URL=https://d1u0od8csdmwjs.cloudfront.net
```

Use the same flag for `flutter build apk --dart-define=...` / release builds.

---

## Optional – Create an admin user

With the EB CLI installed and the environment linked:

```powershell
eb ssh GuardianLens-Backend-env
cd /var/app/current/backend
source /var/app/venv/*/bin/activate
python3 manage.py createsuperuser
```

Or register a parent account from the app; admin access is optional.

---

## Costs to watch

- **Elastic Beanstalk / EC2**: t3.micro instance + root volume
- **Application Load Balancer**: usually the largest fixed cost (~$16–20/month)
- **RDS db.t4g.micro**: free-tier eligible on new accounts, otherwise ~$15/month
- No NAT gateway, no ECR, no Docker, no custom domain

For a demo you can stop/delete the environment (and RDS) when not in use.
