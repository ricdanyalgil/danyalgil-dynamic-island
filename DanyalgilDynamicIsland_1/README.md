# Danyalgil Dynamic Island 🏝️

A sua Dynamic Island para macOS, feita em Swift + SwiftUI. Passe o mouse sobre o notch para expandir; afaste para recolher.

## O que ela faz

Mídia de qualquer app — inclusive navegador (YouTube Music, YouTube, Deezer…), Spotify e Apple Music: capa, faixa, play/pause e trocar de faixa. Funciona mesmo nas versões novas do macOS em que a Apple restringiu o framework de mídia, graças ao adaptador MediaRemoteAdapter (que usa um binário do sistema autorizado para ler a mídia). Bateria ao conectar o carregador, HUD de volume/brilho nas laterais do notch, AirPods ao conectar. Dropzone: arraste arquivos para o notch e envie por AirDrop. Notificações de Slack, WhatsApp, Telegram, Mensagens, FaceTime, Mail e Gmail (via Chrome/Safari). Clima (temperatura da sua cidade, sem pedir localização) no cabeçalho da ilha e na aba de widgets. Agenda: próximos eventos do Calendário e alerta na ilha 5 minutos antes de começar. Widgets para deixar a barra de menus limpa: relógio, clima, Wi‑Fi (com liga/desliga), bateria, controle de volume e brilho por slider, e atalhos de apps que você escolhe (menu ✨ → "Adicionar app à ilha…"). Eventos de terminal: Claude Code, VSCode, Antigravity ou qualquer script avisam a ilha quando terminam.

As abas da ilha expandida: ♪ mídia • 📅 agenda • ▦ widgets • 📥 bandeja/AirDrop.

## Como compilar

Requisitos: macOS 14+ e Xcode. Na primeira compilação é preciso internet (o Swift baixa o pacote do adaptador de mídia).

```bash
cd DanyalgilDynamicIsland   # (a pasta do projeto)
./build_app.sh
rm -rf "/Applications/Danyalgil Dynamic Island.app" && mv "Danyalgil Dynamic Island.app" /Applications/
open "/Applications/Danyalgil Dynamic Island.app"
```

O app roda sem ícone no Dock; o controle fica no ícone ✨ da barra de menus.

## Permissões (importante!)

1. Acesso Total ao Disco — para as notificações de Slack/WhatsApp/Telegram/Mail. Ajustes → Privacidade e Segurança → Acesso Total ao Disco → botão “+” → Aplicativos → Danyalgil Dynamic Island. Depois feche e abra o app. ATENÇÃO: toda vez que você recompilar, remova e adicione o app de novo nessa lista (a assinatura muda e o macOS invalida a permissão).
2. Calendário — o app pede sozinho na primeira execução (para a aba de agenda).
3. Automação — só se o adaptador de mídia falhar (fallback Spotify/Música).

## Dar o app para outra pessoa instalar

O build gera o arquivo `DanyalgilDynamicIsland-instalador.zip`. Envie esse zip. A pessoa deve descompactar, mover o "Danyalgil Dynamic Island.app" para Aplicativos e, como o app não é notarizado pela Apple, liberar o Gatekeeper na primeira abertura:

```bash
xattr -cr "/Applications/Danyalgil Dynamic Island.app"
open "/Applications/Danyalgil Dynamic Island.app"
```

(ou clicar com o botão direito no app → Abrir → Abrir). Depois é só configurar as permissões acima. Para distribuir sem esses passos seria preciso uma conta Apple Developer (US$ 99/ano) com notarização.

## Avisar a ilha pelo terminal

Servidor local em `http://127.0.0.1:9876`:

```bash
curl "http://127.0.0.1:9876/notify?app=CI&title=Build%20ok&color=green&icon=checkmark.circle.fill"
```

Parâmetros: `title`, `body`, `app`, `color` (green, red, blue, orange, purple, yellow, pink) e `icon` (SF Symbol). Instale o atalho:

```bash
chmod +x scripts/notch-notify && sudo cp scripts/notch-notify /usr/local/bin/
notch-notify "Terminou!" "Sua tarefa acabou" "Terminal" "green"
```

