# PowerShell script to run arbitrage monitoring overnight
$logFolder = "$PSScriptRoot\data\logs"
$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$consoleLog = "$logFolder\console_$timestamp.log"

# Create logs folder if it doesn't exist
if (-not (Test-Path $logFolder)) {
    New-Item -Path $logFolder -ItemType Directory | Out-Null
}

# Function for the main script to monitor jobs
function Start-ArbitrageMonitoring {
    param (
        [string]$ScriptName,
        [string]$LogPrefix
    )
    
    Write-Host "Starting $ScriptName at $(Get-Date)" | Tee-Object -Append $consoleLog
    
    while ($true) {
        $processLog = "$logFolder\${LogPrefix}_$timestamp.log"
        try {
            # Start the script and redirect output
            $process = Start-Process -FilePath "npx" -ArgumentList "hardhat run scripts/$ScriptName --network localhost" -NoNewWindow -PassThru -RedirectStandardOutput $processLog -RedirectStandardError $processLog
            
            # Wait for process to exit
            $process.WaitForExit()
            
            # If we get here, the process has exited
            $exitCode = $process.ExitCode
            $message = "$ScriptName exited with code $exitCode at $(Get-Date). Restarting in 10 seconds..."
            Write-Host $message | Tee-Object -Append $consoleLog
            Start-Sleep -Seconds 10
        }
        catch {
            $errorMsg = "Error running ${ScriptName}: $($_.Exception.Message)"
            Write-Host $errorMsg | Tee-Object -Append $consoleLog
            Start-Sleep -Seconds 30
        }
    }
}

# Start both scripts in parallel
$arbitrageJob = Start-Job -ScriptBlock {
    param($logFolder, $timestamp, $consoleLog)
    
    function Start-Script {
        param ([string]$ScriptName, [string]$LogPrefix)
        
        $processLog = "$logFolder\${LogPrefix}_$timestamp.log"
        while ($true) {
            try {
                $process = Start-Process -FilePath "npx" -ArgumentList "hardhat run scripts/$ScriptName --network localhost" -NoNewWindow -PassThru -RedirectStandardOutput $processLog -RedirectStandardError $processLog
                $process.WaitForExit()
                $exitCode = $process.ExitCode
                Write-Output "$ScriptName exited with code $exitCode. Restarting in 10 seconds..."
                Start-Sleep -Seconds 10
            }
            catch {
                Write-Output "Error running ${ScriptName}: $($_.Exception.Message)"
                Start-Sleep -Seconds 30
            }
        }
    }
    
    Start-Script -ScriptName "arbitrage.ts" -LogPrefix "arbitrage"
} -ArgumentList $logFolder, $timestamp, $consoleLog

$monitorJob = Start-Job -ScriptBlock {
    param($logFolder, $timestamp, $consoleLog)
    
    function Start-Script {
        param ([string]$ScriptName, [string]$LogPrefix)
        
        $processLog = "$logFolder\${LogPrefix}_$timestamp.log"
        while ($true) {
            try {
                $process = Start-Process -FilePath "npx" -ArgumentList "hardhat run scripts/$ScriptName --network localhost" -NoNewWindow -PassThru -RedirectStandardOutput $processLog -RedirectStandardError $processLog
                $process.WaitForExit()
                $exitCode = $process.ExitCode
                Write-Output "$ScriptName exited with code $exitCode. Restarting in 10 seconds..."
                Start-Sleep -Seconds 10
            }
            catch {
                Write-Output "Error running ${ScriptName}: $($_.Exception.Message)"
                Start-Sleep -Seconds 30
            }
        }
    }
    
    Start-Script -ScriptName "monitor-arbitrage.ts" -LogPrefix "monitor"
} -ArgumentList $logFolder, $timestamp, $consoleLog

Write-Host "Both scripts are running in the background." | Tee-Object -Append $consoleLog
Write-Host "Monitor logs at: $logFolder" | Tee-Object -Append $consoleLog
Write-Host "Press Ctrl+C to stop all scripts." | Tee-Object -Append $consoleLog

