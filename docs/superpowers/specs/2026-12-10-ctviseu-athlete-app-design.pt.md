# Clube de Triatlo de Viseu — Aplicação de Gestão de Atletas

**Documento de design para o clube** · 10 de dezembro de 2026 · Para aprovação

## 1. O que é e porquê

O clube passa a ter um único sítio para guardar as fichas dos atletas, em vez de folhas de cálculo e mensagens espalhadas. Cada um dos três treinadores gere o seu grupo a partir do telemóvel, de forma rápida e segura. O clube consegue, a qualquer momento, exportar todos os seus dados para Excel, por isso os dados são sempre do clube.

**Sucesso é:** todos os atletas estão no sistema (importados de uma vez, sem os voltar a escrever), cada treinador usa a aplicação todas as semanas e a direção obtém um Excel completo com um clique.

## 2. Requisitos obrigatórios do clube

1. **3 treinadores, 3 grupos.** Cada treinador gere o seu grupo.
2. **Acesso por biometria** (impressão digital ou rosto) na aplicação.
3. **Exportação de todos os dados para Excel.**
4. **Aplicação Android** (ficheiro APK).
5. **Painel web de administração.**
6. **Importação dos atletas e do histórico existentes.**

## 3. Como funciona

```
 Aplicação Android (treinadores) ─┐
                                  ├──►  Base de dados segura na União Europeia
 Painel web (direção do clube)   ─┘     (Supabase, alojada na UE)
```

- **Aplicação Android**: para os treinadores, no dia a dia.
- **Painel web**: para a direção. Aberto no computador, é onde se importam e exportam dados e se gerem treinadores e grupos.
- **Base de dados**: uma só, alojada na UE. As regras de quem vê o quê estão na própria base de dados, não apenas na aplicação.

## 4. Quem faz o quê

| Perfil | Onde | Pode |
|---|---|---|
| **Administrador** (direção, 1–2 pessoas) | Painel web e aplicação | Tudo: todos os grupos, contas dos treinadores, mudar atletas de grupo, importar, exportar tudo, apagar ou anonimizar atletas, ver o registo de alterações |
| **Treinador** (3) | Aplicação | **Seu grupo:** ver, criar e editar atletas. **Outros grupos:** apenas consultar, sem alterar. Exportar o seu grupo |

- Um treinador **pode ver** os atletas dos outros grupos, **mas não os pode alterar**.
- Como os treinos podem mudar e um treinador pode ficar com atletas de outro grupo, **todos os treinadores veem as notas médicas, o contacto de emergência e o nome e telefone do encarregado de educação** de qualquer atleta, com ligação direta para telefonar.
- O **NIF, a morada e os emails** só são vistos pelo treinador do próprio grupo e pela direção, porque não são precisos para dar um treino.
- Quando um treinador abre as notas médicas de um atleta de outro grupo, isso fica registado (sem o impedir), como boa prática de proteção de dados de saúde.
- **Todos os atletas pertencem a um grupo.** Os atletas inativos mantêm o grupo, com o estado "inativo".
- **Os grupos seguem os escalões.** Cada grupo tem os escalões da FTP que abrange (por exemplo, Benjamins + Infantis → grupo 1). O escalão de cada atleta é calculado a partir da data de nascimento e da época. A direção pode editar a tabela de escalões, se a Federação a alterar.
- **Mudança de grupo semi-automática, iniciada pela direção:**
  1. No início de cada época (data configurável, por defeito 1 de janeiro), o painel avisa: "N atletas mudam de escalão".
  2. O ecrã **"Mudanças de escalão"** mostra cada atleta que deve mudar: grupo atual → grupo proposto, e porquê.
  3. Todas as mudanças vêm marcadas. A direção desmarca as exceções, por exemplo um atleta que fica mais um ano no grupo.
  4. Ao confirmar, as mudanças são feitas todas de uma vez, ficam registadas e os treinadores veem-nas logo. É possível descarregar um resumo em Excel.
  - A mudança totalmente automática pode ser ativada mais tarde. Fica desligada nesta versão para que nenhum atleta mude de grupo sem a direção ver.
