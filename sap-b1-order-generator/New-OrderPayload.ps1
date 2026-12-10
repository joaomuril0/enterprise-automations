# Local example only. Does not send requests.
$payload = @{
    CardCode = 'DEMO-CUSTOMER'
    DocDate = (Get-Date).ToString('yyyy-MM-dd')
    DocDueDate = (Get-Date).AddDays(1).ToString('yyyy-MM-dd')
    DocumentLines = @(
        @{ ItemCode='DEMO-ITEM'; Quantity=1; UnitPrice=10; WarehouseCode='DEMO' }
    )
}
$payload | ConvertTo-Json -Depth 5
