-- Supabase owns PostGIS helpers as supabase_admin; postgres cannot revoke their ACLs.
-- Do not claim the previous REVOKE warnings closed that vendor-owned surface.
-- Prevent private target geography values from entering column statistics instead.
begin;
alter table public.help_requests alter column exact_location set statistics 0;
alter table public.help_requests alter column approx_location set statistics 0;
alter table public.profiles alter column last_location set statistics 0;
-- Verify target analyzers with sampling disabled. ANALYZE does not erase old
-- histograms; the next migration removes stale exact-location statistics.
analyze public.help_requests;
analyze public.profiles;
commit;
