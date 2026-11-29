-- TeamKo Supabase PostgreSQL Schema
-- Run this script in the Supabase SQL Editor to set up tables, indexes,
-- auth profile sync, and Row Level Security (RLS) policies.

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Core tables
-- -----------------------------------------------------------------------------

create table if not exists public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  kind text not null default 'shared' check (kind in ('local', 'shared')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  version integer not null default 1,
  deleted_at timestamptz
);

create table if not exists public.workspace_members (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  role text not null check (role in ('owner', 'administrator', 'member', 'viewer')),
  joined_at timestamptz not null default now(),
  primary key (workspace_id, user_id)
);

create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  name text not null,
  description text not null default '',
  icon text,
  status text not null default 'active'
    check (status in ('active', 'paused', 'completed', 'archived')),
  priority text not null default 'normal'
    check (priority in ('low', 'normal', 'high', 'urgent')),
  starts_at timestamptz,
  due_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  version integer not null default 1,
  deleted_at timestamptz
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  project_id uuid references public.projects(id) on delete set null,
  parent_task_id uuid references public.tasks(id) on delete cascade,
  title text not null,
  description text not null default '',
  status text not null default 'backlog'
    check (status in ('backlog', 'todo', 'in_progress', 'in_review', 'completed')),
  priority text not null default 'normal'
    check (priority in ('low', 'normal', 'high', 'urgent')),
  due_at timestamptz,
  created_by uuid references public.users(id) on delete set null,
  modified_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  version integer not null default 1,
  deleted_at timestamptz
);

