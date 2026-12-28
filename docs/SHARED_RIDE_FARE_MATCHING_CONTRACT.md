# RIVO Shared Ride — Fare Quote & Matching Contract

Status: implementation contract for the backend; not yet deployed.

## Booking intent

Each ride request has an immutable customer choice: `shared` or `private`. Only `shared` requests may enter a shared-match proposal. A private request must never be attached to a shared group.

## Individual fare quote

A quote belongs to exactly one ride request and one quote revision. Required snapshot fields:

- ride_request_id, quote_revision, status, created_at, expires_at, accepted_at;
- amount_minor, currency;
- own_route_distance_m, own_route_duration_s;
- detour_distance_m, detour_duration_s;
- pricing_rule_version and a structured breakdown of fare components;
- route/provider metadata sufficient to audit how the quote was produced.

The quote is calculated by trusted server-side code from road-network routes. It must not be calculated or trusted from browser-supplied totals. Tariff coefficients remain configuration, not constants invented in this contract.

## Shared proposal lifecycle

1. Find a compatible second request only when both requests are active, unexpired and explicitly `shared`.
2. Calculate each customer's quote independently, including the incremental detour attributable to the paired booking.
3. Create a proposal with one quote per participant and a bounded expiry.
4. Display each customer their own total and expected detour.
5. Record acceptance against the exact quote revision. Any revised amount or detour invalidates the previous acceptance.
6. Confirm only when all participants have accepted, within one database transaction that locks/claims both requests and validates capacity and state again.
7. If declined, expired, cancelled or no longer compatible, release the proposal and return eligible requests to shared search or a clear terminal state. Never change service mode automatically.
8. A separately calculated Private Ride offer is a new explicit choice, not a fallback mutation.

## MVP invariants

- Maximum two customer bookings per shared group.
- Passenger capacity is checked separately against the assigned vehicle's verified/legal capacity and each booking's party_size.
- A ride request can belong to at most one active group/proposal at a time.
- All state transitions and quote acceptances are auditable.
- No payment card data is stored by RIVO.

## Current frontend boundary

The React prototype now exposes Shared Ride and Private Ride selection. It still uses local demo prices and a simulated matching/driver lifecycle. It does not yet create server-backed bookings, find another real customer, calculate live shared detours, or collect multi-party quote acceptance. Do not represent the current demo as a live taxi dispatch service.
