-- Noodrem: zet de oude (open) toegang terug als er na de lockdown iets stuk is.
drop policy if exists "contact_form_insert" on public.tasks;
grant all on all tables in schema public to anon, authenticated;
create policy "anon_all_agenda_categories" on public.agenda_categories for all to anon using (true) with check (true);
create policy "Public insert agent_logs" on public.agent_logs for insert to anon with check (true);
create policy "Public read agent_logs" on public.agent_logs for select to anon using (true);
create policy "Public insert agent_sessions" on public.agent_sessions for insert to anon with check (true);
create policy "Public read agent_sessions" on public.agent_sessions for select to anon using (true);
create policy "Public update agent_sessions" on public.agent_sessions for update to anon using (true);
create policy "anon_all_alert_rules" on public.alert_rules for all to anon using (true) with check (true);
create policy "Public insert cost_tracking" on public.cost_tracking for insert to anon with check (true);
create policy "Public read cost_tracking" on public.cost_tracking for select to anon using (true);
create policy "Public update cost_tracking" on public.cost_tracking for update to anon using (true);
create policy "anon all" on public.goals for all to public using (true) with check (true);
create policy "notes_all" on public.notes for all to anon using (true) with check (true);
create policy "planner_all" on public.planner_events for all to anon using (true) with check (true);
create policy "projects_all" on public.projects for all to anon using (true) with check (true);
create policy "Public read projects" on public.projects for select to anon using (true);
create policy "anon_all" on public.tasks for all to anon using (true) with check (true);
