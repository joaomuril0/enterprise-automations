# E-commerce integration monitor

## Problema
A consulta manual ao painel pode atrasar a identificação de pedidos com falha na integração com o ERP.

## Arquitetura
Agendador (5 min) → autenticação OAuth → API de status → lista de pedidos com erro → último log → deduplicação → alerta por e-mail.

A solução original foi testada com consulta autenticada, renovação de token, execução no servidor e envio de um erro histórico. Operação contínua e primeira ocorrência real ainda precisam de validação. O endpoint de último erro pode retornar eventos antigos, portanto o status atual deve ser verificado primeiro.

## Exemplo
`Select-NewAlerts.ps1` demonstra a seleção de novos pedidos em erro usando dados sintéticos. Não acessa a rede nem envia e-mail.

```powershell
.\Select-NewAlerts.ps1
```

Para implantação, implemente um adaptador autorizado para a API, paginação completa, controle persistente por plataforma e pedido, SMTP autorizado, retry e logs sanitizados. Só atualize o estado após envio bem-sucedido. Não descarte IDs antigos se a listagem falhar.
