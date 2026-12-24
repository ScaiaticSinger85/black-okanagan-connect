-- Run in a fresh Supabase project's SQL editor. Do not run over an existing production schema.
begin;
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null check(length(display_name) between 1 and 100),
 username text not null unique check(username ~ '^[a-z0-9_.]{1,30}$'),
 bio text not null default '' check(length(bio)<=400), location text not null,
 interests text[] not null default '{}', occupation text, organization text, website text, avatar_url text,
 visibility text not null default 'public' check(visibility in ('public','members','private')), demo boolean not null default false check(not demo)
);
create table public.admin_users (user_id uuid primary key references auth.users(id) on delete cascade);
create table public.items (
 id uuid primary key default gen_random_uuid(), kind text not null check(kind in ('post','question','event','food','business','job','workshop','resource','group','organization','spotlight')),
 title text not null check(length(title) between 1 and 150), body text not null check(length(body) between 1 and 5000), category text not null, location text not null,
 author_id uuid not null references public.profiles(id) on delete cascade, author_name text not null, created_at timestamptz default now() not null,
 demo boolean not null default false check(not demo), image text, alt text, meta jsonb not null default '{}', image_urls text[] not null default '{}' check(cardinality(image_urls)<=4),
 status text not null default 'active' check(status in ('active','removed')), verified boolean not null default false
);
create table public.comments (
 id uuid primary key default gen_random_uuid(), item_id uuid not null references public.items(id) on delete cascade,
 author_id uuid not null references public.profiles(id) on delete cascade, author_name text not null,
 body text not null check(length(body) between 1 and 3000), parent_id uuid references public.comments(id) on delete cascade, created_at timestamptz not null default now()
);
create table public.reviews (
 id uuid primary key default gen_random_uuid(), item_id uuid not null references public.items(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade, author_name text not null,
 rating smallint not null check(rating between 1 and 5), body text not null check(length(body)<=3000), created_at timestamptz not null default now(),
 unique(item_id,user_id)
);
create table public.reactions (item_id uuid references public.items(id) on delete cascade, user_id uuid references public.profiles(id) on delete cascade, type text check(type in ('like','save','rsvp','interested','going','join','join_request','request','member','applied','attend','follow')), primary key(item_id,user_id,type));
create table public.follows (follower_id uuid references public.profiles(id) on delete cascade, target_id uuid references public.profiles(id) on delete cascade, primary key(follower_id,target_id), check(follower_id<>target_id));
create table public.blocks (blocker_id uuid references public.profiles(id) on delete cascade, blocked_id uuid references public.profiles(id) on delete cascade, primary key(blocker_id,blocked_id), check(blocker_id<>blocked_id));
create table public.messages (id uuid primary key default gen_random_uuid(), sender_id uuid not null references public.profiles(id) on delete cascade, recipient_id uuid not null references public.profiles(id) on delete cascade, body text not null check(length(body) between 1 and 3000), read boolean not null default false, created_at timestamptz default now(), check(sender_id<>recipient_id));
create table public.notifications (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade, body text not null, read boolean not null default false, created_at timestamptz default now());
create table public.reports (id uuid primary key default gen_random_uuid(), reporter_id uuid not null references public.profiles(id) on delete cascade, target_id uuid not null, target_type text not null, reason text not null check(length(reason) between 1 and 2000), status text not null default 'open' check(status in ('open','resolved')), created_at timestamptz not null default now());
create index items_kind_idx on public.items(kind,status,created_at desc);
create index messages_participant_idx on public.messages(sender_id,recipient_id,created_at desc);
create index comments_item_idx on public.comments(item_id,created_at);
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.admin_users where user_id=auth.uid())$$;
create or replace function public.is_blocked(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.blocks where (blocker_id=a and blocked_id=b) or (blocker_id=b and blocked_id=a))$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon,authenticated;
revoke all on function public.is_blocked(uuid,uuid) from public;
grant execute on function public.is_blocked(uuid,uuid) to anon,authenticated;
do $$declare t text; begin foreach t in array array['profiles','admin_users','items','comments','reviews','reactions','follows','blocks','messages','notifications','reports'] loop execute format('alter table public.%I enable row level security',t); end loop; end$$;
create policy profile_read on public.profiles for select using ((visibility='public' or (visibility='members' and auth.uid() is not null) or id=auth.uid() or public.is_admin()) and not public.is_blocked(auth.uid(),id));
create policy profile_insert on public.profiles for insert to authenticated with check(id=auth.uid());
create policy profile_update on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy admin_read on public.admin_users for select to authenticated using(user_id=auth.uid());
create policy item_read on public.items for select using ((status='active' or author_id=auth.uid() or public.is_admin()) and not public.is_blocked(auth.uid(),author_id));
create policy item_insert on public.items for insert to authenticated with check(author_id=auth.uid() and not verified and status='active');
create policy item_update on public.items for update to authenticated using(author_id=auth.uid() or public.is_admin()) with check(author_id=auth.uid() or public.is_admin());
create policy item_delete on public.items for delete to authenticated using(author_id=auth.uid() or public.is_admin());
create function public.protect_item() returns trigger language plpgsql set search_path='' as $$begin
 if not public.is_admin() and (new.verified is distinct from old.verified or new.status is distinct from old.status or new.author_id is distinct from old.author_id) then raise exception 'Only administrators can change listing status or verification.'; end if;
 return new; end$$;
