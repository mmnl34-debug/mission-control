-- Pas toepassen NADAT het dashboard met SUPABASE_SECRET_KEY live en getest is.
-- Daarna kan de publieke sleutel alleen nog contactaanvragen insturen.
drop policy if exists "anon_all_agenda_categories" on public.agenda_categories;
drop policy if exists "Public insert agent_logs" on public.agent_logs;
drop policy if exists "Public read agent_logs" on public.agent_logs;
drop policy if exists "Public insert agent_sessions" on public.agent_sessions;
drop policy if exists "Public read agent_sessions" on public.agent_sessions;
drop policy if exists "Public update agent_sessions" on public.agent_sessions;
drop policy if exists "anon_all_alert_rules" on public.alert_rules;
drop policy if exists "Public insert cost_tracking" on public.cost_tracking;
drop policy if exists "Public read cost_tracking" on public.cost_tracking;
drop policy if exists "Public update cost_tracking" on public.cost_tracking;
drop policy if exists "anon all" on public.goals;
drop policy if exists "notes_all" on public.notes;
drop policy if exists "planner_all" on public.planner_events;
drop policy if exists "projects_all" on public.projects;
drop policy if exists "Public read projects" on public.projects;
drop policy if exists "anon_all" on public.tasks;

revoke all on all tables in schema public from anon, authenticated;
grant insert on public.tasks to anon;

create policy "contact_form_insert" on public.tasks for insert to anon
with check (
  status = 'todo'
  and project in ('Helix Studio Contact', 'E-commerce')
  and priority between 1 and 2
  and char_length(title) <= 600
  and char_length(coalesce(description, '')) <= 10000
);
