# RIVO Backend & Shared Ride — Architecture Plan

Status: planning only. This document does not change the live application or connect external services.

## Product principle

RIVO is a taxi service where every customer can choose to share a ride when a compatible passenger is available. Shared Ride is a first-class booking option, not a separate brand or a replacement for a private ride.

At booking, the customer can choose:
- Shared ride: allow a compatible passenger to join, with the fare and any expected detour shown before confirmation.
- Private ride: do not match another passenger.

Never add a second passenger to a confirmed private ride.

## Current prototype

The existing app is a React 19 + Vite 7 frontend. Its README says dispatch, authentication, payments, GPS, notifications and ride persistence are simulated locally. Existing UI should be preserved while real services are introduced behind service interfaces.

## Proposed backend

Use Supabase (managed PostgreSQL, Auth, Realtime and Row Level Security) as the initial backend. Keep business rules in database constraints/RPC or trusted server-side functions; do not rely on browser-only checks for booking, matching, pricing or driver assignment.

No Supabase project has been created and no credentials have been added yet.

## Core data model (first iteration)

- profiles: auth user, display name, phone, role (customer/driver/admin), account status.
- driver_profiles: driver approval status, current availability, vehicle reference.
- vehicles: plate and vehicle details, capacity, active status.
- ride_requests: customer, pickup/dropoff coordinates and labels, requested service mode (shared/private), party size, status, requested time, quoted fare and quote expiry.
- shared_groups: a matched shared trip, assigned driver/vehicle, lifecycle status, maximum passenger capacity.
- shared_group_members: request membership, pickup/dropoff sequence, allocated fare, agreed detour and member status.
- ride_events: append-only lifecycle/audit events.
- driver_locations: latest location with timestamp; access restricted to relevant active rides and dispatch.

Use UUID primary keys, UTC timestamps, numeric coordinates, explicit status enums/check constraints, and created_at/updated_at fields.

## Matching rules — MVP

1. Only match requests that are still searching, opted into shared mode, and are not expired.
2. Compare route direction and pickup/dropoff compatibility using actual road-network route estimates, not straight-line distance alone.
3. Enforce configurable maximum pickup wait, total detour, passenger capacity and service-area constraints.
4. Calculate an independent, route-based fare quote for each booking, including that customer's own route and the incremental detour caused by the paired booking.
5. Show each customer their own final fare and estimated detour; require explicit acceptance from every participant before confirming the shared group.
6. Keep quote revisions and acceptance timestamps auditable; a changed route or price requires renewed acceptance.
7. Confirm the group atomically so the same request cannot be assigned twice.
8. If no compatible match is found before the matching timeout, offer a separately priced private ride; require the customer to opt in. Never silently change the customer's choice.
9. Keep private rides completely outside shared matching.

Initial matching can be a conservative server-side algorithm for one driver and up to two customer bookings. Optimize only after collecting real operational data.

## Security and reliability

- Enable RLS on every customer/driver data table.
- Customers can read only their own profile and ride details for rides they belong to.
- Drivers can read only assigned active rides and the minimum passenger details needed to complete them.
- Admin access must be explicitly authorized and audited.
- Never expose Supabase service-role credentials in Vite client variables.
- Use server-side transactions/constraints to prevent double assignment and duplicate payment actions.
- Store payment provider references and payment status; do not store card numbers or CVV.
- Validate all coordinates, party sizes, state transitions and fare calculations server-side.

## Delivery sequence

1. Create Supabase project and configure environment secrets.
2. Add database migrations, constraints and RLS policies.
3. Implement authenticated customer/driver profiles.
4. Replace local-only ride persistence with backend APIs.
5. Implement private ride dispatch baseline.
6. Implement shared matching, fare allocation and real-time status updates.
7. Add driver location updates and operational/admin tools.
8. Test concurrency, permissions, cancellations, timeouts and failure recovery before production.

## Decisions still required

- Supported passenger capacity per vehicle.
- Maximum detour and pickup wait.
- Whether shared matching is available immediately or only during selected operating hours.
- Fare allocation policy and cancellation/no-show rules.
- Driver onboarding and approval process.
- Payment provider and whether payment is authorized before or after a match.

Do not deploy this plan as production behavior until the business rules, local taxi requirements, privacy obligations and payment flow have been reviewed.


## Shared Ride fare contract (approved product direction)

- Pricing is per customer booking, not an equal split of a combined fare.
- The quote is derived from that customer's own road-network route and the incremental detour attributable to the paired booking.
- Each customer receives a separate quote containing currency, total amount, route distance/time, expected pickup/drop-off detour, quote expiry and pricing-rule version.
- A shared group is not confirmed until every participant has explicitly accepted their own quote and detour.
- If either participant declines or a quote expires, release the proposed pairing safely. Do not alter either customer's selected service mode.
- A Private Ride quote is calculated independently and is shown only as a separate opt-in offer.
- Tariff coefficients are intentionally not hardcoded here. Current frontend prices are prototype/demo values, not a production tariff.
- The browser must never be authoritative for fare calculation or matching. Trusted server-side code calculates and stores immutable quote snapshots.
