param(
    [string[]]$SourceDirs = @(
        ".\books",
        ".\characters",
        ".\weapons",
        ".\artifacts",
        ".\creatures",
        ".\misc"
    ),
    [string]$OutputDir = ".\output"
)

$ErrorActionPreference = "Stop"
if (-not (Get-Command pandoc -ErrorAction SilentlyContinue)) {
    throw "未找到 pandoc，请先安装并加入 PATH"
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

foreach ($dir in $SourceDirs) {
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        Write-Warning "目录不存在，跳过: $dir"
        continue
    }

    $bookName = Split-Path $dir -Leaf
    $outputFile = Join-Path $OutputDir ($bookName + ".epub")

    # 按数字比较版本，避免 1.10 排在 1.2 前面。
    $mdFiles = @(Get-ChildItem -LiteralPath $dir -Filter *.md -File |
        Sort-Object {
            if ($_.Name -match '^(\d+\.\d+)-') { [version]$Matches[1] }
            else { [version]'0.0' }
        }, Name)

    if ($mdFiles.Count -eq 0) {
        Write-Warning "没有 md 文件: $dir"
        continue
    }

    $arguments = @(
        "--from=markdown", "--toc", "--embed-resources",
        "--resource-path=$dir", "--metadata=title=$bookName",
        "--metadata=lang=zh-CN", "-o", $outputFile
    )
    $coverPath = Join-Path $dir "images/cover.png"
    if (Test-Path -LiteralPath $coverPath) {
        $arguments += "--epub-cover-image=$coverPath"
    }

    # 合并成临时输入，避免文件路径总长度超过 Windows 命令行限制。
    $tempFile = [IO.Path]::GetTempFileName()
    try {
        $mdFiles | ForEach-Object {
            [IO.File]::ReadAllText($_.FullName)
            ""
        } | Set-Content -LiteralPath $tempFile -Encoding UTF8
        & pandoc $tempFile @arguments
        if ($LASTEXITCODE -ne 0) { throw "生成失败: $bookName" }
        Write-Host "生成成功: $outputFile" -ForegroundColor Green
    } finally {
        Remove-Item -LiteralPath $tempFile -Force
    }
}