- Fora disso, só a direção muda atletas de grupo.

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
- Lista do meu grupo, com pesquisa e avisos ⚠ de licença ou exame médico a expirar (≤30 dias) ou expirado.
- Consulta dos outros grupos, só de leitura.
- Ficha completa do atleta, com ligação direta para o atleta, o encarregado de educação e o contacto de emergência.
- Adicionar atletas ao grupo.
- Lista de alertas de documentos a expirar.
- Exportar o meu grupo para Excel.

**Painel web (direção):**
- Resumo: atletas por grupo, documentos a expirar, data da última cópia de segurança.
- Tabela de todos os atletas: filtros, edição, mudança de grupo, desativar, apagar ou anonimizar (RGPD).
- Grupos e treinadores: criar, renomear, ativar ou desativar contas.
- Importação e exportação (ver abaixo).
- Registo de alterações.

### Fase 2
- Registo de presenças nos treinos pela aplicação (criar o treino de hoje em dois toques e marcar presenças).
- Registo de resultados de provas pela aplicação.

O histórico de presenças e resultados é **importado e exportado já na Fase 1**. A Fase 2 só acrescenta o registo de dados novos na aplicação.

## 7. Ficha do atleta

- **Identificação**: nome, data de nascimento, sexo, NIF (opcional), fotografia (opcional)
- **Contactos**: telefone, email, morada
- **Clube**: grupo, estado (ativo, inativo, lesionado), data de entrada, número de sócio
- **Federação**: número de licença FTP e respetiva validade
- **Saúde**: validade do exame médico desportivo, notas médicas (acesso restrito), contacto de emergência
- **Menores**: encarregado de educação (nome, telefone, email, parentesco)
- **Consentimentos**: tratamento de dados, uso de imagem, quem consentiu (o atleta ou o encarregado de educação)
- **Desportivo**: nível de natação, ciclismo e corrida, notas de equipamento, notas gerais

## 8. Importação dos dados existentes

O clube entrega **um ficheiro com todos os atletas e o histórico de presenças e resultados**, e ainda **a distribuição dos atletas pelos 3 grupos**. Os atletas que não estejam na distribuição são colocados no grupo do seu escalão. Todos os atletas ficam obrigatoriamente com grupo.

1. Fica disponível um **modelo Excel** com as mesmas colunas da exportação. Exportar, editar no Excel e voltar a importar funciona sempre.
2. Se o ficheiro do clube tiver outros nomes de colunas, o sistema faz a correspondência e a direção confirma.
3. **Primeiro é feita uma simulação**: cada linha aparece como *Novo*, *Atualizar* ou *Erro* (com o motivo). Nada é gravado sem confirmação.
4. **Sem duplicados**: os atletas são reconhecidos pelo número de licença FTP ou, se não houver, por nome + data de nascimento.
5. A importação faz-se por ordem: **atletas → presenças → resultados**.
6. A importação **nunca apaga** dados e só preenche os campos que vêm preenchidos no ficheiro.
7. A importação ou é gravada toda, ou não é gravado nada, e fica registada.

## 9. Exportação para Excel

- Um ficheiro com as folhas **Atletas, Grupos, Treinadores, Presenças, Resultados** e **Info** (data e autor da exportação).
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

1. Testes automáticos, sobretudo a garantir que **nenhum treinador altera atletas de outro grupo nem vê o NIF, a morada e os emails de outros grupos**.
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

- Acesso dos próprios atletas.
- Planos de treino, quotas e pagamentos, chat, ligação ao Strava ou Garmin.
- Publicação na Google Play Store e versão iPhone (possíveis mais tarde).
- Envio de emails pelo sistema (o clube não tem domínio próprio; é possível acrescentar depois).

## 14. O que precisamos do clube

1. O ficheiro com os atletas, as presenças e os resultados.
2. A distribuição dos atletas pelos 3 grupos e os escalões que cada grupo abrange.
3. Os nomes dos grupos e dos 3 treinadores, e quem será administrador.
4. O logótipo e as cores do clube (opcional).
