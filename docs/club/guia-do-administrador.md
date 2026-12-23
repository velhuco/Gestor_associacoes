# Guia do administrador · Painel web Gestor de Atletas

Para quem gere o Clube de Triatlo de Viseu no painel web. Os treinadores têm o seu próprio
[Guia do treinador](guia-do-treinador.md).

## 1. Entrar

1. Abra o endereço do painel no navegador do computador.
2. Entre com o email e a palavra-passe. Na primeira vez, escolha uma palavra-passe nova (mínimo 10 caracteres)
   e ative o código de 2 passos: leia o QR com uma aplicação autenticadora (Google Authenticator, Microsoft
   Authenticator, 1Password…).
3. A partir daí, cada entrada pede o código de 6 dígitos dessa aplicação.

Se perder o telemóvel com a aplicação autenticadora, peça a quem gere a instalação para apagar o fator de 2 passos
e repor a palavra-passe.

## 2. Painel

- Número de atletas por grupo (toque em **ver atletas** para abrir a lista filtrada) e de sócios fora da escola.
- Último export manual e última cópia semanal automática (domingo à noite).
- **Alertas de validade:** licenças FTP e exames médicos expirados (vermelho) ou a expirar em 30 dias (amarelo).
- **Atenção a exportações:** aparece quando alguém exporta mais de 3 vezes em 24 horas, ou entre as 23:00 e as 07:00.
  Abra **ver registo** para confirmar. Se não reconhecer a atividade, desative a conta em **Treinadores e grupos**.

## 3. Atletas

- Pesquisa por nome, licença FTP ou número de sócio (ignora acentos) e filtros por grupo, sócio/escola, estado e
  **Só com alertas**. Os filtros ficam no endereço da página, por isso pode guardá-lo como favorito.
- **+ Novo atleta** propõe o grupo pela idade.
- Seleção múltipla para mudar de grupo ou desativar vários atletas.

### Ficha do atleta

- **Dados pessoais:** editar. Se alguém alterou a ficha entretanto, a gravação é recusada; recarregue e repita.
- **Assiduidade**, **Dados biométricos** (adicionar, corrigir ou eliminar medições), **Cronometragem**, **Testes**.
- **Histórico:** todas as alterações à ficha, com quem e quando.
- **Ver notas médicas:** cada abertura fica registada, também para o administrador.
- **Mudar de grupo…** pede um motivo, que fica no histórico. Um sócio sem grupo tem **Pôr num grupo…**.
- **Anonimizar…** (direito ao apagamento, RGPD): só desbloqueia escrevendo o nome completo. Apaga os dados
  pessoais e as notas médicas e mantém só estatísticas anónimas. **Não se pode desfazer.**

## 4. Treinadores e grupos

- **Novo treinador:** nome, email e grupos. O painel mostra uma palavra-passe temporária **uma só vez**: entregue-a
  em pessoa, nunca por email. No primeiro acesso o treinador escolhe uma nova.
- **Repor palavra-passe** termina todas as sessões do treinador (app e painel) e gera uma temporária nova.
- **Desativar** corta o acesso. A sessão aberta acaba em, no máximo, 15 minutos.
- Grupos e idades: Iniciação 1 (6–8), Iniciação 2 (9–11), Formação (12–13), Formação Avançada (14–19).
  As idades não se podem sobrepor.

## 5. Horário dos treinos

O horário semanal de cada grupo. As sessões são geradas automaticamente com 14 dias de antecedência.
Nas férias, os treinadores cancelam as sessões uma a uma (na app ou no painel).

## 6. Importar

Assistente em 4 passos para ficheiros `.xlsx` ou `.csv`:

1. Escolher o ficheiro.
2. Confirmar as colunas.
3. **Pré-visualização:** cada linha aparece como **Novo**, **Atualizar** ou **Erro**. Nada é gravado neste passo.
4. Gravar. Basta um erro para nada ser gravado: corrija o ficheiro e volte a importar.

Antes da importação real, confirme no ficheiro: códigos postais no formato `xxxx-xxx` (use `3500-000` se não
souber), datas válidas e o grupo de cada atleta da escola.

## 7. Exportar e cópias

- **Exportar** cria um Excel com todos os atletas.
- **Cópias semanais:** as últimas 12, guardadas num espaço privado. Os links de transferência expiram.
- Os ficheiros têm dados pessoais de menores: guarde-os num local seguro (não no ambiente de trabalho nem em
  pens USB soltas) e apague-os quando já não precisar.

## 8. Registo de alterações

Tudo o que foi alterado, importado ou exportado, com a pessoa e a hora. Filtre por pessoa, ação e datas.

## 9. Mudanças de grupo (mudança de época)

Em setembro (ou na data de mudança de época do clube), o painel propõe a mudança de grupo de cada atleta pela
idade. Reveja a lista, ajuste as exceções e confirme.

## 10. Definições do clube

- Nome, cores, modo de grupos (**aberto**: todos os treinadores editam todos os atletas; **por grupo**: cada um
  edita os seus) e fórmula da alavanca (o clube usa **manual**).
- **Código da aplicação** e o respetivo **QR**: é o que os treinadores leem na primeira utilização da app.
- **Versão da app:** quando sai uma versão nova, os telemóveis Android mostram **Nova versão disponível**.

## 11. Proteção de dados (RGPD)

- Antes de registar um atleta, confirme que o clube tem o consentimento assinado. Nos menores de 18 anos, o
  consentimento é do encarregado de educação e deve dizer que **todos os treinadores** veem as notas médicas e os
  contactos de emergência.
- Pedidos de apagamento: use **Anonimizar…**.
- Um treinador que sai do clube: **Desativar** no mesmo dia.
- Telemóvel de um treinador perdido ou roubado: **Repor palavra-passe** para terminar as sessões.
