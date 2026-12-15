#################################################################
#region utility-functions
function ConvertToGoldSilverCopper {
	param (
		[int]$MoneyAmount
	)
	
	if ($MoneyAmount -gt 0) {
		$gold = [math]::Floor($MoneyAmount / 10000)
		$remainingAfterGold = $MoneyAmount % 10000
		$silver = [math]::Floor($remainingAfterGold / 100)
		$copper = $remainingAfterGold % 100
		
		$result = ""
		if ($gold -gt 0) { $result += "$($gold)g" }
		if ($silver -gt 0) {
			if ($result -ne "") { $result += ", " }
			$result += "$($silver)s"
		}
		if ($copper -gt 0) {
			if ($result -ne "") {
				if ($silver -gt 0) { $result += " and " }
				else { $result += ", " }
			}
			$result += "$($copper)c"
		}
		return $result
	}
	else { return 0 }
}
#################################################################
function Backup-TableData {
	param (
		[string]$tableName,
		[string]$tableNameFile,
		[string]$columnName,
		[int]$value,
		[string]$SourceDatabase,
		[string]$BackupDir
	)

	# $backupDirFull = "$CharacterBackupDir\$AccountName\$characterName ($CurrentDate) - $Race $Class $Gender LV$Level"
	if (!(Test-Path $BackupDir)) {
		New-Item -Path $BackupDir -ItemType Directory | Out-Null
	}
	
	$backupFile = "$BackupDir\$tableNameFile.sql"
	# Write-Host "File: $BackupDir\$tableNameFile.sql" -ForegroundColor Yellow
	$whereClause = "$columnName=$value"
	
	$mysqldumpCommand = "& `"$mysqldumpPath`" --host=`"$SourceServerName`" --port=`"$SourcePort`" --user=`"$SourceUsername`" --password=`"$SourcePassword`" --skip-add-drop-table --skip-add-locks --skip-comments --no-create-info --compact --hex-blob --where=`"$whereClause`" `"$SourceDatabase`" `"$tableName`" > `"$backupFile`""
	Invoke-Expression $mysqldumpCommand 2>$null
	
	if ($LASTEXITCODE -eq 0) {
		# Write-Host "Backed up data from $table to $backupFile" -ForegroundColor Green
	} else {
		Write-Host "Error backing up data from $tableName to $backupFile." -ForegroundColor Red
	}
}
#################################################################
function Backup-TableData-Array {
	param (
		[string]$tableName,
		[string]$tableNameFile,
		[string]$columnName,
		[int[]]$values,
		[string]$SourceDatabase,
		[string]$BackupDir
	)
	
	# Create backup directory
	# $backupDirFull = "$CharacterBackupDir\$AccountName\$characterName ($CurrentDate) - $Race $Class $Gender LV$Level"
	if (!(Test-Path $BackupDir)) {
		New-Item -Path $BackupDir -ItemType Directory | Out-Null
	}
	
	$backupFile = "$BackupDir\$tableNameFile.sql"
	$valuesList = $values -join ","
	$whereClause = "$columnName IN ($valuesList)"
	
	$mysqldumpCommand = "& `"$mysqldumpPath`" --host=`"$SourceServerName`" --port=`"$SourcePort`" --user=`"$SourceUsername`" --password=`"$SourcePassword`" --skip-add-drop-table --skip-add-locks --skip-comments --no-create-info --compact --hex-blob --where=`"$whereClause`" `"$SourceDatabase`" `"$tableName`" > `"$backupFile`""
	Invoke-Expression $mysqldumpCommand 2>$null

	if ($LASTEXITCODE -eq 0) {
		# Write-Host "Backed up data from $table to $backupFile" -ForegroundColor Green
	} else {
		Write-Host "Error backing up data from $tableName to $backupFile." -ForegroundColor Red
	}
}
#################################################################
function ConvertFromUnixTime {
	param (
		[int64]$unixTime
	)

	$epoch = [datetime]'1970-01-01 00:00:00'
	$readableTime = $epoch.AddSeconds($unixTime).ToLocalTime()
	return $readableTime
}
#################################################################
function Execute-Query {
	param (
		[Parameter(Mandatory=$true)]
		[string]$Query,
		
		[Parameter(Mandatory=$true)]
		[string]$TableName,
		
		[Parameter(Mandatory=$true)]
		[string]$ConnectionName
	)

	try {
		# if ($TableName -in @("character_settings")) {
			# Write-Output "[$($TableName)] Query: $Query"
		# }
		# SimplySql errors are non-terminating by default, so -ErrorAction Stop is
		# required for the catch block to see failed inserts/updates.
		Invoke-SqlUpdate -ConnectionName $ConnectionName -Query $Query -ErrorAction Stop | Out-Null
		# Write-Output "Query for $TableName executed successfully." -ForegroundColor Green
		return $true
	} catch {
		Write-Host "($TableName) An error occurred: $($_.Exception.Message)" -ForegroundColor Red
		return $false
	}
}
#################################################################
# Function to check if a table exists
function Table-Exists {
	param (
		[Parameter(Mandatory=$true)]
		[string]$TableName,

		[Parameter(Mandatory=$true)]
		[string]$ConnectionName
	)

	try {
		$query = "SHOW TABLES LIKE '$TableName'"
		$result = Invoke-SqlQuery -ConnectionName $ConnectionName -Query $query -ErrorAction Stop 3>$null		#supress warnings when no results found
		return ($null -ne $result)
	}
	catch {
		Write-Error "Error checking if table '$TableName' exists: $_"
		return $false
	}
}
#################################################################
function Check-Value-in-DB {
	param (
		[string]$Query,
		[string]$ValueColumn,
		[string]$ConnectionName
	)
	
		$value = $null
		try {
			# Write-Host "Check-Value-in-DB Query: $Query" -ForegroundColor Cyan
			$Result = Invoke-SqlQuery -ConnectionName $ConnectionName -Query $Query -ErrorAction Stop 3>$null		#supress warnings when no results found
			# $Result = Invoke-SqlScalar -ConnectionName $ConnectionName -Query $Query 3>$null		#supress warnings when no results found
			
			if ($Result) {
				$value = $Result.$ValueColumn
				# Write-Host "ID for username '$characterNameToSearch': $guid" -ForegroundColor Cyan
				return $value
#################################################################
			#found no value
			} else {
				# Write-Host "`nNo character found with name '$characterNameToSearch'" -ForegroundColor Red
				return $null
			}
			# $reader.Close()
#################################################################
		} catch {
			Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
		}
#################################################################
}
#################################################################
function Get-ItemNameById {
	param(
		[int]$ItemId
	)
	
	if ($ItemId -le 0) {
		return $ItemId
	}

	$Query = "SELECT name FROM item_template WHERE entry = @ItemId"
	
	try {
		$Result = Invoke-SqlQuery -ConnectionName "WorldConn" -Query $Query -Parameters @{ ItemId = $ItemId } -ErrorAction Stop 3>$null		#supress warnings when no results found
		if ($Result -and $Result.name) {
			# Write-Host "Item ID $ItemId name found: $Result.name."
			return $Result.name
		} else {
			# Write-Host "Item ID $ItemId not found in the database."
			return "Unknown"
		}
	}
	catch {
		# Write-Host "Failed to lookup item ID $ItemId : ${_}"
		return "Unknown"
	}
}
#################################################################
function Get-MapNameById {
	param(
		[int]$MapId
	)
	
	$Query = "SELECT Name FROM Maps WHERE ID = @MapId"
	
	try {
		$result = Invoke-SQLiteQuery -DataSource $MapZoneDBFilePath -Query $Query -SqlParameters @{ MapId = $MapId }
		if ($Result -and $Result.name) {
			return $Result.name
		} else {
			return "Unknown"
		}
	}
	catch {
		return "Unknown"
	}
}
#################################################################
function Get-ZoneNameById {
	param(
		[int]$ZoneId
	)
	
	$Query = "SELECT Name FROM Zones WHERE ID = @ZoneId"
	
	try {
		$result = Invoke-SQLiteQuery -DataSource $MapZoneDBFilePath -Query $Query -SqlParameters @{ ZoneId = $ZoneId }
		if ($Result -and $Result.name) {
			return $Result.name
		} else {
			return "Unknown"
		}
	}
	catch {
		return "Unknown"
	}
}
#################################################################
function CreateCharacterInfoFile {
	param(
		[string]$backupDirFull,
		[int]$CharacterId,
		[int]$CharacterAccountId,
		[string]$CharacterAccountName,
		[string]$CharacterCreationDate,
		[string]$CharacterName,
		[string]$CharacterRaceString,
		[string]$CharacterClassString,
		[string]$CharacterGenderString,
		[int]$CharacterLevel,
		[int]$CharacterHonor,
		[string]$CharacterMoneyConverted,
		[int]$CharacterXP,
		[int]$CharacterHealth,
		[int]$CharacterMana,
		[int]$CharacterSkin,
		[int]$CharacterFace,
		[int]$CharacterHairStyle,
		[int]$CharacterHairColor,
		[int]$CharacterFacialStyle,
		[int]$CharacterBankSlots,
		[int]$CharacterArenapoints,
		[int]$CharacterTotalKills,
		[string]$CharacterEquipmentCache,
		[int]$CharacterAmmoId,
		[int]$CharacterCurMap,
		[int]$CharacterCurZone
	)
		
	# Create the text file path
	$CharacterInfoFilePath = Join-Path -Path $backupDirFull -ChildPath "character_info.txt"
	
	# Create the text file and write the character information
	New-Item -ItemType File -Path $CharacterInfoFilePath -Force | Out-Null
	
	# Step 2: Split the string into an array
	$CharacterEquipmentList = $CharacterEquipmentCache -split ' '
	# Step 3: Remove all items with the value 0
	$FilteredCharacterEquipmentList = $CharacterEquipmentList | Where-Object { $_ -ne 0 }
	
	# Iterate through each ItemID in the list
	foreach ($ItemId in $FilteredCharacterEquipmentList) {
		# Get the Item Name using the function
		$ItemName = Get-ItemNameById -ItemId $ItemId
		
		# Format the result as "ItemName (ItemID)" and add it to the result list
		$FormattedItemList += "$ItemName ($ItemId), "
	}
	
	# Join all items in the list into a single line, separated by commas
	$FormattedItemListLine = $FormattedItemList -join " "
	
	#Ammo Name and ID
	$AmmoItemName = Get-ItemNameById -ItemId $CharacterAmmoId
	$FormattedAmmoItem = "$AmmoItemName ($CharacterAmmoId)"
	
	#Get Map and Zone names
	$CharacterCurMapName = Get-MapNameById -MapId $CharacterCurMap
	$CharacterCurZoneName = Get-ZoneNameById -ZoneId $CharacterCurZone
	
	# Create the text file and write the character information
	$Content = @(
		"Account ID: $CharacterAccountId"
		"Account Name: $CharacterAccountName"
		"Creation Date: $CharacterCreationDate"
		"ID: $CharacterId"
		"Name: $CharacterName"
		"Race: $CharacterRaceString"
		"Class: $CharacterClassString"
		"Gender: $CharacterGenderString"
		"Level: $CharacterLevel"
		"Honor Points: $CharacterHonor"
		"Money: $CharacterMoneyConverted"
		"XP: $CharacterXP"
		"Health: $CharacterHealth"
		"Mana: $CharacterMana"
		"Skin: $CharacterSkin"
		"Face: $CharacterFace"
		"Hair Style: $CharacterHairStyle"
		"Hair Color: $CharacterHairColor"
		"Facial Style: $CharacterFacialStyle"
		"Bank Slots: $CharacterBankSlots"
		"Equipment Cache: $FormattedItemListLine"
		"Ammo ID: $FormattedAmmoItem"
		"Arena Points: $CharacterArenapoints"
		"Total Kills: $CharacterTotalKills"
		"Current Map: $CharacterCurMapName"
		"Current Zone: $CharacterCurZoneName"
	)
	
	$Content | Out-File -FilePath $CharacterInfoFilePath -Append
}
#################################################################
function GetCharacterRaceString {
	param(
		[int]$Race
	)
	
	switch ($Race) {
		1 { $RaceString = "Human" }
		2 { $RaceString = "Orc" }
		3 { $RaceString = "Dwarf" }
		4 { $RaceString = "Night_Elf" }
		5 { $RaceString = "Undead" }
		6 { $RaceString = "Tauren" }
		7 { $RaceString = "Gnome" }
		8 { $RaceString = "Troll" }
		10 { $RaceString = "Blood_Elf" }
		11 { $RaceString = "Draenei" }
		default { $RaceString = "Unknown_Race" }
	}
	
	return $RaceString
}
#################################################################
function GetCharacterClassString {
	param(
		[int]$Class
	)
	
	switch ($Class) {
		1 { $ClassString = "Warrior" }
		2 { $ClassString = "Paladin" }
		3 { $ClassString = "Hunter" }
		4 { $ClassString = "Rogue" }
		5 { $ClassString = "Priest" }
		6 { $ClassString = "Death_Knight" }
		7 { $ClassString = "Shaman" }
		8 { $ClassString = "Mage" }
		9 { $ClassString = "Warlock" }
		11 { $ClassString = "Druid" }
		default { $ClassString = "Unknown_Class" }
	}
	
	return $ClassString
}
#################################################################
function GetCharacterGenderString {
	param(
		[int]$Gender
	)
	
	switch ($Gender) {
		0 { $GenderString = "Male" }
		1 { $GenderString = "Female" }
		default { $GenderString = "Unknown_Gender" }
	}
	
	return $GenderString
}
#################################################################
function GetMaxValueFromColumn {
	param(
		[string]$ConnectionName,
		[string]$Query,
		[string]$Column
	)
	
	# Write-Host "ConnectionName: $ConnectionName"
	# Write-Host "Column: $Column"
	# Write-Host "Query: $Query"
	$MaxColumnResult = Invoke-SqlQuery -ConnectionName $ConnectionName -Query $Query 3>$null		#supress warnings when no results found
	# Extract the numeric value from the DataRow
	if ($MaxColumnResult -and $MaxColumnResult[0] -ne [DBNull]::Value) {
		$MaxValue = $MaxColumnResult[0]
		# Write-Host "Found record. Starting from $MaxValue."
	} else {
		# If no records found, set MaxValue to 0
		# Write-Host "No records found. Starting from 0."
		$MaxValue = 0
	}
	#assign new value to highest value in column + 1
	$newID = $MaxValue + 1
	# Write-Host "newID: $newID"
			
	return $newID
}
#################################################################
# Reopens one of the target connections declared in the config file.
# SimplySql keeps the dead connection object after a timeout, so it has to be
# closed before the same connection name can be opened again.
function Open-TargetConnection {
	param (
		[Parameter(Mandatory=$true)]
		[string]$ConnectionName
	)

	switch ($ConnectionName) {
		"AuthConn"  { $database = $TargetDatabaseAuth }
		"CharConn"  { $database = $TargetDatabaseCharacters }
		"WorldConn" { $database = $TargetDatabaseWorld }
		"PBotConn"  { $database = $TargetDatabasePlayerbots }
		default { throw "Unknown connection name '$ConnectionName'." }
	}

	Close-SqlConnection -ConnectionName $ConnectionName -ErrorAction SilentlyContinue | Out-Null

	$credential = New-Object System.Management.Automation.PSCredential($TargetUsername, (ConvertTo-SecureString $TargetPassword -AsPlainText -Force))
	Open-MySqlConnection -Server $TargetServerName -Port $TargetPort -Database $database -Credential $credential -ConnectionName $ConnectionName | Out-Null
}
#################################################################
# A command timeout closes the underlying session while SimplySql keeps
# handing out the dead connection object, so every later command fails with
# "Connection 'x' is not open." and Table-Exists starts reporting that every
# table is missing.  This checks the connection and rebuilds it when needed.
function Confirm-SqlConnection {
	param (
		[Parameter(Mandatory=$true)]
		[string]$ConnectionName
	)

	try {
		Invoke-SqlScalar -ConnectionName $ConnectionName -Query "SELECT 1" -ErrorAction Stop | Out-Null
		return $true
	} catch {
		# the connection is gone, rebuild it below
	}

	try {
		Open-TargetConnection -ConnectionName $ConnectionName
	} catch {
		Write-Host "Could not reopen the '$ConnectionName' connection: $($_.Exception.Message)" -ForegroundColor Red
		return $false
	}

	Write-Host "Re-opened the '$ConnectionName' connection." -ForegroundColor Yellow
	return $true
}
#################################################################
# Splits a batch of statements into single statements.  A plain -split ";"
# would cut inside a string such as WHERE name = 'a;b', so the text is walked
# and only a semicolon outside of quotes and comments ends a statement.
function Split-SqlStatements {
	param (
		[string]$Sql
	)

	if ([string]::IsNullOrWhiteSpace($Sql)) {
		return @()
	}

	$statements = @()
	$current = ""
	$inSingle = $false
	$inDouble = $false
	$inBacktick = $false
	$inLineComment = $false
	$inBlockComment = $false

	for ($i = 0; $i -lt $Sql.Length; $i++) {
		$ch = $Sql[$i]
		$next = if (($i + 1) -lt $Sql.Length) { $Sql[$i + 1] } else { [char]0 }

		if ($inLineComment) {
			if ($ch -eq "`n") { $inLineComment = $false }
			continue
		}

		if ($inBlockComment) {
			if ($ch -eq '*' -and $next -eq '/') {
				$inBlockComment = $false
				$i++
			}
			continue
		}

		if (!($inSingle -or $inDouble -or $inBacktick)) {
			if ($ch -eq '-' -and $next -eq '-') {
				$inLineComment = $true
				$i++
				continue
			}
			if ($ch -eq '#') {
				$inLineComment = $true
				continue
			}
			if ($ch -eq '/' -and $next -eq '*') {
				$inBlockComment = $true
				$i++
				continue
			}
		}

		if ($ch -eq "'" -and -not ($inDouble -or $inBacktick)) {
			# '' inside a string is an escaped quote, not the end of the string
			if ($inSingle -and $next -eq "'") {
				$current += "''"
				$i++
				continue
			}
			$inSingle = -not $inSingle
			$current += $ch
			continue
		}

		if ($ch -eq '"' -and -not ($inSingle -or $inBacktick)) {
			if ($inDouble -and $next -eq '"') {
				$current += '""'
				$i++
				continue
			}
			$inDouble = -not $inDouble
			$current += $ch
			continue
		}

		if ($ch -eq '`' -and -not ($inSingle -or $inDouble)) {
			if ($inBacktick -and $next -eq '`') {
				$current += '``'
				$i++
				continue
			}
			$inBacktick = -not $inBacktick
			$current += $ch
			continue
		}

		if ($ch -eq ';' -and -not ($inSingle -or $inDouble -or $inBacktick)) {
			$statement = $current.Trim()
			if ($statement -ne "") {
				$statements += $statement
			}
			$current = ""
			continue
		}

		$current += $ch
	}

	$lastStatement = $current.Trim()
	if ($lastStatement -ne "") {
		$statements += $lastStatement
	}

	return $statements
}
#################################################################
# Runs a batch of statements one at a time.  A single slow statement can no
# longer time out the whole batch and kill the connection, and a statement that
# fails (for example on a table the core does not have) is reported instead of
# aborting the rest of the cleanup.
function Invoke-SqlStatements {
	param (
		[Parameter(Mandatory=$true)]
		[string]$Query,

		[Parameter(Mandatory=$true)]
		[string]$ConnectionName,

		[int]$CommandTimeout = 600,

		[string]$Description = ""
	)

	$statements = @(Split-SqlStatements -Sql $Query)
	$total = $statements.Count
	$index = 0
	$failed = 0

	foreach ($statement in $statements) {
		$index++

		if (!(Confirm-SqlConnection -ConnectionName $ConnectionName)) {
			$failed++
			Write-Host "($ConnectionName) Statement $index/$total was skipped, the connection is not open." -ForegroundColor Red
			continue
		}

		try {
			Invoke-SqlUpdate -ConnectionName $ConnectionName -Query $statement -CommandTimeout $CommandTimeout -ErrorAction Stop | Out-Null
		} catch {
			$failed++
			Write-Host "($ConnectionName) Statement $index/$total failed: $($_.Exception.Message)" -ForegroundColor Red
		}
	}

	if ($failed -gt 0) {
		Write-Host "($ConnectionName) $failed of $total statements failed ($Description)." -ForegroundColor Red
	}

	return $failed
}
#################################################################
# Returns the column names of a target table in table order.  Used to map
# account dump values by column name instead of hardcoded positions.
function Get-TableColumns {
	param (
		[Parameter(Mandatory=$true)]
		[string]$TableName,

		[Parameter(Mandatory=$true)]
		[string]$ConnectionName
	)

	$Query = "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = @TableName ORDER BY ORDINAL_POSITION;"
	$Result = Invoke-SqlQuery -ConnectionName $ConnectionName -Query $Query -Parameters @{ TableName = $TableName } -ErrorAction Stop
	if (-not $Result) {
		throw "Could not find table '$TableName' in the target database."
	}

	$Columns = @()
	foreach ($Row in $Result) {
		$Columns += [string]$Row.COLUMN_NAME
	}
	return $Columns
}
#################################################################
# Splits one SQL VALUES row into its values.  Commas inside quoted strings
# or nested parentheses do not split, and backslash/doubled-quote escapes
# inside strings are respected.
function Split-SqlValueList {
	param (
		[string]$Values
	)

	$Result = @()
	if ([string]::IsNullOrEmpty($Values)) {
		return $Result
	}

	$Current = ""
	$InSingle = $false
	$InDouble = $false
	$InBacktick = $false
	$Depth = 0

	for ($i = 0; $i -lt $Values.Length; $i++) {
		$Ch = $Values[$i]

		if ($InSingle) {
			$Current += $Ch
			if ($Ch -eq '\' -and ($i + 1) -lt $Values.Length) {
				$i++
				$Current += $Values[$i]
				continue
			}
			if ($Ch -eq "'") {
				if (($i + 1) -lt $Values.Length -and $Values[$i + 1] -eq "'") {
					$i++
					$Current += "'"
					continue
				}
				$InSingle = $false
			}
			continue
		}

		if ($InDouble) {
			$Current += $Ch
			if ($Ch -eq '\' -and ($i + 1) -lt $Values.Length) {
				$i++
				$Current += $Values[$i]
				continue
			}
			if ($Ch -eq '"') {
				if (($i + 1) -lt $Values.Length -and $Values[$i + 1] -eq '"') {
					$i++
					$Current += '"'
					continue
				}
				$InDouble = $false
			}
			continue
		}

		if ($InBacktick) {
			$Current += $Ch
			if ($Ch -eq '`') {
				if (($i + 1) -lt $Values.Length -and $Values[$i + 1] -eq '`') {
					$i++
					$Current += '`'
					continue
				}
				$InBacktick = $false
			}
			continue
		}

		if ($Ch -eq "'") { $InSingle = $true; $Current += $Ch; continue }
		if ($Ch -eq '"') { $InDouble = $true; $Current += $Ch; continue }
		if ($Ch -eq '`') { $InBacktick = $true; $Current += $Ch; continue }
		if ($Ch -eq '(') { $Depth++; $Current += $Ch; continue }
		if ($Ch -eq ')') { $Depth--; $Current += $Ch; continue }
		if ($Ch -eq ',' -and $Depth -eq 0) {
			$Result += $Current.Trim()
			$Current = ""
			continue
		}
		$Current += $Ch
	}

	$Result += $Current.Trim()
	return $Result
}
#################################################################
# Parses the INSERT statement(s) of a dump file into its optional column
# list and the list of value rows.  Quoted strings may contain commas,
# parentheses or semicolons without breaking the parser.
function Get-SqlInsertData {
	param (
		[string]$SqlContent
	)

	$Columns = @()
	$Rows = @()

	if ([string]::IsNullOrWhiteSpace($SqlContent)) {
		return [pscustomobject]@{ Columns = $Columns; Rows = $Rows }
	}

	$InsertMatches = [regex]::Matches($SqlContent, '(?i)\bINSERT\s+INTO\b')
	foreach ($Match in $InsertMatches) {
		$Pos = $Match.Index + $Match.Length
		$Len = $SqlContent.Length

		while ($Pos -lt $Len -and [char]::IsWhiteSpace($SqlContent[$Pos])) { $Pos++ }

		# Table name (optionally backtick quoted, optionally database qualified)
		if ($Pos -lt $Len -and $SqlContent[$Pos] -eq '`') {
			$Pos++
			while ($Pos -lt $Len) {
				if ($SqlContent[$Pos] -eq '`') {
					if (($Pos + 1) -lt $Len -and $SqlContent[$Pos + 1] -eq '`') { $Pos += 2; continue }
					$Pos++
					break
				}
				$Pos++
			}
		} else {
			while ($Pos -lt $Len -and $SqlContent[$Pos] -match '[A-Za-z0-9_\.\$]') { $Pos++ }
		}
		while ($Pos -lt $Len -and [char]::IsWhiteSpace($SqlContent[$Pos])) { $Pos++ }

		# Optional column list before VALUES
		if ($Pos -lt $Len -and $SqlContent[$Pos] -eq '(') {
			$ColStart = $Pos + 1
			$Pos++
			while ($Pos -lt $Len -and $SqlContent[$Pos] -ne ')') { $Pos++ }
			$ColText = $SqlContent.Substring($ColStart, $Pos - $ColStart)
			$Columns = @($ColText -split ',' | ForEach-Object { $_.Trim().Trim('`').Trim() } | Where-Object { $_ -ne '' })
			if ($Pos -lt $Len) { $Pos++ }
			while ($Pos -lt $Len -and [char]::IsWhiteSpace($SqlContent[$Pos])) { $Pos++ }
		}

		if (($Pos + 6) -gt $Len -or $SqlContent.Substring($Pos, 6) -ine 'VALUES') { continue }
		$Pos += 6

		while ($Pos -lt $Len) {
			while ($Pos -lt $Len -and ([char]::IsWhiteSpace($SqlContent[$Pos]) -or $SqlContent[$Pos] -eq ',')) { $Pos++ }
			if ($Pos -ge $Len -or $SqlContent[$Pos] -ne '(') { break }

			$Pos++
			$RowStart = $Pos
			$Depth = 1
			$InSingle = $false
			$InDouble = $false
			while ($Pos -lt $Len -and $Depth -gt 0) {
				$Ch = $SqlContent[$Pos]
				if ($InSingle) {
					if ($Ch -eq '\') { $Pos += 2; continue }
					if ($Ch -eq "'") {
						if (($Pos + 1) -lt $Len -and $SqlContent[$Pos + 1] -eq "'") { $Pos += 2; continue }
						$InSingle = $false
					}
				} elseif ($InDouble) {
					if ($Ch -eq '\') { $Pos += 2; continue }
					if ($Ch -eq '"') {
						if (($Pos + 1) -lt $Len -and $SqlContent[$Pos + 1] -eq '"') { $Pos += 2; continue }
						$InDouble = $false
					}
				} else {
					if ($Ch -eq "'") { $InSingle = $true }
					elseif ($Ch -eq '"') { $InDouble = $true }
					elseif ($Ch -eq '(') { $Depth++ }
					elseif ($Ch -eq ')') { $Depth-- }
				}
				$Pos++
			}

			if ($Depth -ne 0) { break }
			$RowText = $SqlContent.Substring($RowStart, $Pos - $RowStart - 1)
			$Rows += ,@(Split-SqlValueList -Values $RowText)
		}
	}

	return [pscustomobject]@{ Columns = @($Columns); Rows = $Rows }
}
#################################################################
# Converts a textual account locale ('enUS') to the numeric locale id the
# target account table expects.  Unknown names default to enUS (0), like
# the core's GetLocaleByName.
function ConvertTo-LocaleId {
	param (
		[string]$Value
	)

	$Trimmed = $Value.Trim()
	if ($Trimmed -ieq "NULL") { return 0 }
	if ($Trimmed.Length -ge 2 -and $Trimmed.StartsWith("'") -and $Trimmed.EndsWith("'")) {
		$Text = $Trimmed.Substring(1, $Trimmed.Length - 2)
	} else {
		$Text = $Trimmed
	}
	if ($Text -match '^\d+$') { return [int]$Text }

	$LocaleIds = @{
		"enus" = 0
		"kokr" = 1
		"frfr" = 2
		"dede" = 3
		"zhcn" = 4
		"zhtw" = 5
		"eses" = 6
		"esmx" = 7
		"ruru" = 8
		"engb" = 0
	}
	$Key = $Text.ToLowerInvariant()
	if ($LocaleIds.ContainsKey($Key)) {
		return $LocaleIds[$Key]
	}

	Write-Host "Unknown account locale '$Text', defaulting to enUS (0)." -ForegroundColor Yellow
	return 0
}
#################################################################
# Builds an INSERT statement using the target table's column names.
# Values are matched to columns through the dump's column list when present,
# otherwise through the target column order.  The locale column is converted
# from text to its numeric id and columns in $ColumnOverrides get new values.
function ConvertTo-ColumnMappedInsert {
	param (
		[Parameter(Mandatory=$true)]
		[string]$TableName,

		[Parameter(Mandatory=$true)]
		$InsertData,

		[Parameter(Mandatory=$true)]
		[string[]]$TargetColumns,

		[hashtable]$ColumnOverrides = @{}
	)

	$Rows = @($InsertData.Rows)
	if ($Rows.Count -eq 0) { return $null }

	$SourceColumns = @($InsertData.Columns)
	if ($SourceColumns.Count -eq 0) {
		$ValueCount = @($Rows[0]).Count
		$FlagsColumn = $TargetColumns | Where-Object { $_ -ieq "Flags" } | Select-Object -First 1
		if ($ValueCount -eq $TargetColumns.Count) {
			$SourceColumns = $TargetColumns
		} elseif ($FlagsColumn -and $ValueCount -eq ($TargetColumns.Count - 1)) {
			# Older account dumps do not contain the Flags column
			$SourceColumns = @($TargetColumns | Where-Object { $_ -ine $FlagsColumn })
		} elseif ($ValueCount -lt $TargetColumns.Count) {
			$SourceColumns = @($TargetColumns[0..($ValueCount - 1)])
		} else {
			throw "Cannot import '$TableName': the dump has $ValueCount values but the target table only has $($TargetColumns.Count) columns."
		}
	}

	$SourceIndex = @{}
	for ($i = 0; $i -lt $SourceColumns.Count; $i++) {
		$SourceIndex[$SourceColumns[$i].ToLowerInvariant()] = $i
	}
	$OverrideIndex = @{}
	foreach ($Key in $ColumnOverrides.Keys) {
		$OverrideIndex[$Key.ToLowerInvariant()] = $ColumnOverrides[$Key]
	}

	$UsedColumns = @()
	foreach ($Column in $TargetColumns) {
		$Lower = $Column.ToLowerInvariant()
		if ($OverrideIndex.ContainsKey($Lower) -or $SourceIndex.ContainsKey($Lower)) {
			$UsedColumns += $Column
		}
	}
	if ($UsedColumns.Count -eq 0) {
		throw "Cannot import '$TableName': no dump columns match the target table columns."
	}

	$ValueRows = @()
	foreach ($Row in $Rows) {
		$RowValues = @($Row)
		if ($RowValues.Count -ne $SourceColumns.Count) {
			throw "Cannot import '$TableName': expected $($SourceColumns.Count) values per row but found $($RowValues.Count)."
		}

		$Values = @()
		foreach ($Column in $UsedColumns) {
			$Lower = $Column.ToLowerInvariant()
			if ($OverrideIndex.ContainsKey($Lower)) {
				$Values += [string]$OverrideIndex[$Lower]
			} else {
				$Value = $RowValues[$SourceIndex[$Lower]].Trim()
				if ($Lower -eq "locale") {
					$Value = [string](ConvertTo-LocaleId -Value $Value)
				}
				$Values += $Value
			}
		}
		$ValueRows += "(" + ($Values -join ",") + ")"
	}

	$QuotedColumns = ($UsedColumns | ForEach-Object { "``$_``" }) -join ","
	return "INSERT INTO ``$TableName`` ($QuotedColumns) VALUES " + ($ValueRows -join ",") + ";"
}
#################################################################
# Reads a .sql file and returns $null when it is missing or empty, so callers
# can skip it instead of passing $null into regex matching.
function Read-SqlFile {
	param (
		[Parameter(Mandatory=$true)]
		[string]$Path
	)

	if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
	if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
	if ((Get-Item -LiteralPath $Path).Length -eq 0) { return $null }

	$Content = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
	if ([string]::IsNullOrWhiteSpace($Content)) { return $null }
	return $Content
}
#################################################################
# Older and newer world databases name the creature template entry column
# differently ('id1' vs 'id').  Returns whichever exists on the connection.
function Get-CreatureIdColumn {
	param (
		[Parameter(Mandatory=$true)]
		[string]$ConnectionName
	)

	$Columns = @(Get-TableColumns -TableName "creature" -ConnectionName $ConnectionName)
	foreach ($Column in $Columns) {
		if ($Column -ieq "id1") { return "id1" }
	}
	foreach ($Column in $Columns) {
		if ($Column -ieq "id") { return "id" }
	}
	throw "Could not find an 'id1' or 'id' column in the creature table."
}
#################################################################
# Makes a string safe to use as a Windows folder/file name.  Falls back to
# $Fallback when the name is null, empty or nothing usable is left.
function ConvertTo-SafePathName {
	param (
		[string]$Name,
		[string]$Fallback = "Unknown"
	)

	if ([string]::IsNullOrWhiteSpace($Name)) { return $Fallback }

	$Safe = $Name.Trim()
	# Characters that Windows does not allow in file or folder names
	$Safe = $Safe -replace '[\\/:*?"<>|]', '-'
	# Control characters
	$Safe = $Safe -replace '[\x00-\x1F]', ''
	# Trailing dots and spaces are not allowed on Windows
	$Safe = $Safe.Trim().TrimEnd('.', ' ')
	# Reserved DOS device names
	if ($Safe -match '^(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\..*)?$') {
		$Safe = "_$Safe"
	}
	if ([string]::IsNullOrWhiteSpace($Safe)) { return $Fallback }
	return $Safe
}
#################################################################
#endregion
#################################################################