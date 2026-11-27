# App Attest no IDP

Contrato do que o app iOS manda e do que o backend da Sicredi precisa responder. A Apple só aparece na primeira vez, para atestar a chave. Nos logins seguintes o app assina no próprio aparelho.

## Fluxo

```text
App                              Servidor                         Apple
 |                                  |                               |
 | 1. generateKey e guarda o keyId  |                               |
 |                                  |                               |
 |------- pede challenge ---------->|                               |
 |<------ 2. challenge --------------|                               |
 |                                  |                               |
 |------- 3. attestKey -------------------------------------------->|
 |<------ 4. attestation object ------------------------------------|
 |                                  |                               |
 |--- 5. keyId + attestation ------>|                               |
 |                                  | 6. valida e guarda a chave    |
 |                                  |    publica, contador 0        |
 |                                  |                               |
 |<------ 7. challenge novo --------|                               |
 | 8. generateAssertion             |                               |
 |--- 9. login + assertion -------->|                               |
 |                                  | 10. assinatura ok e           |
 |                                  |     contador subiu            |
```

Os passos 1 a 6 rodam uma vez por chave. Se o usuário apagar o app ou restaurar o iPhone, a chave da Apple morre e esses passos rodam de novo. A chave antiga pode ficar guardada até a nova ser aceita.

Os passos 7 a 10 rodam em cada login.

## Quem faz o quê

| Quem | Responsabilidade |
|---|---|
| App | Cria a chave, guarda o keyId no Keychain, chama a Apple e monta o JSON |
| Servidor | Emite o challenge, valida attestation e assertion, guarda chave pública e contador |
| Apple | Devolve o attestation object. Não entra no login |

O App ID é `TeamID.bundle` do app que está chamando. Exemplo: `A1B2C3D4E5.br.com.sicredi.app`. Chave de desenvolvimento não serve em TestFlight nem na loja.

JSON nas rotas. Campo binário vai em Base64. O SHA-256 é dos bytes de antes do Base64. Resposta normal é HTTP 200 com `accepted`. JSON inválido é 400.

## 1 - generateKey e guarda o keyId

O app chama `generateKey`. A chave privada fica no Secure Enclave. O que volta é o `keyId`, o SHA-256 da chave pública. O app guarda isso no Keychain. Nenhuma rota nossa aqui.

## 2 - challenge de uso único

`POST /v1/challenge`

```json
{
  "purpose": "attestation",
  "appId": "A1B2C3D4E5.br.com.sicredi.app"
}
```

O servidor sorteia 32 bytes, guarda por 2 minutos e devolve em Base64. Uso único. `purpose` só pode ser `attestation` ou `assertion`.

```json
{
  "accepted": true,
  "reason": "Challenge de attestation emitido.",
  "challengeId": "6f1c1d2e-3a4b-4c5d-8e9f-0123456789ab",
  "challenge": "base64 de 32 bytes"
}
```

Guardar `challengeId`, os bytes, a finalidade, o App ID e a hora.

## 3 - attestKey

O app faz SHA-256 dos 32 bytes do challenge e chama `attestKey`. O iOS fala com a Apple. O backend não vê essa ida.

## 4 - attestation object

A Apple devolve um CBOR para o app. Aberto:

```json
{
  "fmt": "apple-appattest",
  "attStmt": {
    "x5c": ["certificado da chave", "intermediario"],
    "receipt": "bytes"
  },
  "authData": "bytes"
}
```

## 5 - keyId + attestation

`POST /v1/attest`

```json
{
  "challengeId": "6f1c1d2e-3a4b-4c5d-8e9f-0123456789ab",
  "keyId": "base64 devolvido pelo generateKey",
  "attestation": "base64 do CBOR do attestKey"
}
```

## 6 - valida e guarda a chave pública, contador 0

O challenge tem que existir, ser de attestation, estar dentro dos 2 minutos e ainda não ter sido usado. Aí marca como usado.

No CBOR, `fmt` é `apple-appattest`. A cadeia de `x5c` fecha na Apple App Attestation Root CA. O primeiro certificado é o da chave.

