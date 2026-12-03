# Power Automate: new staff request with approval

A team leader requests an account for a new colleague. The request is approved, then lands in a list that the onboarding script reads. No more requests by email that get lost.

Covers: **Development** (workflows and integrations with Power Automate) and **Automation**.

> Status: design. The exported flow package and screenshots are added once it is built in a test tenant.

## How it fits together

```text
Microsoft Forms request
        |
        v
Power Automate: start and wait for an approval (HR or the location manager)
        |
   approved?  --- no --->  email the requester with the reason
        |
       yes
        v
Add a row to the SharePoint list "New staff"  (FirstName, LastName, Department, JobTitle, Groups, StartDate)
        |
        v
Post a message in the ICT Team channel
        |
        v
New-StaffOnboarding.ps1 reads the list export and creates the accounts
```

## Build steps

1. **SharePoint list** *New staff* in the ICT site, with the columns above plus *Status* (Requested, Approved, Created).
2. **Microsoft Forms** with the same fields, plus the requester's name.
3. **Flow** (automated cloud flow), trigger: *When a new response is submitted* (Forms).
4. *Get response details*.
5. *Start and wait for an approval*, type *Approve/Reject, first to respond*, assigned to the approver group.
6. *Condition* on the outcome:
    - Approve: *Create item* in the list with Status = Approved, then *Post message in a chat or channel* to the ICT Team.
    - Reject: *Send an email* to the requester with the approver's comments.
7. Test with one approved and one rejected request.

## Next step

Replace the manual export with a scheduled run: an Azure Automation runbook reads the approved items through Microsoft Graph, runs the onboarding, and sets Status = Created.
