# Data retention and deletion

> **[LEGAL DRAFT] [RELEASE BLOCKER]** This is a proposed minimum-data schedule, not a statement of current implementation. Counsel, security, provider contracts, and Nima must approve it. The final Persian privacy policy must match the implemented data flows.

## Principles

- Collect only data required for a visible feature, security, billing, or a documented legal obligation.
- Prefer on-device storage. Do not persist precise location by default.
- Separate direct identifiers from analytics and use random, resettable identifiers.
- Encrypt transport, restrict staff access, log privileged access, and keep secrets out of the app package.
- Apply deletion to primary storage promptly and let encrypted backups age out on a documented cycle.
- Never place purchase tokens, email addresses, coordinates, or support content in general analytics logs.

## Proposed schedule

| Data | Proposed source/storage | Working retention | Deletion/event | Approval needed |
|---|---|---|---|---|
| Precise foreground location | Device memory; map request | Current request/session only; no history by default | End session/request | Map provider + privacy review |
| Search/map query and coarse area | Provider and transient app logs | No app-side retention; provider term governs | Provider schedule | Provider contract/policy |
| Local favorites/itinerary/settings | Device | Until user clears it or uninstalls | In-app clear control and Android removal | Product QA |
| Cloud itinerary/account, if added | Approved backend | Active account, then 30-day deletion queue | User deletion or account closure | Legal + backend evidence |
| Purchase token/transaction reference | Restricted entitlement service | While entitlement/service exists plus legally required financial/fraud period | Pseudonymize/delete after approved period | Myket + Iranian accountant/counsel |
| Entitlement state and product ID | Device and entitlement service | While needed to restore purchase | Service closure/account resolution | Myket + legal |
| Crash diagnostics without direct identifiers | Approved processor | 30 days | Automatic expiry | Security + processor |
| Security/audit logs | Restricted logging system | 90 days; longer only for an active incident | Automatic expiry/incident hold release | Security + legal |
| Support email and attachments | Support mailbox | 24 months after ticket closure | Mailbox deletion workflow | Legal + support |
| Privacy request evidence | Restricted case record | Period required to prove handling; proposed 3 years | Scheduled expiry | Iranian counsel |
| Consent/policy acceptance record, if required | Restricted backend | Approved limitation period | Scheduled expiry | Iranian counsel |
| Backups | Encrypted backup store | Rolling maximum 30 days | Expiry; restore process reapplies tombstones | Operations |

Do not select a statutory period by guess. The financial, tax, consumer, consent, and dispute periods remain **[EXTERNAL APPROVAL]** items for qualified Iranian counsel/accounting advice.

## Required controls

- A Persian in-app privacy entry visible before collection and from Settings.
- Just-in-time location explanation before the Android permission prompt.
- Foreground location only unless a separately documented feature justifies more.
- Controls to clear local history, favorites, itinerary, and cached map data.
- A documented email workflow for access, correction, deletion, and objection requests.
- Identity verification proportionate to the request; never ask for unnecessary identity documents.
- A deletion register containing request ID, dates, systems checked, exceptions, and completion, but not deleted content.
- Processor inventory with purpose, fields, country/region, contract, retention, sub-processors, breach contact, and exit plan.
- Quarterly access review and restore test; annual retention review; review on every new SDK.

## Request workflow

1. Acknowledge the request through `Nima1991zare@gmail.com`; do not promise a deadline until counsel confirms the applicable period.
2. Verify control of the relevant email/account or purchase reference with minimum necessary data.
3. Search device-independent systems: backend, support, logs, billing references, processors, and backups.
4. Export, correct, restrict, or delete as applicable. Record a reason and expiry for any legal hold.
5. Confirm completion and explain data controlled independently by Myket or the map provider.
6. Reapply deletion tombstones after any backup restoration.

## Launch evidence

- [ ] Actual data-flow diagram matches the release build and every SDK.
- [ ] Android permissions and network destinations are inventoried from the signed artifact.
- [ ] Provider agreements and privacy links are archived.
- [ ] Retention jobs have automated tests and an owner.
- [ ] A deletion test proves removal from primary systems and expiry from backups.
- [ ] Privacy copy names the selected map, hosting, analytics, and crash providers.