O SHA-256 dos bytes do challenge entra num segundo hash, junto com o `authData`. O resultado tem que ser a extensão OID `1.2.840.113635.100.8.2` do certificado. O resto dos campos está na doc da Apple, "Validating apps that connect to your server".

Também tem que bater: `keyId` é o SHA-256 da chave pública (65 bytes, começa com `0x04`), os 32 primeiros bytes do `authData` são o SHA-256 do App ID, o contador vem 0 e o `credentialId` é o `keyId`. O `aaguid` é `appattestdevelop` em dev, ou `appattest` seguido de sete bytes zero em TestFlight, App Store e Enterprise. A mesma chave pública não pode estar em outro usuário.

O receipt vem junto. Conferir assinatura, cadeia, App ID no campo 2, chave pública no campo 3 e data do campo 12 com no máximo cinco minutos. Tipo `ATTEST`. Guardar.

Gravar `keyId`, chave pública, contador 0, receipt, ambiente e App ID, ligados ao usuário e ao aparelho.

```json
{
  "accepted": true,
  "reason": "Attestation aceita.",
  "counter": 0,
  "keyId": "o mesmo keyId do pedido"
}
```

Challenge inexistente, repetido, vencido ou attestation que não passou: `accepted: false` e um `reason` curto.

## 7 - challenge novo

Mesma rota do passo 2, com `purpose` `assertion`. O challenge da attestation não serve.

```json
{
  "purpose": "assertion",
  "appId": "A1B2C3D4E5.br.com.sicredi.app"
}
```

## 8 - generateAssertion

O app junta os bytes do challenge com `|login` e chama `generateAssertion`. Se a operação não for login, o sufixo muda, mas os dois lados usam a mesma concatenação. Continua no aparelho. A Apple não entra.

## 9 - login + assertion

`POST /v1/assert`, junto do login.

```json
{
  "challengeId": "outro-uuid",
  "keyId": "o keyId aceito no passo 6",
  "clientData": "base64",
  "assertion": "base64 do CBOR do generateAssertion"
}
```

O CBOR tem `signature` (DER, ECDSA P-256) e `authenticatorData`: 32 bytes de SHA-256 do App ID, 1 byte de flags e o contador em UInt32 big-endian.

## 10 - assinatura ok e contador subiu

O challenge é de assertion, existe, não venceu e não foi usado. Existe attestation aceita para esse `keyId`, nesse App ID e nesse usuário. O `clientData` começa com os bytes do challenge.

O nonce é o SHA-256 do `authenticatorData` seguido do SHA-256 do `clientData`. A assinatura tem que fechar nesse nonce com a chave pública guardada. Os 32 primeiros bytes do `authenticatorData` são o SHA-256 do App ID. O contador é maior que o guardado. Na primeira assertion, maior que 0. Grava o novo só se ele ainda for o maior.

Login só segue com `accepted: true`.

```json
{
  "accepted": true,
  "reason": "Assertion aceita.",
  "counter": 1,
  "keyId": "o mesmo keyId do pedido"
}
```

Pedido repetido, challenge vencido, chave desconhecida ou assinatura que não fecha: `accepted: false`.

## Métrica de fraude

Não está no fluxo do app. O servidor chama a Apple com o receipt do passo 6. O retorno é uma conta aproximada de chaves atestadas naquele aparelho em cerca de 30 dias. Reinstalação também sobe o número. Não barra usuário só com isso.

POST do receipt em Base64, sem JSON.

```text
Desenvolvimento: https://data-development.appattest.apple.com/v1/attestationData
TestFlight, App Store e Enterprise: https://data.appattest.apple.com/v1/attestationData
```

Header `Authorization` com JWT no mesmo esquema do token de provider da APNs, chave com DeviceCheck. Receipt de um ambiente não serve no outro.

200 devolve outro receipt. Guardar esse no lugar do anterior. O campo 17 é a métrica. Antes da data do campo 19 a resposta é 304. Depois do campo 21 o receipt pode não servir mais. 400 é ambiente ou corpo errado, 401 é JWT, 404 é receipt sem dado, 429 é limite, 500 e 503 são falha da Apple.
