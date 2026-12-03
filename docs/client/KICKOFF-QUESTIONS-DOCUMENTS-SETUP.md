# IPS Onboarding System: Everything We Need From You

Dylan and Denise, thank you again for the time on the call. We're excited to build this for IPS!

This one document has **everything we need from you** to get started:

1. **Account setup:** the services the system runs on
2. **IRIS API check**
3. **Questions** for Dylan, Denise, Jesse and your domain manager
4. **Documents and info to gather**
5. **Costs**

Rough answers and "not sure" are completely fine. Answer what's easy, and we'll cover the rest on a quick call. If it's easier, we can do the whole account setup together on **one 30-minute screen share**. Just tell us a time.

> **Please don't email or text us real merchant documents, IDs, card numbers, passwords or account numbers.** Black out names and numbers on any examples. We only need to see what things look like, not whose they are.

**Where to add us:** whenever a step says "invite Allie," use **aestivers@allieway.com**.

---

## Part 1: Account setup (Dylan)

The system runs on a few cloud services. **They're set up in IPS's name and billed to IPS's card**, so IPS owns its accounts and its data. You add The Allie Way as an admin so we can build and maintain everything. Each service bills you directly, and we turn on spending limits and alerts everywhere.

**For each account, first check: do you already have one?** If you do, it's quicker. Just add us.

**Before you start:** use a shared company email for these accounts (for example, `admin@yourdomain.com`), not a personal inbox. That way the accounts never depend on one person.

### 1. Supabase: database and secure document storage
*Do you already have a Supabase account?* ☐ Yes ☐ No

- **If yes:** go to your organization's **Settings → Team → Invite member**, enter **aestivers@allieway.com**, and choose the **Owner** role.
- **If no:**
  1. Sign up at **supabase.com** with the IPS company email.
  2. Create an organization named **IPS** and choose the **Pro** plan.
  3. Add the company card under **Billing**.
  4. Invite **aestivers@allieway.com** as **Owner** (Settings → Team → Invite member).
  5. You don't need to create a project. We'll do that.

### 2. Twilio: text messages to merchants
*Do you already have a Twilio account?* ☐ Yes ☐ No
*If yes, is IPS already registered there for business texting (A2P 10DLC)?* ☐ Yes ☐ No ☐ Not sure

- **If yes:** in the Twilio Console, open the account menu (top right) → **Manage users** → **Invite user**. Enter **aestivers@allieway.com** and choose the **Administrator** role. If IPS is already registered for texting, we can skip the registration step.
- **If no:**
  1. Sign up at **twilio.com** with the IPS company email.
  2. Upgrade from the free trial by adding the company card under **Billing**.
  3. Invite **aestivers@allieway.com** as **Administrator** (as above).
  4. We'll handle the texting registration and the phone number. We just need the business info in Part 1, item 6.

### 3. Mailgun: email reminders and notifications
*Do you already have a Mailgun account?* ☐ Yes ☐ No
*If yes, is a sending domain already set up and verified?* ☐ Yes ☐ No ☐ Not sure

- **If yes:** go to **Account settings → Users → Invite user**, enter **aestivers@allieway.com**, and choose the **Admin** role. If a domain is already verified, we can skip the domain setup.
- **If no:**
  1. Sign up at **mailgun.com** with the IPS company email and choose the **Basic** plan or higher.
  2. Add the company card.
  3. Invite **aestivers@allieway.com** as **Admin** (as above).
  4. We'll set up the sending domain. It needs a few domain settings (see item 5).

### 4. Anthropic (Claude): the AI assistant
*Do you already have an Anthropic Console (Claude API) account?* ☐ Yes ☐ No
*(A regular Claude chat subscription is different. This is the developer account.)*

- **If yes:** go to **Settings → Members → Invite**, enter **aestivers@allieway.com**, and choose **Admin**.
- **If no:**
  1. Sign up at **console.anthropic.com** with the IPS company email and create an organization named **IPS**.
  2. Add the company card under **Settings → Billing**.
  3. Invite **aestivers@allieway.com** as **Admin**.

### 5. Your website domain: email settings
*Who manages the IPS website domain, and with which company (GoDaddy, Cloudflare, Google, Namecheap, etc.)?* ______________

We'll send a few settings to add to your domain. This is what makes reminder emails land in the inbox, not spam. Either:
- ☐ your domain person adds the settings we send (about 10 minutes), **or**
- ☐ you give Allie delegate access to the domain's settings (GoDaddy and Cloudflare both have a "Delegate access" or "Members" option; please don't share your login).

