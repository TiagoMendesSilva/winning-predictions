# Infraestrutura de deploy

Estrutura de apoio ao deploy do backend na AWS e à distribuição do aplicativo mobile (Android e iOS) para um grupo fechado de aproximadamente 100 usuários.

```text
infra/
├── terraform/          # VPC, IAM, EC2, RDS, Elastic IP e alarmes CloudWatch
├── backend/            # Bootstrap da EC2, deploy/rollback, systemd e Nginx
├── mobile/             # Build EAS Android/iOS, Firebase App Distribution e TestFlight
├── Makefile            # Atalhos para Terraform e deploy
└── .gitignore          # Ignora estado do Terraform e segredos locais
```

## Ordem de execução

### 1. Firebase e Apple

Siga as seções 5, 6 e 9 de [`docs/PLANO_DEPLOY.md`](../docs/PLANO_DEPLOY.md):

1. Criar/reutilizar projeto no Firebase.
2. Registrar o app Android `com.tiagomendessilva.mobile`.
3. Cadastrar SHA-1 de release no Google Cloud OAuth e no Firebase.
4. Criar grupo `testers` no App Distribution.
5. Contratar o Apple Developer Program, criar o app no App Store Connect com o bundle ID e criar o cliente OAuth iOS no Google Cloud.
6. Para iOS: configurar TestFlight (recomendado para ~100 usuários) ou Firebase App Distribution Ad Hoc.

### 2. AWS com Terraform

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars
# editar terraform.tfvars (região, key_name, ssh_cidr, db_password, domínio)

terraform init
terraform plan
terraform apply
terraform output
```

Para state remoto, copie `backend.tf.example` para `backend.tf` e crie antes o bucket S3 e a tabela de lock no DynamoDB.

### 3. Backend

```bash
scp infra/backend/backend.env.example ubuntu@<API_PUBLIC_IP>:/tmp/backend.env
ssh ubuntu@<API_PUBLIC_IP> \
  'sudo install -o root -g root -m 600 /tmp/backend.env /etc/winning-predictions/backend.env'
ssh ubuntu@<API_PUBLIC_IP> 'sudo nano /etc/winning-predictions/backend.env'

cd infra/backend
API_HOST=<API_PUBLIC_IP> \
API_DOMAIN=api.seudominio.com \
SSH_KEY=~/.ssh/winning-predictions-prod.pem \
ENABLE_TLS=1 \
LETSENCRYPT_EMAIL=seu-email@dominio.com \
./deploy.sh
```

Detalhes em [`backend/README.md`](backend/README.md).

### 4. Mobile

Android (Firebase App Distribution):

```bash
cd infra/mobile
./build-android.sh

APK_PATH=/caminho/app-release.apk ./distribute-firebase.sh
```

iOS (TestFlight — recomendado para ~100 usuários):

```bash
cd infra/mobile
./build-ios.sh
./submit-testflight.sh
```

iOS (Firebase App Distribution Ad Hoc — alternativa):

```bash
cd infra/mobile
IPA_PATH=/caminho/app.ipa \
FIREBASE_IOS_APP_ID=<app-id-ios> \
./distribute-firebase-ios.sh
```

Detalhes em [`mobile/README.md`](mobile/README.md).

## Atalhos com Make

```bash
cd infra
make help
make tf-plan
make backend-deploy
make mobile-build
make mobile-build-ios
make mobile-submit-testflight
```

## Observações

- Nunca commite `terraform.tfvars`, `terraform.tfstate`, `backend.env`, keystores, certificados Apple ou service account JSON.
- `FOOTBAL_API_KEY` é o nome exato esperado pelo `application.properties`.
- O `GOOGLE_CLIENT_ID` do backend deve ser igual ao `EXPO_PUBLIC_GOOGLE_CLIENT_ID` do app.
- Para iOS, o Google Sign-In também exige cliente OAuth iOS + `iosUrlScheme` + `iosClientId`.
- Para ~100 usuários: Android via Firebase App Distribution; iOS via TestFlight (evita o limite de 100 dispositivos/ano do Ad Hoc).
- O RDS é privado; a porta 5432 só é liberada para o Security Group da EC2.
- A porta 8080 do backend não é exposta publicamente; o Nginx faz o proxy para `127.0.0.1:8080`.
