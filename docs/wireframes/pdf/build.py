# Builds the client PDF of the wireframes: HTML (A4 landscape) rendered by Chromium.
import base64, json, os, html
from PIL import Image
D = os.path.dirname(os.path.abspath(__file__))
def b64(p): return 'data:image/png;base64,' + base64.b64encode(open(p, 'rb').read()).decode()
LOGO_I, LOGO_T, LOGO_F = (b64(f'{D}/assets/{n}.png') for n in ('infantes', 'triatlo', 'fortes'))

WEB = [
 ('web-login', 'Entrada no painel', 'O administrador entra com email e palavra-passe.',
  ['Acesso só para quem o administrador criou: não há registo livre.', 'Não é enviado nenhum email pelo sistema.'], []),
 ('web-login-totp', 'Verificação em dois passos', 'Depois da palavra-passe, o administrador escreve o código de 6 dígitos da aplicação autenticadora do telemóvel (Google Authenticator, Microsoft Authenticator…).',
  ['Protege os dados de menores: sem o telemóvel do administrador, ninguém entra no painel.', 'Na primeira entrada aparece um código QR para configurar a aplicação.'], []),
 ('web-dashboard', 'Painel inicial', 'Resumo do clube: atletas por grupo, número de sócios, última exportação e cópia semanal.',
  ['Alertas de licença FTP e exame médico: expirados ou a expirar nos próximos 30 dias.', 'Cada alerta abre a ficha do atleta.'], []),
 ('web-atletas', 'Lista de atletas', 'Todos os atletas e sócios, com pesquisa e filtros por grupo, sócio/escola e estado.',
  ['Sócios adultos e atletas da escola convivem na mesma lista.', 'Filtro "só com alertas" para tratar licenças e exames.'], ['Ações em lote (mudar de grupo, desativar): úteis para o clube?']),
 ('web-atleta-t1', 'Ficha do atleta · Dados pessoais', 'Dados de identificação, contactos (atleta e/ou encarregado de educação), licença FTP, exame médico, consentimentos e contacto de emergência.',
  ['As notas médicas ficam protegidas: cada consulta fica registada.'], []),
 ('web-atleta-t2', 'Ficha do atleta · Assiduidade', 'Resumo de presenças por período e lista dos treinos: presente, falta, falta justificada ou em prova.', [], []),
 ('web-atleta-t3', 'Ficha do atleta · Dados biométricos', 'Histórico de medições (peso, altura, altura sentado a 90º, comprimento da perna) e índices calculados automaticamente.',
  ['IMC com categoria da OMS para 5–19 anos; índice córmico, esquélico e Alavanca.', 'Estimativa do pico de crescimento (PHV), com margem de ±0,5 anos.'], ['Qual a fórmula da Alavanca que o clube usa? (por agora: índice esquélico)']),
 ('web-atleta-t4', 'Ficha do atleta · Cronometragem', 'Resultados em prova com os parciais (natação, T1, ciclismo, T2, corrida) e classificações.',
  [], ['"Cronometragem" são os resultados das provas, ou tempos medidos nos treinos?']),
 ('web-atleta-t5', 'Ficha do atleta · Testes', 'Melhores marcas e evolução nos testes do clube (natação, corrida, CMJ, SJ, assimetria) e avaliações de 1 a 5 por segmento.', [], []),
 ('web-atleta-t6', 'Ficha do atleta · Histórico', 'Quem alterou o quê e quando, nesta ficha.', [], []),
 ('web-horario', 'Horário dos treinos', 'O horário semanal de cada grupo, tal como na carta do clube: dia, hora, segmento e local.',
  ['Os treinos de cada semana são criados automaticamente, com duas semanas de antecedência.', 'Cancelar um treino (piscina fechada, prova) ou acrescentar um treino extra.', 'Mudar o horário a meio da época não apaga os treinos passados.'],
  ['Férias (Natal, Páscoa): marcar um período "sem treinos", ou cancelar treino a treino?']),
 ('web-treinadores', 'Treinadores e grupos', 'O administrador cria as contas dos treinadores com uma palavra-passe temporária, que entrega em mão.',
  ['Grupos de treino e as respetivas idades.', 'Mostra o modo de desbloqueio (impressão digital / Face ID) e a versão da aplicação de cada treinador.'], ['Confirmar idades da Iniciação 2 (por agora 9–11 anos).']),
 ('web-importar-1-ficheiro', 'Importar · 1. Ficheiro', 'Carregar o ficheiro Excel do clube (lista de sócios, resultados, presenças, testes ou medições).', [], []),
 ('web-importar-2-colunas', 'Importar · 2. Colunas', 'O sistema reconhece as colunas do ficheiro do clube (por exemplo "Telemóvel", "CTT_Concelho") e pede ajuda só nas que não reconhece.', [], []),
 ('web-importar-3-previsao', 'Importar · 3. Pré-visualização', 'Antes de gravar, cada linha aparece como Novo, Atualizar ou Erro, com o motivo. Nada é gravado até o administrador confirmar.',
  ['Datas em formato português, nomes com ou sem acentos.', 'O grupo é atribuído pela idade quando não vem no ficheiro.'],
  ['Com erros, gravar tudo ou nada (proposta atual) ou permitir gravar só as linhas sem erro?']),
 ('web-importar-4-concluido', 'Importar · 4. Concluído', 'Resultado da importação e histórico das importações anteriores.', [], []),
 ('web-exportar', 'Exportar e cópias', 'Exportação para Excel a qualquer momento, no mesmo formato da importação.',
  ['Cópia automática semanal (domingo à noite); ficam guardadas as últimas 12.', 'Os dados são sempre do clube: podem sair em Excel quando quiserem.'], []),
 ('web-registo', 'Registo de alterações', 'Todas as criações, alterações, importações e exportações, com autor e data. Inclui as consultas às notas médicas.', [], []),
 ('web-definicoes', 'Definições do clube', 'Nome e cor do clube, modo de grupos, grupo por defeito, fórmula da Alavanca, época e regras de idade, código de configuração da aplicação.',
  ['Modo de grupos "aberto": os 3 treinadores podem criar e alterar tudo, como pedido.'], ['Cor oficial: verde do logótipo (#98c43b)?']),
 ('web-mudancas-grupo', 'Mudanças de grupo (desligado)', 'No modo aberto, escolhido pelo Triatlo Viseu, a mudança automática de grupos no início da época está desligada.',
  ['Continua disponível para outros clubes que trabalhem por grupos.'], []),
 ('web-mudancas-grupo-bygroup', 'Mudanças de grupo (só para referência)', 'Como funcionaria no modo "por grupo": proposta de mudanças pela idade, com exceções justificadas.', [], []),
]
APP = [
 ('app-setup', 'Configuração inicial', 'Na primeira utilização, o treinador introduz o código do clube ou lê o código QR mostrado no painel.', [], []),
 ('app-login', 'Entrada', 'Email e palavra-passe dados pelo administrador.', [], []),
 ('app-mudar-password', 'Nova palavra-passe', 'Na primeira entrada o treinador escolhe a sua palavra-passe e ativa o desbloqueio por impressão digital ou Face ID.', [], []),
 ('app-bloqueio', 'Bloqueio', 'A aplicação bloqueia ao fim de 5 minutos sem uso e desbloqueia com impressão digital ou Face ID.', ['Protege os dados dos atletas se o telemóvel ficar esquecido.'], []),
 ('app-semana', 'Semana (ecrã inicial)', 'Ao abrir a aplicação, o treinador vê os treinos da semana a partir do horário do clube, com os de hoje no topo.',
  ['Um toque no treino abre as presenças, já com o grupo certo.', 'Treinos cancelados aparecem riscados, com o motivo.'], []),
 ('app-atletas', 'Atletas', 'Lista com pesquisa e filtro por grupo; o sinal ⚠ indica licença ou exame médico a expirar.', [], []),
 ('app-atleta-a1', 'Ficha · Assiduidade', 'A ficha segue o rascunho do clube, com os separadores Assiduidade, Dados biométricos, Cronometragem e Testes. Os contactos ficam em "Ficha e contactos", no topo.', ['Toque no número para ligar ao encarregado de educação.'], []),
 ('app-atleta-a2', 'Ficha · Dados biométricos', 'Medidas, índices calculados e gráficos de evolução. Nova medição diretamente no telemóvel.', ['IMC com categoria da OMS; estimativa do pico de crescimento (PHV).'], ['Fórmula da Alavanca a confirmar.']),
 ('app-atleta-a3', 'Ficha · Cronometragem', 'Resultados em prova, com parciais.', ['A introdução de novos resultados de provas está prevista para a fase 2.'], ['Resultados de provas, ou tempos de treino?']),
 ('app-atleta-a4', 'Ficha · Testes', 'Melhores marcas, gráficos de evolução e avaliações de 1 a 5.', [], []),
 ('app-testes-lote', 'Registo de testes em grupo', 'Escolher o teste e o grupo, e escrever os tempos ou marcas de todos os atletas de seguida.', ['Assinala novos recordes pessoais e valores com formato errado.'], []),
 ('app-presencas', 'Presenças do treino', 'O treino vem do horário: o treinador só marca cada atleta como Presente, Falta, Justificada ou Prova.', ['"Todos presentes" num toque, depois corrigir as exceções.', 'Um treino extra, fora do horário, também se pode criar aqui.'], []),
 ('app-alertas', 'Alertas', 'Licenças FTP e exames médicos expirados ou a expirar nos próximos 30 dias.', [], ['Notificações no telemóvel (push): são precisas?']),
 ('app-relatorio', 'Relatório do atleta', 'Relatório em PDF para partilhar com o atleta ou a família: medições, testes e assiduidade.', ['Não inclui NIF, morada, emails nem notas médicas.'], ['Este relatório é útil para o clube?']),
 ('app-exportar', 'Exportar e conta', 'Exportar para Excel a partir do telemóvel; dados da conta e terminar sessão.', [], []),
]

