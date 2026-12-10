$current = @(
    [pscustomobject]@{ CardCode='DEMO-001'; Branch='A' }
    [pscustomobject]@{ CardCode='DEMO-002'; Branch='B' }
)
$target = 'B'
$current | ForEach-Object {
    [pscustomobject]@{ CardCode=$_.CardCode; CurrentBranch=$_.Branch; TargetBranch=$target; RequiresChange=($_.Branch -ne $target) }
}
