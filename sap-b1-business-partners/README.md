# SAP Business One — Business partners

Objetivo: automatizar alterações em lote de parceiros de negócio, incluindo atribuições por filial e condições de pagamento.

Fluxo sugerido: importar lista autorizada → consultar cadastro atual → preparar plano de alterações → validar dependências e permissões → aprovar → aplicar via Service Layer → conferir retorno e registrar resultado.

O exemplo local `New-ChangePlan.ps1` apenas compara dados fictícios e gera um plano. Não altera nenhum cadastro. A implementação real deve respeitar vínculos com documentos existentes, tratar erros por parceiro e confirmar a semântica das propriedades na versão instalada do SAP.

Nunca envie uma lista real de clientes ao Git.
