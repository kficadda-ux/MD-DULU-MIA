create table if not exists public.message_typing (
  sender_id uuid not null references auth.users(id) on delete cascade,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  updated_at timestamptz not null default now(),
  primary key (sender_id, recipient_id),
  check (sender_id <> recipient_id)
);

alter table public.message_typing enable row level security;

create or replace function public.message_typing_friends(first_user uuid, second_user uuid)
returns boolean
language sql
stable
set search_path = ''
as $$
  select auth.uid() in (first_user, second_user)
    and exists (
    select 1
    from public.friendships as friendship_row
    where to_jsonb(friendship_row)->>'status' = 'accepted'
      and (
        (
          coalesce(
            to_jsonb(friendship_row)->>'requester_id',
            to_jsonb(friendship_row)->>'user_id',
            to_jsonb(friendship_row)->>'sender_id'
          ) = first_user::text
          and coalesce(
            to_jsonb(friendship_row)->>'addressee_id',
            to_jsonb(friendship_row)->>'friend_id',
            to_jsonb(friendship_row)->>'receiver_id'
          ) = second_user::text
        )
        or (
          coalesce(
            to_jsonb(friendship_row)->>'requester_id',
            to_jsonb(friendship_row)->>'user_id',
            to_jsonb(friendship_row)->>'sender_id'
          ) = second_user::text
          and coalesce(
            to_jsonb(friendship_row)->>'addressee_id',
            to_jsonb(friendship_row)->>'friend_id',
            to_jsonb(friendship_row)->>'receiver_id'
          ) = first_user::text
        )
      )
  );
$$;

revoke all on function public.message_typing_friends(uuid, uuid) from public, anon;
grant execute on function public.message_typing_friends(uuid, uuid) to authenticated;

drop policy if exists "Participants can view typing status" on public.message_typing;
create policy "Participants can view typing status"
  on public.message_typing for select
  to authenticated
  using (
    (auth.uid() = sender_id or auth.uid() = recipient_id)
    and public.message_typing_friends(sender_id, recipient_id)
  );

drop policy if exists "Users can publish their own typing status" on public.message_typing;
create policy "Users can publish their own typing status"
  on public.message_typing for insert
  to authenticated
  with check (
    auth.uid() = sender_id
    and public.message_typing_friends(sender_id, recipient_id)
  );

drop policy if exists "Users can update their own typing status" on public.message_typing;
create policy "Users can update their own typing status"
  on public.message_typing for update
  to authenticated
  using (auth.uid() = sender_id and public.message_typing_friends(sender_id, recipient_id))
  with check (
    auth.uid() = sender_id
    and public.message_typing_friends(sender_id, recipient_id)
  );

drop policy if exists "Users can clear their own typing status" on public.message_typing;
create policy "Users can clear their own typing status"
  on public.message_typing for delete
  to authenticated
  using (auth.uid() = sender_id);

grant select, insert, update, delete on public.message_typing to authenticated;
