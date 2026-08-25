# Prepare deploy script (PowerShell)
# WARNING: This script is a helper. It DOES NOT run commits/pushes/deploy by default.
# Uncomment the final git/push/deploy lines only after manual review. Do NOT run this on production.

param(
    [string]$BranchName = "feature/continuacao-tarefas-4-13",
    [string]$BackupDir = "C:\\Projetos\\ERP\\backups",
    [string]$DbDumpFile = "C:\\Projetos\\ERP\\backups\\db-backup-$(Get-Date -Format 'yyyyMMdd_HHmmss').sql"
)

Write-Host "=== PREPARE DEPLOY SCRIPT ==="
Write-Host "Branch: $BranchName"
Write-Host "Backup dir: $BackupDir"
Write-Host "DB dump file: $DbDumpFile"

# 1) Show git status
Write-Host "\n> 1) Git status"
git --no-pager status --short

# 2) Create local backup folder if needed
if (-not (Test-Path -Path $BackupDir)) {
    Write-Host "Creating backup directory: $BackupDir"
    New-Item -Path $BackupDir -ItemType Directory | Out-Null
}

# 3) Local DB backup (placeholder)
Write-Host "\n> 2) Local DB backup (CUSTOMIZE BEFORE RUNNING)"
Write-Host "Review and adjust the DB backup command below for your local environment."
Write-Host "If using PostgreSQL with pg_dump, uncomment the pg_dump line and configure connection details."

# Example (commented):
# & "C:\Program Files\PostgreSQL\14\bin\pg_dump.exe" -h localhost -p 5432 -U postgres -F p -f "$DbDumpFile" my_database

# Fallback: copy demo/h2/sql files or local dev db file (if present)
if (Test-Path -Path ".\.tmp-db") {
    Copy-Item -Path ".\.tmp-db" -Destination "$BackupDir\tmp-db-backup-$(Get-Date -Format 'yyyyMMdd_HHmmss')" -Force
    Write-Host "Copied local .tmp-db to backups folder"
}

# 4) Create branch locally (dry-run). This will only create branch name string; uncomment actual git checkout to execute.
Write-Host "\n> 3) Create branch locally (dry-run)"
Write-Host "Suggested command: git checkout -b $BranchName"
# Run if you want to create it now (uncomment):
# git checkout -b $BranchName

# 5) Run pre-commit checks (builds/tests/lint)
Write-Host "\n> 4) Run backend tests"
Push-Location "BackEnd"
Write-Host "Running: .\mvnw.cmd test -DskipTests=false"
# Uncomment to run tests
# .\mvnw.cmd test
Pop-Location

Write-Host "\n> 5) Run frontend tests"
Push-Location "FrontEnd"
Write-Host "Running: flutter test --reporter compact"
# Uncomment to run frontend tests
# flutter test --reporter compact
Pop-Location

# 6) Add files to commit (DRY)
Write-Host "\n> 6) Git add (dry-run). Review files below before actual staging"
git --no-pager status --short
Write-Host "If you want to stage all changes: git add -A"
# git add -A

# 7) Suggested commit message (contains Co-authored-by trailer)
$commitMsg = @"
Continuacao: Tarefas 4..13 — ajustes locais e melhorias

- Corrige reset da Entrada de Mercadoria
- Preserva mapping contábil e ajusta caixa para saldo físico
- Permite multiplos custos TSO na mesma categoria
- UI: formas de pagamento por contexto

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>
"@

Write-Host "\n> 7) Suggested commit message:\n$commitMsg"
Write-Host "To commit locally: git commit -m `"<message>`" (ensure author/trailer included)"

# 8) Run migrations locally (DRY). Customize command according to your DB and migration tool.
Write-Host "\n> 8) Migrations (DO NOT RUN IN PRODUCTION). Review and run locally only."
Write-Host "Example (Postgres + psql): psql -h <host> -U <user> -d <db> -f BackEnd/scripts/migrations/V20260821__caixa_saldo_fisico_esperado.sql"

# 9) Deploy step (DRY). Read README.md and customize. Below are placeholders only.
Write-Host "\n> 9) Deploy (PLACEHOLDERS; DO NOT RUN UNTIL REVIEWED)"
Write-Host "Follow project README for exact deploy commands. Example placeholders:"
Write-Host "- Backend: ./mvnw.cmd -Pprod package && docker-compose up -d api"
Write-Host "- Frontend: flutter build web && rsync -av build/web/ user@server:/var/www/app"

# 10) Final note
Write-Host "\nScript prepared. NOTHING was committed/pushed/deployed by this run."
Write-Host "To actually commit/push/deploy: review the commands above, uncomment the ones you trust, then run this script locally."

Write-Host "\n=== END ==="
