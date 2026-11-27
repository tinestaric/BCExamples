# Define the feature flag symbol you want to remove
$featureFlag = "FPS_FMS_CLEAN26"

# Define the file extension to search within (e.g., ".al" for AL files)
$fileExtension = "*.al"

# Define the folder to search in
$folderPath = "C:\Repo\Projects\4PS\NL\4PSConstructExtensionsNL\4PS DSP\app\src\codeunit\DspAttachmentManagement.Codeunit.al"

# Recursively get all files with the specified extension
$files = Get-ChildItem -Path $folderPath -Recurse -Filter $fileExtension -File

foreach ($file in $files) {
    # Read the file content (returns array of lines)
    $content = Get-Content -Path $file.FullName

    # Create a new array for storing modified content
    $newContent = @()
    $insideFlagBlock = $false
    $processingElseBlock = $false
    $flagRemoved = $false

    # Stack to handle nesting of #if and #endif blocks
    $stack = [System.Collections.Stack]::new()

    foreach ($line in $content) {
        # Check if we're entering an #if or #if not block
        if ($line -match "#if\s+(not\s+)?(\w+)") {
            $symbolName = $matches[2]  # Capture the symbol name (second capturing group)
            $stack.Push($symbolName)   # Track symbol on the stack to handle nested #if

            if ($symbolName -eq $featureFlag) {
                # Determine whether we're in a "not" block or a regular block for the symbol
                if ($matches[1]) { $insideFlagBlock = "not_flag" }
                else { $insideFlagBlock = "true_flag" }

                # Indicate that we're processing the target flag and setting the removal state
                $flagRemoved = $true
                $processingElseBlock = $false
                continue
            }
        }

        # Check if we're entering an #else block inside the target feature flag block
        if ($line -match "#else" -and $stack.Count -gt 0 -and $stack.Peek() -eq $featureFlag) {
            $processingElseBlock = $true
            continue
        }

        # Check if we're exiting the #endif block
        if ($line -match "#endif") {
            if ($stack.Count -gt 0) {
                if ($stack.Pop() -eq $featureFlag) {  # End of the target flag block
                    $insideFlagBlock = $false  # Reset block state
                    continue
                }
            }
        }

        # Skip lines inside the feature flag block if necessary
        if ($insideFlagBlock -eq "true_flag" -and $processingElseBlock) {
            continue
        }
        elseif ($insideFlagBlock -eq "not_flag" -and -not $processingElseBlock) {
            continue
        }

        # Add the remaining lines to the new content (i.e., the non-flagged code)
        $newContent += $line
    }

    # Write the modified content back to the file if changes were made
    if ($flagRemoved) {
        # Count how many blank lines were at the end of the original content
        $trailingBlanks = 0
        for ($i = $content.Count - 1; $i -ge 0; $i--) {
            if ($content[$i] -match '^\s*$') {
                $trailingBlanks++
            }
            else {
                break
            }
        }

        # Join modified lines with CRLF
        $textToWrite = $newContent -join "`r`n"

        # Re-append the same number of blank lines as in the original file
        if ($trailingBlanks -gt 0) {
            $textToWrite += ("`r`n" * $trailingBlanks)
        }

        # Write back without forcing an extra newline
        if ((Get-Command Set-Content).Parameters.Keys -contains 'NoNewline') {
            Set-Content -Path $file.FullName -Value $textToWrite -NoNewline
        }
        else {
            [System.IO.File]::WriteAllText($file.FullName, $textToWrite, [System.Text.Encoding]::UTF8)
        }

        Write-Host "Feature flag block for '$featureFlag' (including nested #if and #endif) removed in file: $($file.FullName)"
    }
}
