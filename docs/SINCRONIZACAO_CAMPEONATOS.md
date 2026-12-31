# Sincronização de campeonatos e autenticação

Documento de referência para entender o fluxo de login/JWT e como carregar a liga e os jogos do Campeonato Paulista Série A1 (`leagueId=475`) na base de dados, sem alterar o código.

## 1. Por que o Brasileirão funcionou e o Paulista não

O app não carrega jogos diretamente da API externa de futebol. Ele consulta o backend, que lê os dados já persistidos no PostgreSQL (`league`, `team`, `fixture`, `prediction`).

- **Brasileirão (`leagueId=71`)**: os dados da temporada 2027 já foram sincronizados e gravados no banco anteriormente. Além disso, o backend antigo já retornava o campeonato `71` fixo no `/home`. Por isso a listagem e os jogos aparecem normalmente para qualquer usuário autenticado no app.
- **Paulista (`leagueId=475`)**: é um campeonato novo. O código passou a consultar o ID `475`, mas ele ainda não existe nas tabelas `league`/`fixture` até que os endpoints de sincronização sejam chamados com um JWT válido.
- **Atualizar apenas o APK não popula o banco.** É necessário:
  1. Ter o backend novo implantado na EC2 (com `/home` retornando `71` e `475` quando existirem na base).
  2. Chamar os endpoints de sincronização para `475` com um JWT válido.

O `HomeService` busca os IDs `71` e `475` no banco e retorna apenas os que existem. Se `475` ainda não foi sincronizado, ele é omitido da resposta do `/home` sem gerar erro.

## 2. Fluxo de autenticação

O backend **não possui login por e-mail/senha**. O fluxo é:

1. O app faz login no Google Sign-In e obtém um **Google ID token** (`id_token`).
2. O app envia esse ID token para `POST /auth/google` no corpo `{ "token": "<GOOGLE_ID_TOKEN>" }`.
3. O backend valida o ID token do Google e devolve um **JWT próprio da aplicação** no campo `token`.
4. O app usa esse JWT no header `Authorization: Bearer <JWT>` em todas as rotas protegidas, incluindo `/home`, `/fixtures`, `/predictions`, `/ranking` e os endpoints de sincronização.

### Tokens que não devem ser confundidos

| Token | Origem | Formato | Uso |
|---|---|---|---|
| Google ID token (`id_token`) | Google Sign-In / OAuth Google | JWT com `alg: RS256`, emissor `accounts.google.com` e `aud` igual ao Client ID | Enviar no body de `POST /auth/google` |
| Google access token | Google OAuth | String opaca, geralmente começa com `ya29.` | **Não** serve no `/auth/google` |
| JWT da aplicação | Resposta de `POST /auth/google` | JWT com `alg: HS256/HS384/HS512` e `sub` = e-mail do usuário | Usar como `Bearer` nas rotas protegidas |

O endpoint `GET /token`, existente em `JwtController`, gera um JWT para `tiagomendessilva85@gmail.com`, mas **está protegido** pela regra `anyRequest().authenticated()` do `SecurityConfig`. Ou seja, ele também exige um JWT válido para ser chamado e não serve para gerar o primeiro token.

## 3. Opção A — Gerar o JWT pelo login Google (fluxo oficial)

Pré-requisito: obter o `id_token` do Google usando o mesmo Client ID configurado em `GOOGLE_CLIENT_ID` no backend e escopo `openid email profile`.

```bash
API="https://app.tiagomendessilva.com.br"
GOOGLE_ID_TOKEN="<COLE_AQUI_O_ID_TOKEN_DO_GOOGLE>"

curl -s -X POST "$API/auth/google" \
  -H "Content-Type: application/json" \
  -d "{\"token\":\"$GOOGLE_ID_TOKEN\"}"
```

Resposta esperada (exemplo):

```json
{
  "token": "eyJhbGciOiJIUzUxMiJ9...",
  "userId": 1,
  "name": "Seu Nome",
  "email": "seu@email.com"
}
```

Extraindo o JWT para uma variável:

```bash
JWT=$(curl -s -X POST "$API/auth/google" \
  -H "Content-Type: application/json" \
  -d "{\"token\":\"$GOOGLE_ID_TOKEN\"}" | jq -r '.token')
```

No Postman, para o `POST /auth/google`, use **Body → raw → JSON** com `{"token":"<GOOGLE_ID_TOKEN>"}`. Para as rotas seguintes, use **Authorization → Bearer Token → `<JWT>`** (sem digitar `Bearer` dentro do campo).

## 4. Opção B — Gerar um JWT localmente com o mesmo segredo do backend

Esta opção é útil para testes administrativos quando não há um Google ID token disponível. Não altera o código: apenas cria um JWT HS256/HS384/HS512 assinado com o mesmo `JWT_SECRET` usado pelo backend.

Requisitos:

