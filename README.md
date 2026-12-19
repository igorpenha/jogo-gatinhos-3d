# Minerva, Sirius & Dobe — A Grande Aventura da Casa (protótipo)

Capítulo 1 jogável de ponta a ponta no **Godot 4.8** (Forward+): abertura, menu,
opções com volume e remapeamento de controles, suporte a joystick Xbox,
música original sintetizada em loop e a sala da casa em 3D cartoon com os
três gatinhos. Investigue o sumiço do peixinho Bolha, colete 10 novelos e brinque com o cenário.

## Como jogar (no Dell G3)

- Atalho **"Jogo dos Gatinhos 3D"** na área de trabalho, ou
- abrir o projeto `E:\APPS CRIADOS\jogo-gatinhos-3d` no Godot e apertar Play (F5), ou
- rodar `Jogar.bat` dentro da pasta do projeto.

## Controles

| Ação | Teclado/mouse | Joystick Xbox |
|---|---|---|
| Mover | WASD ou setas | Analógico esquerdo |
| Pular | Espaço | A |
| Trocar de gato | Q / E | LB / RB |
| Interagir / brincar | F | X |
| Miar | G | Y |
| Furtivo | Shift | B |
| Câmera | Mouse (rodinha aproxima) | Analógico direito |
| Pausa | Esc | Start |

As teclas podem ser remapeadas em **Opções** (clique na tecla e aperte outra).
Volume da música/efeitos, tela cheia e sombras também ficam em Opções e são
salvos automaticamente. A tela de Opções mostra se um controle está conectado.

## Os gatinhos

- **Minerva** (prateada, olhos azuis): rápida, pula mais alto e passa em frestas.
- **Sirius** (preto gordinho): lento, mas é o único que empurra a caixa de papelão.
- **Dobe** (tigrado cinza, olhos verdes): equilibrado, miado distrai o Rex.

Novelos: topo da estante (suba pelas caixas), topo do arranhador e parapeito
da janela (suba pelo banquinho/aquário). Perto do aquário, aperte F.

## Estrutura

- `scripts/main.gd` — estados (abertura/menu/opções/jogo/pausa), HUD, câmera
- `scripts/cat.gd` — gatinhos 3D de primitivas com animação procedural
- `scripts/room.gd` — sala construída por código (estilo casinha de boneca)
- `scripts/settings.gd` — volumes, input teclado+joystick, persistência
- `assets/music.ogg` e `assets/sfx/` — música e efeitos sintetizados por
  código (Python/numpy + ffmpeg), sem material licenciado

## Cenário v6

Sala com lareira acesa e foto dos três gatinhos, hall com escada para o
segundo andar (geladeira da cozinha ao fundo), Loro no poleiro, pegadas
molhadas do aquário até a porta e jardim de verdade lá fora: cerca branca
de ripas, árvores, flores, casinha do Rex, casas vizinhas e chaminé
fumegando. Móveis e natureza dos kits **CC0** Kenney e KayKit
(`assets/cc0/`, ver `LICENCAS.md`), recoloridos na paleta do jogo; texturas
geradas por `tools/make_textures.py`.

Teste automático: `Godot --headless --path . -- --selftest`
Benchmark de FPS: `Godot --path . -- --bench`
Screenshots: `Godot --path . -- --shot=saida.png --shot-angle=wide --shot-clean`
(ângulos: wide, janela, sofa, aquario, lareira, escada, exterior, close)

## Capítulo 1 completo (2026-12-19)

Capítulo jogável de ponta a ponta: sala → cozinha → quintal (Rex, árvore) →
escada → quarto (aspirador robô) → final com a reviravolta do aquário novo e
gancho para o Capítulo 2. História em 16 estágios com diálogos em pt-BR,
objetivos no HUD, marcador dourado, habilidades distintas por gato (Minerva
rápida/pulo alto, Sirius forte, Dobe miado que distrai), 10 novelos
colecionáveis, save automático (`user://progresso.cfg`, menu Continuar),
17 SFX novos sintetizados (miados distintos, passos, Rex, Loro, aspirador...)
e assets CC0 Kenney/KayKit (ver `assets/cc0/LICENCAS.md`).

Verificação: `--selftest`, `--playthrough` (capítulo inteiro automatizado,
stage 15) e `--bench` (~174 FPS na GTX 1660 Ti do Dell G3). Screenshots em
`shots-cap1/` no Dell e `capitulo1-*.png` nos arquivos do Igor.

## Rodar em outro PC

Instale o **Godot 4.8** (edição GDScript), clone o repositório, abra o
`project.godot` no editor e aperte Play (F5). Na primeira abertura o Godot
importa os assets e compila os shaders — pode levar alguns minutos.
