# Supabase setup — RIVO

Status: preparation only. No Supabase project is connected to this repository.

## What this migration provides

The first migration creates the initial relational model for customer profiles, drivers, vehicles, ride requests, shared groups, group membership, ride events and driver locations. The second migration adds per-booking fare quote revisions and explicit shared-match proposals. Both migrations add validation constraints and indexes.

Row Level Security (RLS) is enabled on every table. There are deliberately no client access policies in this first migration, so the browser cannot read or write these tables yet. This is a fail-closed foundation, not a production-ready API.

## Before applying

1. Create a Supabase project for RIVO.
2. Keep the database password and service-role key private.
3. Review both ordered migrations in `supabase/migrations/`, including the fare quote and proposal schema.
4. Apply it to the new project using the Supabase SQL editor or Supabase CLI.
5. Do not add a service-role key to Vite or any `VITE_*` variable.

## Still required before the app can use the database

- A second migration with role-aware RLS policies and safe profile provisioning. Users must not be able to grant themselves driver or admin roles.
- Server-side transactional functions for booking, shared matching, accepting/rejecting, cancellation and fare quotes. Matching must lock/claim requests atomically to prevent double assignment.
- Per-booking fare quote history: each quote stores route distance/time, detour, amount in minor currency units, currency, expiry, pricing-rule version, status and accepted_at. A changed offer creates a new quote revision; never overwrite an already accepted quote.
- A shared match must collect explicit acceptance of each participant's own fare and detour before atomically confirming the group. A decline/timeout releases the proposal without changing the selected service mode.
- The second migration is schema groundwork only. Active-proposal exclusivity, two-member maximum, route compatibility and all-or-nothing acceptance still require audited transactional RPCs; do not expose direct client writes.
- Authentication screens and session handling.
- A secure server-side driver location update path and access limited to relevant active rides.
- Payment provider integration; store provider references and status only, never card numbers or CVV.
- Automated tests for permissions, concurrent matching, private-ride isolation, capacity, cancellations and timeouts.
- Production review of taxi operating rules, privacy obligations and payment requirements.

## Product invariants

- Shared matching only considers requests explicitly created with `service_mode = 'shared'`.
- Private requests must never enter a shared group.
- A shared group is limited to at most two customer bookings in the MVP. Vehicle passenger capacity remains separately configurable; each booking's `party_size` must fit the actual vehicle and legal configuration.
- Every customer receives an independent route-based fare quote, including their own route and the incremental detour attributable to the other booking.
- Every customer must see and accept their own fare and expected detour before a shared match is confirmed.
- A Private Ride is never eligible for matching and is never silently substituted for a Shared Ride.
- Current UI prices and matching flow are demo-only until tariff configuration and trusted backend functions exist.
- If matching times out, offer a separately priced private option; never silently convert the request.