def bullets(xs, cls=''):
    return ''.join(f'<li class="{cls}">{html.escape(x)}</li>' for x in xs)

def notes(desc, pts, qs):
    h = f'<p class="desc">{html.escape(desc)}</p>'
    if pts: h += f'<ul class="pts">{bullets(pts)}</ul>'
    if qs: h += f'<div class="q"><b>Para decidir</b><ul>{bullets(qs)}</ul></div>'
    return h

page_no = [0]
def footer():
    page_no[0] += 1
    return f'<footer><img src="{LOGO_T}" class="ft"><span>Gestor de Atletas · Wireframes para revisão · dezembro 2026</span><span class="pg">{page_no[0]}</span></footer>'

pages = []
# cover
page_no[0] += 1
pages.append(f'''<section class="page cover">
  <div class="logos"><img src="{LOGO_I}" class="li"><img src="{LOGO_T}" class="lt"></div>
  <div class="ctitle"><div class="kicker">Associação Os Infantes de Viseu · Triatlo Viseu</div>
  <h1>Gestor de Atletas</h1><p class="sub">Esboços do painel de gestão e da aplicação para iPhone e Android</p>
  <p class="meta">Versão para revisão · 11 de dezembro de 2026</p></div>
  <div class="cfoot"><p>Estes esboços (wireframes) mostram <b>o conteúdo e o percurso</b> de cada ecrã, não o aspeto final: cores, letra e imagens serão trabalhados depois. Todos os nomes e números são fictícios.</p><img src="{LOGO_F}" class="lf"></div>
</section>''')
# index + review points
web_list = ''.join(f'<li>{html.escape(t)}</li>' for _, t, *_ in WEB)
app_list = ''.join(f'<li>{html.escape(t)}</li>' for _, t, *_ in APP)
pages.append(f'''<section class="page"><header><span class="sec">Introdução</span><h2>O que está neste documento</h2></header>
<div class="idx"><div><h3>1 · Painel de gestão (computador)</h3><p class="small">Para o administrador: atletas, treinadores, importação e exportação, definições.</p><ol>{web_list}</ol></div>
<div><h3>2 · Aplicação (iPhone e Android)</h3><p class="small">Para os treinadores, no treino: fichas, presenças, testes, medições.</p><ol>{app_list}</ol>
<div class="q big"><b>Pontos para o clube decidir</b><ol>
<li>Idades da <b>Iniciação 2</b>: 9 a 11 anos?</li>
<li>Fórmula da <b>Alavanca</b>: índice esquélico, perna/altura, ou valor escrito à mão?</li>
<li><b>Cronometragem</b>: resultados de provas, ou tempos de treino?</li>
<li>Importação com erros: <b>tudo ou nada</b>, ou gravar só as linhas certas?</li>
<li>O <b>relatório PDF</b> do atleta e as <b>notificações no telemóvel</b> são úteis?</li>
<li><b>Cor oficial</b> da aplicação: o verde do logótipo?</li>
<li><b>Férias</b>: período sem treinos no horário, ou cancelar treino a treino?</li></ol></div></div></div>
{footer()}</section>''')

