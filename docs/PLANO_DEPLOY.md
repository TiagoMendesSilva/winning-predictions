# Plano de Deploy — Winning Predictions

Documento de planejamento para publicação do aplicativo mobile (Android e iOS) para um grupo limitado de aproximadamente 100 usuários, além do deploy do backend/banco de dados em produção na AWS (EC2 + RDS PostgreSQL).

> **Escopo deste documento:** planejamento e operação de deploy. As alterações de código listadas na seção 4 ainda não foram aplicadas ao projeto.

---

## 1. Objetivo e escopo

| Componente | Destino em produção |
|---|---|
| Aplicativo Android (React Native / Expo) | Firebase App Distribution (APK para até ~100 testers) |
| Aplicativo iOS (React Native / Expo) | TestFlight (recomendado para ~100 usuários) ou Firebase App Distribution Ad Hoc |
| Versão web (opcional) | Firebase Hosting |
| Backend Spring Boot | EC2 Ubuntu 24.04 + Nginx + systemd |
| Banco de dados | Amazon RDS PostgreSQL privado |
| Autenticação | Google Sign-In (Android e iOS) + JWT emitido pelo backend |
| DNS/TLS | Domínio próprio + Let's Encrypt |

**Premissa:** o aplicativo é React Native com Expo e será distribuído para um grupo fechado de aproximadamente 100 usuários. Para Android, o Firebase App Distribution atende com folga (limites atuais: 500 testers por projeto e 200 por grupo). Para iOS, a recomendação é **TestFlight**, pois o App Distribution para iOS usa distribuição Ad Hoc e exige registro de UDID, com limite da Apple de 100 dispositivos por família de produto por ano de assinatura — exatamente no limite de 100 usuários. O Firebase continua sendo usado para Android, Hosting opcional e, se desejado, para iOS via Ad Hoc. O backend e o banco permanecem na AWS. Para lojas públicas, veja a seção 9.8.

---

## 2. Premissas e decisões

1. **Região AWS:** `sa-east-1` (São Paulo) para menor latência no Brasil, ou `us-east-1` para menor custo.
2. **RDS Multi-AZ:** recomendado para produção; pode ser desativado inicialmente para reduzir custo.
3. **Domínios:** `api.seudominio.com` para a API e `app.seudominio.com` para a versão web (se usada).
4. **Firebase:** reutilizar o projeto existente `winning-predictions-9da50` (presente em `mobile/google-services.json`) ou criar um novo.
5. **Android:** Firebase App Distribution, grupo `testers` com os e-mails dos ~100 usuários.
6. **iOS:** TestFlight (recomendado) com testers externos ou internos; alternativa Firebase App Distribution Ad Hoc se você quiser um único canal e aceitar o limite de 100 dispositivos/ano da Apple.
7. **Apple:** é obrigatória a assinatura do **Apple Developer Program** (US$ 99/ano) tanto para TestFlight quanto para Ad Hoc. O EAS Build gera o IPA na nuvem; não é necessário Mac para o build, mas é necessário configurar credenciais Apple/App Store Connect.
8. **Google OAuth:** manter o Web Client ID atual; cadastrar cliente Android com SHA-1 de release e cliente iOS com o bundle ID no mesmo projeto Google Cloud.
9. **Banco:** o Terraform cria o RDS com o usuário master `winning_predictions_app` e database `winning_predictions`. O Flyway aplica as migrações `V1` a `V11` na primeira subida.
10. **Segredos:** nunca versionar `terraform.tfvars`, `backend.env`, keystore, certificados Apple ou service account JSON.

---

## 3. Arquitetura

```text
┌──────────────────────────────┐        ┌──────────────────────────────┐
│  Android (Expo / EAS Build)  │        │  iOS (Expo / EAS Build)      │
│  package: com.tiagomendessilva.mobile │  bundle: com.tiagomendessilva.mobile
└──────────────┬───────────────┘        └──────────────┬───────────────┘
               │ APK                                   │ IPA
               ▼                                       ▼
┌──────────────────────────────┐        ┌──────────────────────────────┐
│  Firebase App Distribution   │        │  TestFlight (App Store       │
│  (entrega do APK aos testers)│        │  Connect) — recomendado      │
└──────────────────────────────┘        └──────────────┬───────────────┘
                                                       │
               ┌───────────────────────────────────────┘
               ▼
┌─────────────────────────────────────────────────────────────┐
│  AWS VPC 10.20.0.0/16                                       │
│                                                             │
│  ┌─────────────────────────────┐      ┌──────────────────┐  │
│  │ EC2 pública (Elastic IP)    │      │ RDS PostgreSQL   │  │
│  │ Ubuntu 24.04 + Java 21      │─────▶│ Subnets privadas │  │
│  │ Nginx (443) → Spring :8080  │ TLS  │ Multi-AZ (opc.)  │  │
│  │ systemd: winning-predictions│      │ Backup 14 dias   │  │
│  └──────────────┬──────────────┘      └──────────────────┘  │
│                 │                                            │
└─────────────────┼────────────────────────────────────────────┘
                  │ HTTPS
                  ▼
        ┌──────────────────────┐        ┌──────────────────────────────┐
        │ API Football         │        │ Google Cloud OAuth           │
        │ v3.football.api-sports.io │   │ Android (SHA-1) + iOS (bundle)│
        └──────────────────────┘        └──────────────────────────────┘

Firebase Hosting (opcional): app.seudominio.com → build web do Expo
```

