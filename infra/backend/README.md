# Deploy do backend (EC2)

## 1. Provisionar a infraestrutura

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars
# editar terraform.tfvars
terraform init
terraform plan
terraform apply
terraform output
```

## 2. Criar o arquivo de ambiente na EC2

O `backend.env` não é versionado e não é criado automaticamente com segredos.

```bash
scp infra/backend/backend.env.example ubuntu@<API_PUBLIC_IP>:/tmp/backend.env
ssh ubuntu@<API_PUBLIC_IP> \
  'sudo install -o root -g root -m 600 /tmp/backend.env /etc/winning-predictions/backend.env'
ssh ubuntu@<API_PUBLIC_IP> 'sudo nano /etc/winning-predictions/backend.env'
```

Preencha todas as variáveis. O `DB_URL` deve usar o endpoint do RDS com `?sslmode=require`.

## 3. Apontar o DNS

```text
api.seudominio.com  A  <API_PUBLIC_IP>
```

Aguarde a propagação antes de habilitar o TLS.

## 4. Deploy

```bash
cd infra/backend

API_HOST=<API_PUBLIC_IP> \
API_DOMAIN=api.seudominio.com \
SSH_KEY=~/.ssh/winning-predictions-prod.pem \
ENABLE_TLS=1 \
LETSENCRYPT_EMAIL=seu-email@dominio.com \
./deploy.sh
```

Variáveis opcionais:

| Variável | Default | Descrição |
|---|---|---|
| `SSH_USER` | `ubuntu` | Usuário SSH |
| `SSH_PORT` | `22` | Porta SSH |
| `SSH_KEY` | vazio | Caminho da chave privada |
| `SKIP_BUILD` | `0` | `1` para não rodar o Maven |
| `JAR_PATH` | `backend/target/guesses-0.0.1-SNAPSHOT.jar` | JAR a enviar |
| `ENABLE_TLS` | `0` | `1` para emitir certificado com Certbot |
| `LETSENCRYPT_EMAIL` | vazio | Obrigatório se `ENABLE_TLS=1` |
| `FORCE_NGINX_CONFIG` | `0` | `1` para recriar o config do Nginx (sobrescreve ajustes do Certbot) |

## 5. Validar

```bash
curl -fsS https://api.seudominio.com/verify/health
ssh ubuntu@<API_PUBLIC_IP> 'sudo journalctl -u winning-predictions -n 100 --no-pager'
```

## 6. Rollback

```bash
API_HOST=<API_PUBLIC_IP> \
SSH_KEY=~/.ssh/winning-predictions-prod.pem \
./rollback.sh
```

O rollback restaura `app.jar.prev` e reinicia o serviço. Migrações Flyway são forward-only; para reverter schema, restaure um snapshot do RDS.
