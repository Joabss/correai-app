# CorreAI App

App Flutter (Android) para a [correai-api](../correai-api): registro de corridas e caminhadas, histórico, resumo, evolução semanal e desafios.

## Funcionalidades

- **Entrada**: cadastro com nome, e-mail e confirmação de senha, login ou acesso anônimo. Após autenticar, o app abre em Início. Sessões existentes são mantidas e seus tokens migram para armazenamento seguro; sessões novas renovam tokens quando necessário.
- **Início**: nome e foto do perfil (toque na foto para abrir dados pessoais), resumo, recordes pessoais em seção expansível para não poluir a tela; gráfico de evolução das últimas 8 semanas.
- **Atividades**: lista paginada com rolagem infinita, atualização por arrastar, remoção e registro manual de atividades.
- **Gravar**: cronômetro com GPS (iniciar, pausar, retomar, finalizar ou cancelar). Cancelar pede confirmação antes de descartar tempo e percurso sem salvar atividade. Se desistir do cancelamento, mantém o estado anterior (em andamento ou pausado). Calcula distância e pace em tempo real, ignora leituras imprecisas (>30 m) e o intervalo em pausa, e roda em segundo plano com notificação. Ao finalizar, escolha o tipo e salve.
- **Registro manual**: acessível em Atividades, sem GPS: tipo, distância, duração (`mm:ss` ou `h:mm:ss`), tipo de treino, esforço, notas e foto opcional pela câmera.
- **Desafios**: distância, atividades e pace médio (semanal ou mensal), com progresso. Conquistar gera medalha permanente, mesmo após editar/apagar atividades. Desafios com medalha ficam protegidos contra remoção; um novo desafio do mesmo tipo/período mantém os conquistados. Preserva os contratos `/goals`.
- **Desafios compartilhados**: acessíveis pela tela de desafios pessoais. Consulte desafios publicados, adira durante o período, acompanhe o progresso e veja as badges conquistadas. Crie e confira rascunhos antes de publicar; a publicação é irreversível. A tela de comunidade permite pesquisar e criar grupos, aderir ou sair, solicitar e aceitar amizades e bloquear ou desbloquear usuários.
- **Conquistas**: aba independente dos desafios, com vitrine de 19 badges hexagonais (`GET /achievements/me`). Badges desbloqueadas aparecem coloridas; as bloqueadas ficam em cinza com cadeado. Toque em qualquer badge para ver nome, descrição e data de conquista. O desbloqueio é automático conforme o histórico de atividades (distâncias, sequências de dias, horário, recorde pessoal batido etc.) e é permanente.
- **Coach (IA)**: aberto pelo botão **Coach** no Início ou pelo menu lateral. É um chat com o coach (`POST /coach/ask`) que consulta estatísticas, atividades e desafios e pode sugerir um desafio, criado com **Criar desafio** (`POST /goals`). Requer a API com o Ollama em execução. A resposta pode levar até ~90 s, pois o app aguarda até 100 s. A conversa fica só na memória: as 10 últimas mensagens vão como histórico, e ela some ao sair da tela. Em caso de erro, a pergunta volta ao campo para reenvio.
- **Configurações**: acessível pelo menu lateral (ícone de três linhas), fora da navegação inferior; Voltar retorna ao Início. Toque na foto para ampliá-la, usar zoom e escolher **Tirar nova foto** ou **Escolher da galeria**, sem entrar na edição de dados. Solicite a edição para alterar nome, e-mail ou converter conta anônima; tema claro, escuro ou conforme o aparelho, com paleta laranja ou vibrante. A alteração de e-mail exige a senha atual. A opção Sair remove a sessão do aparelho; finalize ou descarte uma gravação antes de sair.

## Como rodar no celular

1. Suba a API (`./mvnw spring-boot:run` na correai-api). O celular e o PC precisam estar na mesma rede Wi-Fi e a porta 8080 liberada no firewall.
2. Descubra o IP do PC (`hostname -I`) e rode:

```bash
flutter run --dart-define=API_BASE_URL=http://<IP_DO_PC>:8080
```

O valor padrão está em `lib/core/config.dart`. HTTP sem TLS é permitido apenas em builds de desenvolvimento; builds de release exigem `API_BASE_URL` com HTTPS. Configure um servidor HTTPS para produção e remova a flag `usesCleartextTraffic`.

Na primeira gravação o Android pede permissão de localização (escolha "Durante o uso do app") e de notificações.

