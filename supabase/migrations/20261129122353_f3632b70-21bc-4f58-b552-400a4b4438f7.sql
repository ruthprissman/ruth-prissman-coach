CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated, service_role;

CREATE OR REPLACE FUNCTION private.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.admins
    WHERE email = (auth.jwt() ->> 'email')
      AND email = 'ruthprissman@gmail.com'
  );
$$;

REVOKE ALL ON FUNCTION private.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.is_admin() TO authenticated, service_role;

DO $$
DECLARE
  p record;
  new_qual text;
  new_check text;
  policy_roles text;
  create_sql text;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname, cmd, roles, qual, with_check
    FROM pg_policies
    WHERE schemaname IN ('public', 'storage')
      AND (qual ILIKE '%is_admin%' OR with_check ILIKE '%is_admin%')
  LOOP
    new_qual := regexp_replace(p.qual, '(public\.)?is_admin\(\)', 'private.is_admin()', 'g');
    new_check := regexp_replace(p.with_check, '(public\.)?is_admin\(\)', 'private.is_admin()', 'g');
    SELECT string_agg(format('%I', policy_role), ', ')
      INTO policy_roles
      FROM unnest(p.roles) AS policy_role;

    EXECUTE format('DROP POLICY %I ON %I.%I', p.policyname, p.schemaname, p.tablename);

    create_sql := format(
      'CREATE POLICY %I ON %I.%I FOR %s TO %s',
      p.policyname, p.schemaname, p.tablename, p.cmd, policy_roles
    );
    IF new_qual IS NOT NULL THEN
      create_sql := create_sql || format(' USING (%s)', new_qual);
    END IF;
    IF new_check IS NOT NULL THEN
      create_sql := create_sql || format(' WITH CHECK (%s)', new_check);
    END IF;
    EXECUTE create_sql;
  END LOOP;
END;
$$;

DROP FUNCTION public.is_admin();