**Fluxo de autenticação (Android e iOS):**

```text
App → GoogleSignin.signIn() → ID Token → POST /auth/google
    → Backend valida ID Token (GoogleIdTokenVerifier)
    → Backend emite JWT próprio → App salva JWT → chamadas autenticadas
```

**Distribuição para ~100 usuários:**

```text
Android: APK → Firebase App Distribution → grupo testers (até 200 por grupo)
iOS:     IPA → TestFlight → testers externos (até 10.000) ou internos (até 100)
iOS alt: IPA Ad Hoc → Firebase App Distribution → UDIDs registrados (limite Apple: 100/ano)
```

---

## 4. Diagnóstico do projeto e pendências de código

### 4.1 O que já existe

- Backend Spring Boot 3.5.3, Java 21, Maven Wrapper, porta padrão `8080`.
- PostgreSQL + Flyway com migrações `V1` a `V11`.
- Health check público: `GET /verify/health` → `{"status":"UP"}`.
- Segurança JWT stateless; rotas públicas: `/auth/**`, `/verify/**`, `/error`, `/leagues/*/logo`, `/shields/**`.
- Mobile Expo 54 / React Native 0.81, Android package `com.tiagomendessilva.mobile`; `ios.supportsTablet = true`, sem `ios.bundleIdentifier` definido.
- Firebase já configurado em `mobile/google-services.json` (Android):
  - Projeto: `winning-predictions-9da50`
  - App ID Android: `1:121656480060:android:b25f900477434cd8cece39`
- EAS configurado em `mobile/eas.json` apenas com perfis Android (perfil `production` gera APK).
- Assets de ícone/splash presentes em `mobile/assets/`.

### 4.2 Pendências obrigatórias antes do deploy

| Item | Arquivo | Ajuste necessário |
|---|---|---|
| URL da API fixa no app | `mobile/src/api/api.ts:5` | Usar `process.env.EXPO_PUBLIC_API_URL` com `https://api.seudominio.com` |
| Assinatura de release Android | `mobile/android/app/build.gradle:115` | Release usa `signingConfigs.debug`; configurar keystore de produção ou credenciais EAS |
| Bundle ID iOS ausente | `mobile/app.json` | Adicionar `ios.bundleIdentifier` (ex.: `com.tiagomendessilva.mobile`) e `ios.buildNumber` |
| Perfis iOS no EAS | `mobile/eas.json` | Adicionar perfis iOS de build (TestFlight/store e Ad Hoc/internal) e `submit` |
| Google Sign-In iOS | `mobile/app.json` + `LoginScreen.tsx` | Adicionar `iosUrlScheme` no plugin e `iosClientId` no `GoogleSignin.configure`; criar cliente OAuth iOS com o bundle ID |
| Client ID hardcoded | `mobile/src/services/google-auth.service.ts:5-6` | Ler de `EXPO_PUBLIC_GOOGLE_CLIENT_ID` |
| Chave RapidAPI no cliente | `mobile/src/api/soccer.api.ts` | Rotacionar a chave exposta e, preferencialmente, mover a chamada para o backend |
| Logs e clock skew | `backend/.../GoogleTokenService.java:25-49` | Remover `System.out.println` sensíveis e reduzir `setAcceptableTimeSkewSeconds(86400)` |
| CORS | `backend/.../security/SecurityConfig.java` | Adicionar CORS apenas se usar Firebase Hosting (web) |
| Branding/versão | `mobile/app.json` | Ajustar `name`/`slug` se desejado e definir `android.versionCode` |
| Perfil de build Android | `mobile/eas.json` | Revisar variáveis de ambiente e `autoIncrement` do `versionCode` |
| Conta Apple | Apple Developer / App Store Connect | Contratar Apple Developer Program e criar o app com o bundle ID |

> `mobile/android` está no `.gitignore`. Em builds EAS, o diretório nativo é regenerado; configurações de assinatura devem ficar em `eas credentials` ou em config plugin, não apenas no `build.gradle` local.

### 4.3 Pontos de atenção

- `backend/src/main/resources/application.properties` está versionado e usa placeholders de ambiente. Em produção, todas as variáveis devem ser definidas no `backend.env`.
- `FOOTBAL_API_KEY` está escrito com um “L” apenas; é exatamente o nome usado no `application.properties`.
- O `GOOGLE_CLIENT_ID` do backend deve ser igual ao `EXPO_PUBLIC_GOOGLE_CLIENT_ID` usado como `webClientId` no app.
- Para iOS, o Google Sign-In exige um cliente OAuth iOS (bundle ID) e o `iosUrlScheme` correspondente no `app.json`; o `webClientId` continua sendo usado para obter o `idToken` validado pelo backend.
- `JWT_SECRET` precisa ter pelo menos 32 bytes (usar `openssl rand -base64 48`).
- O backend precisa de saída HTTPS para Google e API Football; o Security Group da EC2 permite saída irrestrita por padrão.
- `google-services.json` não torna o SDK Firebase obrigatório. Para App Distribution, o APK é suficiente; para iOS via TestFlight, nenhum SDK Firebase é necessário. Se usar Firebase App Distribution no iOS, será necessário cadastrar um app iOS no Firebase (e `GoogleService-Info.plist` apenas se usar SDK Firebase).
- Para ~100 usuários, o limite do Firebase App Distribution (500 testers/projeto, 200/grupo) não é problema. O limite crítico é o Ad Hoc da Apple (100 dispositivos por família de produto por ano), motivo pelo qual TestFlight é recomendado no iOS.

