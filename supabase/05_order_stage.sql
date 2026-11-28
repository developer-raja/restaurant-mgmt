-- Chicken Nova — order stage: new orders start In progress, then are marked Completed.
-- Separate from payment status (paid / unpaid). RUN in Supabase → SQL Editor. Safe to re-run.

-- existing orders were already served: backfill them as completed
alter table public.orders add column if not exists stage text not null default 'completed';
alter table public.orders add column if not exists completed_at timestamptz;

-- from now on a new order starts in progress
alter table public.orders alter column stage set default 'in_progress';

alter table public.orders drop constraint if exists orders_stage_check;
alter table public.orders add constraint orders_stage_check check (stage in ('in_progress', 'completed'));

update public.orders set completed_at = created_at where stage = 'completed' and completed_at is null;
