-- Per-booking fare quotes and explicit two-party Shared Ride proposals.
-- This migration is a schema draft. Apply only after review in a new Supabase project.
-- RLS is enabled with no client policies until audited RPCs and policies are implemented.

create table if not exists public.ride_fare_quotes (
  id uuid primary key default gen_random_uuid(),
  ride_request_id uuid not null references public.ride_requests(id) on delete cascade,
  quote_revision integer not null check (quote_revision > 0),
  service_mode text not null check (service_mode in ('shared', 'private')),
  status text not null default 'offered'
    check (status in ('draft', 'offered', 'accepted', 'declined', 'expired', 'superseded')),
  amount_minor integer not null check (amount_minor >= 0),
  currency char(3) not null default 'EUR',
  own_route_distance_m integer not null check (own_route_distance_m >= 0),
  own_route_duration_s integer not null check (own_route_duration_s >= 0),
  detour_distance_m integer not null default 0 check (detour_distance_m >= 0),
  detour_duration_s integer not null default 0 check (detour_duration_s >= 0),
  fare_breakdown jsonb not null default '{}'::jsonb,
  route_snapshot jsonb not null default '{}'::jsonb,
  pricing_rule_version text not null,
  expires_at timestamptz not null,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  unique (ride_request_id, quote_revision),
  unique (id, ride_request_id),
  check ((status = 'accepted') = (accepted_at is not null))
);

create index if not exists ride_fare_quotes_request_created_idx
  on public.ride_fare_quotes (ride_request_id, created_at desc);

create table if not exists public.shared_match_proposals (
  id uuid primary key default gen_random_uuid(),
  status text not null default 'proposed'
    check (status in ('proposed', 'accepted', 'declined', 'expired', 'cancelled', 'confirmed')),
  expires_at timestamptz not null,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((status = 'confirmed') = (confirmed_at is not null))
);

create table if not exists public.shared_match_proposal_members (
  proposal_id uuid not null references public.shared_match_proposals(id) on delete cascade,
  ride_request_id uuid not null references public.ride_requests(id) on delete cascade,
  fare_quote_id uuid not null,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (proposal_id, ride_request_id),
  unique (proposal_id, fare_quote_id),
  foreign key (fare_quote_id, ride_request_id)
    references public.ride_fare_quotes(id, ride_request_id),
  check (accepted_at is null or accepted_at >= created_at)
);

create index if not exists shared_match_proposals_expiry_idx
  on public.shared_match_proposals (expires_at)
  where status = 'proposed';

create index if not exists shared_match_members_request_idx
  on public.shared_match_proposal_members (ride_request_id);

-- Only one open proposal may hold a booking at a time.
create unique index if not exists shared_match_one_open_proposal_per_request_idx
  on public.shared_match_proposal_members (ride_request_id)
  where accepted_at is null;

alter table public.ride_fare_quotes enable row level security;
alter table public.shared_match_proposals enable row level security;
alter table public.shared_match_proposal_members enable row level security;

-- Deliberately no client policies: access remains denied until audited RPCs are ready.
