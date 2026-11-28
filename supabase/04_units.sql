-- Chicken Nova — units + lower units (kg/g, l/ml, dozen/tray/packet/pcs).
-- RUN AFTER 02_profit_inventory.sql and 03_receipt_purchase.sql, in Supabase → SQL Editor.
-- Safe to re-run.

-- 1) pack size (pcs per tray / packet) and finer stock precision (250 g = 0.250 kg)
alter table public.inventory_items add column if not exists pack_size numeric(10,2) not null default 1;
alter table public.inventory_items alter column qty type numeric(12,3);

-- 2) recipe unit. null = same unit as the stock item.
alter table public.recipe_items add column if not exists unit text;

-- 3) tidy existing free-text stock units onto the fixed list
update public.inventory_items set unit = case lower(trim(coalesce(unit,'')))
  when 'kg' then 'kg' when 'kgs' then 'kg' when 'kilo' then 'kg'
  when 'g' then 'g' when 'gm' then 'g' when 'gram' then 'g' when 'grams' then 'g'
  when 'l' then 'l' when 'ltr' then 'l' when 'litre' then 'l' when 'liter' then 'l'
  when 'ml' then 'ml'
  when 'dozen' then 'dozen' when 'doz' then 'dozen'
  when 'tray' then 'tray'
  when 'packet' then 'packet' when 'pkt' then 'packet' when 'box' then 'packet'
  when 'pcs' then 'pcs' when 'pc' then 'pcs' when 'piece' then 'pcs' when 'pieces' then 'pcs' when 'nos' then 'pcs'
  else unit end;

-- 4) unit helpers (base units: g, ml, pcs)
create or replace function public.unit_factor(u text, pack numeric)
returns numeric language sql immutable as $$
  select case lower(coalesce(u,''))
    when 'kg' then 1000 when 'g' then 1
    when 'l' then 1000 when 'ml' then 1
    when 'dozen' then 12 when 'pcs' then 1
    when 'tray' then greatest(coalesce(pack,1),1)
    when 'packet' then greatest(coalesce(pack,1),1)
    else null end
$$;

create or replace function public.unit_family(u text)
returns text language sql immutable as $$
  select case lower(coalesce(u,''))
    when 'kg' then 'w' when 'g' then 'w'
    when 'l' then 'v' when 'ml' then 'v'
    when 'dozen' then 'c' when 'pcs' then 'c' when 'tray' then 'c' when 'packet' then 'c'
    else null end
$$;

-- multiply a qty in from_u by this to get the qty in to_u; 1 if same / unknown / not convertible
create or replace function public.unit_ratio(from_u text, to_u text, pack numeric)
returns numeric language sql immutable as $$
  select case
    when from_u is null or lower(from_u) = lower(coalesce(to_u,'')) then 1
    when public.unit_family(from_u) is not null
         and public.unit_family(from_u) = public.unit_family(to_u)
      then public.unit_factor(from_u, pack) / public.unit_factor(to_u, pack)
    else 1 end
$$;

-- 5) sale trigger: food cost + stock deduction now convert recipe unit -> stock unit
create or replace function public.fn_order_item_cost_and_stock()
returns trigger language plpgsql as $$
declare
  food_cost numeric(10,2);
begin
  select coalesce(sum(r.qty_per_plate * public.unit_ratio(r.unit, i.unit, i.pack_size) * i.unit_cost), 0)
    into food_cost
  from public.recipe_items r
  join public.inventory_items i on i.id = r.inventory_item_id
  where r.menu_item_id = NEW.menu_item_id;
  NEW.cost := food_cost;

  update public.inventory_items i
  set qty = greatest(0, i.qty - r.qty_per_plate * public.unit_ratio(r.unit, i.unit, i.pack_size) * NEW.qty)
  from public.recipe_items r
  where r.menu_item_id = NEW.menu_item_id
    and i.id = r.inventory_item_id
    and i.owner_id = NEW.owner_id;

  return NEW;
end $$;