### Claude Code (hook no ~/.claude/settings.json)

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "curl -s 'http://127.0.0.1:9876/notify?app=Claude%20Code&title=Claude%20terminou&body=Tarefa%20conclu%C3%ADda&color=orange&icon=sparkles' > /dev/null"
          }
        ]
      }
    ]
  }
}
```

### VSCode / Antigravity / qualquer comando

```bash
npm run build && notch-notify "Build terminou" "" "VSCode" "blue"
antigravity run … ; notch-notify "Antigravity terminou" "" "Antigravity" "purple" "wand.and.stars"
```

## Atualizações automáticas (sua página)

O app checa a cada 12 horas um arquivo `version.json` numa página sua e avisa na ilha quando sair versão nova (menu ✨ → "Verificar atualizações…" checa na hora; "Baixar nova versão…" abre a página).

Como configurar a sua página (grátis, via GitHub): crie um repositório público chamado `danyalgil-dynamic-island` na sua conta do GitHub e adicione um arquivo `version.json` com:

```json
{ "version": "2.0", "url": "https://github.com/SEU_USUARIO/danyalgil-dynamic-island/releases" }
```

Depois ajuste a URL no arquivo `Sources/NotchFlow/UpdateChecker.swift` (constante `defaultFeedURL`) para apontar para o seu repositório — ou, sem recompilar, rode:

```bash
defaults write com.danyalgil.dynamicisland updateFeedURL "https://raw.githubusercontent.com/SEU_USUARIO/danyalgil-dynamic-island/main/version.json"
```

Quando você lançar uma versão nova: publique o zip do instalador no repositório (Releases), aumente o `"version"` no JSON (ex.: "2.1"), e todos os Macs com o app instalado verão o aviso na ilha. A versão instalada é a constante `currentVersion` no `UpdateChecker.swift` — aumente-a junto a cada build que você distribuir.

## Monitorar outros apps nas notificações

Edite `Sources/NotchFlow/NotificationCenterWatcher.swift` e adicione uma regra na lista `rules` (o casamento é por "identificador contém o texto") (descubra com `osascript -e 'id of app "NomeDoApp"'`). Entradas com `requiredKeyword` filtram por palavra (ex.: só notificações do Chrome que mencionem "gmail").

## Se o Slack/WhatsApp não aparecer

1. Confirme o Acesso Total ao Disco (e re-adicione após cada recompilação!).
2. Teste se o banco de notificações existe (o Terminal precisa ter Acesso Total ao Disco):
   `sqlite3 ~/Library/Group\ Containers/group.com.apple.usernoted/db2/db "SELECT COUNT(*) FROM record;"`
   Se der erro, me mande a mensagem — o formato pode ter mudado na sua versão do macOS.
3. O app só mostra notificações NOVAS (entregues depois que ele abriu) e o app de origem não pode estar em primeiro plano (o macOS não registra notificação de app focado).

## Novidades da versão 2.1

Bluetooth ao lado do Wi‑Fi na aba de widgets (com liga/desliga). Modo silencioso (reunião): botão 🌙 no cabeçalho da ilha ou menu ✨ — nenhuma mensagem ou popup aparece enquanto ativo (só os HUDs de volume/brilho que você mesmo aciona). Agenda detalhada: colunas Hoje e Amanhã, eventos de dia inteiro, e clique na aba abre o app Calendário. Player polido: barra de progresso com tempos, cantos mais arredondados. Suporte a Mac sem notch: a ilha vira uma pílula flutuante arredondada abaixo da barra de menus, com os mesmos recursos.

## Uma nota sobre duas mídias ao mesmo tempo

O macOS expõe apenas UMA sessão de mídia ativa por vez (a que responde às teclas de play/pause do teclado). Se duas abas tocam música, a ilha mostra a sessão ativa e troca automaticamente quando você dá play na outra — é um limite do próprio sistema, não do app.

## Estrutura do código

`AppDelegate` inicia tudo e cria o menu ✨; `NotchWindowController` posiciona o painel sobre o notch; `NotchViewModel` é o cérebro; `NotchShape` desenha a ilha; `NotchContentView`/`ExpandedView` são a interface; `MediaManager` (adaptador de mídia), `BatteryManager`, `AudioManager`, `BrightnessManager`, `WifiManager`, `WeatherManager`, `CalendarManager` cuidam dos dados; `NotificationCenterWatcher` lê o banco de notificações; `EventServer` recebe eventos de terminal.

## Limitações conhecidas

O HUD nativo de volume/brilho continua aparecendo (suprimi-lo exige mexer em processo do sistema — arriscado). Itens de barra de menus de outros apps (Google Drive, AnyDesk…) não podem ser embutidos na ilha — o macOS não permite; use os atalhos de apps da aba de widgets. O nome da rede Wi‑Fi pode aparecer vazio sem permissão de localização (mostra só ligado/desligado). A leitura de notificações depende do formato interno do banco do macOS.
