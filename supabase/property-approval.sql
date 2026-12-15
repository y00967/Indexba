-- مستشارك: طلبات نشر العقارات والتعليقات مع موافقة الإدارة
create table if not exists public.property_submissions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  city text not null,
  property_type text not null default 'سكني',
  transaction_type text not null default 'sale' check (transaction_type in ('sale','rent')),
  price numeric,
  description text not null default '',
  image_paths text[] not null default '{}',
  status text not null default 'pending' check (status in ('pending','published','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id)
);
alter table public.property_submissions enable row level security;
grant select on public.property_submissions to anon, authenticated;
grant insert, update on public.property_submissions to authenticated;
drop policy if exists "property submissions visible to public or owner or admin" on public.property_submissions;
create policy "property submissions visible to public or owner or admin"
on public.property_submissions for select to anon, authenticated
using (status='published' or (auth.uid()=user_id) or public.is_admin());
drop policy if exists "members submit own property requests" on public.property_submissions;
create policy "members submit own property requests"
on public.property_submissions for insert to authenticated
with check (auth.uid()=user_id and status='pending');
drop policy if exists "admins review property requests" on public.property_submissions;
create policy "admins review property requests"
on public.property_submissions for update to authenticated
using (public.is_admin()) with check (public.is_admin());

create table if not exists public.property_comments (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.property_submissions(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  comment text not null check (char_length(comment) between 1 and 1000),
  status text not null default 'pending' check (status in ('pending','published','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id)
);
alter table public.property_comments enable row level security;
grant select on public.property_comments to anon, authenticated;
grant insert, update on public.property_comments to authenticated;
drop policy if exists "property comments visible after approval" on public.property_comments;
create policy "property comments visible after approval"
on public.property_comments for select to anon, authenticated
using (status='published' or auth.uid()=user_id or public.is_admin());
drop policy if exists "members submit own property comments" on public.property_comments;
create policy "members submit own property comments"
on public.property_comments for insert to authenticated
with check (auth.uid()=user_id and status='pending');
drop policy if exists "admins moderate property comments" on public.property_comments;
create policy "admins moderate property comments"
on public.property_comments for update to authenticated
using (public.is_admin()) with check (public.is_admin());

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('property-images','property-images',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists "public reads approved property images" on storage.objects;
create policy "public reads approved property images" on storage.objects for select to anon, authenticated
using (
  bucket_id='property-images' and (
    (storage.foldername(name))[1]=auth.uid()::text
    or public.is_admin()
    or exists (
      select 1 from public.property_submissions p
      where p.status='published' and name = any(p.image_paths)
    )
  )
);
drop policy if exists "members upload own property images" on storage.objects;
create policy "members upload own property images" on storage.objects for insert to authenticated
with check (bucket_id='property-images' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "owners delete own property images" on storage.objects;
create policy "owners delete own property images" on storage.objects for delete to authenticated
using (bucket_id='property-images' and (storage.foldername(name))[1]=auth.uid()::text);
