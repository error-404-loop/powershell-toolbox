<#
.SYNOPSIS
  Exports a staff phone book from Active Directory to CSV and/or HTML.
.DESCRIPTION
  Pulls enabled AD users with name, title, department, office phone,
  mobile, email, manager (resolved to a display name) and office, and
  writes them to a CSV file and/or a simple searchable HTML table you
  can drop on an intranet page. Read-only - changes nothing in AD.
  Requires the ActiveDirectory module (RSAT).
.PARAMETER SearchBase
  Optional distinguished name of the OU to start from. Defaults to the
  whole domain.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\ADPhoneBook.csv.
.PARAMETER HtmlPath
  Path for the HTML export. Defaults to .\ADPhoneBook.html.
  Pass an empty string to skip one of the two outputs.
.EXAMPLE
  .\Export-ADPhoneBook.ps1
.EXAMPLE
  .\Export-ADPhoneBook.ps1 -SearchBase "OU=Staff,DC=contoso,DC=com" -HtmlPath ""
#>
[CmdletBinding()]
param(
    [string]$SearchBase,
    [string]$CsvPath  = ".\ADPhoneBook.csv",
    [string]$HtmlPath = ".\ADPhoneBook.html"
)

Import-Module ActiveDirectory

$params = @{
    Filter     = { Enabled -eq $true }
    Properties = 'Title', 'Department', 'telephoneNumber', 'MobilePhone',
                 'EmailAddress', 'Manager', 'Office'
}
if ($SearchBase) { $params.SearchBase = $SearchBase }

$users = Get-ADUser @params |
    Where-Object { $_.DistinguishedName -notlike '*OU=Service Accounts*' }

$book = foreach ($user in $users) {
    $managerName = $null
    if ($user.Manager) {
        $managerName = (Get-ADUser -Identity $user.Manager).Name
    }
    [PSCustomObject]@{
        Name        = $user.Name
        Title       = $user.Title
        Department  = $user.Department
        OfficePhone = $user.telephoneNumber
        Mobile      = $user.MobilePhone
        Email       = $user.EmailAddress
        Manager     = $managerName
        Office      = $user.Office
    }
}
$book = $book | Sort-Object Name

if ($CsvPath) {
    $book | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "CSV written to $CsvPath ($($book.Count) entries)" -ForegroundColor Green
}

if ($HtmlPath) {
    $rows = foreach ($entry in $book) {
        "<tr><td>$($entry.Name)</td><td>$($entry.Title)</td><td>$($entry.Department)</td>" +
        "<td>$($entry.OfficePhone)</td><td>$($entry.Mobile)</td><td>$($entry.Email)</td>" +
        "<td>$($entry.Manager)</td><td>$($entry.Office)</td></tr>"
    }
    $html = @"
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Phone Book</title>
<style>body{font-family:Segoe UI,Arial,sans-serif}table{border-collapse:collapse}
td,th{border:1px solid #ccc;padding:4px 8px}input{margin-bottom:10px;padding:4px;width:300px}</style>
</head><body>
<input id="q" type="text" placeholder="Search..." onkeyup="filterRows()">
<table id="book"><thead><tr><th>Name</th><th>Title</th><th>Department</th><th>Office Phone</th>
<th>Mobile</th><th>Email</th><th>Manager</th><th>Office</th></tr></thead>
<tbody>$($rows -join "`n")</tbody></table>
<script>function filterRows(){var q=document.getElementById('q').value.toLowerCase();
document.querySelectorAll('#book tbody tr').forEach(function(r){
r.style.display=r.textContent.toLowerCase().includes(q)?'':'none';});}</script>
</body></html>
"@
    $html | Set-Content -Path $HtmlPath -Encoding UTF8
    Write-Host "HTML written to $HtmlPath" -ForegroundColor Green
}

$book
