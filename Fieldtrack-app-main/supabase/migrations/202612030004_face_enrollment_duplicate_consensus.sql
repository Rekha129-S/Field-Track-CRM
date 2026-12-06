-- Avoid rejecting a different employee because of one noisy face sample.
-- A duplicate is rejected only when a strict majority of captured samples
-- match the same active employee profile.
create or replace function public.store_verified_employee_face_profile(
  p_user_id uuid,
  p_embeddings jsonb,
  p_photo_path text,
  p_consent_version text,
  p_model_id text,
  p_add_samples boolean,
  p_max_stored_samples integer,
  p_match_threshold double precision
)
returns table(sample_count integer)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  existing public.employee_face_profiles%rowtype;
  other_profile record;
  v_has_existing boolean := false;
  v_sample_count integer;
  v_i integer;
  v_j integer;
  v_index integer;
  v_candidate jsonb;
  v_stored jsonb;
  v_distance_squared double precision;
  v_distance double precision;
  v_nearest double precision;
  v_duplicate_matches integer;
  v_combined jsonb;
  v_trimmed jsonb;
  v_now timestamptz := now();
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only the face service may write biometric profiles.';
  end if;
  if p_user_id is null
    or p_embeddings is null
    or p_photo_path is null
    or p_model_id is null
    or p_add_samples is null
    or p_max_stored_samples is null
    or p_match_threshold is null
    or p_match_threshold <= 0
    or p_match_threshold > 2
    or p_max_stored_samples < 3
    or p_max_stored_samples > 100
    or jsonb_typeof(p_embeddings) <> 'array'
    or jsonb_array_length(p_embeddings) < 3
    or jsonb_array_length(p_embeddings) > 30 then
    raise exception 'Invalid face enrollment data.';
  end if;

  perform pg_advisory_xact_lock(73199204, 1);

  select * into existing
  from public.employee_face_profiles
  where user_id = p_user_id
  for update;
  v_has_existing := found;

  if p_add_samples then
    if not v_has_existing or existing.revoke_at is not null
      or existing.sample_count < 1 then
      raise exception 'No active face profile to add samples to.';
    end if;
    if existing.model_id <> p_model_id then
      raise exception 'Face profile model changed; revoke and re-enroll.';
    end if;
  elsif v_has_existing and existing.revoke_at is null
    and existing.sample_count > 0 then
    raise exception 'Face profile already active.';
  end if;

  for v_i in 0..jsonb_array_length(p_embeddings) - 1 loop
    v_candidate := p_embeddings -> v_i;
    if jsonb_typeof(v_candidate) <> 'array'
      or jsonb_array_length(v_candidate) <> 128 then
      raise exception 'Invalid face embedding dimensions.';
    end if;
    for v_index in 0..127 loop
      if jsonb_typeof(v_candidate -> v_index) <> 'number' then
        raise exception 'Face embeddings must contain finite numeric values.';
      end if;
    end loop;

    if p_add_samples then
      v_nearest := null;
      for v_stored in
        select value
        from jsonb_array_elements(existing.embeddings)
      loop
        v_distance_squared := 0;
        for v_index in 0..127 loop
          v_distance_squared := v_distance_squared
            + power(
              (v_candidate ->> v_index)::double precision
              - (v_stored ->> v_index)::double precision,
              2
            );
        end loop;
        v_distance := sqrt(v_distance_squared);
        if v_nearest is null or v_distance < v_nearest then
          v_nearest := v_distance;
        end if;
      end loop;
      if v_nearest is null or v_nearest > p_match_threshold then
        raise exception 'Added face samples do not match the active face profile.';
      end if;
    end if;
  end loop;

  if not p_add_samples then
    for v_i in 0..jsonb_array_length(p_embeddings) - 2 loop
      for v_j in (v_i + 1)..(jsonb_array_length(p_embeddings) - 1) loop
        v_distance_squared := 0;
        for v_index in 0..127 loop
          v_distance_squared := v_distance_squared
            + power(
              ((p_embeddings -> v_i) ->> v_index)::double precision
              - ((p_embeddings -> v_j) ->> v_index)::double precision,
              2
            );
        end loop;
        if sqrt(v_distance_squared) > p_match_threshold then
          raise exception 'Enrollment samples contain different faces.';
        end if;
      end loop;
    end loop;
  end if;

  for other_profile in
    select enrolled_profile.user_id, enrolled_profile.embeddings
    from public.employee_face_profiles as enrolled_profile
    where enrolled_profile.user_id <> p_user_id
      and enrolled_profile.revoke_at is null
      and enrolled_profile.sample_count > 0
  loop
    v_duplicate_matches := 0;
    for v_candidate in
      select value from jsonb_array_elements(p_embeddings)
    loop
      v_nearest := null;
      for v_stored in
        select value from jsonb_array_elements(other_profile.embeddings)
      loop
        v_distance_squared := 0;
        for v_index in 0..127 loop
          v_distance_squared := v_distance_squared
            + power(
              (v_candidate ->> v_index)::double precision
              - (v_stored ->> v_index)::double precision,
              2
            );
        end loop;
        v_distance := sqrt(v_distance_squared);
        if v_nearest is null or v_distance < v_nearest then
          v_nearest := v_distance;
        end if;
      end loop;
      if v_nearest <= p_match_threshold then
        v_duplicate_matches := v_duplicate_matches + 1;
      end if;
    end loop;
    if v_duplicate_matches >= (jsonb_array_length(p_embeddings) / 2 + 1) then
      raise exception 'Duplicate face is already registered to another employee.';
    end if;
  end loop;

  if p_add_samples then
    v_combined := existing.embeddings || p_embeddings;
  else
    v_combined := p_embeddings;
  end if;
  v_sample_count := jsonb_array_length(v_combined);
  select coalesce(jsonb_agg(value order by ordinality), '[]'::jsonb)
    into v_trimmed
  from jsonb_array_elements(v_combined) with ordinality
  where ordinality > greatest(v_sample_count - p_max_stored_samples, 0);
  v_sample_count := jsonb_array_length(v_trimmed);

  if v_has_existing then
    update public.employee_face_profiles
    set embeddings = v_trimmed,
        enrollment_photo_path = p_photo_path,
        sample_count = v_sample_count,
        model_id = p_model_id,
        consent_at = case when p_add_samples then existing.consent_at else v_now end,
        consent_version = case
          when p_add_samples then existing.consent_version
          else p_consent_version
        end,
        revoke_at = null,
        updated_at = v_now
    where user_id = p_user_id;
  else
    insert into public.employee_face_profiles (
      user_id,
      embeddings,
      enrollment_photo_path,
      consent_at,
      consent_version,
      sample_count,
      model_id,
      created_at,
      updated_at,
      revoke_at
    ) values (
      p_user_id,
      v_trimmed,
      p_photo_path,
      v_now,
      p_consent_version,
      v_sample_count,
      p_model_id,
      v_now,
      v_now,
      null
    );
  end if;

  return query select v_sample_count;
end;
$$;

revoke all on function public.store_verified_employee_face_profile(
  uuid, jsonb, text, text, text, boolean, integer, double precision
) from public, anon, authenticated;
grant execute on function public.store_verified_employee_face_profile(
  uuid, jsonb, text, text, text, boolean, integer, double precision
) to service_role;

notify pgrst, 'reload schema';
