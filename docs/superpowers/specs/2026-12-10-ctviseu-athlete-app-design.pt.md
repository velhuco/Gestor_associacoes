# Triatlo Viseu (Associação Os Infantes de Viseu) — Aplicação de Gestão de Atletas

**Documento de design para o clube** · 10 de dezembro de 2026 · Aprovado

## 1. O que é e porquê

O clube passa a ter um único sítio para guardar as fichas dos atletas, em vez de folhas de cálculo e mensagens espalhadas. Cada um dos três treinadores gere o seu grupo (ou grupos) a partir do telemóvel, de forma rápida e segura. O clube consegue, a qualquer momento, exportar todos os seus dados para Excel, por isso os dados são sempre do clube.

**Sucesso é:** todos os atletas estão no sistema (importados de uma vez, sem os voltar a escrever), cada treinador usa a aplicação todas as semanas e a direção obtém um Excel completo com um clique.

## 2. Requisitos obrigatórios do clube

1. **3 treinadores, 4 grupos.** Cada treinador gere o seu grupo (ou grupos).
2. **Acesso por biometria** (impressão digital ou rosto) na aplicação.
3. **Exportação de todos os dados para Excel.**
4. **Aplicação para Android e iPhone** (mesma aplicação). No Android é instalada por ficheiro APK. No iPhone é distribuída pela Apple (TestFlight e depois App Store), o que exige uma conta Apple Developer em nome do clube (cerca de 99 €/ano).
5. **Painel web de administração.**
6. **Importação dos atletas e do histórico existentes.**
7. **Histórico de capacidade e performance de cada atleta**, com testes definidos pelos treinadores.

## 3. Como funciona

```
 Aplicação Android (treinadores) ─┐
                                  ├──►  Base de dados segura na União Europeia
 Painel web (direção do clube)   ─┘     (Supabase, alojada na UE)
```

- **Aplicação Android e iPhone**: para os treinadores, no dia a dia (desbloqueio por impressão digital, Face ID ou Touch ID).
- **Painel web**: para a direção. Aberto no computador, é onde se importam e exportam dados e se gerem treinadores e grupos.
- **Base de dados**: uma só, alojada na UE. As regras de quem vê o quê estão na própria base de dados, não apenas na aplicação.

## 4. Quem faz o quê

| Perfil | Onde | Pode |
|---|---|---|
| **Administrador** (direção, 1–2 pessoas) | Painel web e aplicação | Tudo: contas dos treinadores, importar, exportar tudo, apagar ou anonimizar atletas, ver o registo de alterações |
| **Treinador** (3) | Aplicação | Ver, criar e editar todos os atletas, testes, avaliações e presenças. Exportar |

- **Todos os treinadores veem e alteram todos os atletas.** Com 3 treinadores, não faz sentido restringir.
- Os **grupos** (Iniciação 1, Iniciação 2, Formação, Formação Avançada) servem apenas para **organizar e filtrar as listas**. Qualquer treinador pode mudar um atleta de grupo. Não há mudanças automáticas de grupo no fim da época.
- **Época = ano civil (janeiro a dezembro).** A idade de cada atleta é a que completa nesse ano, como na FTP. Na importação, cada atleta da escola é colocado no grupo pela idade: **Iniciação 1 = 6–8 anos, Iniciação 2 = 9–11, Formação = 12–13, Formação Avançada = 14–19** (Iniciação 2 por confirmar). Depois, qualquer treinador pode mudar um atleta de grupo.
- A lista do clube junta **sócios** (muitos adultos) e **atletas da escola**: cada pessoa pode ser sócio, atleta da escola, ou ambos. Só os atletas da escola têm grupo.
- Ficam só para a direção: criar contas de treinadores, importar, exportar tudo, apagar ou anonimizar atletas e ver o registo de alterações.
- *Nota técnica:* o sistema também tem um modo "por grupos" (cada treinador só altera os seus grupos, com mudanças de grupo por idade), pensado para outros clubes. Na Triatlo Viseu fica desligado.

## 5. Segurança e acesso

**Na aplicação:**
1. A direção cria a conta do treinador no painel web com uma palavra-passe temporária e entrega-a em mão.
2. No primeiro acesso, o treinador entra com email e palavra-passe e é obrigado a mudá-la.
3. A partir daí, a aplicação abre **só com biometria**: impressão digital ou reconhecimento facial. É pedida sempre que a aplicação é aberta e depois de 5 minutos em segundo plano.
4. Funciona na grande maioria dos telemóveis Android. Nos telemóveis que só têm reconhecimento facial básico, a proteção é um pouco menor, e a direção vê no painel que tipo de proteção cada treinador tem.
5. Se a biometria falhar 5 vezes, é preciso voltar a entrar com a palavra-passe.

