# Deploying Syntra on AWS (Single EC2 + Docker Compose)

This setup runs the full Syntra stack (`web`, `syntra-api`, `syntra-ai`, `mysql`, `redis`, `kafka`, `prometheus`, `grafana`) on a single AWS EC2 instance using [docker-compose.prod.yml](../../docker-compose.prod.yml).

- **Only port `80` (HTTP)** is exposed publicly (plus `22` for SSH, and `443` reserved for HTTPS later).
- MySQL, Redis, Kafka, Spring Boot API, and FastAPI AI stay strictly on the private Docker network.
- Prometheus (`9090`) and Grafana (`3001`) bind to `127.0.0.1` on the EC2 host — access them via SSH tunnel.

## Recommended instance sizing

| Resource | Recommendation |
|---|---|
| Instance type | `t3.medium` (2 vCPU, 4 GB RAM) — minimum recommended with MySQL + Kafka + Spring Boot + AI + Grafana |
| Storage | `30 GB` `gp3` EBS volume (encrypted) |
| OS | Ubuntu 24.04 LTS |
| Swap | 2 GB (added automatically by `user_data.sh`) |

---

## Step 1: Provision the EC2 instance

### Option A: Terraform (recommended)

Prerequisites: AWS CLI configured (`aws configure`), Terraform >= 1.5, and an existing EC2 Key Pair in your target region.

```bash
cd SYNTRA/deploy/aws/terraform
terraform init
terraform apply \
  -var="key_pair_name=YOUR_KEY_PAIR_NAME" \
  -var="aws_region=ap-south-1" \
  -var="ssh_allowed_cidr=YOUR_PUBLIC_IP/32"
```

Note the printed `public_ip`, `app_url`, `ssh_command`, and `grafana_tunnel_command`.

### Option B: AWS Console

1. Launch an **Ubuntu 24.04 LTS** `t3.medium` instance with a **30 GB gp3** root volume.
2. In Security Group **Inbound rules**, allow:
   - `SSH (22)` from **My IP**
   - `HTTP (80)` from `0.0.0.0/0`
   - `HTTPS (443)` from `0.0.0.0/0` (for later)
3. Paste the contents of [terraform/user_data.sh](./terraform/user_data.sh) into **Advanced details → User data**.
4. Allocate and associate an **Elastic IP** so the URL doesn't change on stop/start.

---

## Step 2: Copy Syntra to the EC2 instance

Wait ~2 minutes after boot for `user_data.sh` to finish installing Docker, then SSH in:

```bash
ssh -i /path/to/YOUR_KEY.pem ubuntu@YOUR_EC2_PUBLIC_IP
docker --version && docker compose version
```

Clone your repository on the EC2 instance (or `scp` the folder up):

```bash
git clone <YOUR_SYNTRA_REPO_URL>
cd SYNTRA
```

*(If uploading locally without git: run `rsync -avz --exclude node_modules --exclude target --exclude .git -e "ssh -i /path/to/YOUR_KEY.pem" ./SYNTRA/ ubuntu@YOUR_EC2_PUBLIC_IP:~/SYNTRA/` from your laptop.)*

---

## Step 3: Deploy

```bash
chmod +x deploy/aws/deploy.sh
./deploy/aws/deploy.sh
```

On the first run, `deploy.sh`:
1. Creates `.env.prod` from [env.prod.example](./env.prod.example) with randomly generated secrets (`DB_PASSWORD`, `DB_ROOT_PASSWORD`, `JWT_SECRET`, `GRAFANA_ADMIN_PASSWORD`).
2. Auto-detects the EC2 public IP via IMDSv2 and sets `PUBLIC_URL=http://<EC2_PUBLIC_IP>`.
3. Builds the images and starts all containers with `restart: unless-stopped`.

*(Optional)* To connect a real LLM instead of built-in local rules, edit `.env.prod` (`LLM_API_KEY`, `LLM_BASE_URL`, `LLM_MODEL`) and re-run `./deploy/aws/deploy.sh`.

Open `http://YOUR_EC2_PUBLIC_IP` in your browser!

Default seeded accounts (change passwords after login):

| Account | Password | Role |
|---|---|---|
| `admin` | `Admin@123` | Admin |
| `aisha` | `User@123` | User |
| `kabir` | `User@123` | User |

---

## Step 4: Access Grafana & Prometheus (SSH Tunnel)

From your local machine:

```bash
ssh -i /path/to/YOUR_KEY.pem -N \
  -L 3001:localhost:3001 \
  -L 9090:localhost:9090 \
  ubuntu@YOUR_EC2_PUBLIC_IP
```

- Grafana: http://localhost:3001 (user `admin`, password from `GRAFANA_ADMIN_PASSWORD` in `.env.prod`)
- Prometheus: http://localhost:9090

---

## Day-2 operations

### View logs
```bash
docker compose -f docker-compose.prod.yml --env-file .env.prod logs -f syntra-api
```

### Update after pulling new code
```bash
git pull
./deploy/aws/deploy.sh
```

### Backup MySQL
```bash
docker compose -f docker-compose.prod.yml --env-file .env.prod exec -T mysql \
  mysqldump -u syntra -p"$(grep '^DB_PASSWORD=' .env.prod | cut -d= -f2-)" syntra \
  > syntra-backup-$(date +%F).sql
```

### Check resource usage
```bash
docker stats
free -h
```

---

## Adding a custom domain + HTTPS later

1. Point a Route 53 (or DNS) `A` record to your Elastic IP.
2. Put **Caddy** (automatic Let's Encrypt TLS) or Nginx + Certbot in front of port `80` (moving `web` from `80:80` to `127.0.0.1:8081:80`).
3. Update `PUBLIC_URL=https://your-domain.com` in `.env.prod` and re-run `./deploy/aws/deploy.sh` so `CORS_ORIGINS` matches.
