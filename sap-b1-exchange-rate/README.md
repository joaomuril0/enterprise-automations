# SAP Business One — Exchange rate

Automação para consultar a taxa de venda USD/BRL do Banco Central do Brasil (PTAX) e atualizar o ERP via Service Layer.

Fluxo: consultar PTAX → validar data e valor → autenticar no ERP → atualizar taxa pela interface suportada → registrar execução.

O projeto original foi testado em homologação e produção. A versão de portfólio inclui somente a leitura da cotação pública; a escrita no ERP depende de versão, permissões, calendário e validação em homologação.

`Get-Ptax.ps1` consulta um dia específico e retorna a última cotação de venda disponível. Não escreve no SAP. Em feriados e fins de semana, aplique uma regra de negócio explícita, sem confundir data de publicação e data de aplicação.
