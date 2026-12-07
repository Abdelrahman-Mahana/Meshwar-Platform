<#
.SYNOPSIS
    Configures Cloud Firestore Point-in-Time Recovery (PITR), daily managed backup
    schedules, and optional daily Cloud Storage (GCS) export automation for MASHWAR.

.DESCRIPTION
    Remediation script for QA-REG-05 / QA-INT-11 (Disaster Recovery & Data Durability):
    1. Enables Point-in-Time Recovery (PITR) on the Firestore database using
       `gcloud firestore databases update --enable-pitr`, providing 7-day per-minute
       version history for accidental deletion or corruption recovery.
    2. Creates a daily managed Firestore backup schedule (default 14-day retention)
       using `gcloud firestore backups schedules create --recurrence=daily`.
       Checks existing schedules first for idempotency.
    3. Optionally provisions a dedicated GCS bucket (`gs://<ExportBucket>`) with
       uniform bucket-level access and triggers/schedules a daily GCS export via
       `gcloud firestore export` + Cloud Scheduler (when `-ConfigureGcsExport` is set).

    Restore Runbook Reference:
      - From managed backup:
          gcloud firestore databases restore --source-backup=<BACKUP_NAME> `
            --destination-database=<TARGET_DB_ID> --project=<PROJECT_ID>
      - From GCS export:
          gcloud firestore import gs://<ExportBucket>/<EXPORT_PREFIX> `
            --database=<DATABASE_ID> --project=<PROJECT_ID>

.PARAMETER ProjectId
    GCP / Firebase project ID. Defaults to 'mashwar-qatar-2026-ec99d'.

.PARAMETER DatabaseId
    Cloud Firestore database ID. Defaults to '(default)'.

.PARAMETER Retention
    Retention duration for daily managed Firestore backups (e.g. '7d', '14d', '14w').
    Defaults to '14d'.

.PARAMETER Region
    GCP region for GCS export bucket and Cloud Scheduler job. Defaults to 'europe-west1'.

.PARAMETER ExportBucket
    GCS bucket name for scheduled Firestore exports.
    Defaults to '<ProjectId>-firestore-backups'.

.PARAMETER ConfigureGcsExport
    When specified, also creates the GCS export bucket (if missing), grants
    Cloud Firestore export IAM permissions, and creates a daily Cloud Scheduler job
    to export Firestore to GCS.

.PARAMETER SchedulerServiceAccount
    Service account email used by Cloud Scheduler to invoke the Firestore export API
    when `-ConfigureGcsExport` is enabled.

.PARAMETER DryRun
    Prints the exact `gcloud` commands that would be executed without mutating GCP.

.EXAMPLE
    .\scripts\firestore_backup_setup.ps1 -DryRun

.EXAMPLE
    .\scripts\firestore_backup_setup.ps1 -ProjectId mashwar-qatar-2026-ec99d -Retention 14d

.EXAMPLE
    .\scripts\firestore_backup_setup.ps1 -ConfigureGcsExport `
      -SchedulerServiceAccount "firestore-backup@mashwar-qatar-2026-ec99d.iam.gserviceaccount.com"
#>
[CmdletBinding()]
param(
    [string]$ProjectId = "mashwar-qatar-2026-ec99d",
    [string]$DatabaseId = "(default)",
    [string]$Retention = "14d",
    [string]$Region = "europe-west1",
    [string]$ExportBucket = "",
    [switch]$ConfigureGcsExport,
    [string]$SchedulerServiceAccount = "",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($ExportBucket)) {
    $ExportBucket = "$ProjectId-firestore-backups"
}

function Invoke-GcloudCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $display = "gcloud " + ($Arguments -join " ")
    if ($DryRun) {
        Write-Host "[DRY-RUN] $display" -ForegroundColor Cyan
        return ""
    }

    Write-Host "[RUN] $display" -ForegroundColor Green
    $output = & gcloud @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        $joined = ($output | Out-String).Trim()
        throw "Command failed (exit $LASTEXITCODE): $display`n$joined"
    }
    return ($output | Out-String).Trim()
}

Write-Host "=== MASHWAR Firestore PITR & Backup Setup (QA-REG-05 / QA-INT-11) ===" -ForegroundColor Yellow
Write-Host "ProjectId   : $ProjectId"
Write-Host "DatabaseId  : $DatabaseId"
Write-Host "Retention   : $Retention"
Write-Host "Region      : $Region"
Write-Host "ExportBucket: gs://$ExportBucket"
Write-Host "DryRun      : $DryRun"
Write-Host ""

if (-not $DryRun) {
    $gcloudCmd = Get-Command gcloud -ErrorAction SilentlyContinue
    if ($null -eq $gcloudCmd) {
        throw "Google Cloud CLI ('gcloud') is not installed or not in PATH. Install from https://cloud.google.com/sdk/docs/install"
    }

    $activeAccount = Invoke-GcloudCommand -Arguments @(
        "auth", "list",
        "--filter=status:ACTIVE",
        "--format=value(account)"
    )
    if ([string]::IsNullOrWhiteSpace($activeAccount)) {
        throw "No active gcloud account found. Run 'gcloud auth login' before executing this script."
    }
    Write-Host "Authenticated gcloud account: $activeAccount" -ForegroundColor DarkGray
}

# ------------------------------------------------------------------------------
# Step 1: Enable Point-in-Time Recovery (PITR) on Cloud Firestore
# ------------------------------------------------------------------------------
Write-Host "`n[1/3] Enabling Firestore Point-in-Time Recovery (PITR)..." -ForegroundColor Yellow
$pitrArgs = @(
    "firestore", "databases", "update",
    "--database=$DatabaseId",
    "--enable-pitr",
    "--project=$ProjectId"
)
Invoke-GcloudCommand -Arguments $pitrArgs | Out-Null