- O `JWT_SECRET` precisa ser exatamente o mesmo do backend em produção. Se necessário, leia da EC2:
  ```bash
  ssh ubuntu@<IP_EC2> \
    "sudo sed -n 's/^JWT_SECRET=//p' /etc/winning-predictions/backend.env"
  ```
- O e-mail usado em `sub` precisa existir na tabela `user` do banco. O e-mail `tiagomendessilva85@gmail.com` é o mesmo usado no `JwtController` do projeto.

```bash
API="https://app.tiagomendessilva.com.br"
EMAIL="tiagomendessilva85@gmail.com"
JWT_SECRET="<MESMO_JWT_SECRET_DO_BACKEND>"

JWT=$(JWT_SECRET="$JWT_SECRET" EMAIL="$EMAIL" python3 - <<'PY'
import base64, hashlib, hmac, json, os, time

secret = os.environ["JWT_SECRET"].encode("utf-8")
email = os.environ["EMAIL"]
size = len(secret)

if size >= 64:
    alg, digest = "HS512", hashlib.sha512
elif size >= 48:
    alg, digest = "HS384", hashlib.sha384
else:
    alg, digest = "HS256", hashlib.sha256

def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")

now = int(time.time())
header = {"alg": alg}
payload = {"sub": email, "iat": now, "exp": now + 86400}

unsigned = (
    b64url(json.dumps(header, separators=(",", ":")).encode("utf-8"))
    + "."
    + b64url(json.dumps(payload, separators=(",", ":")).encode("utf-8"))
)
signature = hmac.new(secret, unsigned.encode("ascii"), digest).digest()
print(unsigned + "." + b64url(signature))
PY
)
```

Validando o JWT:

```bash
curl -s "$API/auth/me" \
  -H "Authorization: Bearer $JWT"
```

Se retornar os dados do usuário, o JWT está válido.

## 5. Carregar o Paulista e conferir

Com `API` e `JWT` definidos:

```bash
# 1. Carregar a liga (POST)
curl -i -X POST "$API/leagues/sync?leagueId=475&season=2027" \
  -H "Authorization: Bearer $JWT"

# 2. Carregar os jogos (GET)
curl -s "$API/fixtures/sync?leagueId=475&season=2027" \
  -H "Authorization: Bearer $JWT" | jq '{results, errors}'

# 3. Conferir o /home (deve conter 71 e 475)
curl -s "$API/home" \
  -H "Authorization: Bearer $JWT" \
  | jq '[.[] | {id, name, temProximoJogo: (.nextFixture != null)}]'

# 4. Conferir os jogos do Paulista
curl -s "$API/fixtures?leagueId=475&season=2027" \
  -H "Authorization: Bearer $JWT" \
  | jq 'length'
```

Observações:

- O `POST /leagues/sync` retorna HTTP `201`.
- O `GET /fixtures/sync` pode retornar um JSON grande contendo a lista completa de jogos; o `jq` acima resume para `results` e `errors`.
- Se `/home` continuar mostrando somente o Brasileirão depois da sincronização, verifique se o backend novo foi realmente implantado na EC2 e se a URL usada é a de produção correta.
- Se o `/fixtures/sync` retornar `results: 0`, confira os `errors` retornados pela API externa e se existem jogos para `league=475&season=2027`.

## 6. Sequência completa em um único bloco

```bash
API="https://app.tiagomendessilva.com.br"
EMAIL="tiagomendessilva85@gmail.com"
JWT_SECRET="<MESMO_JWT_SECRET_DO_BACKEND>"

JWT=$(JWT_SECRET="$JWT_SECRET" EMAIL="$EMAIL" python3 - <<'PY'
import base64, hashlib, hmac, json, os, time

secret = os.environ["JWT_SECRET"].encode("utf-8")
email = os.environ["EMAIL"]
size = len(secret)

if size >= 64:
    alg, digest = "HS512", hashlib.sha512
elif size >= 48:
    alg, digest = "HS384", hashlib.sha384
else:
    alg, digest = "HS256", hashlib.sha256

def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")

now = int(time.time())
header = {"alg": alg}
payload = {"sub": email, "iat": now, "exp": now + 86400}
unsigned = (
    b64url(json.dumps(header, separators=(",", ":")).encode("utf-8"))
    + "."
    + b64url(json.dumps(payload, separators=(",", ":")).encode("utf-8"))
)
signature = hmac.new(secret, unsigned.encode("ascii"), digest).digest()
print(unsigned + "." + b64url(signature))
PY
)

curl -s "$API/auth/me" -H "Authorization: Bearer $JWT"
curl -i -X POST "$API/leagues/sync?leagueId=475&season=2027" -H "Authorization: Bearer $JWT"
curl -s "$API/fixtures/sync?leagueId=475&season=2027" -H "Authorization: Bearer $JWT" | jq '{results, errors}'
curl -s "$API/home" -H "Authorization: Bearer $JWT" | jq '[.[] | {id, name}]'
curl -s "$API/fixtures?leagueId=475&season=2027" -H "Authorization: Bearer $JWT" | jq 'length'
```