create trigger protect_item before update on public.items for each row execute function public.protect_item();
create policy comment_read on public.comments for select using (exists(select 1 from public.items where id=item_id) and not public.is_blocked(auth.uid(),author_id));
create policy comment_insert on public.comments for insert to authenticated with check(author_id=auth.uid() and exists(select 1 from public.items where id=item_id and status='active'));
create policy comment_delete on public.comments for delete to authenticated using(author_id=auth.uid() or public.is_admin());
create policy review_read on public.reviews for select using (exists(select 1 from public.items where id=item_id) and not public.is_blocked(auth.uid(),user_id));
create policy review_insert on public.reviews for insert to authenticated with check(user_id=auth.uid() and exists(select 1 from public.items where id=item_id and status='active'));
create policy review_delete on public.reviews for delete to authenticated using(user_id=auth.uid() or public.is_admin());
create policy reaction_read on public.reactions for select using(user_id=auth.uid() or (type='like' and exists(select 1 from public.items where id=item_id) and not public.is_blocked(auth.uid(),user_id)));
create policy reaction_insert on public.reactions for insert to authenticated with check(user_id=auth.uid() and exists(select 1 from public.items where id=item_id and status='active'));
create policy reaction_delete on public.reactions for delete to authenticated using(user_id=auth.uid());
create policy follows_read on public.follows for select using(not public.is_blocked(auth.uid(),follower_id) and not public.is_blocked(auth.uid(),target_id));
create policy follows_insert on public.follows for insert to authenticated with check(follower_id=auth.uid() and not public.is_blocked(follower_id,target_id));
create policy follows_delete on public.follows for delete to authenticated using(follower_id=auth.uid());
create policy blocks_read on public.blocks for select to authenticated using(blocker_id=auth.uid());
create policy blocks_insert on public.blocks for insert to authenticated with check(blocker_id=auth.uid());
create policy blocks_delete on public.blocks for delete to authenticated using(blocker_id=auth.uid());
create policy message_read on public.messages for select to authenticated using(auth.uid() in (sender_id,recipient_id) and not public.is_blocked(sender_id,recipient_id));
create policy message_insert on public.messages for insert to authenticated with check(sender_id=auth.uid() and not read and not public.is_blocked(sender_id,recipient_id));
create policy message_update on public.messages for update to authenticated using(recipient_id=auth.uid() and not public.is_blocked(sender_id,recipient_id)) with check(recipient_id=auth.uid() and not public.is_blocked(sender_id,recipient_id));
create function public.protect_message() returns trigger language plpgsql set search_path='' as $$begin if new.id<>old.id or new.sender_id<>old.sender_id or new.recipient_id<>old.recipient_id or new.body<>old.body or new.created_at<>old.created_at then raise exception 'Only read status may be changed';end if;return new;end$$;
create trigger protect_message before update on public.messages for each row execute function public.protect_message();
create policy notification_read on public.notifications for select to authenticated using(user_id=auth.uid());
create policy notification_update on public.notifications for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create function public.protect_notification() returns trigger language plpgsql set search_path='' as $$begin if new.id<>old.id or new.user_id<>old.user_id or new.body<>old.body or new.created_at<>old.created_at then raise exception 'Only read status may be changed';end if;return new;end$$;
create trigger protect_notification before update on public.notifications for each row execute function public.protect_notification();
create policy report_read on public.reports for select to authenticated using(reporter_id=auth.uid() or public.is_admin());
create policy report_insert on public.reports for insert to authenticated with check(reporter_id=auth.uid() and status='open');
create policy report_update on public.reports for update to authenticated using(public.is_admin()) with check(public.is_admin());
create function public.notify_activity() returns trigger language plpgsql security definer set search_path='' as $$declare recipient uuid; note text; begin
 if tg_table_name='messages' then recipient:=new.recipient_id; note:='You received a new message.';
 elsif tg_table_name='follows' then recipient:=new.target_id; note:='A member started following you.';
 elsif tg_table_name='comments' then select author_id into recipient from public.items where id=new.item_id; if recipient=new.author_id then return new;end if;note:='Someone commented on your post.';
 elsif tg_table_name='reactions' and new.type='like' then select author_id into recipient from public.items where id=new.item_id; if recipient=new.user_id then return new;end if;note:='Someone liked your post.';
 end if;
 if recipient is not null then insert into public.notifications(user_id,body) values(recipient,note);end if;return new;end$$;
create trigger message_notify after insert on public.messages for each row execute function public.notify_activity();
create trigger follow_notify after insert on public.follows for each row execute function public.notify_activity();
create trigger comment_notify after insert on public.comments for each row execute function public.notify_activity();
create trigger reaction_notify after insert on public.reactions for each row execute function public.notify_activity();
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('community-media','community-media',true,5242880,array['image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
create policy media_upload on storage.objects for insert to authenticated with check(bucket_id='community-media' and (storage.foldername(name))[1]=auth.uid()::text);
create policy media_delete on storage.objects for delete to authenticated using(bucket_id='community-media' and (storage.foldername(name))[1]=auth.uid()::text);
-- Public bucket: only images intended for public use should be uploaded. Use a separate private bucket for private attachments.
alter publication supabase_realtime add table public.items,public.comments,public.messages,public.notifications;
commit;
