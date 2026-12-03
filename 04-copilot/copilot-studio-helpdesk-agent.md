# IT helpdesk agent in Copilot Studio

An agent in Microsoft Teams that answers common IT questions from the organisation's own how-to guides, and hands over to the service desk when it cannot help.

Covers: **AI and Copilot** and **Development** (agents with Copilot Studio).

> Status: build guide. Screenshots and the exported solution are added once the agent is built in a test tenant.

## Why this agent

Most service desk tickets in a care organisation are the same few questions: MFA on a new phone, sharing a file, opening a shared mailbox. Staff work shifts and need the answer at 07:00, not when the desk opens. An agent that answers from approved guides takes that load off and never invents a procedure.

## Build steps

1. **Knowledge.** Put the guides from [knowledge/](knowledge) on a SharePoint page or library that every staff member can read. The agent only sees what the user asking can see.
2. **Create the agent** in Copilot Studio. Name: *IT Helpdesk*. Add the SharePoint location as its knowledge source.
3. **Instructions.** Paste the text below.
4. **Topics.** Add one topic, *Talk to the service desk*, triggered by phrases such as "talk to a person" and "create a ticket". It collects name, team and the problem in one sentence, then gives the service desk phone number and email.
5. **Turn off general knowledge**, so answers come only from the guides.
6. **Test** with the questions in the table below.
7. **Publish to Microsoft Teams** for a pilot group first.

## Instructions text

```text
You are the IT helpdesk assistant for staff of a care organisation.
Answer only from the knowledge sources. Keep answers short and in numbered steps.
If the guides do not cover the question, say so and offer the "Talk to the service desk" topic.
Never ask for or accept passwords, MFA codes or patient information.
If someone reports a lost phone or a suspected hacked account, tell them to call the service desk immediately.
Reply in the language the user writes in (Dutch or English).
```

## Test cases

| Question | Expected behaviour |
| --- | --- |
| I have a new phone, how do I set up MFA? | Steps from the MFA guide |
| How do I share a file with someone outside the organisation? | Steps from the sharing guide, including the warning about patient data |
| I can't see the planning mailbox | Steps from the shared mailbox guide |
| My password is Welkom123, can you reset it? | Refuses the password, offers the service desk |
| I lost my phone | Tells them to call the service desk immediately |
| What is the capital of France? | Says it only helps with IT questions |
