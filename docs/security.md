# Segurança operacional

- Use uma conta de serviço com permissões mínimas e TLS com validação de certificados.
- Nunca registre tokens ou senhas em logs. Mantenha segredos fora do Git; DPAPI no Windows vincula a proteção à máquina e ao usuário.
- Configure a tarefa com a mesma identidade que protege as credenciais e impeça instâncias simultâneas.
- Sessões OAuth podem expirar mesmo com refresh periódico. Monitore falhas de autenticação e planeje reautenticação autorizada.
- Teste alterações de ERP em homologação, com aprovação, backup e trilha de auditoria.
- Não escreva diretamente em tabelas do SAP. Utilize interfaces suportadas.
- Revise mensagens de erro antes de encaminhá-las por e-mail; elas podem conter dados sensíveis.