### 6. Business info for texting registration
Phone carriers require every business that texts customers to register. We'll file it fast. It has to be in IPS's name. **Skip this if Twilio already shows IPS as registered.**
- Legal business name, **exactly** as it appears on the IRS EIN letter
- EIN
- Business address and phone number
- Website URL
- Business type (LLC, corporation, etc.)
- An authorized contact: name, title, email and phone
- How merchants agree to receive texts from IPS today, e.g., a checkbox on the application or a line in your terms. If there's nothing yet, we'll add it to the new application.

### 7. Email forwarding (Denise, later; we'll walk you through it)
For the Conversations view, we'll set up one rule in Denise's email that forwards **only messages from the banks and processors** into the system. Her other email stays private. It takes about 10 minutes. We just need to know who manages her email account (question 22 for Denise below).

---

## Part 2: IRIS API check (Dylan, Denise or Chris, as an admin)

This decides how we connect everything to IRIS.
1. Log in to IRIS CRM (now called NMI Merchant Central) as an admin.
2. Look in **Settings** (or your user/profile menu) for **API**, **Open API** or **API Tokens**.
3. **If it's there:** tell us. **Don't create or send us a token yet.** We'll set up a secure way to connect.
4. **Either way, please ask IRIS/NMI support:**
   - "Does our plan include Open API access? If not, what does it take to turn it on, and is there a cost?"
   - "Can the API upload and download documents on a lead or merchant?"
   - "Do you offer webhooks, so another system is notified when a lead's status changes, a document is uploaded or an e-signature is completed?"
   - "Is there a limit on how many file uploads a web form can have?"
   - "What exactly does our Maverick Payments integration sync? Can data go from IRIS to Maverick, or only from Maverick into IRIS?"

---

## Part 3: Questions

### For Dylan

**About IPS**
1. What's your title? What does Chris handle?
2. About how many applications do you send per month, and how many get approved?
3. Where do leads come from, and how do they get into IRIS today? (What is "Billing"?)
4. Who should be able to log into the new system, and what should each person see? (For example: Dylan sees everything, reps see only their own deals.)

**Banks and processors**

5. Please list every bank and processor you submit to. For each one: does it use an online application or a PDF, is there a portal or dashboard you log into, and who is your contact there?
6. Do Maverick or Nexio offer IPS an API for submitting applications or pulling processing reports? Who should we ask?
7. Is "Solero" Celero?
8. Are there any banks or processors IPS is adding or dropping soon?

**Outside agents**

9. How many outside agents send you deals, and how do they send them today?
10. Would they use a login where they submit a deal and see its live status? Should agents see a merchant's documents, or only the status?

**Growth and retention**

11. What other services or products could you offer merchants who are already processing with you?
12. What happens when a merchant refers someone? Is there a referral reward?
13. Birthday and holiday cards: digital, mailed, or both? Is a team photo available for the cards?
14. Are merchant dates of birth stored in IRIS for every merchant, or only some?

**Data and security**

15. Do any of your banks have rules for vendors or software that handle merchant information? Have you ever filled out a security questionnaire for a bank?
16. Do you have a written information security or data retention policy? (Fine if not.)
17. How long should merchant documents be kept after approval or after a deal is declined?
18. Do you or the team use any AI tools today? For what?

**Money (rough numbers are fine)**

19. Your estimate was about $500/month average revenue per active merchant. Could you check that against your residuals? It helps us measure the win from re-activating merchants.
20. Roughly how many merchants are actively processing with IPS right now?

### For Denise

**Your bank and document rules (the heart of the system)**
1. How do you decide which bank a merchant goes to and which documents they need? Write it down roughly, or we'll capture it on a **30-minute screen share**. Your choice.
2. What funding-size cutoffs change the document list? You mentioned about $250K/month needs a P&L and balance sheet. Are there other cutoffs?
3. Which business types need extra documents, and which ones?
4. Which banks require months of processing history before they'll take a merchant?
5. When there's more than one owner, what does each owner need to provide?
6. When a merchant wants 2 to 4 accounts, how do you choose the combination of banks?

**How you work today**

7. Which IRIS statuses do you use? Please list them in order.
8. Which bank PDF applications already fill in automatically from IRIS, and which don't yet?
9. About how many hours a week go to chasing documents and answering bank requests?
10. How many times do you usually follow up, and how far apart, before a deal goes on the "is this still happening?" list?
11. What do you use DocuSign for besides bank PDFs?

