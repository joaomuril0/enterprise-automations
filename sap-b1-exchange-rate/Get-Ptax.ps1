param([datetime]$Date = (Get-Date))
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$d = $Date.ToString('MM-dd-yyyy', [Globalization.CultureInfo]::InvariantCulture)
$url = "https://olinda.bcb.gov.br/olinda/servico/PTAX/versao/v1/odata/CotacaoDolarDia(dataCotacao=@dataCotacao)?@dataCotacao='$d'&`$format=json"
$r = Invoke-RestMethod -Uri $url -TimeoutSec 30
$q = $r.value | Sort-Object dataHoraCotacao | Select-Object -Last 1
if (-not $q -or [decimal]$q.cotacaoVenda -le 0) { throw 'No valid quote for requested date.' }
[pscustomobject]@{ Date=$Date.ToString('yyyy-MM-dd'); Currency='USD'; SellRate=[decimal]$q.cotacaoVenda; PublishedAt=$q.dataHoraCotacao }