---

## 5. Fase 0 — Contas e pré-requisitos

1. Conta Google (Firebase/Google Cloud).
2. Conta AWS com MFA no root e usuário IAM administrativo.
3. Domínio próprio com acesso ao DNS.
4. Conta Expo/EAS (`https://expo.dev`).
5. **Apple Developer Program** ativo (US$ 99/ano) e acesso ao App Store Connect.
6. Para iOS: certificado de distribuição e provisioning profile gerenciados pelo EAS; App Store Connect API key ou Apple ID configurados no EAS.
7. Ferramentas locais:
   - AWS CLI v2
   - Terraform >= 1.6
   - Firebase CLI (`npm install -g firebase-tools`)
   - EAS CLI (`npm install -g eas-cli`)
   - Node.js 20/22, Java 21, Maven
   - `keytool` (JDK), `psql`, `git`
   - macOS/Xcode apenas se for gerar builds iOS locais; o EAS Build gera o IPA na nuvem.
8. Acesso ao repositório GitHub.
9. Alertas de orçamento configurados na AWS (ex.: US$ 50/mês).

---

## 6. Fase 1 — Firebase (desde a criação da conta)

### 6.1 Criar conta e projeto

1. Acesse `https://console.firebase.google.com/`.
2. Faça login com a conta Google (crie uma se necessário).
3. Clique em **Criar projeto**.
4. Nome: `Winning Predictions`.
5. ID do projeto: `winning-predictions-prod` (ou reutilize `winning-predictions-9da50`).
6. Google Analytics: opcional; não é necessário para App Distribution.
7. Aceite os termos e conclua a criação.

> Se reutilizar `winning-predictions-9da50`, pule para 6.2.

### 6.2 Registrar o app Android

1. No console do Firebase: **Adicionar app** → **Android**.
2. Nome do app: `Winning Predictions`.
3. Package name: `com.tiagomendessilva.mobile` (exatamente igual ao `app.json`).
4. Apelido: `Winning Predictions Android`.
5. SHA-1 de debug: opcional neste momento.
6. Registrar app e baixar o `google-services.json`.
7. Salvar em `mobile/google-services.json` (substituir o existente se criar novo projeto).

> **iOS (opcional no Firebase):** se for usar Firebase App Distribution também no iOS, cadastre um app iOS com o bundle ID `com.tiagomendessilva.mobile` e guarde o App ID iOS. Para TestFlight, o cadastro no Firebase não é necessário. Só adicione o SDK Firebase/`GoogleService-Info.plist` se for usar Analytics/Crashlytics.

### 6.3 SHA-1/SHA-256 do keystore de release

```bash
keytool -genkeypair -v -storetype PKCS12 \
  -keystore winning-release.keystore \
  -alias winning \
  -keyalg RSA -keysize 2048 -validity 10000

keytool -list -v -keystore winning-release.keystore -alias winning
```

Cadastrar:

1. **Firebase Console** → Configurações do projeto → Seus apps → app Android → Adicionar impressão digital → SHA-1 e SHA-256.
2. **Google Cloud Console** → projeto dono do Web Client ID usado pelo app → APIs e serviços → Credenciais → Criar credenciais → ID do cliente OAuth → Android:
   - Package: `com.tiagomendessilva.mobile`
   - SHA-1: release (e debug, se necessário)

> O cliente Android precisa estar no mesmo projeto Google Cloud do Web Client ID usado como `webClientId` no app e como `GOOGLE_CLIENT_ID` no backend.

### 6.4 Ativar o App Distribution

1. Firebase Console → **Release & Monitor** → **App Distribution** → **Começar**.
2. **Testers & Groups** → criar grupo `testers` e adicionar e-mails (até 200 por grupo; para ~100 usuários, um grupo é suficiente).
3. **Distribuir** → upload do APK → notas da versão → selecionar grupo → **Distribuir**.
4. Testers recebem convite por e-mail e instalam via app **App Tester** ou link direto.
5. Cada novo release precisa de `versionCode` maior.

> Limites atuais do Firebase App Distribution: 500 testers por projeto e 200 por grupo. Para iOS, o App Distribution exige build Ad Hoc e registro de UDID; a alternativa recomendada para ~100 usuários é TestFlight (seção 9.6). Se optar por App Distribution no iOS, veja a seção 9.7.

### 6.5 Distribuir via CLI

```bash
npm install -g firebase-tools
firebase login
firebase use winning-predictions-9da50

firebase appdistribution:distribute ./app-release.apk \
  --app "1:121656480060:android:b25f900477434cd8cece39" \
  --groups "testers" \
  --release-notes "1.0.0 - primeiro release"
```

Para CI/CD, criar service account com papel **Firebase App Distribution Admin** e usar:

