# E-commerce integration monitor — V3.1

Monitoramento proativo de falhas na integração de pedidos entre e-commerce e ERP. Exemplo de portfólio em PowerShell 5.1, inspirado em um projeto corporativo com Nordware e SAP Business One.

## Evolução da solução

| Versão | Funcionalidade |
| --- | --- |
| V1 | Alertas de quantidade de erros por e-mail |
| V2 | Identificação por pedido, canal, etapa e mensagem de erro |
| V3 | Consulta direta da listagem de pedidos, eliminando o contador do dashboard; aviso de regularização |
| V3.1 | Confirmação individual da integração pela mesma API de listagem, usando o número do pedido e seu status atual |

## Arquitetura

```mermaid
flowchart TD
    A[Windows Task Scheduler - 5 min] --> B[OAuth token refresh]
    B --> C[Order list - Error filter]
    C --> D[Compare persisted state]
    D --> E[New errors - retrieve latest error]
    D --> F[Missing orders - query by order number]
    F --> G{Integration confirmed?}
    G -->|Yes| H[Recovery notification]
    G -->|No or unknown| I[Keep pending in state]
    E --> J[SMTP notification]
    H --> J
    J --> K[Persist state after successful send]
    I --> K
```

A quantidade de erros vem exclusivamente da lista paginada de pedidos. O dashboard não é consultado. Um pedido que desaparece da lista só é considerado regularizado quando sua identidade e o status `integrated` são confirmados. Erros históricos não determinam o status atual. Falhas na listagem preservam o estado; falhas na confirmação individual mantêm o pedido pendente.

## Demonstração local

No Windows PowerShell 5.1:

```powershell
.\Monitor.ps1 -Demo
```

O modo de demonstração usa dados sintéticos, sem rede, credenciais, envio de e-mail ou gravação de estado. Inclui verificações de novo erro, pedido persistente, pedido regularizado, falha de confirmação e deduplicação em nova rodada.

| Resultado esperado | Valor fictício |
| --- | --- |
| Erros atuais | 2 |
| Novo erro | DEMO-004 |
| Regularizado | DEMO-001 |
| Aguardando confirmação | DEMO-003 |
| Alertas repetidos | 0 |

O antigo `Select-NewAlerts.ps1` também executa essa demonstração.

## Adaptador de API (exemplo configurável)

`Monitor.ps1` contém um exemplo de execução real com autenticação OAuth, paginação, consulta individual, armazenamento local de estado e SMTP. Os endereços e rotas em `config.example.json` são fictícios, não endpoints de produção.

1. Copie `config.example.json` para `config.json` e informe somente endpoints autorizados, identificador de cliente, plataforma e servidor SMTP.
2. Confirme o contrato da API: listagem retorna `Total`, `PerPage`, `CurrentPage`, `Items`; pedido inclui `Number`, `EcommerceName`, `StatusBahnReference` e, opcionalmente, canal, filial e datas.
3. A listagem utiliza filtro de erro, período de três meses e paginação. A confirmação individual utiliza `orderNumber` sem filtro de status. O adaptador do último erro é opcional para complementar o alerta.
4. Crie o diretório local `runtime` e configure as credenciais com o mesmo usuário Windows que executará a tarefa:

```powershell
New-Item -ItemType Directory -Path .\runtime -Force | Out-Null
$token = Read-Host "Refresh token autorizado" -AsSecureString
$token | ConvertFrom-SecureString | Set-Content .\runtime\refresh_token.enc
Get-Credential | Export-Clixml .\runtime\email.xml
notepad .\runtime\recipients.txt
```

Informe um destinatário autorizado por linha. O token e a credencial são protegidos pelo DPAPI do Windows. Use somente escopos concedidos pelo provedor; a sessão offline, quando permitida, possui suas próprias regras de expiração e revogação. Não armazene a senha do sistema de integração. As mensagens originais dos erros podem conter informações sensíveis e ficam desativadas por padrão (`IncludeRawError`).

5. Valide em homologação e execute:

```powershell
.\Monitor.ps1 -ConfigPath .\config.json
```

6. Agende a execução a cada cinco minutos no Windows Task Scheduler com a mesma identidade Windows, sem instâncias concorrentes. Preserve os arquivos de estado e não execute manualmente enquanto a tarefa estiver ativa.

## Segurança e limitações

- Os exemplos são reconstruídos para portfólio, não uma distribuição do script corporativo. Não contêm credenciais, endereços internos, pedidos reais ou e-mails reais.
- No ambiente original foram validados renovação de autenticação, envio de erro histórico e confirmação de regularização com e-mail. A autenticação offline teve validade inicial anunciada de 30 dias; validade permanente não foi demonstrada.
- O exemplo publicado não foi executado contra uma API real nem em um ambiente PowerShell nesta revisão. Valide os testes e adapte o contrato antes de implantação.
- O envio utiliza o cmdlet legado Send-MailMessage por compatibilidade demonstrativa com PowerShell 5.1. Prefira uma biblioteca ou API de e-mail mantida em produção.
- A persistência após envio reduz duplicidade, mas não garante entrega exatamente uma vez se ocorrer falha entre SMTP e gravação de estado.
- Alertas de indisponibilidade e restabelecimento do próprio monitoramento são melhorias futuras, não funcionalidades implementadas nesta versão.

Veja também [segurança operacional](../docs/security.md).
