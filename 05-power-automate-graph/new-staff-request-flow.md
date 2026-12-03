# Power Automate: new staff request with approval

A team leader requests an account for a new colleague. The request is approved, then lands in a list that the onboarding script reads. No more requests by email that get lost.

Covers: **Development** (workflows and integrations with Power Automate) and **Automation**.

> Status: built and tested in a Microsoft 365 trial tenant, with one approved and one rejected request.

![Approved run](screenshots/flow-run-approved.png)

## How it fits together

```text
Microsoft Forms request (internal only, names recorded)
        |
        v
Power Automate: start and wait for an approval (the location manager)
        |
   approved?  --- no --->  email the requester with the reason
        |
       yes
        v
Add a row to the SharePoint list "New staff" (Status = Approved)
        |
        v
Post a message in the team's Planning channel
        |
        v
New-StaffOnboarding.ps1 reads the list export and creates the accounts
```

## What was built

| Part | Setup |
| --- | --- |
| Form | *New staff request*: first name, last name, department, job title, start date. All required. Only people in the organisation can respond, and their names are recorded. |
| List | *New staff* in the Team Wijkzorg Utrecht site: First name, Last name, Department, Job title, Start date, Status (Requested, Approved, Rejected, Created). |
| Trigger | Forms: *When a new response is submitted*, then *Get response details*. |
| Approval | *Start and wait for an approval*, Approve/Reject, first to respond. The title is the new colleague's name; the details carry department, job title, start date and the requester. |
| Approved | SharePoint *Create item* with Status = Approved, then Teams *Post message in a chat or channel* as Flow bot in the Planning channel. |
| Rejected | Outlook *Send an email (V2)* to the requester. The body holds only the approver's comment, read with this expression: `first(body('Start_and_wait_for_an_approval')?['responses'])?['comments']` |

## Test results

| Test | Result |
| --- | --- |
| Approve "Anna de Vries, Wijkverpleegkundige" | Approved in 44 seconds. Row added to the list with Status Approved, message posted in Planning. The email step was skipped. |
| Reject "Tom Bakker, Helpende" with the comment "Position already filled" | Email sent to the requester: "Reason: Position already filled". The list and Teams steps were skipped. |

| Approved | Rejected |
| --- | --- |
| ![List item](screenshots/sharepoint-list-item.png) | ![Rejection email](screenshots/rejection-email.png) |
| ![Teams post](screenshots/teams-post.png) | ![Approval with comment](screenshots/approval-request.png) |

The rejected run: [flow-run-rejected.png](screenshots/flow-run-rejected.png).

## What I fixed during testing

- **Names ran together** ("Annade Vries") in the approval title, because two dynamic values sat next to each other with no space. Fixed by adding the space.
- **The rejection email showed the full response summary** (approver, dates, outcome) instead of the reason. Replaced it with the expression above, so the requester only sees the comment.
- **The Forms trigger started with an invalid connection.** The connection had to be created again with the tenant admin account.
- **The first approval in a new tenant is slow to appear**, because the Approvals backend is set up on first use. Later ones arrived within seconds.

## Next steps

- Format the approval details as separate lines with labels. Right now they show as one run-on line.
- Add a Groups column and pass it to the onboarding script.
- Replace the manual export with a scheduled run: an Azure Automation runbook reads the approved items through Microsoft Graph, runs the onboarding, and sets Status = Created.