**No painel web:** email, palavra-passe e um código de uma aplicação autenticadora (por exemplo, Google Authenticator).

## 6. Funcionalidades

### Fase 1
**Aplicação (treinador):**
- Lista do meu grupo (um separador por grupo para o treinador da Iniciação), com pesquisa e avisos ⚠ de licença ou exame médico a expirar (≤30 dias) ou expirado.
- Consulta dos outros grupos, só de leitura.
- Ficha completa do atleta, com ligação direta para o atleta, o encarregado de educação e o contacto de emergência.
- Adicionar atletas ao grupo.
- Lista de alertas de documentos a expirar.
- Exportar o meu grupo para Excel.

**Painel web (direção):**
- Resumo: atletas por grupo, documentos a expirar, data da última cópia de segurança.
- Tabela de todos os atletas: filtros, edição, mudança de grupo, desativar, apagar ou anonimizar (RGPD).
- Grupos e treinadores: criar, renomear, faixas de idade, atribuir treinadores a um ou mais grupos, ativar ou desativar contas.
- **Mudanças de grupo** e lista de **exceções**.
- Importação e exportação (ver abaixo).
- Registo de alterações.

### Histórico de capacidade e performance (Fase 1)
Cada atleta tem um histórico da sua evolução, com três fontes:

1. **Testes de controlo, definidos pelos treinadores.**
   - Qualquer treinador cria um teste: nome (por exemplo, "50 m livres"), segmento (natação, ciclismo, corrida, transições, outro), unidade (tempo, distância, repetições, pontos), se o melhor é o valor mais baixo ou o mais alto, e a descrição ou protocolo.
   - Os testes são **partilhados por todo o clube**, por isso os resultados são comparáveis entre grupos. Só quem criou o teste, ou a direção, o pode alterar.
   - Os treinadores registam os resultados dos atletas dos seus grupos. Num dia de testes, escolhem o teste e o grupo e escrevem um valor por atleta.
2. **Avaliação do treinador:** por atleta e por segmento, uma nota de 1 a 5 e um comentário (por exemplo, uma vez por período).
3. **Resultados de provas.**

**Onde aparece:**

- Na ficha do atleta, separador **"Performance"**: gráfico e lista de cada teste ao longo do tempo, com o melhor resultado assinalado, a evolução das avaliações e as provas.
- **Comparação do grupo** num teste: últimos e melhores resultados de todos os atletas.

### Registo de assiduidade (Fase 1)
- O treinador cria o treino de hoje em dois toques (grupo e segmento; data e hora já preenchidas) e marca quem esteve presente, faltou ou justificou.
- A assiduidade de cada atleta fica na sua ficha e na exportação para Excel.

### Fase 2
- Registo de resultados de provas pela aplicação. O histórico de provas já é importado e exportado na Fase 1.

## 7. Ficha do atleta

**Ficha simples, a ajustar ao rascunho com separadores que o clube vai enviar.** A lista abaixo é provisória.

- **Identificação**: nome, data de nascimento, sexo, NIF (opcional), fotografia (opcional)
- **Contactos**: telefone, email, morada
- **Clube**: grupo, estado (ativo, inativo, lesionado), data de entrada, número de sócio
- **Federação**: número de licença FTP e respetiva validade
- **Saúde**: validade do exame médico desportivo, notas médicas (acesso restrito), contacto de emergência
- **Menores**: encarregado de educação (nome, telefone, email, parentesco)
- **Consentimentos**: tratamento de dados, uso de imagem, quem consentiu (o atleta ou o encarregado de educação)
- **Desportivo**: nível de natação, ciclismo e corrida, notas de equipamento, notas gerais

## 8. Importação dos dados existentes

O clube entrega **um ficheiro com todos os atletas e o histórico de presenças e resultados**, e, se o clube quiser, o grupo de cada atleta. Os atletas sem grupo indicado ficam no grupo por defeito, e podem ser mudados depois por qualquer treinador.

1. Fica disponível um **modelo Excel** com as mesmas colunas da exportação. Exportar, editar no Excel e voltar a importar funciona sempre.
2. Se o ficheiro do clube tiver outros nomes de colunas, o sistema faz a correspondência e a direção confirma.
3. **Primeiro é feita uma simulação**: cada linha aparece como *Novo*, *Atualizar* ou *Erro* (com o motivo). Nada é gravado sem confirmação.
4. **Sem duplicados**: os atletas são reconhecidos pelo número de licença FTP ou, se não houver, por nome + data de nascimento.
5. A importação faz-se por ordem: **atletas → presenças → resultados → testes e avaliações** (se o ficheiro tiver esse histórico).
6. A importação **nunca apaga** dados e só preenche os campos que vêm preenchidos no ficheiro.
7. A importação ou é gravada toda, ou não é gravado nada, e fica registada.