```bash
export GOOGLE_APPLICATION_CREDENTIALS=/caminho/service-account.json
firebase appdistribution:distribute ./app-release.apk \
  --app "1:121656480060:android:b25f900477434cd8cece39" \
  --groups "testers" \
  --release-notes "Build CI"
```

### 6.6 Firebase Hosting (opcional — versão web)

```bash
cd mobile
npx expo export --platform web

firebase login
firebase use winning-predictions-9da50
firebase init hosting
# public: dist | SPA: Yes | GitHub Actions: No

firebase deploy --only hosting
```

Depois, em Hosting → Adicionar domínio personalizado, configurar `app.seudominio.com` e criar o registro DNS indicado.

> A versão web exige CORS no backend e URL de API em HTTPS. O app Android nativo não é afetado por CORS.

### 6.7 Firebase Authentication?

O fluxo atual usa Google Sign-In no app, validação do ID Token no backend e JWT próprio. **Não é necessário ativar Firebase Authentication.** Ativá-lo exigiria mudar a validação no backend e o client ID utilizado.

---

## 7. Fase 2 — AWS: rede, IAM e RDS

A estrutura Terraform está em `infra/terraform/`.

### 7.1 Preparar variáveis

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars
# editar terraform.tfvars com região, key_name, ssh_cidr, db_password, domínio
```

`terraform.tfvars` não deve ser commitado. Para state remoto, copie `backend.tf.example` para `backend.tf` e crie previamente o bucket S3 e a tabela de lock no DynamoDB.

### 7.2 Provisionar

```bash
terraform init
terraform plan
terraform apply
```

Recursos criados:

- VPC, Internet Gateway, subnet pública da EC2 e duas subnets privadas para o RDS.
- Security Group da EC2 (22 restrito, 80/443 públicos, sem 8080 exposto).
- Security Group do RDS (5432 apenas a partir da EC2).
- IAM Role/Instance Profile com SSM e CloudWatch Agent.
- RDS PostgreSQL privado, criptografado, com backup e deletion protection.
- EC2 Ubuntu 24.04 com Java 21, Nginx, Certbot e usuário `winning` (via `setup-ec2.sh`).
- Elastic IP associado à EC2.
- Alarmes CloudWatch básicos (CPU da EC2, CPU e storage do RDS).

### 7.3 Saídas do Terraform

```bash
terraform output
```

Valores importantes:

- `api_public_ip` / `api_health_url`
- `rds_endpoint`
- `db_name`
- `db_username`
- `ssh_command`

### 7.4 Banco de dados

O Terraform cria:

- Database: `winning_predictions`
- Usuário master: `winning_predictions_app`
- Senha: definida em `var.db_password`

O Flyway cria as tabelas na primeira subida do backend. Para migrar dados de um banco local existente:

```bash
pg_dump -h localhost -U <usuario> -Fc winning_predictions > backup.dump

pg_restore -h <rds-endpoint> -U winning_predictions_app -d winning_predictions \
  --no-owner --no-privileges backup.dump
```

O dump inclui `flyway_schema_history`, então o Flyway reconhece as migrações aplicadas.

> Para produção com múltiplas aplicações, recomenda-se criar um usuário separado com privilégios mínimos em vez de usar o master user.

---

## 8. Fase 3 — AWS: EC2 e backend

### 8.1 Preparar o ambiente na EC2

O `user_data` da EC2 executa `infra/backend/setup-ec2.sh`, que instala Java 21, Nginx, Certbot, cliente PostgreSQL e cria o usuário/diretórios da aplicação.

Depois que o Terraform terminar, crie o arquivo de ambiente na EC2:

```bash
scp infra/backend/backend.env.example ubuntu@<API_PUBLIC_IP>:/tmp/backend.env
ssh ubuntu@<API_PUBLIC_IP> \
  'sudo install -o root -g root -m 600 /tmp/backend.env /etc/winning-predictions/backend.env'
ssh ubuntu@<API_PUBLIC_IP> 'sudo nano /etc/winning-predictions/backend.env'
```

Preencha todas as variáveis (seção 12). Em especial:

- `DB_URL` com o endpoint do RDS e `?sslmode=require`
- `DB_USERNAME` / `DB_PASSWORD`
- `GOOGLE_CLIENT_ID` (mesmo Web Client ID do app)
- `JWT_SECRET` forte
- `FOOTBAL_API_KEY`
- `SHOW_SQL=false`, logs em `WARN`, `ALLOW_EXPIRED_PREDICTIONS=false`

### 8.2 Configurar DNS

No provedor do domínio:

```text
api.seudominio.com  A  <API_PUBLIC_IP>
```

Se usar Cloudflare, iniciar com “DNS only” para facilitar a emissão do certificado.

### 8.3 Deploy do backend

O script `infra/backend/deploy.sh`:

1. Gera o JAR (`./mvnw clean package -DskipTests`), salvo se `SKIP_BUILD=1`.
2. Envia o JAR, a unit systemd e o template Nginx para a EC2.
3. Instala o JAR em `/opt/winning-predictions/app.jar`, preservando o anterior em `app.jar.prev`.
4. Cria a configuração do Nginx com `API_DOMAIN` (preservando a configuração TLS existente em redeploys; use `FORCE_NGINX_CONFIG=1` para regenerar).
5. Reinicia o serviço `winning-predictions`.
6. Opcionalmente emite o certificado TLS com Certbot (`ENABLE_TLS=1`).

Uso:

```bash
cd infra/backend
API_HOST=<API_PUBLIC_IP> \
API_DOMAIN=api.seudominio.com \
SSH_KEY=~/.ssh/winning-predictions-prod.pem \
ENABLE_TLS=1 \
LETSENCRYPT_EMAIL=seu-email@dominio.com \
./deploy.sh
```

Se a EC2 usar AWS Session Manager em vez de SSH, o script pode ser adaptado; o procedimento manual é:

```bash
cd backend
./mvnw clean package -DskipTests
scp target/guesses-0.0.1-SNAPSHOT.jar ubuntu@<IP>:/tmp/app.jar
ssh ubuntu@<IP> 'sudo install -o winning -g winning -m 644 /tmp/app.jar /opt/winning-predictions/app.jar && sudo systemctl restart winning-predictions'
```

### 8.4 Validar

```bash
curl -fsS https://api.seudominio.com/verify/health
# {"status":"UP"}

