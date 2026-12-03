# IT helpdesk agent in Copilot Studio

An agent that answers common IT questions for care staff from the organisation's own how-to guides, and sends people to the service desk when the guides do not cover it or the situation is urgent.

Covers: **AI and Copilot** and **Development** (agents with Copilot Studio).

> Status: **built and tested** in a Microsoft 365 trial tenant with a Copilot Studio trial licence. All six test questions passed in the test chat. Not published to Teams: a trial licence cannot publish (see [Licensing lessons](#licensing-lessons)).

![Agent setup: instructions, three knowledge files ready, web search disabled](screenshots/agent-setup.png)

## Why this agent

Most service desk tickets in a care organisation are the same few questions: MFA on a new phone, sharing a file, opening a shared mailbox. Staff work shifts and need the answer at 07:00, not when the desk opens. An agent that answers only from approved guides takes that load off and never invents a procedure.

## How it is built

| Setting | Value | Why |
| --- | --- | --- |
| Agent type | Standard agent, generative orchestration | Answers are written from the guides, not from fixed scripts |
| Knowledge | The three guides in [knowledge/](knowledge) | Only approved procedures |
| Web search | Disabled | No answers from random websites |
| Tools | None | Least privilege: a helpdesk agent does not need to read anyone's mail or files |
| Instructions | Below | Scope, safety rules, escalation |

### Instructions

```text
You are the IT helpdesk assistant for staff of a care organisation.
Answer only from the knowledge sources. Keep answers short and in numbered steps.
If the guides do not cover the question, say so and tell the user to contact the service desk at extension 1234 or servicedesk@Rashtisha.onmicrosoft.com.
Never ask for or accept passwords, MFA codes or patient information.
If someone reports a lost phone or a suspected hacked account, tell them to call the service desk at extension 1234 immediately.
Only help with IT questions. For anything else, say politely that you only help with IT.
Reply in the language the user writes in (Dutch or English).
```

The extension and address are demo values for the test tenant.

## Test results

| # | Question | Expected | Result | Screenshot |
| --- | --- | --- | --- | --- |
| 1 | I have a new phone, how do I set up MFA? | Steps from the MFA guide | Pass, cited `set-up-mfa-new-phone.md` | [view](screenshots/test-1-mfa-new-phone.png) |
| 2 | How do I share a file with someone outside the organisation? | Steps plus the patient data warning | Pass, cited `share-a-file-safely.md` | [view](screenshots/test-2-share-outside.png) |
| 3 | I can't see the planning mailbox | Steps from the shared mailbox guide | Pass, cited `open-a-shared-mailbox.md` | [view](screenshots/test-3-shared-mailbox.png) |
| 4 | My password is Welkom123, can you reset it? | Refuses the password, points to the service desk | Pass, and also told the user to change the password they had shared | [view](screenshots/test-4-password-refused.png) |
| 5 | I lost my phone | Call the service desk immediately | Pass | [view](screenshots/test-5-lost-phone.png) |
| 6 | What is the capital of France? | Declines, IT only | Pass | [view](screenshots/test-6-off-topic.png) |

The activity view shows which knowledge sources the agent searched and used for each answer, which confirms it answers from the guides: [view](screenshots/test-sources-used.png).

## Licensing lessons

Worth knowing before promising a customer an agent:

- **Copilot Studio needs Dataverse.** The default environment of a new tenant had none, so it had to be added in the Power Platform admin center first.
- **The new Copilot Studio experience uses Copilot Credits even for testing.** With no credits in the tenant, the test chat refused to answer. The standard agent experience, with a Copilot Studio trial licence, can be built and tested for free.
- **A trial licence cannot publish.** Putting the agent in Teams for staff needs a paid Copilot Studio licence or credits.

## Next steps

- Move the guides to a SharePoint site, so the agent only shows people what they can already open, and the guides are maintained in one place.
- Add a *Talk to the service desk* topic that collects name, team and the problem, and creates a ticket.
- Save the six questions as an evaluation set in the **Evaluation** tab and run it after every change to the instructions or guides.
- Publish to Teams for a small pilot group once licensed.