**Your voice**

12. Is there anything you'd never want a reminder to say, or a tone you can't stand in automated messages?
13. What name and email should reminders come from? Should replies go to your current inbox?

**Bank requests (stipulations)**

14. Which banks put the actual request in the email? Which ones only say "you have a new ticket," so you have to log in to read it?
15. What email address do bank requests and ticket notices go to: your inbox or a shared one?
16. What are the most common requests you get, and which ones are usually mistakes?

**Inactive merchants**

17. Which processors tell you when a merchant stops processing, and which don't?
18. Where do you check processing activity today for each processor? (IRIS, a dashboard, or a report.)

**Tools**

19. Email system: Gmail/Google Workspace, Outlook/Microsoft 365, or something else?
20. Do you text merchants today? From what phone or app?

**Conversations view (one place to see every message)**

21. Which email addresses or domains do bank and processor messages come from (underwriting, ticket notices, relationship managers)? We'll forward only those into the system, not your whole inbox.
22. Who manages your email account? (If you use Microsoft 365, an admin may need to allow forwarding outside the company.)
23. Who else should see the Conversations view: Dylan, Jesse, reps? Should reps see only their own merchants?
24. When a merchant replies, should it still also show up in your inbox as it does now? (We'll assume yes unless you say otherwise.)

### For Jesse (15 minutes when he's free)
1. How do you find out a merchant has been approved?
2. Which gateway(s) do you set up?
3. How do you schedule install and training, and how long does an install take?
4. How do you know whether a merchant actually started processing after install?

---

## Part 4: Documents and info to gather

Please black out merchant names, numbers and personal details on everything.

**Business info**
- [ ] Legal business name and EIN (as on the IRS letter); business address, phone and website (Part 1, item 6)
- [ ] Logo and brand colors (for the merchant portal and emails)

**How the process works today**
- [ ] Denise's bank and document rules, written roughly, or schedule the 30-minute screen share
- [ ] The current document-request email and list you send merchants
- [ ] Your IPS generic application (fillable PDF)
- [ ] One PDF application from each bank that still uses PDFs
- [ ] Screenshots of the IRIS web form (pre-app), the lead page and the status list
- [ ] Any checklists, notes or cheat sheets Denise works from

**Examples (names blacked out)**
- [ ] 10 to 20 of Denise's real emails: "here's your application," document reminders and check-ins (this is how we capture her voice)
- [ ] 5 to 10 bank requests (stipulations), including the frustrating ones
- [ ] Jesse's welcome email
- [ ] A recent "approved, not processing" list (the Maverick export Dylan mentioned)

**Lists**
- [ ] Every bank and processor, with application type (online or PDF), contact, and the email addresses or domains they send from
- [ ] Other services you could offer existing merchants
- [ ] Who needs a login, and their role
- [ ] Outside agents who might use the agent login (names and emails can come later)

---

## Part 5: Costs

**There's no charge from The Allie Way.** We're building and maintaining this system for IPS. The only costs are the cloud services above, which bill IPS directly based on usage:

| Service | What it does for IPS | Estimated cost |
|---|---|---|
| **Supabase** | Secure database, encrypted document storage and the system's behind-the-scenes logic | About $25/month |
| **Twilio** | Text reminders and check-ins from Denise | About $5 to $15/month, plus about 1¢ per text, plus a small one-time registration fee |
| **Mailgun** | Email reminders and notifications | About $15 to $35/month depending on volume |
| **Anthropic (AI)** | Document checks and drafting messages | About $20 to $100/month depending on volume |
| **Mailed cards** (optional) | Birthday and holiday cards | About $2 to $4 per card, only if you want physical cards |

**Expected total: about $75 to $200 a month**, mostly depending on how many texts and applications go through. Spending limits and alerts are turned on for every account.

---

## Your checklist

**Dylan**
- [ ] Part 1: Set up or share the Supabase, Twilio, Mailgun and Anthropic accounts (or book the 30-minute screen share)
- [ ] Part 1: Domain manager contact, plus the business info for texting registration
- [ ] Part 2: IRIS API check
- [ ] Part 3: Your questions
- [ ] Part 4: Maverick inactive export and the lists

**Denise**
- [ ] Part 3: Your questions
- [ ] Part 4: Example emails, bank requests, applications and screenshots
- [ ] Book the 30-minute rules screen share

**Jesse**
- [ ] Part 3: His 4 questions and the welcome email

Thank you both! Once these are in, we'll get building.

The Allie Way Team · aestivers@allieway.com
