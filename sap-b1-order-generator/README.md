# SAP Business One — Order generator

Objetivo: preparar pedidos de venda de teste para integração pela Service Layer.

O exemplo gera um payload JSON fictício localmente, sem autenticar nem gravar documentos. Em homologação, valide cliente, item, filial, depósito, preço, vendedor, uso fiscal, datas e estoque. Confirme os nomes de propriedades na metadata da Service Layer. Antes de qualquer POST, implemente aprovação e controle de idempotência para evitar pedidos duplicados.

```powershell
.\New-OrderPayload.ps1
```
