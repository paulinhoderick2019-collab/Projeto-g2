# SAMPA ZERO

Jogo mobile (Android) de **extração e sobrevivência multiplayer** em uma **São Paulo pós-apocalíptica**, feito em **Godot 4.7** (renderer Mobile / Vulkan).

Entre na cidade, saqueie, sobreviva aos infectados (e a outros jogadores, se o PvP estiver ligado) e chegue a uma zona de extração antes do tempo acabar. O que você extrai vai para o esconderijo; se morrer, perde o que levou.

## Recursos
- Cidade procedural de São Paulo (avenidas, prédios, viadutos, vegetação invadindo tudo, asfalto e calçadas destruídos) com ciclo de clima/neblina
- Infectados com IA (visão, audição, perseguição, tipos variados), carregados por proximidade
- Armas modeladas pelo autor (fuzil, rifle de caça, pistola, facão, katana), granadas, curativos, coletes, mochilas
- Loot em containers e corpos, inventário, esconderijo, loja, kit de saída
- Controles de toque (analógico flutuante, mira, atirar, recarregar, pular, agachar…)
- **Multiplayer** host-autoritativo via ENet: um jogador cria a sala, até 7 amigos entram pelo IP (porta padrão 24567)

## Como rodar
1. Abra o projeto no Godot **4.7.2** (`project.godot`). Na primeira abertura ele importa os assets (alguns minutos).
2. Para Android: instale os export templates 4.7.2, configure SDK/JDK e seu keystore em *Projeto → Exportar → Android* (o `export_presets.cfg` vem sem credenciais).
3. O APK pronto está nos *Releases* / pasta `apk/` (volumes `.7z` de 29 MB: junte todos e extraia o `.001` com 7-Zip ou ZArchiver).

## Multiplayer
- **MULTIPLAYER → CRIAR SALA** abre uma sala na porta 24567; os amigos usam **ENTRAR** com o IP do anfitrião.
- Mesma rede Wi-Fi funciona direto; pela internet é preciso liberar/encaminhar a porta UDP no roteador.
- Se o anfitrião cair, o cliente volta ao esconderijo com o equipamento devolvido.

## Estado atual
Testado com renderização por software e com dois processos locais (anfitrião + cliente). **Ainda não testado em aparelho Android real**: desempenho, consumo de memória e toque precisam de validação.

## Pendências conhecidas
- Primeira pessoa sem braços; arma grande demais na tela
- Muralha do perímetro e torres de vigia ainda simples
- Otimização de tamanho (APK ~400 MB) e qualidade por aparelho
- Documentar a procedência/licença dos assets de terceiros (texturas, áudio, modelos de personagem e animações) antes de qualquer publicação

## Armas
Os modelos das cinco armas foram feitos pelo autor do projeto.