ssh ubuntu@<IP> 'sudo journalctl -u winning-predictions -n 100 --no-pager'
```

Verificar nos logs:

- Flyway aplicou as migrações sem erro.
- Conexão com o RDS usando SSL.
- Serviço ouvindo em `127.0.0.1:8080`/`0.0.0.0:8080` atrás do Nginx.

### 8.5 Rollback

```bash
cd infra/backend
API_HOST=<API_PUBLIC_IP> SSH_KEY=~/.ssh/winning-predictions-prod.pem ./rollback.sh
```

O script restaura `app.jar.prev` e reinicia o serviço. Para reverter schema, restaurar snapshot do RDS (Flyway é forward-only).

---

## 9. Fase 4 — Mobile: build e distribuição (Android + iOS)

### 9.1 Variáveis de ambiente

Criar `.env` local ou configurar variáveis no EAS (recomendado para build de produção):

```env
EXPO_PUBLIC_API_URL=https://api.seudominio.com
EXPO_PUBLIC_GOOGLE_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
EXPO_PUBLIC_GOOGLE_IOS_CLIENT_ID=<ios-client-id>.apps.googleusercontent.com
```

Exemplo em `infra/mobile/eas.env.example`. A variável `EXPO_PUBLIC_GOOGLE_IOS_CLIENT_ID` só terá efeito após o ajuste do Google Sign-In para iOS no código.

### 9.2 Ajustes antes do build

**Android:**

- Alterar `mobile/src/api/api.ts` para usar `EXPO_PUBLIC_API_URL`.
- Configurar assinatura de release via EAS credentials ou keystore próprio.
- Cadastrar SHA-1 de release no Google Cloud OAuth e no Firebase.
- Incrementar `android.versionCode` a cada release.
- Confirmar `android.package` = `com.tiagomendessilva.mobile`.

**iOS:**

- Adicionar `ios.bundleIdentifier` (ex.: `com.tiagomendessilva.mobile`) e `ios.buildNumber` em `mobile/app.json`.
- Adicionar perfis iOS no `mobile/eas.json` (build para TestFlight/store e build Ad Hoc/internal) e o perfil `submit`.
- Criar cliente OAuth **iOS** no Google Cloud com o bundle ID.
- Adicionar `iosUrlScheme` no plugin `@react-native-google-signin/google-signin` em `app.json` e `iosClientId` no `GoogleSignin.configure` em `LoginScreen.tsx`.
- Configurar credenciais Apple no EAS (`eas credentials`) e criar o app no App Store Connect com o bundle ID.
- Para TestFlight: conta Apple Developer Program ativa; build de produção enviado via `eas submit`.
- Para Firebase App Distribution iOS (Ad Hoc): cadastrar app iOS no Firebase e registrar os UDIDs dos testers.

> O EAS Build gera o IPA na nuvem; não é necessário Mac. Um Mac com Xcode só é necessário se você optar por builds iOS locais.

### 9.3 Build Android

```bash
cd mobile
eas login
eas build -p android --profile production
```

O perfil `production` atual gera APK (`buildType: apk`), adequado ao App Distribution. Para Google Play, usar `app-bundle`.

Script auxiliar:

```bash
cd infra/mobile
./build-android.sh
```

### 9.4 Distribuir Android no Firebase App Distribution

```bash
cd infra/mobile
APK_PATH=/caminho/app-release.apk \
FIREBASE_APP_ID="1:121656480060:android:b25f900477434cd8cece39" \
TESTER_GROUPS=testers \
RELEASE_NOTES="1.0.0 - primeiro release" \
./distribute-firebase.sh
```

Para ~100 usuários, use um grupo `testers` com os e-mails. Limites do Firebase: 500 testers/projeto e 200/grupo.

### 9.5 Build iOS

```bash
cd mobile
eas login
eas build -p ios --profile production
```

- **TestFlight/App Store:** perfil com distribuição `store` (padrão do EAS) e `ios.bundleIdentifier` configurado.
- **Ad Hoc (Firebase App Distribution):** perfil `preview` com `"distribution": "internal"` e `"ios": { "buildConfiguration": "Release" }`; registre os dispositivos com `eas device:create` antes do build.
- O EAS solicita credenciais da Apple (Apple ID/App Store Connect API key) e gerencia certificado e provisioning profile.
- Cada envio precisa de `buildNumber` maior (use `autoIncrement` no perfil).

Script auxiliar:

```bash
cd infra/mobile
./build-ios.sh
```

### 9.6 Distribuir iOS via TestFlight (recomendado para ~100 usuários)

1. Crie o app no App Store Connect com o mesmo bundle ID do `app.json`.
2. Configure o perfil `submit.production.ios` no `eas.json` (ou rode `eas submit` interativo):
   - `appleId`
   - `ascAppId`
   - `appleTeamId`
3. Gere o build de produção e envie ao TestFlight:

```bash
cd mobile
eas build -p ios --profile production
eas submit -p ios --profile production --latest
```

Script auxiliar:

```bash
cd infra/mobile
./submit-testflight.sh
```

4. No App Store Connect → TestFlight:
   - **Testers internos:** até 100 membros da equipe com papel no App Store Connect; não passam por beta review.
   - **Testers externos:** até 10.000; o primeiro build passa por beta app review; convite por e-mail ou link público.
   - Para ~100 usuários, crie um grupo externo com os e-mails ou use um link público e desative-o ao atingir o limite.
   - Builds do TestFlight expiram em 90 dias; envie um novo build periodicamente.
5. Os testers instalam o app **TestFlight** e aceitam o convite.

Vantagens: não exige coleta de UDID, não consome o limite de 100 dispositivos do Ad Hoc e é o fluxo oficial da Apple para beta.

### 9.7 Distribuir iOS via Firebase App Distribution (Ad Hoc — alternativa)

Use esta opção apenas se quiser concentrar tudo no Firebase e os ~100 dispositivos forem fixos.

1. Cadastre um app iOS no Firebase com o bundle ID `com.tiagomendessilva.mobile` e anote o App ID iOS.
2. Gere um build Ad Hoc:

```bash
cd mobile
eas device:create
eas build -p ios --profile preview
```

3. Os testers aceitam o convite no Firebase e registram o dispositivo; o Firebase coleta o UDID e envia por e-mail (ou exporta CSV em Testers & Groups → Export Apple UDIDs).
4. Registre os UDIDs no Apple Developer Portal (Certificates, Identifiers & Profiles → Devices).
5. Atualize o provisioning profile e gere um novo IPA com os UDIDs incluídos. Se for apenas inclusão de UDID, não altere `buildNumber`; o Firebase notifica somente os novos dispositivos.
6. Distribua o IPA:

```bash
cd infra/mobile
IPA_PATH=/caminho/app.ipa \
FIREBASE_IOS_APP_ID=<app-id-ios> \
TESTER_GROUPS=testers \
RELEASE_NOTES="1.0.0 - primeiro release" \
./distribute-firebase-ios.sh
```

**Atenção:** a Apple permite 100 dispositivos por família de produto (iPhone, iPad etc.) por ano de assinatura. Com ~100 usuários, você fica no limite; trocas de aparelho consomem novos slots. Por isso, TestFlight é a recomendação para iOS.

### 9.8 Lojas públicas (Google Play / App Store)

Se no futuro a distribuição deixar de ser fechada:

- **Google Play:** gerar AAB (`app-bundle`), criar conta no Play Console, configurar assinatura, ficha, classificação, política de privacidade e Data Safety; enviar para teste interno → fechado → produção.
- **App Store:** gerar build de produção, enviar via `eas submit`, preencher App Store Connect, política de privacidade, App Privacy, classificação etária e enviar para revisão da Apple.

Firebase App Distribution e TestFlight não substituem as lojas para distribuição pública.

---

## 10. Fase 5 — Integrações

| Integração | Configuração | Onde | Variável/valor |
|---|---|---|---|
| App → API | HTTPS com domínio próprio | EC2 + Nginx + Certbot | `EXPO_PUBLIC_API_URL=https://api.seudominio.com` |
| Google Sign-In Android | Web Client ID + Android OAuth com SHA-1 | Google Cloud Console | `EXPO_PUBLIC_GOOGLE_CLIENT_ID` |
| Google Sign-In iOS | iOS OAuth client (bundle ID) + URL scheme + `iosClientId` | Google Cloud Console + `app.json`/`LoginScreen.tsx` | `EXPO_PUBLIC_GOOGLE_IOS_CLIENT_ID` + `iosUrlScheme` |
| Validação do ID Token | Mesmo Web Client ID do app | `backend.env` | `GOOGLE_CLIENT_ID` |
| JWT da aplicação | Segredo forte e estável | `backend.env` | `JWT_SECRET` |
| Android Distribution | Projeto + app Android + grupo `testers` | Firebase Console/CLI | App ID `1:121656480060:android:b25f900477434cd8cece39` |
| iOS TestFlight (recomendado) | App Store Connect + build de produção + testers | App Store Connect / EAS Submit | `eas submit -p ios --profile production --latest` |
| iOS Firebase App Distribution (opcional) | App iOS + UDIDs registrados + Ad Hoc | Firebase Console/Apple Developer | `FIREBASE_IOS_APP_ID` |
| Firebase Hosting (opcional) | Build web do Expo | Firebase Console | `app.seudominio.com` |
| API Football | Chave API-Sports | `backend.env` | `FOOTBAL_API_KEY` |
| RDS | Endpoint privado + SSL | `backend.env` | `DB_URL=...?sslmode=require` |
| DNS/TLS | Registro A para Elastic IP | Provedor DNS | `api.seudominio.com` |
| CORS (web) | Liberar origem do Hosting | Backend (alteração futura) | `https://app.seudominio.com` |

