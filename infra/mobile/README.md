# Deploy e distribuição do aplicativo mobile (Android + iOS)

Distribuição fechada para aproximadamente 100 usuários:

| Plataforma | Canal recomendado | Observação |
|---|---|---|
| Android | Firebase App Distribution (APK) | Limites: 500 testers/projeto e 200/grupo |
| iOS | TestFlight | Até 100 testers internos ou 10.000 externos; não exige UDID |
| iOS (alternativa) | Firebase App Distribution Ad Hoc | Exige UDID; limite Apple de 100 dispositivos por família/ano |

## 1. Pré-requisitos

- `eas-cli` instalado e autenticado (`npm install -g eas-cli && eas login`).
- `firebase-tools` instalado e autenticado (`npm install -g firebase-tools && firebase login`).
- Projeto Firebase com app Android `com.tiagomendessilva.mobile`.
- SHA-1 de release cadastrado no Google Cloud OAuth e no Firebase.
- Apple Developer Program ativo e app criado no App Store Connect com o bundle ID `com.tiagomendessilva.mobile`.
- Cliente OAuth iOS criado no Google Cloud com o bundle ID.
- Variáveis de ambiente configuradas no EAS ou em `.env`:

```env
EXPO_PUBLIC_API_URL=https://api.seudominio.com
EXPO_PUBLIC_GOOGLE_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
EXPO_PUBLIC_GOOGLE_IOS_CLIENT_ID=<ios-client-id>.apps.googleusercontent.com
```

Exemplo em `eas.env.example`.

## 2. Ajustes necessários no app (antes do build)

- `mobile/app.json`: adicionar `ios.bundleIdentifier`, `ios.buildNumber` e `iosUrlScheme` no plugin do Google Sign-In.
- `mobile/eas.json`: adicionar perfis iOS. Use `eas.ios.example.json` como referência e faça o merge no arquivo existente.
- `mobile/src/screens/LoginScreen.tsx`: configurar `iosClientId` no `GoogleSignin.configure`.
- `mobile/src/api/api.ts`: usar `EXPO_PUBLIC_API_URL`.

## 3. Android — build e distribuição

### 3.1 Build

```bash
cd infra/mobile
./build-android.sh
```

Executa em `mobile/`:

```bash
eas build --platform android --profile production --non-interactive
```

Baixe o APK gerado pelo link do EAS.

### 3.2 Distribuir no Firebase App Distribution

```bash
cd infra/mobile

APK_PATH=/caminho/para/app-release.apk \
FIREBASE_APP_ID="1:121656480060:android:b25f900477434cd8cece39" \
TESTER_GROUPS=testers \
RELEASE_NOTES="1.0.0 - primeiro release" \
./distribute-firebase.sh
```

Variáveis:

| Variável | Default | Descrição |
|---|---|---|
| `APK_PATH` | obrigatório | Caminho do APK de release |
| `FIREBASE_APP_ID` | `1:121656480060:android:b25f900477434cd8cece39` | App ID Android no Firebase |
| `TESTER_GROUPS` | `testers` | Grupo(s) de testers |
| `RELEASE_NOTES` | `Build YYYY-MM-DD` | Notas da versão |

## 4. iOS — build e TestFlight (recomendado)

### 4.1 Build

```bash
cd infra/mobile
./build-ios.sh
```

Executa em `mobile/`:

```bash
eas build --platform ios --profile production --non-interactive
```

O EAS gerencia certificado e provisioning profile. Na primeira execução, configure as credenciais Apple via `eas credentials`.

### 4.2 Enviar para o TestFlight

```bash
cd infra/mobile
./submit-testflight.sh
```

Executa em `mobile/`:

```bash
eas submit --platform ios --profile production --latest --non-interactive
```

Configure `submit.production.ios` no `eas.json` com `appleId`, `ascAppId` e `appleTeamId` (veja `eas.ios.example.json`).

### 4.3 Testers no TestFlight

- **Internos:** até 100 usuários com papel no App Store Connect; não passam por beta review.
- **Externos:** até 10.000; o primeiro build passa por beta app review.
- Para ~100 usuários: criar grupo externo com os e-mails ou usar link público e desativar ao atingir o limite.
- Builds expiram em 90 dias; envie um novo build periodicamente.
- Testers instalam o app **TestFlight** e aceitam o convite.

## 5. iOS — Firebase App Distribution (Ad Hoc, alternativa)

Use somente se quiser um único canal (Firebase) e os ~100 dispositivos forem fixos.

```bash
cd mobile
eas device:create
eas build --platform ios --profile preview
```

O perfil `preview` deve usar `"distribution": "internal"`. Depois:

1. Os testers registram o dispositivo pelo Firebase; o UDID é enviado por e-mail ou exportado em Testers & Groups → Export Apple UDIDs.
2. Registre os UDIDs no Apple Developer Portal (Devices).
3. Atualize o provisioning profile e gere um novo IPA com os UDIDs.
4. Distribua:

```bash
cd infra/mobile
IPA_PATH=/caminho/app.ipa \
FIREBASE_IOS_APP_ID=<app-id-ios> \
TESTER_GROUPS=testers \
RELEASE_NOTES="1.0.0 - primeiro release" \
./distribute-firebase-ios.sh
```

> A Apple permite 100 dispositivos por família de produto por ano de assinatura. Com ~100 usuários você fica no limite; trocas de aparelho consomem novos slots.

## 6. Firebase Hosting (opcional)

Para publicar a versão web:

```bash
cd mobile
npx expo export --platform web

cp ../infra/mobile/firebase.json.example firebase.json
cp ../infra/mobile/.firebaserc.example .firebaserc

firebase deploy --only hosting
```

> A versão web precisa de CORS configurado no backend e da URL da API em HTTPS.

## 7. Lojas públicas

Para Google Play, altere o perfil Android para `app-bundle` e use o Play Console. Para App Store, envie o build de produção via `eas submit` e complete a ficha no App Store Connect. Firebase App Distribution e TestFlight não substituem as lojas para distribuição pública.
