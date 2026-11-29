REVOKE ALL ON TABLE public.admins FROM anon;
GRANT SELECT ON TABLE public.admins TO authenticated;
GRANT ALL ON TABLE public.admins TO service_role;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated, service_role;

DROP POLICY IF EXISTS "Admin can read admins" ON public.admins;
CREATE POLICY "Admin can read admins"
ON public.admins
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));