---

## 11. Fase 6 — CI/CD (opcional)

Sugestão de pipeline:

**Backend (GitHub Actions):**

1. Checkout + Java 21.
2. `cd backend && ./mvnw -B clean package -DskipTests`.
3. Autenticação na AWS via OIDC (sem chaves fixas).
4. Upload do JAR para S3.
5. `aws ssm send-command` na EC2 para baixar o JAR, instalar e reiniciar o serviço.

**Mobile (GitHub Actions ou EAS):**

Android:
1. `eas build -p android --profile production --non-interactive`.
2. Download do APK gerado.
3. `firebase appdistribution:distribute` com service account do Firebase.

iOS:
1. `eas build -p ios --profile production --non-interactive`.
2. `eas submit -p ios --profile production --latest --non-interactive` (TestFlight).
3. Para Ad Hoc/Firebase: gerar IPA com perfil `preview`/internal e distribuir via `firebase appdistribution:distribute`.

Segredos necessários:

- `AWS_DEPLOY_ROLE_ARN`
- `EXPO_TOKEN`
- `FIREBASE_SERVICE_ACCOUNT` (JSON)
- `FIREBASE_APP_ID`
- `FIREBASE_IOS_APP_ID` (se usar App Distribution no iOS)
- `APPLE_ID`, `ASC_APP_ID`, `APPLE_TEAM_ID` ou App Store Connect API key (EAS Submit)

