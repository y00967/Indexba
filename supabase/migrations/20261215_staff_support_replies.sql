-- مستشارك: تمكين موظفي الدعم النشطين من قراءة رسائل الدعم والرد عليها.
-- نفّذ هذا الملف مرة واحدة في Supabase SQL Editor.
create or replace function public.is_active_staff()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.admin_staff s
    where s.user_id = auth.uid()
      and s.active = true
  );
$$;

grant execute on function public.is_active_staff() to authenticated;

alter table public.contact_messages enable row level security;

drop policy if exists "Active staff can read support messages" on public.contact_messages;
create policy "Active staff can read support messages"
on public.contact_messages
for select
to authenticated
using (public.is_active_staff());

drop policy if exists "Active staff can reply to support messages" on public.contact_messages;
create policy "Active staff can reply to support messages"
on public.contact_messages
for update
to authenticated
using (public.is_active_staff())
with check (public.is_active_staff());

-- يضمن أن الموظف يستطيع التحقق من تعيينه النشط دون الاطلاع على تعيينات الآخرين.
alter table public.admin_staff enable row level security;
drop policy if exists "Users can read their own staff assignment" on public.admin_staff;
create policy "Users can read their own staff assignment"
on public.admin_staff
for select
to authenticated
using (user_id = auth.uid());
