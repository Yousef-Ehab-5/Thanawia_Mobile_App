# Final cost breakdown for your approval (Phase 9)

**Nothing below has been bought or created.** Prices were checked on 3 Dec 2026 against the vendors' own pages unless marked *unverified*. US dollars, before tax (VAT or card fees may apply). Re-check each price on the day you pay.

## 1. The proposed stack

| Need | Choice | Source of the figures |
|---|---|---|
| Database, auth, storage, realtime | **Supabase Pro**, new project, Frankfurt | supabase.com/pricing |
| Backups | Daily backups, 7 days (included). **No PITR initially** | supabase.com/docs/guides/platform/backups |
| Dashboards hosting | **Cloudflare Pages Free** (3 projects, direct upload) | developers.cloudflare.com/pages/platform/limits |
| Transactional e-mail | **Resend Free** (custom SMTP in Supabase) | resend.com/pricing |
| Domain | One domain, three dashboard subdomains | *unverified*: price depends on the domain and registrar |
| Android | Google Play Console | one-time fee |
| iOS | Apple Developer Program, cloud macOS builds | yearly fee |

## 2. Recurring and one-time costs

| Item | Monthly | Yearly / once | Notes |
|---|---|---|---|
| Supabase Pro plan, **production in its own organization** | **$25** | $300 | Includes $10 a month of compute credit, which covers one Micro compute instance (the production project). Spend cap on (default) |
| Production compute (Micro) | $0 | | Covered by the credit |
| Daily backups (7 days) | $0 | | Included in Pro |
| Point-in-time recovery | **$0 (not enabled)** | | Optional later: about $100 a month for 7 days (and it replaces daily backups) |
| Cloudflare Pages (3 sites) | $0 | $0 | Free plan: 500 builds a month, 20,000 files and 25 MiB per file per site; our sites are 45 to 47 files, 44 MB, no file over 20 MB |
| Cloudflare DNS, SSL, DDoS protection | $0 | $0 | Free plan |
| Resend Free | $0 | $0 | 3,000 e-mails a month, **100 a day**, 3 domains |
| Domain | about $1 | **about $10 to $15** | *Unverified typical `.com` price*; renewal prices can differ. **Ownership of `thanawia.com` is unresolved** (`identifiers.md`) |
| Google Play Console | | **$25 once** | Third-party summaries; confirm on Google's page |
| Apple Developer Program | | **$99 a year** | Third-party summaries; confirm on Apple's page. Organization enrolment needs a D-U-N-S number |
| Cloud macOS builds (Codemagic) | $0 | $0 | 500 free macOS minutes a month for a personal account; $0.095 a minute beyond (Codemagic docs). A few builds a month stay inside the free minutes |
| Error monitoring (Sentry Developer) | $0 | $0 | Not integrated yet; separate approval |

### Totals

| | Amount |
|---|---|
| **Monthly, fixed** | **$25** (Supabase Pro) |
| **First year** | $300 (Supabase) + about $12 (domain) + $99 (Apple) + $25 (Google, once) = **about $436** |
| **Following years** | about **$411** (Supabase, domain, Apple) |
| Cash needed on day one | $25 (Supabase) + domain + $25 (Google when you publish) + $99 (Apple when you publish) |

### If you keep the development project in the **same** organization as production

Additional projects on a Pro organization add their full compute cost: the development project (Micro) adds **$10 a month**, so the monthly total becomes **$35**. Putting production alone in a new organization keeps it at $25 and keeps member access and billing separate. The existing development project and all its records stay untouched either way. (If the development project is on a free organization it may be paused by Supabase after a period of inactivity: check its plan before relying on it.)

## 3. What can raise the bill, and the trigger for each

| Item | Extra cost | Trigger to add it |
|---|---|---|
| Resend Pro (50,000 e-mails a month, no daily limit) | +$20 a month | The daily cap of 100 is being reached (many sign-ups in a day), or the monthly 3,000 |
| Supabase compute Small (instead of Micro) | +$5 a month net of the credit (Small is $15) | Slow screens or high database load at real volume (measure first) |
| Point-in-time recovery, 7 days | +$100 a month | **Triggers in `backup-recovery-plan.md` §3**: for example the first center beyond the pilot, or cash receipts that cannot be re-created from paper records |
| Apple/Google fees | as listed | When you publish |
| Sentry Team | about $26 a month (secondary source) | If the free 5,000 errors a month is not enough |
| Extra storage or egress | usage-based | Photos are limited to 2 MB each and listing photos only; unlikely at pilot size |

## 4. What you are approving

1. Supabase Pro in a new organization, Frankfurt, spend cap on, **no PITR**.
2. A domain you own (decision pending on `thanawia.com`).
3. Cloudflare (free), Resend (free).
4. Store accounts when you are ready to publish.
5. Identifiers `com.thanawia.app` (Android and iOS) and `com.thanawia.app.dev` for development builds, **subject to the domain-ownership answer** in `identifiers.md`.

Approve each in writing (for example "approved: items 1 and 3"); I will not create or pay for anything before that.