---

## 12. Fase 7 — Monitoramento, backup e segurança

### 12.1 Variáveis de ambiente do backend

```env
DB_URL=jdbc:postgresql://<rds-endpoint>:5432/winning_predictions?sslmode=require
DB_USERNAME=winning_predictions_app
DB_PASSWORD=<senha-forte>
GOOGLE_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
GOOGLE_CLIENT_SECRET=<client-secret>
JWT_SECRET=<openssl rand -base64 48>
FOOTBAL_API_KEY=<chave-api-sports>
SHOW_SQL=false
HIBERNATE_BIND_LOG_LEVEL=WARN
HIBERNATE_SQL_LOG_LEVEL=WARN
SECURITY_LOG_LEVEL=WARN
ALLOW_EXPIRED_PREDICTIONS=false
```

### 12.2 Monitoramento

- CloudWatch: CPU/status check da EC2, CPU/memória/conexões/storage do RDS.
- Alarmes configurados no Terraform para CPU da EC2, CPU e free storage do RDS.
- Uptime externo ou Route 53 Health Check em `https://api.seudominio.com/verify/health`.
- Logs: `journalctl -u winning-predictions` ou CloudWatch Agent.
- Alertas por SNS/e-mail.

### 12.3 Backup

- RDS: backup automático de 14 dias + snapshot manual antes de deploy com migração.
- EC2: AMI mensal ou backup do JAR/configuração.
- Testar restauração periodicamente.

### 12.4 Segurança

- RDS sem acesso público; porta 5432 apenas do Security Group da EC2.
- EC2 sem porta 8080 exposta; SSH restrito ou via SSM.
- TLS obrigatório; `sslmode=require` no banco.
- Segredos fora do Git; usar `backend.env` com permissão `600` ou Secrets Manager/SSM.
- Rotacionar a chave RapidAPI exposta no histórico do repositório.
- Habilitar MFA na AWS, alertas de orçamento e proteção contra exclusão do RDS.

---

## 13. Fase 8 — Checklist de go-live

- [ ] Domínio `api.seudominio.com` apontando para o Elastic IP
- [ ] Certificado TLS válido e renovação automática testada
- [ ] `GET https://api.seudominio.com/verify/health` retornando `UP`
- [ ] Flyway aplicou todas as migrações no RDS
- [ ] RDS privado, criptografado e com backup habilitado
- [ ] `backend.env` com permissão `600` e fora do Git
- [ ] `JWT_SECRET` forte e estável
- [ ] `SHOW_SQL=false`, logs em `WARN`, `ALLOW_EXPIRED_PREDICTIONS=false`
- [ ] Login Google funcionando no APK de release (SHA-1 correto)
- [ ] App apontando para a API HTTPS de produção
- [ ] APK distribuído no Firebase App Distribution e instalado por um tester
- [ ] iOS: `ios.bundleIdentifier` configurado e cliente OAuth iOS criado
- [ ] iOS: build de produção enviado ao TestFlight e instalado por um tester
- [ ] iOS: login Google funcionando no build de release
- [ ] Grupo de ~100 testers configurado (Android no Firebase; iOS no TestFlight)
- [ ] Alarmes CloudWatch e alerta de orçamento ativos
- [ ] Chaves expostas rotacionadas
- [ ] Plano de rollback documentado e testado

---

## 14. Fase 9 — Rollback

