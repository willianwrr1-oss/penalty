# Pênalti Pro

Jogo de cobrança de pênalti em Godot 4.4, para Android.

## Primeiro APK
1. Use o repositório **público** `willianwrr1-oss/penalty` (a Release sai do branch padrão).
2. Envie todo o conteúdo desta pasta. A pasta oculta `.github` pode não subir pelo navegador: nesse caso, crie
   `.github/workflows/apk.yml` em "Add file > Create new file" e cole o conteúdo.
3. Em Actions, aguarde "Gerar APK". O arquivo `Penalti-Pro.apk` aparece em Releases.

## Controles
"Mira com seta": toque ou arraste no gol, ajuste Efeito e Força e toque em CHUTAR. "Deslize" é a alternativa, em Configurações.

Outro nome de repositório: ajuste `REPO` em `scripts/version.gd`.

## Nova versão
Mude `NAME` e `NOTES` em `scripts/version.gd` e envie. O app avisa em "Atualizar o app".

## Assinatura
`signing/release.jks` (alias `penaltipro`) precisa ser sempre a mesma, senão a atualização não instala por cima.
Em repositório público ela fica visível a qualquer pessoa.

## Atletas e movimentos
`tools/make_players.py` gera `assets/player.bin` a partir da malha base do MakeHuman (CC0).
O chute vem de captura de movimento: The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217. Conversão BVH de Bruce Hahne.
