# Guia do treinador · Gestor de Atletas

Para os treinadores do Clube de Triatlo de Viseu: instalação, primeira utilização e dia a dia na aplicação
Android e no painel web.

## 0. Instalar e primeira utilização

Precisa do seu email, da palavra-passe temporária que o administrador lhe entregou em mão e de impressão digital
ou rosto registado no telemóvel. Se tem uma versão de teste instalada, desinstale-a primeiro (os dados estão no
servidor, não se perdem).

1. Abra no telemóvel o link da versão mais recente que o administrador lhe enviou (termina em `.apk`).
2. Toque em **Transferir**, depois em **Abrir**. Se o Android pedir, autorize a instalação desta origem e toque em **Instalar**.
3. Abra **Gestor de Atletas**, toque em **Ler código QR** e aponte a câmara ao QR que o administrador mostra
   (em alternativa, cole o código de texto que começa por `GA1.`).
4. Entre com o email e a palavra-passe temporária, escolha uma nova (pelo menos 10 caracteres) e confirme com a
   impressão digital ou o rosto.

Quando houver uma versão nova, a aplicação mostra **Nova versão disponível**: toque em **Descarregar** e instale por cima.

## 1. Abrir a aplicação

- A aplicação pede sempre a impressão digital ou o rosto ao abrir, e outra vez se ficar mais de 5 minutos em
  segundo plano. O código do telemóvel sozinho não a abre.
- Ao fim de 5 tentativas falhadas, volta a pedir email e palavra-passe.
- **"A sua sessão terminou. Entre de novo."** quer dizer que o administrador terminou a sua sessão. Entre outra vez.

## 2. Semana

É o ecrã inicial: o horário de treinos da semana, com **Hoje** primeiro.

- A faixa de dias tem um ponto nos dias com treino. As setas mudam de semana.
- Cada sessão mostra a hora, a modalidade (pela cor), o grupo e o local. **Agora** marca a sessão em curso;
  uma sessão cancelada aparece riscada, com o motivo.
- Os seus grupos aparecem primeiro. **Todos os grupos** mostra o resto.
- As horas são sempre as de Lisboa, mesmo que o telemóvel esteja noutro fuso horário.

## 3. Presenças

Toque numa sessão para marcar presenças.

| Botão | Significa |
|---|---|
| **P** | Presente |
| **F** | Falta |
| **J** | Falta justificada |
| **Pr** | Em prova |

- Depois de marcar, toque em **Guardar presenças**.
- **Todos presentes** marca o grupo inteiro; depois corrija só quem faltou.
- O resumo em cima ("4 presentes · 1 falta…") atualiza-se enquanto marca.
- **Sem rede na piscina:** as marcações ficam no telemóvel com **Por enviar (sem rede)** e são enviadas quando
  voltar a ter rede e abrir a aplicação ou a Semana. Guardar de novo a mesma sessão substitui a versão que estava à espera.
- **Cancelar sessão** (por exemplo, "piscina fechada") pede um motivo. **Treino extra** cria uma sessão fora do horário.
- Nas férias, cancele as sessões uma a uma (o horário é gerado com 14 dias de antecedência).

## 4. Atletas

- Lista de todo o clube, com pesquisa que ignora acentos ("joao" encontra "João") e filtros por grupo, sócios e estado.
- As etiquetas de alerta mostram licenças FTP e exames médicos expirados ou a expirar.
- **Novo atleta** propõe o grupo certo para a idade.

### A ficha do atleta

| Separador | O que tem |
|---|---|
| **Ficha** | Dados, encarregados de educação e telefone (toque para ligar). NIF, morada e emails só aparecem a quem o clube autoriza. |
| **Assiduidade** | Taxa de presença, totais e histórico. |
| **Biométricos** | Peso, altura, altura sentado, etc., com gráfico de evolução. Uma medição por dia, sem datas futuras. |
| **Cronometragem** | Tempos de provas, no formato m:ss,d (por exemplo 1:05,3). |
| **Testes** | Resultados de testes, com o **Recorde pessoal** e a comparação com o grupo. |

- **Notas médicas** e contactos de emergência estão visíveis a todos os treinadores, por segurança. **Cada vez que abre
  as notas médicas fica registado.** Abra-as só quando precisar.
- Se outra pessoa alterou a ficha enquanto a editava, aparece "Esta ficha foi alterada por outra pessoa. Recarregue."
  Recarregue e volte a fazer a alteração.
- **Relatório** cria um PDF com biométricos, melhores testes e assiduidade (época ou últimos 12 meses). Nunca inclui
  NIF, morada, emails, telefones nem notas médicas. Partilhe-o só com o atleta ou o encarregado de educação.

## 5. Testes em lote

No separador **Testes**: escolha o teste, o grupo e a data, e escreva um valor por atleta. Em branco = não fez.

- Formatos de tempo aceites: `1:05,3`, `65.3`, `1:02:03`. Um formato errado fica assinalado e **Guardar** fica desligado.
- Um valor melhor do que o anterior mostra **Recorde pessoal** antes de guardar.
- Sem rede, os valores ficam no ecrã para tentar de novo (não ficam em espera como as presenças).
- **Criar teste…** junta um teste novo ao catálogo do clube.

## 6. Alertas

Licenças e exames médicos dos seus grupos: primeiro os **Expirados**, depois os que expiram em 30 dias. Toque num
para abrir a ficha.

## 7. Exportar

Cria um ficheiro Excel e abre a partilha do telemóvel. Exporta os atletas que tem autorização para ver.
O ficheiro tem dados pessoais de menores: guarde-o em local seguro e apague-o quando já não precisar.
Exportações frequentes ou fora de horas são assinaladas ao administrador.

## 8. Painel web (computador)

Também pode entrar no painel com o mesmo email e palavra-passe, mais um código de 2 passos de uma aplicação
autenticadora (por exemplo, Google Authenticator). Lá vê **Atletas** (lista e ficha completa, incluindo corrigir
ou eliminar medições) e **Horário dos treinos**. As páginas de administração estão reservadas ao administrador.

## 9. Boas práticas de proteção de dados

- Não faça capturas de ecrã das fichas nem partilhe dados fora do clube, do atleta e do encarregado de educação.
- Não empreste o telemóvel desbloqueado com a aplicação aberta.
- Se perder o telemóvel, avise logo o administrador para terminar a sua sessão.