## 9. Exportação para Excel

- Um ficheiro com as folhas **Atletas, Grupos, Treinadores, Exceções, Presenças, Resultados, Testes, Resultados de testes, Avaliações** e **Info** (data e autor da exportação).
- Colunas em português e datas em formato Excel.
- **A pedido**: no painel web (tudo) ou na aplicação (cada treinador exporta o seu grupo).
- **Automática todas as semanas** (domingo às 23h): fica guardada no painel e são mantidas as últimas 12.
- Há também uma **cópia de segurança semanal completa** da base de dados.

## 10. Proteção de dados (RGPD)

- Dados alojados na **União Europeia**.
- Consentimentos registados por atleta. Nos menores de 18 anos, o consentimento é dado pelo encarregado de educação.
- **O formulário de consentimento do clube deve indicar que todos os treinadores do clube têm acesso às notas médicas e aos contactos de emergência.** O clube deve atualizá-lo antes da entrada em produção.
- Direito ao esquecimento: a direção pode apagar ou anonimizar um atleta.
- Registo de todas as alterações, importações e exportações.
- Os ficheiros exportados contêm dados pessoais e devem ser guardados em local seguro.

## 11. Testes e aceitação

1. Testes automáticos, sobretudo a garantir que **só os treinadores e a direção do clube têm acesso aos dados** e que as ações reservadas à direção estão protegidas.
2. Testes da importação e da exportação com o ficheiro real do clube.
3. Testes em pelo menos dois telemóveis Android reais (um com impressão digital, outro com reconhecimento facial).
4. **Semana de teste com os 3 treinadores e a direção**, num ambiente de testes, com uma lista de tarefas (procurar um atleta, editar, exportar, etc.). Depois recolhem-se as opiniões e fazem-se os ajustes.
5. Só depois se faz a importação definitiva e a entrada em produção.

## 12. Entrega e passagem para o clube

- A aplicação é entregue como ficheiro APK, com instruções de instalação. Avisa quando há uma versão nova.
- O painel web fica num endereço web próprio.
- Durante o desenvolvimento, as contas técnicas (base de dados, alojamento, chave de assinatura da aplicação) ficam com o programador. **Na entrada em produção são transferidas para o clube**, com um guia simples. A chave de assinatura tem de ser bem guardada: sem ela não é possível atualizar a aplicação.
- Custo previsto: **0 €/mês**, com planos gratuitos.

## 13. Fora do âmbito desta versão

- ~~Horário dos treinos (fica para mais tarde).~~ *Revisto a 11/12/2026: entra na fase 1, a pedido do clube.* Cada grupo tem o seu horário semanal (dia, hora, segmento, local), igual ao da carta do clube. Os treinos são criados automaticamente com duas semanas de antecedência; a aplicação abre no ecrã **Semana** e o treinador marca as presenças num treino já pronto. Um treino pode ser cancelado (não volta a ser criado) ou acrescentado fora do horário.
- Acesso dos próprios atletas.
- Planos de treino e ligação ao Strava ou Garmin (previstos para a Fase 3, ver abaixo), quotas e pagamentos, chat.
- Publicação na Google Play Store e versão iPhone (possíveis mais tarde).
- Envio de emails pelo sistema (o clube não tem domínio próprio; é possível acrescentar depois).

## 13a. Futuro: Fase 3, planeamento de treino (estilo TrainingPeaks)
Ideia do clube para uma fase posterior. Será desenhada com o clube quando chegar a altura. Em linhas gerais:
- **Criação de treinos estruturados** pelos treinadores (aquecimento, séries, retorno à calma, por tempo, distância, ritmo ou esforço) e uma biblioteca de treinos.
- **Calendário de treino** por grupo e por atleta, com planos de grupo e ajustes individuais.
- **Acesso dos atletas ou dos encarregados de educação** para verem o plano e marcarem os treinos feitos, com esforço e comentários. Implica contas para atletas e rever os consentimentos.
- **Ligação a Garmin, Strava ou Apple Health** para importar os treinos realizados.
- **Carga de treino e evolução**, ligadas ao histórico de performance da Fase 1.

A Fase 1 já é construída a pensar nisto, para que a Fase 3 se acrescente sem refazer o que existe.

## 14. O que precisamos do clube

1. O ficheiro com os atletas, as presenças, os resultados e, se existir, o histórico de testes.
2. A distribuição dos atletas pelos 4 grupos, incluindo as exceções atuais.
3. As faixas de idade da Iniciação 2, da Formação e da Formação Avançada.
4. Os nomes dos 3 treinadores e quem será administrador.
5. O logótipo e as cores do clube em boa resolução (opcional).