# ------------------------------------------------------------------------------
# Step 2: Create Daily Managed Firestore Backup Schedule (Idempotent)
# ------------------------------------------------------------------------------
Write-Host "`n[2/3] Ensuring daily managed Firestore backup schedule (retention=$Retention)..." -ForegroundColor Yellow
$hasDailySchedule = $false
if (-not $DryRun) {
    $existingSchedules = Invoke-GcloudCommand -Arguments @(
        "firestore", "backups", "schedules", "list",
        "--database=$DatabaseId",
        "--project=$ProjectId",
        "--format=value(dailyRecurrence)"
    )
    if (-not [string]::IsNullOrWhiteSpace($existingSchedules)) {
        $hasDailySchedule = $true
        Write-Host "Daily Firestore backup schedule already exists; skipping creation." -ForegroundColor DarkGray
    }
}

if (-not $hasDailySchedule) {
    $scheduleArgs = @(
        "firestore", "backups", "schedules", "create",
        "--database=$DatabaseId",
        "--recurrence=daily",
        "--retention=$Retention",
        "--project=$ProjectId"
    )
    Invoke-GcloudCommand -Arguments $scheduleArgs | Out-Null
}

# ------------------------------------------------------------------------------
# Step 3: Optional Daily Scheduled GCS Export via Cloud Scheduler
# ------------------------------------------------------------------------------
Write-Host "`n[3/3] Daily GCS export configuration..." -ForegroundColor Yellow
if ($ConfigureGcsExport) {
    if (-not $DryRun -and [string]::IsNullOrWhiteSpace($SchedulerServiceAccount)) {
        throw "Parameter '-SchedulerServiceAccount' is required when '-ConfigureGcsExport' is enabled."
    }
    $saEmail = if ([string]::IsNullOrWhiteSpace($SchedulerServiceAccount)) {
        "firestore-backup@$ProjectId.iam.gserviceaccount.com"
    } else {
        $SchedulerServiceAccount
    }

    # Ensure GCS bucket exists with uniform bucket-level access
    $bucketUri = "gs://$ExportBucket"
    $bucketExists = $false
    if (-not $DryRun) {
        & gcloud storage buckets describe $bucketUri --project=$ProjectId *> $null
        $bucketExists = ($LASTEXITCODE -eq 0)
    }
    if (-not $bucketExists) {
        Invoke-GcloudCommand -Arguments @(
            "storage", "buckets", "create", $bucketUri,
            "--project=$ProjectId",
            "--location=$Region",
            "--uniform-bucket-level-access"
        ) | Out-Null
    } else {
        Write-Host "GCS bucket $bucketUri already exists." -ForegroundColor DarkGray
    }

    # Grant backup service account Firestore import/export admin + GCS object admin
    Invoke-GcloudCommand -Arguments @(
        "projects", "add-iam-policy-binding", $ProjectId,
        "--member=serviceAccount:$saEmail",
        "--role=roles/datastore.importExportAdmin"
    ) | Out-Null

    Invoke-GcloudCommand -Arguments @(
        "storage", "buckets", "add-iam-policy-binding", $bucketUri,
        "--member=serviceAccount:$saEmail",
        "--role=roles/storage.objectAdmin"
    ) | Out-Null

    # Create daily Cloud Scheduler HTTP job invoking Firestore exportDocuments API at 02:00 UTC
    $exportEndpoint = "https://firestore.googleapis.com/v1/projects/$ProjectId/databases/${DatabaseId}:exportDocuments"
    $payload = "{`"outputUriPrefix`":`"$bucketUri/daily`"}"
    Invoke-GcloudCommand -Arguments @(
        "scheduler", "jobs", "create", "http", "mashwar-firestore-daily-gcs-export",
        "--project=$ProjectId",
        "--location=$Region",
        "--schedule=0 2 * * *",
        "--time-zone=UTC",
        "--uri=$exportEndpoint",
        "--http-method=POST",
        "--headers=Content-Type=application/json",
        "--message-body=$payload",
        "--oauth-service-account-email=$saEmail",
        "--oauth-token-scope=https://www.googleapis.com/auth/datastore"
    ) | Out-Null
} else {
    Write-Host "Skipping GCS export provisioning (pass -ConfigureGcsExport to enable)." -ForegroundColor DarkGray
    Write-Host "Manual on-demand GCS export command:" -ForegroundColor DarkGray
    Write-Host "  gcloud firestore export gs://$ExportBucket/manual-$(Get-Date -Format 'yyyyMMdd-HHmmss') --database=$DatabaseId --project=$ProjectId" -ForegroundColor DarkGray
}

# ------------------------------------------------------------------------------
# Verification summary
# ------------------------------------------------------------------------------
Write-Host "`nVerifying Firestore database PITR & backup schedules..." -ForegroundColor Yellow
Invoke-GcloudCommand -Arguments @(
    "firestore", "databases", "describe",
    "--database=$DatabaseId",
    "--project=$ProjectId",
    "--format=yaml(name,locationId,pointInTimeRecoveryEnablement)"
) | Out-Null

Invoke-GcloudCommand -Arguments @(
    "firestore", "backups", "schedules", "list",
    "--database=$DatabaseId",
    "--project=$ProjectId"
) | Out-Null

Write-Host "`nFirestore backup setup complete." -ForegroundColor Green
