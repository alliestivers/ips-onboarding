# IPS Merchant Onboarding & Growth System
### Scope of Work, v2 (December 2, 2026)
Prepared by The Allie Way for Dylan Gaines and the IPS team

---

## 1. The short version

IPS is great at closing merchants. The problems start **after the deal is closed**: applications stall waiting on documents, bank requests go back and forth for weeks, and approved merchants go quiet without anyone noticing. Today, Denise holds all of this together with her inbox, her memory and a lot of hand-typing.

We're going to build IPS a **Merchant Onboarding Portal with a built-in AI assistant**. It:

- **routes every merchant to the right bank and the right document list** automatically, based on business type and funding size,
- gives each merchant **one simple link** to fill out their application and upload each document, so you always know exactly what's in and what's missing,
- **sends the reminders for you, in Denise's voice**, about only the documents still missing,
- **checks every document as it arrives** so problems are caught now, not weeks later at underwriting,
- **drafts responses to bank requests for Denise to approve**, so nothing reaches a merchant without her OK,
- **keeps IRIS up to date** without hand-typing,
- **notices when an installed merchant isn't processing** and reaches out, and
- **keeps happy merchants close** with check-ins, surveys, birthday cards and referral asks, and
- **shows every message in one Conversations view**: what went out, what came back from merchants and banks, and what's waiting on a reply.

Denise goes from doing all the chasing to reviewing and approving. The personal touch IPS is known for stays. It just stops costing her whole day.

**The Allie Way builds, hosts and maintains this for IPS at no charge.** (See Section 9.)

**Why this matters (your estimates from the call):** about 35 approved merchants are not processing at any given time, and IPS averages about $500/month per active merchant. That's roughly **$17,500/month ($210,000/year) in revenue IPS has already earned the right to and isn't collecting.** That number is before counting faster approvals, fewer lost applications, referrals and new services sold to existing merchants.

---

## 2. What we heard

| Today | What it costs |
|---|---|
| The document list changes by business type, funding size and bank. The rules live in Denise's head. | Key-person risk, and slow to train anyone else |
| Applications and document lists go out by email. Merchants send some of it, then go quiet. | Denise follows up 4 to 5 times per deal. Deals sit for weeks or months. |
| Merchants who want 2 to 4 accounts mean 2 to 4 applications typed by hand | Hours of typing, and room for mistakes |
| PDF banks: fill the PDF, load it into DocuSign, send it, collect it, email the package | Lots of handoffs |
| Bank requests arrive by email or ticket. Some are wrong, some ask for documents already sent, some include internal notes. | Denise has to check every one before a merchant sees it, then chase the answer |
| IRIS statuses are updated by hand | The pipeline is never quite current |
| Inactive merchants are found by checking processor dashboards once a month | Up to a month late, and no one reaches out |
| No contact with happy, active merchants | No surveys, thank-yous, birthday cards, referrals or upsells |

**What must not change:** the personal touch. In Dylan's words, "your AI agent can be Denise." Messages come from Denise, sound like Denise, and Denise approves anything sensitive.

---

## 3. How it works: the merchant's experience

1. **Deal closes.** Dylan or Denise clicks **"Start application"** on the merchant. (Or an outside agent submits the deal through their own login. See Section 4.9.)
2. **A few routing questions:** business type, expected monthly funding size, whether they've processed before, how many accounts they want. The system picks the **right bank(s)** and builds the **exact document list** from IPS's rules.
3. **The merchant gets one branded link** ("Your IPS Application") by email and text from Denise. On the page:
   - The application form fills in once and covers every bank they're applying to.
   - **Every document has its own upload slot**, with plain instructions and the option to take a photo with their phone.
   - A **progress bar** shows how much is done ("4 of 7 done!").
   - They can save and come back later.
   - Any other owners get their own invite for their ID and information.
4. **Each document has its own status**, so IPS always knows exactly where things stand:

   `Missing → Received → Checked by AI → Needs a redo → Accepted by Denise`

5. **Reminders name exactly what's missing.** For example: *"Hi Sarah, it's Denise! We're almost there. Just need your March bank statement. Here's the link to upload it: …"* The link goes straight to that one slot. Reminders stop the moment it's uploaded or the merchant replies.
6. **Signatures.** Online banks get the data pushed into their application where possible. PDF banks get their application filled in automatically and sent for e-signature.
7. **Package ready.** When everything is in, Denise gets a one-click "ready to submit" package for each bank. The submission is logged and IRIS is updated.

---

## 4. What we're building

### 4.1 Bank and document rules (Denise's matrix, written down)
- One editable table: **business type × funding size × processing history → eligible banks + required documents.** Each bank can add its own extra documents.
- Base documents every merchant needs: driver's license, voided check, articles of incorporation, 2 to 3 months of bank statements, processing statements (if already processing), EIN letter. Extras by type (e.g., nutra vendor documents) and by size (e.g., P&L and balance sheet at about $250K/month and up).
- Denise or Dylan can change the rules any time without calling us.

