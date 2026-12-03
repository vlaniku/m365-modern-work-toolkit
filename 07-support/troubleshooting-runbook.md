# Service desk runbook: common Microsoft 365 incidents

Covers: **Technical support** (investigate and resolve incidents, working with experienced colleagues when needed).

Each entry follows the same order: check, fix, and when to escalate.

## A user cannot sign in

- **Check:** run `Get-UserSignInDiagnostics.ps1`. It shows whether the account is enabled, which MFA methods exist, and the error code of the last sign-ins.
- **Fix:** 50126 means reset the password. 50053 means wait or unlock. 50076 or 500121 means MFA, so help register a new method or issue a Temporary Access Pass. 53003 means Conditional Access blocked it, so read which policy in the sign-in log.
- **Escalate:** if the sign-ins come from an unknown country or IP, treat it as a possible compromised account: block sign-in, revoke sessions, and call a senior colleague.

## A user does not receive email

- **Check:** message trace in the Exchange admin center for the sender and the last 48 hours. Check the user's inbox rules and the quarantine.
- **Fix:** release from quarantine, remove a wrong inbox rule, or fix a full mailbox.
- **Escalate:** an inbox rule the user did not make (forwarding to an outside address) is a sign of a compromised account.

## A shared mailbox does not appear in Outlook

- **Check:** does the user have Full Access? Is automapping on?
- **Fix:** add the permission with `New-SharedMailbox.ps1`, or add the mailbox by hand following the [knowledge guide](../04-copilot/knowledge/open-a-shared-mailbox.md).
- **Escalate:** rarely needed.

## Files do not sync in OneDrive

- **Check:** the OneDrive icon status, then the file name and path length against the SharePoint limits (see [06-migration](../06-migration)).
- **Fix:** rename the file, shorten the path, or reset the OneDrive app.
- **Escalate:** if many users of one library have the same problem, it is likely a permissions or library setting.

## A user cannot open a Team or its files

- **Check:** is the user a member of the Team? Is the Team private? Are the files labelled with a sensitivity label that restricts access?
- **Fix:** add them through a Team owner, never directly on the SharePoint site.
- **Escalate:** if the user should not get access, the Team owner decides, not the service desk.

## After every incident

Write down what happened and what fixed it. If it happens three times, it becomes a knowledge guide or a script.