try {
    # Keep the main script running until Ctrl+C
    while ($true) {
        Start-Sleep -Seconds 60
        $date = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Write-Host "[$date] Scripts running. Checking status..." | Tee-Object -Append $consoleLog
        
        # Check job statuses
        if ($arbitrageJob.State -ne "Running") {
            Write-Host "Arbitrage job not running. Restarting..." | Tee-Object -Append $consoleLog
            Remove-Job -Job $arbitrageJob -Force
            $arbitrageJob = Start-Job -ScriptBlock {
                param($logFolder, $timestamp, $consoleLog)
                
                function Start-Script {
                    param ([string]$ScriptName, [string]$LogPrefix)
                    
                    $processLog = "$logFolder\${LogPrefix}_$timestamp.log"
                    while ($true) {
                        try {
                            $process = Start-Process -FilePath "npx" -ArgumentList "hardhat run scripts/$ScriptName --network localhost" -NoNewWindow -PassThru -RedirectStandardOutput $processLog -RedirectStandardError $processLog
                            $process.WaitForExit()
                            $exitCode = $process.ExitCode
                            Write-Output "$ScriptName exited with code $exitCode. Restarting in 10 seconds..."
                            Start-Sleep -Seconds 10
                        }
                        catch {
                            Write-Output "Error running ${ScriptName}: $($_.Exception.Message)"
                            Start-Sleep -Seconds 30
                        }
                    }
                }
                
                Start-Script -ScriptName "arbitrage.ts" -LogPrefix "arbitrage"
            } -ArgumentList $logFolder, $timestamp, $consoleLog
        }
        
        if ($monitorJob.State -ne "Running") {
            Write-Host "Monitor job not running. Restarting..." | Tee-Object -Append $consoleLog
            Remove-Job -Job $monitorJob -Force
            $monitorJob = Start-Job -ScriptBlock {
                param($logFolder, $timestamp, $consoleLog)
                
                function Start-Script {
                    param ([string]$ScriptName, [string]$LogPrefix)
                    
                    $processLog = "$logFolder\${LogPrefix}_$timestamp.log"
                    while ($true) {
                        try {
                            $process = Start-Process -FilePath "npx" -ArgumentList "hardhat run scripts/$ScriptName --network localhost" -NoNewWindow -PassThru -RedirectStandardOutput $processLog -RedirectStandardError $processLog
                            $process.WaitForExit()
                            $exitCode = $process.ExitCode
                            Write-Output "$ScriptName exited with code $exitCode. Restarting in 10 seconds..."
                            Start-Sleep -Seconds 10
                        }
                        catch {
                            Write-Output "Error running ${ScriptName}: $($_.Exception.Message)"
                            Start-Sleep -Seconds 30
                        }
                    }
                }
                
                Start-Script -ScriptName "monitor-arbitrage.ts" -LogPrefix "monitor"
            } -ArgumentList $logFolder, $timestamp, $consoleLog
        }
        
        # Create daily summary report
        $today = Get-Date -Format "yyyy-MM-dd"
        $summaryFile = "$logFolder\$today-summary.json"
        if (Test-Path $summaryFile) {
            $summary = Get-Content $summaryFile | ConvertFrom-Json
            Write-Host "Today's summary:" | Tee-Object -Append $consoleLog
            Write-Host "  Opportunities found: $($summary.opportunitiesFound)" | Tee-Object -Append $consoleLog
            Write-Host "  Executions attempted: $($summary.executionsAttempted)" | Tee-Object -Append $consoleLog
            Write-Host "  Executions succeeded: $($summary.executionsSucceeded)" | Tee-Object -Append $consoleLog
            Write-Host "  Total profit (USD): $($summary.totalProfitUSD)" | Tee-Object -Append $consoleLog
        }
    }
}
finally {
    # Clean up jobs when script exits
    Write-Host "Stopping all scripts..." | Tee-Object -Append $consoleLog
    Stop-Job -Job $arbitrageJob, $monitorJob
    Remove-Job -Job $arbitrageJob, $monitorJob
    Write-Host "All scripts stopped." | Tee-Object -Append $consoleLog
}