### 4.2 Merchant application portal
- Branded IPS page, mobile-first, no password to remember (secure link sign-in).
- One application form that fills every selected bank's application, including the multi-bank cases.
- A separate upload slot and status for each document, progress bar, save and resume, invites for other owners.

### 4.3 AI document check
As each document comes in, the assistant checks that it's the right kind, readable and not expired, that bank statements cover the right months, and that names and business details match the application. It flags problems right away ("This looks like page 1 of 3, can you add the rest?"). **Denise has the final say on every document.**

### 4.4 Follow-up assistant (in Denise's voice)
- Email and text reminders on a set schedule. They name the exact missing items, link to the exact upload slot, and include Denise's Calendly link.
- Written from Denise's real emails, so they sound like her.
- Respects quiet hours and opt-outs. Never sends a duplicate.
- **"Still with us?" check** after a set time: *"Are you still planning to move forward, or do you need more time?"* The answer goes to the rep.
- **"Known slow" switch:** the rep can pause or stretch reminders for deals they know will take longer.
- **Nothing is ever closed automatically.** Stale deals go to a "Decide" list for Dylan and Denise.

### 4.5 Bank request (stipulation) inbox
- The assistant reads bank requests and ticket notices, matches each to the right merchant and marks it "Stips pending."
- It splits the request into separate asks and **flags problems**: documents already on file, asks that don't fit the merchant, internal underwriter comments.
- It **drafts a clean, friendly request to the merchant in Denise's voice** with internal notes removed. **Denise approves, edits or rejects it in one click. Nothing reaches a merchant without her approval.** After that, the follow-up assistant handles the chasing.
- Optional: it drafts Denise's reply to the bank when the bank made a mistake ("Already provided on 11/14, attached again").

### 4.6 IRIS sync
IRIS stays IPS's main system. The portal pushes application data, documents and statuses into IRIS, so the team keeps working where it already does. No double typing.

### 4.7 Approval to install
When a merchant is approved, Jesse is notified automatically, the welcome email goes out, and the merchant gets a link to book their own install and training time. The system tracks **approval → install → first transaction**.

### 4.8 Activation watch and win-back
- **Weekly** check of every installed merchant, replacing the monthly manual check. Sources: the Maverick data already in IRIS, processor APIs or reports, and as a last resort the assistant reading processor dashboards.
- Each merchant is sorted into one of: **Never processed / Stopped / Slowing down / Healthy**, along with the estimated monthly revenue at risk.
- Friendly check-ins from Denise or the rep ("Noticed you haven't run anything yet. Everything OK?").
- Each answer is tagged with a reason: backup account, launch delayed, agent moved them, out of business, or switched for rates. Dylan can finally see why revenue leaks, broken down by agent and by bank.

### 4.9 Agent and partner login
Outside agents who bring IPS deals get their own login. They can **submit a deal, see live status and see what's missing**, so they never have to email Denise "where's my deal?" This makes IPS the easiest office in the industry to send business to.

### 4.10 Merchant love and referrals
- Check-ins at 7 and 30 days, plus a quick satisfaction survey every quarter.
- **Happy merchants get a referral ask automatically.** Unhappy scores alert Dylan right away.
- Thank-you notes, birthday cards (IPS has dates of birth) and holiday cards "from the IPS family," digital or mailed.
- Offers for other IPS services when the timing fits, such as volume growth or an anniversary.

### 4.11 Conversations: every message in one place
One tab where the team sees **everything going out and everything coming in**, with merchants and with banks, without digging through inboxes.

