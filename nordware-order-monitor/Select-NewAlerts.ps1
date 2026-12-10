# Demonstracao local; dados ficticios, nenhuma chamada externa.
$ErrorActionPreference = 'Stop'
$orders = @(
    [pscustomobject]@{ Number='DEMO-001'; Platform='Demo'; Status='Error'; Message='Example validation failure' }
    [pscustomobject]@{ Number='DEMO-002'; Platform='Demo'; Status='Integrated'; Message='' }
    [pscustomobject]@{ Number='DEMO-003'; Platform='Demo'; Status='Error'; Message='Example integration failure' }
)
$notified = @('Demo:DEMO-001')
$orders | Where-Object {
    $_.Status -eq 'Error' -and
    ('{0}:{1}' -f $_.Platform, $_.Number) -notin $notified
} | Select-Object Number, Platform, Status, Message