| Cenário | Ação |
|---|---|
| Backend com defeito | `infra/backend/rollback.sh` restaura `app.jar.prev` e reinicia |
| Migração com problema | Restaurar snapshot do RDS anterior ao deploy |
| APK com defeito | Gerar novo APK com `versionCode` maior e distribuir; testers não conseguem instalar versão anterior com `versionCode` menor |
| Build iOS com defeito | Enviar novo build ao TestFlight com `buildNumber` maior; builds expiram em 90 dias |
| iOS Ad Hoc | Rebuildar IPA com UDID atualizado e redistribuir; limite Apple de 100 dispositivos/ano |
| DNS/TLS | Reverter registro A; certificado pode ser reemitido com Certbot |

---

## 15. Fase 10 — Custos estimados

Valores aproximados em `sa-east-1`, sem Multi-AZ:

| Item | Custo mensal aproximado |
|---|---|
| EC2 `t3.small` | US$ 15–20 |
| EBS 30 GB gp3 | US$ 2–4 |
| Elastic IP (associado) | US$ 0 |
| RDS `db.t4g.small` + 50 GB | US$ 25–35 |
| RDS Multi-AZ | aproximadamente dobra o custo do RDS |
| Route 53 hosted zone | US$ 0,50 |
| Domínio | US$ 10–15/ano |
| Firebase App Distribution | Gratuito |
| TestFlight | Gratuito (incluído no Apple Developer Program) |
| Apple Developer Program | US$ 99/ano |
| Google Play Console | US$ 25 (taxa única, se publicar na loja) |
| Firebase Hosting (Spark) | Gratuito com limites |

Total inicial estimado: **US$ 45–70/mês** (sem Multi-AZ) + **US$ 99/ano** do Apple Developer Program, variando conforme região e uso.

---

## 16. Fase 11 — Ordem de execução

1. **Dia 1:** contas, domínio, projeto Firebase, app Android, App Distribution e grupo de testers; contratar Apple Developer Program e criar app no App Store Connect.
2. **Dia 1–2:** Terraform (VPC, IAM, RDS, EC2, Elastic IP, alarmes).
3. **Dia 2–3:** `backend.env`, DNS, deploy do backend, Nginx, TLS e validação do health check.
4. **Dia 3–4:** ajustes de produção no mobile (URL da API, assinatura Android, bundle ID iOS, Google Sign-In iOS, SHA-1), build EAS Android e iOS.
5. **Dia 4–5:** distribuir Android no Firebase App Distribution e iOS no TestFlight; testes ponta a ponta.
6. **Dia 5–6:** monitoramento, backups, alertas e checklist de go-live.

---

## Apêndice A — Estrutura de `infra/`

```text
infra/
├── README.md
├── Makefile
├── .gitignore
├── terraform/
│   ├── README.md
│   ├── versions.tf
│   ├── main.tf
│   ├── variables.tf
│   ├── network.tf
│   ├── security.tf
│   ├── iam.tf
│   ├── rds.tf
│   ├── ec2.tf
│   ├── cloudwatch.tf
│   ├── outputs.tf
│   ├── backend.tf.example
│   └── terraform.tfvars.example
├── backend/
│   ├── README.md
│   ├── setup-ec2.sh
│   ├── deploy.sh
│   ├── rollback.sh
│   ├── winning-predictions.service
│   ├── nginx.conf.template
│   └── backend.env.example
└── mobile/
    ├── README.md
    ├── build-android.sh
    ├── build-ios.sh
    ├── distribute-firebase.sh
    ├── distribute-firebase-ios.sh
    ├── submit-testflight.sh
    ├── eas.env.example
    ├── eas.ios.example.json
    ├── firebase.json.example
    └── .firebaserc.example
```

---

## Apêndice B — Troubleshooting

| Sintoma | Causa provável | Ação |
|---|---|---|
| Backend não sobe | `DB_URL`/credenciais inválidas ou RDS inacessível | Verificar `journalctl`, Security Group e endpoint |
| Flyway falha | Schema existente sem `flyway_schema_history` | Restaurar dump completo ou fazer baseline manual |
| Login Google falha no Android release | SHA-1 de release não cadastrado no projeto OAuth correto | Cadastrar SHA-1 e rebuildar o APK |
| Login Google falha no iOS | Cliente OAuth iOS/`iosUrlScheme`/`iosClientId` ausente ou bundle ID divergente | Criar cliente iOS com o bundle ID, configurar plugin e `LoginScreen` |
| Build iOS falha no EAS | Conta Apple Developer/credenciais não configuradas ou bundle ID ausente | Configurar `eas credentials` e `ios.bundleIdentifier` |
| TestFlight não envia | `submit` sem `ascAppId`/`appleTeamId` ou build number repetido | Ajustar `eas.json` submit e incrementar `buildNumber` |
| iOS Ad Hoc não instala | UDID não incluído no provisioning profile | Registrar dispositivo no Apple Developer e rebuildar IPA |
| App não conecta na API | `EXPO_PUBLIC_API_URL` ausente ou HTTP bloqueado | Rebuildar com HTTPS e URL de produção |
| `firebase appdistribution:distribute` falha | App ID errado ou service account sem permissão | Conferir App ID e papel Firebase App Distribution Admin |
| Certbot falha | DNS ainda não aponta para a EC2 | Corrigir registro A e aguardar propagação |
| Nginx 502 | Serviço `winning-predictions` parado | `systemctl status` e logs do backend |
| CORS na versão web | Backend sem configuração CORS | Adicionar CORS para a origem do Hosting |