- **Everything the system sends** (emails, texts, reminders, approved bank-request messages) is logged automatically, with delivery status: sent, delivered, bounced, failed, or waiting for Denise's approval.
- **Merchant replies** to texts and emails land in the same thread. Replies still reach Denise's inbox too, so nothing changes for her.
- **Bank emails only, not Denise's whole inbox.** A simple rule in Denise's email forwards only messages from the bank and processor addresses we list (for example, anything from a bank's underwriting domain) into the system. Her personal and other email never comes in.
- **One thread per merchant**, combining the merchant's emails and texts with that merchant's bank emails, plus an **all-messages view** that filters by merchant, bank, email or text, incoming or outgoing, and "needs a reply."
- **Automatic matching:** each message is matched to the right merchant by email address, phone number, business name or bank reference number. Anything it can't match goes to a small "Needs matching" list for Denise.
- **Reply right from the thread.** It's sent from Denise's name and logged automatically.
- **Attachments are filed for you.** If a merchant emails a document instead of uploading it, the assistant files it into the right document slot for Denise to accept.
- **Internal notes** on any thread, which merchants never see.

### 4.12 Denise's command center and Dylan's dashboard
- **Approval queue:** every AI draft and document check waiting for Denise, in one place.
- **Pipeline:** every merchant by stage, **days in stage**, what's missing and stuck-deal alerts.
- **Dylan's dashboard:** applications sent, complete on first submit, approval rate by bank, time to approval, time to first transaction, activation rate, inactive revenue at risk and recovered, results by rep and agent, referrals, survey scores.

### 4.13 "Ask IPS" (later, optional)
An internal assistant that knows IPS's bank rules and past bank requests. Example: *"What does Esquire need for a $300K nutra account?"* It makes training new team members faster and gets Denise's knowledge out of her head.

---

## 5. Guardrails (built in, not optional)
- The AI **never** sends a bank request or underwriter comment to a merchant without Denise's approval.
- The AI **never** closes or kills a deal.
- The AI **never** submits to a bank without a person clicking submit.
- Every message is logged against the merchant. Every automation has an on/off switch and a test mode.
- Merchant messages sound like Denise. We tune them with her until she's happy.

---

## 6. How it's built and hosted
- **Built on The Allie Way platform**, the same system we run our own business on. That includes our follow-up sequences, AI drafts that wait for approval, voice-matched messaging, weekly health scoring and live dashboards. IPS gets its own **private, separated workspace** in it.
- **IRIS CRM stays IPS's main record**, connected through the IRIS API (confirmed in Phase 1).
- **Text and email** go out from Denise's name directly through Twilio (texts) and Mailgun (email), on accounts in IPS's name that we set up and manage. This includes the US carrier registration for business texting and the email authentication settings on IPS's domain.
- **IPS owns its accounts.** Cloud services (Supabase, Twilio, Mailgun, AI usage) are set up in IPS's name and billed to IPS directly, estimated at $75 to $200/month by volume. The Allie Way is added as admin to build and maintain.
- **AI** runs through providers that don't store or train on IPS's data.

---

## 7. Data and security
Merchant applications contain highly sensitive information: IDs, dates of birth, bank statements, voided checks and tax IDs. Our approach:
- Documents are stored in **private, encrypted storage** that only IPS's approved users can reach, through expiring secure links. They are never sent around by email.
- **Role-based access:** merchants see only their own application. Agents see only their own deals. Staff see what their role needs.
- **Activity log** of who viewed, uploaded, approved or sent what.
- **AI providers do not keep or train on the data.**
- **IPS owns its data.** We'll export all of it to IPS on request at any time.
- A data retention period agreed with IPS. We'll also complete any vendor security questionnaire IPS's banks require.

---

## 8. Build phases

| Phase | What you get | Why this order |
|---|---|---|
| **1. Foundation** | IRIS connection confirmed. Denise's rules table built. Activation watch and the inactive-merchant list running weekly. First version of Dylan's dashboard. | Mostly read-only, so low risk. It starts recovering revenue right away and puts a dollar figure on the leak. |
| **2. Onboarding portal** | Routing, the merchant portal with per-document uploads and statuses, the AI document check, the follow-up assistant, the IRIS sync, and the Conversations tab (outgoing messages and merchant replies) | Removes Denise's biggest daily time sink and gets merchants approved faster |
| **3. Underwriting and install** | Bank emails forwarded into Conversations, bank request inbox with Denise's approval queue, automatic status updates, handoff to Jesse | Builds on the voice and rules tuned in Phase 2 |
| **4. Growth** | Merchant love and referrals, the agent login, full dashboard, "Ask IPS" | Turns IPS's merchant base and agent network into growth |

Each phase goes live with a short training session. Denise and Dylan test it before merchants ever see it.

---

## 9. Our partnership
- **No build fee.** The Allie Way builds the system, hosts it and maintains it for IPS.
- **What we ask in return:**
  - A point person (Denise) and about 2 to 3 hours of her time up front for the rules walkthrough and voice samples, then quick reviews while we tune things.
  - Honest feedback as we go.
  - Permission to share results as a case study, plus a testimonial once you're happy with it.
  - **Introductions**, when you're ready, to people in your network this could help.
- **Ownership:** IPS owns its data. The Allie Way owns and runs the platform.
- **Running costs:** IPS pays the cloud services directly (estimated at $75 to $200/month, depending on volume; see the kickoff doc). There's no charge from The Allie Way.

---

## 10. How we'll measure success
We'll measure where things stand before launch, then report monthly:
- Days from "application sent" to "complete package" to "submitted"
- % of applications complete the first time
- Manual follow-ups per deal (most should become one-click approvals)
- Time to resolve bank requests
- Days from approval to first transaction
- Activation rate, and inactive revenue recovered
- Referrals and new services sold to existing merchants
- Hours per week Denise gets back

---

## 11. Not included (for now)
Replacing IRIS, changing banks or processors, marketing and lead generation, and anything the banks do on their side (their underwriting, approval rates, or whether they accept online applications). A fully automatic submit to a bank happens only where that bank's system allows it. Everywhere else, it's a one-click package for Denise.

## 12. What could slow us down
- **IRIS API access.** If IPS's plan doesn't include it, IRIS can usually turn it on. We have workarounds in the meantime.
- **Bank and processor systems vary.** Some send updates by email, and some only show them in their portal.
- **Business texting registration** with US carriers. We'll file it in Phase 1, and email reminders work in the meantime.
- **Denise's time** for the rules walkthrough and voice tuning.

## 13. Next steps
1. IPS checks IRIS API access and answers the question list (sent separately).
2. A 30-minute screen share with Denise to capture the bank and document rules.
3. We confirm the Phase 1 plan and start building.

*The Allie Way · aestivers@allieway.com*