Ao abrir Gravar, o app solicita a localização para mostrar o mapa sem iniciar a atividade. Durante a gravação, o mapa mostra o percurso em laranja e separa os trechos antes e depois de uma pausa. Ao salvar a atividade, o percurso é enviado à API como GPX e pode ser aberto em Atividades. Caso o envio falhe depois de salvar a atividade, é possível tentar novamente ou concluir explicitamente sem o percurso. O mapa usa o serviço público do OpenStreetMap: o carregamento das imagens informa ao serviço o IP e a área visualizada, requer conexão e não tem garantia de disponibilidade. Imagens já visualizadas podem ficar no cache do aplicativo; não há download de mapas offline. Consulte a [política de uso](https://operations.osmfoundation.org/policies/tiles/).

Fotos de perfil JPEG ou PNG de até 15 MiB podem ser capturadas ou escolhidas da galeria; a foto é enviada imediatamente após a seleção, mesmo que a edição dos demais dados seja cancelada. Sair ou trocar de aparelho não restaura a sessão anônima: converta-a em conta nas configurações para preservar acesso às atividades. A saída é local e não revoga tokens no servidor.

No registro manual e ao finalizar uma gravação GPS, use **Tirar foto** para capturar o momento.
É possível tirar várias fotos e remover cada uma antes de salvar. As fotos são opcionais e só são
enviadas após criar a atividade (`PUT /activities/{id}/photos/{photoId}`). São aceitos JPEG/PNG de até
15 MiB por foto. Se um upload falhar, tente novamente sem duplicar a atividade nem reenviar fotos
já concluídas, ou conclua explicitamente sem as fotos pendentes. Ao tocar na atividade em Atividades,
os detalhes mostram um carrossel horizontal com gestos, setas e contador, além do percurso.
Nos detalhes, toque no lápis **Editar atividade** para alterar tipo, distância, duração,
treino, esforço, notas e fotos. O formulário carrega os dados atuais; novas capturas e fotos marcadas
para apagar só são enviadas/removidas ao salvar. É possível desfazer uma remoção antes de salvar.
Dados e fotos são operações separadas: se parte falhar, a tela informa o que ficou pendente e permite
tentar novamente sem repetir operações concluídas, ou concluir sem aplicar as alterações de fotos pendentes.
Salvar atualiza o histórico, resumo e desafios. Data/hora de início e percurso são preservados. A edição não recalcula
o percurso GPS a partir da distância informada.
Fotos antigas também aparecem. As fotos são privadas e não são enviadas a serviços de mapas.
Atualize a API antes de usar o app com esses endpoints.
Mantenha a tela aberta até concluir o envio: as fotos pendentes e o estado de nova tentativa
não são recuperados se o Android encerrar o processo do app durante a captura ou o envio.

### Desafios compartilhados e recordes pessoais

Metas pessoais concluídas permanecem em `/goals/badges`, sem imagem PNG. São
independentes das badges fixas da aba **Conquistas** e das badges de desafios compartilhados.

Em **Desafios compartilhados**, use **Meus rascunhos** para criar ou editar um
desafio para amizades ou um grupo; administradores também podem selecionar o público
global e criar modelos de badge com nome, descrição, cor hexadecimal e um dos dois
ícones disponíveis. A imagem SVG é gerada pela API; não há upload de SVG. A seleção
de grupo usa o UUID exibido na pesquisa de grupos. Para amizades e bloqueios, informe
o UUID da outra pessoa: a API ainda não oferece busca de usuários.

É necessário aderir durante o período. Contam atividades realizadas e cadastradas
no período, inclusive antes da adesão; o resultado não muda após o encerramento.
Perder acesso ao desafio não remove badges conquistadas. O fuso de novos desafios
é `America/Sao_Paulo`; na edição, o fuso existente é preservado. A confirmação de
publicação recarrega o rascunho, mas a API não oferece controle de versão para
impedir alterações simultâneas entre a conferência e a publicação.

Em **Recordes pessoais** (Início), expanda para ver ouro, prata e bronze nos três melhores
tempos dos trechos de 5 km, 10 km, meia maratona (21,0975 km) e maratona (42,195 km),
independentemente de corrida ou caminhada. Cada atividade contribui com seu melhor
trecho por distância; as três medalhas não vêm de trechos sobrepostos da mesma atividade.
As gravações novas incluem horário UTC em cada ponto GPX. Percursos antigos sem horário
e registros manuais sem GPX não participam, pois não é possível reconstruir seus tempos
reais. Trechos não atravessam pausas. Excluir uma atividade remove seus PRs, mas não
suas conquistas; editar distância/duração preserva o GPS original e seus tempos.
Atualize a API (incluindo a migração `V9`) antes de instalar esta versão do app.

### Conquistas (badges)

A aba Conquistas mostra a vitrine completa do catálogo fixo de badges, com o total
desbloqueado no primeiro quadro da grade. Cada badge usa um SVG próprio em
`assets/badges/<code>.svg`, renderizado em cinza com um ícone de cadeado quando
ainda bloqueada. A lista completa (nome, descrição e estado) vem de
`GET /achievements/me`; arraste para atualizar. As badges sem critério implementado
no momento (Rei da Montanha, Faça Chuva, Em Grupo, Campeão) aparecem sempre bloqueadas.
Atualize a API (incluindo a migração `V10`) antes de instalar esta versão do app.

## Estrutura

```
lib/
  core/       cliente HTTP, repositório, estado compartilhado, formatação
  models/     modelos da API
  features/   auth, home, history, track (GPS), register, goals, challenges, profile
```

## Qualidade

```bash
flutter analyze
flutter test
```

## Próximos passos

- Planejamento de treinos.