def divider(n, title, sub):
    return f'<section class="page divider"><div><div class="num">{n}</div><h2>{title}</h2><p>{sub}</p></div><img src="{LOGO_T}" class="dl">{footer()}</section>'

pages.append(divider('1', 'Painel de gestão', 'No computador, para o administrador do clube. Acesso protegido com verificação em dois passos.'))
for key, title, desc, pts, qs in WEB:
    img = b64(f'{D}/trim/{key}.png'); w, h = Image.open(f'{D}/trim/{key}.png').size
    pages.append(f'''<section class="page"><header><span class="sec">Painel de gestão</span><h2>{html.escape(title)}</h2></header>
<div class="web"><div class="shot"><img src="{img}"></div><aside>{notes(desc, pts, qs)}</aside></div>{footer()}</section>''')

pages.append(divider('2', 'Aplicação para treinadores', 'iPhone e Android, a mesma aplicação. Pensada para usar no treino, com uma mão.'))
for key, title, desc, pts, qs in APP:
    p = f'{D}/trim/{key}.png'; im = Image.open(p)
    if im.height > 1700:   # very tall: show in two halves side by side
        cut = im.height // 2 + 40
        a, b = f'{D}/trim/{key}-1.png', f'{D}/trim/{key}-2.png'
        im.crop((0, 0, im.width, cut)).save(a); im.crop((0, cut - 80, im.width, im.height)).save(b)
        shots = f'<img src="{b64(a)}" class="ph"><img src="{b64(b)}" class="ph">'
    else:
        shots = f'<img src="{b64(p)}" class="ph">'
    pages.append(f'''<section class="page"><header><span class="sec">Aplicação</span><h2>{html.escape(title)}</h2></header>
<div class="app"><div class="phones">{shots}</div><aside>{notes(desc, pts, qs)}</aside></div>{footer()}</section>''')

css = open(f'{D}/print.css').read()
open(f'{D}/wireframes.html', 'w').write(f'<!DOCTYPE html><html lang="pt-PT"><head><meta charset="utf-8"><title>Gestor de Atletas · Wireframes</title><style>{css}</style></head><body>{"".join(pages)}</body></html>')
print('pages', page_no[0])
