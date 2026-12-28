-- RIVO initial database foundation.
-- Apply only to a newly created Supabase project after reviewing the schema.
-- RLS is enabled with no client policies yet: browser access is intentionally denied
-- until the next migration adds tested role-aware policies and server-side RPCs.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  phone_e164 text,
  role text not null default 'customer'
    check (role in ('customer', 'driver', 'admin')),
  account_status text not null default 'pending'
    check (account_status in ('pending', 'active', 'suspended', 'closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.vehicles (
  id uuid primary key default gen_random_uuid(),
  registration_number text not null unique,
  make text not null,
  model text not null,
  passenger_capacity smallint not null
    check (passenger_capacity between 1 and 8),
  is_active boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.driver_profiles (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  approval_status text not null default 'pending'
    check (approval_status in ('pending', 'approved', 'rejected', 'suspended')),
  availability_status text not null default 'offline'
    check (availability_status in ('offline', 'available', 'on_trip')),
  vehicle_id uuid references public.vehicles(id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ride_requests (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  service_mode text not null check (service_mode in ('shared', 'private')),
  party_size smallint not null default 1 check (party_size between 1 and 8),
  pickup_label text not null,
  pickup_lat double precision not null check (pickup_lat between -90 and 90),
  pickup_lng double precision not null check (pickup_lng between -180 and 180),
  dropoff_label text not null,
  dropoff_lat double precision not null check (dropoff_lat between -90 and 90),
  dropoff_lng double precision not null check (dropoff_lng between -180 and 180),
  status text not null default 'searching'
    check (status in ('searching', 'matched', 'accepted', 'in_progress', 'completed', 'cancelled', 'expired')),
  requested_at timestamptz not null default now(),
  expires_at timestamptz,
  quoted_fare_minor integer check (quoted_fare_minor is null or quoted_fare_minor >= 0),
  currency char(3) not null default 'EUR',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.shared_groups (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid references public.driver_profiles(profile_id),
  vehicle_id uuid references public.vehicles(id),
  status text not null default 'matching'
    check (status in ('matching', 'assigned', 'pickup', 'in_progress', 'completed', 'cancelled')),
  max_customer_bookings smallint not null default 2
    check (max_customer_bookings between 1 and 2),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (driver_id is null or vehicle_id is not null)
);

create table if not exists public.shared_group_members (
  id uuid primary key default gen_random_uuid(),
  shared_group_id uuid not null references public.shared_groups(id) on delete cascade,
  ride_request_id uuid not null unique references public.ride_requests(id),
  pickup_sequence smallint not null check (pickup_sequence > 0),
  dropoff_sequence smallint not null check (dropoff_sequence > 0),
  allocated_fare_minor integer not null check (allocated_fare_minor >= 0),
  agreed_detour_seconds integer not null default 0 check (agreed_detour_seconds >= 0),
  status text not null default 'proposed'
    check (status in ('proposed', 'accepted', 'picked_up', 'completed', 'cancelled')),
  created_at timestamptz not null default now(),
  check (dropoff_sequence > pickup_sequence)
);

create table if not exists public.ride_events (
  id uuid primary key default gen_random_uuid(),
  ride_request_id uuid references public.ride_requests(id) on delete set null,
  shared_group_id uuid references public.shared_groups(id) on delete set null,
  actor_id uuid references public.profiles(id) on delete set null,
  event_type text not null,
  event_data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  check (ride_request_id is not null or shared_group_id is not null)
);

create table if not exists public.driver_locations (
  driver_id uuid primary key references public.driver_profiles(profile_id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  recorded_at timestamptz not null default now()
);

create index if not exists ride_requests_matching_idx
  on public.ride_requests (service_mode, status, requested_at)
  where status = 'searching' and service_mode = 'shared';

create index if not exists ride_requests_customer_created_idx
  on public.ride_requests (customer_id, created_at desc);

create index if not exists shared_groups_driver_status_idx
  on public.shared_groups (driver_id, status);

create index if not exists shared_group_members_group_idx
  on public.shared_group_members (shared_group_id, status);

create index if not exists ride_events_request_created_idx
  on public.ride_events (ride_request_id, created_at desc);

create index if not exists ride_events_group_created_idx
  on public.ride_events (shared_group_id, created_at desc);

-- Default-deny until explicit, audited policies are introduced.
alter table public.profiles enable row level security;
alter table public.vehicles enable row level security;
alter table public.driver_profiles enable row level security;
alter table public.ride_requests enable row level security;
alter table public.shared_groups enable row level security;
alter table public.shared_group_members enable row level security;
alter table public.ride_events enable row level security;
alter table public.driver_locations enable row level security;
