alter table public.posts
  add column if not exists privacy text not null default 'public',
  add column if not exists privacy_user_ids uuid[] not null default '{}';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.posts'::regclass
      and conname = 'posts_privacy_check'
  ) then
    alter table public.posts
      add constraint posts_privacy_check
      check (privacy in ('public', 'friends', 'close_friends', 'dont_show_to', 'only_show_to', 'only_me'));
  end if;
end
$$;
