# Pênalti Pro

Jogo de cobrança de pênalti em Godot 4.4, para Android.

## Primeiro APK
1. Crie o repositório **público** `penalti-pro` na conta `willianwrr1-oss`, branch `main`.
2. Envie todo o conteúdo desta pasta. A pasta oculta `.github` pode não subir pelo navegador: nesse caso, crie
   `.github/workflows/apk.yml` em "Add file > Create new file" e cole o conteúdo.
3. Em Actions, aguarde "Gerar APK". O arquivo `Penalti-Pro.apk` aparece em Releases.

Outro nome de repositório: ajuste `REPO` em `scripts/version.gd`.

## Nova versão
Mude `NAME` e `NOTES` em `scripts/version.gd` e envie. O app avisa em "Atualizar o app".

## Assinatura
`signing/release.jks` (alias `penaltipro`) precisa ser sempre a mesma, senão a atualização não instala por cima.
Em repositório público ela fica visível a qualquer pessoa.

## Modelo dos atletas
Gerado por `tools/make_players.py` a partir da malha base do MakeHuman (CC0).
