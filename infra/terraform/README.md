# Terraform — AWS

Provisiona a base de produção do backend: VPC, subnets, Security Groups, IAM, EC2, Elastic IP, RDS PostgreSQL e alarmes CloudWatch.

## Pré-requisitos

- Terraform >= 1.6
- AWS CLI configurada (`aws sts get-caller-identity`)
- Key pair EC2 criado previamente (ou use apenas SSM, deixando `key_name` nulo)

Criar key pair via CLI (se ainda não existir):

```bash
aws ec2 create-key-pair \
  --key-name winning-predictions-prod \
  --query 'KeyMaterial' \
  --output text > ~/.ssh/winning-predictions-prod.pem
chmod 400 ~/.ssh/winning-predictions-prod.pem
```

## Configuração

```bash
cp terraform.tfvars.example terraform.tfvars
# editar terraform.tfvars
```

Variáveis principais:

| Variável | Default | Descrição |
|---|---|---|
| `aws_region` | `sa-east-1` | Região AWS |
| `project_name` | `winning-predictions` | Prefixo dos recursos |
| `environment` | `prod` | Ambiente |
| `vpc_cidr` | `10.20.0.0/16` | CIDR da VPC |
| `public_subnet_cidr` | `10.20.1.0/24` | Subnet pública da EC2 |
| `private_subnet_cidrs` | duas subnets | Subnets privadas do RDS |
| `instance_type` | `t3.small` | Tipo da EC2 |
| `key_name` | `null` | Key pair SSH (nulo usa somente SSM) |
| `ssh_cidr` | `0.0.0.0/0` | Restrinja para `SEU_IP/32` |
| `db_instance_class` | `db.t4g.small` | Classe do RDS |
| `db_engine_version` | `16.4` | Versão do PostgreSQL |
| `db_allocated_storage` | `50` | Armazenamento inicial (GB) |
| `db_multi_az` | `true` | Multi-AZ do RDS |
| `db_backup_retention_period` | `14` | Retenção de backup (dias) |
| `db_name` | `winning_predictions` | Nome do banco |
| `db_username` | `winning_predictions_app` | Usuário master |
| `db_password` | obrigatório | Senha do RDS (sensitive) |
| `domain_name` | vazio | Domínio da API (usado em outputs) |

> Não commite `terraform.tfvars`. Prefira passar a senha via `TF_VAR_db_password` ou usar um gerenciador de segredos.

## Execução

```bash
terraform init
terraform plan
terraform apply
terraform output
```

## State remoto (recomendado)

1. Crie um bucket S3 versionado e criptografado.
2. Crie uma tabela DynamoDB com chave de hash `LockID` (String).
3. Copie `backend.tf.example` para `backend.tf` e preencha os valores.
4. Rode `terraform init -migrate-state`.

## Observações

- O RDS é criado com `deletion_protection = true` e snapshot final obrigatório. Para destruir, desative a proteção e remova o snapshot se necessário.
- A EC2 não expõe a porta 8080; o acesso é via Nginx nas portas 80/443.
- O `user_data` da EC2 executa `infra/backend/setup-ec2.sh` para instalar Java 21, Nginx, Certbot e criar o usuário `winning`.
- O RDS usa subnets privadas e só aceita conexões do Security Group da EC2.
- Ajuste `db_engine_version` para uma versão disponível na sua região/console AWS.
