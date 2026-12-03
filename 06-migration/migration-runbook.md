# Runbook: file share to SharePoint

Covers: **Implementation and projects** (migrations and technical changes in customer environments).

## Before

1. **Inventory.** List the shares, their owners and the department each belongs to.
2. **Scan.** Run `Test-SharePointMigrationReadiness.ps1` on each share. Send the CSV to the owner.
3. **Clean up with the owner.** Rename blocked names, shorten deep folder paths, archive what nobody has opened in years.
4. **Design the target.** One Team or SharePoint site per department, permissions through groups, never per person.
5. **Plan the cutover.** Agree a date, and tell people the share becomes read-only that day.
6. **Pilot.** Move one small share first and let its users test for a week.

## During

1. Make the source share read-only.
2. Copy with the SharePoint Migration Tool or Migration Manager. Keep the original dates and authors where the tool allows.
3. Check the tool's report for failed items. Fix and copy them again.

## After

1. Spot-check: open ten random files, compare folder counts and sizes with the scan.
2. Send users a short how-to: where the files are now, how to sync them, how to share safely.
3. Keep the old share read-only for 30 days, then archive it.
4. Record the change (see [docs/change-record-template.md](../docs/change-record-template.md)).

## Rollback

The source stays untouched and read-only until sign-off, so rollback is: make the share writable again and tell users to keep working there.
