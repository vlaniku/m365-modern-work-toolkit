# Microsoft 365 Copilot rollout checklist

Covers: **AI and Copilot** (configuration, testing and implementation).

Copilot works with what each user can already open. Most of the rollout work is therefore permissions and data hygiene, not the AI itself.

## 1. Prepare

- [ ] Run `Get-CopilotReadinessReport.ps1` from [03-security-governance](../03-security-governance) and save the report.
- [ ] Make public groups and Teams private where the content is not for everyone.
- [ ] Remove guest accounts that are no longer needed.
- [ ] Make sure every member has MFA registered.
- [ ] Publish sensitivity labels, so confidential and patient files are marked.
- [ ] Check that "Anyone with the link" sharing is restricted for sensitive sites.

## 2. Pilot

- [ ] Choose a pilot group of 10 to 25 people from different roles (care, planning, office).
- [ ] Assign Copilot licences through a group, not one by one.
- [ ] Give a short training: what Copilot is good at, how to check its answers, what not to paste in.
- [ ] Collect feedback after two and four weeks: what saved time, what went wrong.
- [ ] Test on purpose: ask Copilot about HR or patient topics as a normal user and confirm it shows nothing they should not see.

## 3. Roll out

- [ ] Extend in waves, by department.
- [ ] Track use in the Copilot usage reports in the Microsoft 365 admin center.
- [ ] Reassign unused licences after 60 days.
- [ ] Keep a short internal page of good prompts per role.

## 4. Agents

- [ ] Start with one agent with a clear, narrow job, such as the [IT helpdesk agent](copilot-studio-helpdesk-agent.md).
- [ ] Agree who owns each agent and its knowledge sources.
