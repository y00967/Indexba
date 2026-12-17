-- This function is invoked by the auth.users insert trigger only.
-- Prevent direct execution through the exposed PostgREST RPC surface.
REVOKE EXECUTE ON FUNCTION public.start_service_trial_for_new_user() FROM PUBLIC, anon, authenticated;