create table if not exists public.task_assignees (
  task_id uuid not null references public.tasks(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  assigned_at timestamptz not null default now(),
  primary key (task_id, user_id)
);

create table if not exists public.task_comments (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks(id) on delete cascade,
  author_id uuid not null references public.users(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  version integer not null default 1,
  deleted_at timestamptz
);

create table if not exists public.task_tags (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  name text not null,
  color text,
  unique (workspace_id, name)
);

create table if not exists public.task_tag_assignments (
  task_id uuid not null references public.tasks(id) on delete cascade,
  tag_id uuid not null references public.task_tags(id) on delete cascade,
  primary key (task_id, tag_id)
);

create table if not exists public.activity_logs (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  task_id uuid references public.tasks(id) on delete set null,
  actor_id uuid references public.users(id) on delete set null,
  action text not null,
  details_json jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  task_id uuid references public.tasks(id) on delete set null,
  kind text not null,
  payload_json jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table if not exists public.saved_views (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  name text not null,
  view_mode text not null default 'list'
    check (view_mode in ('list', 'board', 'table')),
  filter_json jsonb not null default '{}'::jsonb,
  sort_by text not null default 'default',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 2. Indexes
-- -----------------------------------------------------------------------------

create index if not exists idx_workspace_members_user
  on public.workspace_members (user_id);

create index if not exists idx_projects_workspace
  on public.projects (workspace_id, deleted_at);

create index if not exists idx_tasks_workspace_status
  on public.tasks (workspace_id, status);

create index if not exists idx_tasks_due_at
  on public.tasks (due_at);

create index if not exists idx_tasks_parent
  on public.tasks (parent_task_id);

create index if not exists idx_task_comments_task
  on public.task_comments (task_id, created_at);

create index if not exists idx_activity_logs_task
  on public.activity_logs (task_id, created_at);

create index if not exists idx_saved_views_workspace
  on public.saved_views (workspace_id);

create index if not exists idx_notifications_user_unread
  on public.notifications (user_id, read_at, created_at desc);

-- -----------------------------------------------------------------------------
-- 3. Auto-create public.users row when a Supabase Auth user signs up
-- -----------------------------------------------------------------------------

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
      nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
      split_part(coalesce(new.email, 'Member'), '@', 1)
    )
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- -----------------------------------------------------------------------------
-- 4. Row Level Security (RLS) helpers
-- -----------------------------------------------------------------------------

create or replace function public.is_workspace_member(ws_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.workspace_members wm
    where wm.workspace_id = ws_id
      and wm.user_id = auth.uid()
  );
$$;

create or replace function public.has_workspace_role(ws_id uuid, allowed_roles text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.workspace_members wm
    where wm.workspace_id = ws_id
      and wm.user_id = auth.uid()
      and wm.role = any(allowed_roles)
  );
$$;

-- -----------------------------------------------------------------------------
-- 5. Enable RLS & Policies
-- -----------------------------------------------------------------------------

alter table public.users enable row level security;
alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;
alter table public.projects enable row level security;
alter table public.tasks enable row level security;
alter table public.task_assignees enable row level security;
alter table public.task_comments enable row level security;
alter table public.task_tags enable row level security;
alter table public.task_tag_assignments enable row level security;
alter table public.activity_logs enable row level security;
alter table public.notifications enable row level security;
alter table public.saved_views enable row level security;

-- users
drop policy if exists "users_select_authenticated" on public.users;
create policy "users_select_authenticated" on public.users
  for select to authenticated
  using (true);

drop policy if exists "users_update_self" on public.users;
create policy "users_update_self" on public.users
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- workspaces
drop policy if exists "workspaces_select_member" on public.workspaces;
create policy "workspaces_select_member" on public.workspaces
  for select to authenticated
  using (public.is_workspace_member(id));

drop policy if exists "workspaces_insert_authenticated" on public.workspaces;
create policy "workspaces_insert_authenticated" on public.workspaces
  for insert to authenticated
  with check (true);

drop policy if exists "workspaces_update_admin" on public.workspaces;
create policy "workspaces_update_admin" on public.workspaces
  for update to authenticated
  using (public.has_workspace_role(id, array['owner', 'administrator']))
  with check (public.has_workspace_role(id, array['owner', 'administrator']));

drop policy if exists "workspaces_delete_owner" on public.workspaces;
create policy "workspaces_delete_owner" on public.workspaces
  for delete to authenticated
  using (public.has_workspace_role(id, array['owner']));

-- workspace_members
drop policy if exists "workspace_members_select_member" on public.workspace_members;
create policy "workspace_members_select_member" on public.workspace_members
  for select to authenticated
  using (public.is_workspace_member(workspace_id));

drop policy if exists "workspace_members_insert_admin_or_bootstrap" on public.workspace_members;
create policy "workspace_members_insert_admin_or_bootstrap" on public.workspace_members
  for insert to authenticated
  with check (
    public.has_workspace_role(workspace_id, array['owner', 'administrator'])
    or (
      user_id = auth.uid()
      and role = 'owner'
      and not exists (
        select 1 from public.workspace_members wm
        where wm.workspace_id = workspace_members.workspace_id
      )
    )
  );

drop policy if exists "workspace_members_update_admin" on public.workspace_members;
create policy "workspace_members_update_admin" on public.workspace_members
  for update to authenticated
  using (public.has_workspace_role(workspace_id, array['owner', 'administrator']))
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator']));

drop policy if exists "workspace_members_delete_admin_or_self" on public.workspace_members;
create policy "workspace_members_delete_admin_or_self" on public.workspace_members
  for delete to authenticated
  using (
    user_id = auth.uid()
    or public.has_workspace_role(workspace_id, array['owner', 'administrator'])
  );

-- projects
drop policy if exists "projects_select_member" on public.projects;
create policy "projects_select_member" on public.projects
  for select to authenticated
  using (public.is_workspace_member(workspace_id));

drop policy if exists "projects_write_editor" on public.projects;
create policy "projects_write_editor" on public.projects
  for all to authenticated
  using (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']))
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']));

-- tasks
drop policy if exists "tasks_select_member" on public.tasks;
create policy "tasks_select_member" on public.tasks
  for select to authenticated
  using (public.is_workspace_member(workspace_id));

drop policy if exists "tasks_write_editor" on public.tasks;
create policy "tasks_write_editor" on public.tasks
  for all to authenticated
  using (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']))
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']));

-- task_assignees
drop policy if exists "task_assignees_select_member" on public.task_assignees;
create policy "task_assignees_select_member" on public.task_assignees
  for select to authenticated
  using (
    exists (
      select 1 from public.tasks t
      where t.id = task_assignees.task_id
        and public.is_workspace_member(t.workspace_id)
    )
  );

drop policy if exists "task_assignees_write_editor" on public.task_assignees;
create policy "task_assignees_write_editor" on public.task_assignees
  for all to authenticated
  using (
    exists (
      select 1 from public.tasks t
      where t.id = task_assignees.task_id
        and public.has_workspace_role(t.workspace_id, array['owner', 'administrator', 'member'])
    )
  )
  with check (
    exists (
      select 1 from public.tasks t
      where t.id = task_assignees.task_id
        and public.has_workspace_role(t.workspace_id, array['owner', 'administrator', 'member'])
    )
  );

-- task_comments
drop policy if exists "task_comments_select_member" on public.task_comments;
create policy "task_comments_select_member" on public.task_comments
  for select to authenticated
  using (
    exists (
      select 1 from public.tasks t
      where t.id = task_comments.task_id
        and public.is_workspace_member(t.workspace_id)
    )
  );

drop policy if exists "task_comments_write_editor" on public.task_comments;
create policy "task_comments_write_editor" on public.task_comments
  for all to authenticated
  using (
    exists (
      select 1 from public.tasks t
      where t.id = task_comments.task_id
        and public.has_workspace_role(t.workspace_id, array['owner', 'administrator', 'member'])
    )
  )
  with check (
    author_id = auth.uid()
    and exists (
      select 1 from public.tasks t
      where t.id = task_comments.task_id
        and public.has_workspace_role(t.workspace_id, array['owner', 'administrator', 'member'])
    )
  );

-- task_tags
drop policy if exists "task_tags_select_member" on public.task_tags;
create policy "task_tags_select_member" on public.task_tags
  for select to authenticated
  using (public.is_workspace_member(workspace_id));

drop policy if exists "task_tags_write_editor" on public.task_tags;
create policy "task_tags_write_editor" on public.task_tags
  for all to authenticated
  using (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']))
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']));

-- task_tag_assignments
drop policy if exists "task_tag_assignments_select_member" on public.task_tag_assignments;
create policy "task_tag_assignments_select_member" on public.task_tag_assignments
  for select to authenticated
  using (
    exists (
      select 1 from public.tasks t
      where t.id = task_tag_assignments.task_id
        and public.is_workspace_member(t.workspace_id)
    )
  );

drop policy if exists "task_tag_assignments_write_editor" on public.task_tag_assignments;
create policy "task_tag_assignments_write_editor" on public.task_tag_assignments
  for all to authenticated
  using (
    exists (
      select 1 from public.tasks t
      where t.id = task_tag_assignments.task_id
        and public.has_workspace_role(t.workspace_id, array['owner', 'administrator', 'member'])
    )
  )
  with check (
    exists (
      select 1 from public.tasks t
      where t.id = task_tag_assignments.task_id
        and public.has_workspace_role(t.workspace_id, array['owner', 'administrator', 'member'])
    )
  );

-- activity_logs
drop policy if exists "activity_logs_select_member" on public.activity_logs;
create policy "activity_logs_select_member" on public.activity_logs
  for select to authenticated
  using (public.is_workspace_member(workspace_id));

drop policy if exists "activity_logs_insert_editor" on public.activity_logs;
create policy "activity_logs_insert_editor" on public.activity_logs
  for insert to authenticated
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']));

-- notifications
drop policy if exists "notifications_select_self" on public.notifications;
create policy "notifications_select_self" on public.notifications
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "notifications_update_self" on public.notifications;
create policy "notifications_update_self" on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "notifications_insert_member" on public.notifications;
create policy "notifications_insert_member" on public.notifications
  for insert to authenticated
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']));

-- saved_views
drop policy if exists "saved_views_select_member" on public.saved_views;
create policy "saved_views_select_member" on public.saved_views
  for select to authenticated
  using (public.is_workspace_member(workspace_id));

drop policy if exists "saved_views_write_editor" on public.saved_views;
create policy "saved_views_write_editor" on public.saved_views
  for all to authenticated
  using (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']))
  with check (public.has_workspace_role(workspace_id, array['owner', 'administrator', 'member']));
