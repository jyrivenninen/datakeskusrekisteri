-- Julkaistun määräajan korjaus (esim. jatkettu nähtävilläolo).
-- Päivämäärät ja niiden lähdelainaukset päivittyvät samassa transaktiossa.
-- Vanhat arvot ja lähteet jäävät talteen käsiteltyyn muutosehdotukseen.

CREATE FUNCTION korjaa_maaraaja(
  p_maaraaja_id uuid,
  p_vanha_paattyy_pvm date,
  p_alkaa_pvm date,
  p_paattyy_pvm date,
  p_lahde_url text,
  p_lahde_laji text,
  p_lahde_sivu integer,
  p_lainaus text,
  p_luottamus text,
  p_kasittelija text,
  p_perustelu text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_vanha maaraajat%ROWTYPE;
  v_vanhat_lahteet jsonb;
  v_url text := NULLIF(btrim(COALESCE(p_lahde_url, '')), '');
  v_lainaus text := NULLIF(btrim(COALESCE(p_lainaus, '')), '');
  v_kasittelija text := NULLIF(btrim(COALESCE(p_kasittelija, '')), '');
  v_perustelu text := btrim(COALESCE(p_perustelu, ''));
  v_kentta text;
  v_ehdotus_id uuid;
BEGIN
  IF v_kasittelija IS NULL THEN
    RAISE EXCEPTION 'Kasittelija puuttuu.';
  END IF;
  IF v_url IS NULL OR v_url !~ '^https?://' THEN
    RAISE EXCEPTION 'Lähde-URL puuttuu tai on virheellinen.';
  END IF;
  IF v_lainaus IS NULL THEN
    RAISE EXCEPTION 'Lainaus puuttuu.';
  END IF;
  IF char_length(v_perustelu) < 12 THEN
    RAISE EXCEPTION 'Perustelu vaaditaan (vähintään 12 merkkiä).';
  END IF;
  IF p_paattyy_pvm IS NULL THEN
    RAISE EXCEPTION 'Maaraajalta puuttuu paattyy_pvm';
  END IF;
  IF p_alkaa_pvm IS NOT NULL AND p_alkaa_pvm > p_paattyy_pvm THEN
    RAISE EXCEPTION 'Maaraajan alku on myöhemmin kuin loppu';
  END IF;

  SELECT * INTO v_vanha FROM maaraajat WHERE id = p_maaraaja_id FOR UPDATE;
  IF NOT FOUND OR NOT v_vanha.julkaistu THEN
    RAISE EXCEPTION 'Julkaistua maaraaikaa ei loytynyt.';
  END IF;
  IF v_vanha.paattyy_pvm IS DISTINCT FROM p_vanha_paattyy_pvm THEN
    RAISE EXCEPTION 'Maaraaika on muuttunut: nykyinen paattyy_pvm on %', v_vanha.paattyy_pvm;
  END IF;
  IF v_vanha.alkaa_pvm IS NOT NULL AND p_alkaa_pvm IS NULL THEN
    RAISE EXCEPTION 'Alkupäivää ei voi tyhjentää tällä toiminnolla.';
  END IF;
  IF v_vanha.paattyy_pvm = p_paattyy_pvm
     AND v_vanha.alkaa_pvm IS NOT DISTINCT FROM p_alkaa_pvm THEN
    RAISE EXCEPTION 'Maaraaika on jo korjattu.';
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(l) ORDER BY l.kentta, l.lahde_url), '[]'::jsonb)
  INTO v_vanhat_lahteet
  FROM kentta_lahteet l
  WHERE l.taulu = 'maaraajat' AND l.rivi_id = p_maaraaja_id;

  -- Muu voimassa oleva lähde jäisi tukemaan vanhaa päivämäärää.
  IF EXISTS (
    SELECT 1 FROM kentta_lahteet l
    WHERE l.taulu = 'maaraajat' AND l.rivi_id = p_maaraaja_id
      AND l.tila = 'voimassa' AND l.lahde_url <> v_url
      AND (l.kentta = 'paattyy_pvm'
        OR (l.kentta = 'alkaa_pvm' AND v_vanha.alkaa_pvm IS DISTINCT FROM p_alkaa_pvm))
  ) THEN
    RAISE EXCEPTION 'Määräajalla on muu voimassa oleva lähde. Käsittele se ensin.';
  END IF;

  UPDATE maaraajat
  SET alkaa_pvm = p_alkaa_pvm, paattyy_pvm = p_paattyy_pvm
  WHERE id = p_maaraaja_id;

  FOREACH v_kentta IN ARRAY ARRAY['tyyppi', 'alkaa_pvm', 'paattyy_pvm']
  LOOP
    CONTINUE WHEN v_kentta = 'alkaa_pvm' AND p_alkaa_pvm IS NULL;
    PERFORM tallenna_kentta_lahde(
      'maaraajat', p_maaraaja_id, v_kentta, v_url, p_lahde_sivu,
      CURRENT_DATE, p_luottamus, v_lainaus, 'ihmisen_vahvistama', p_lahde_laji
    );
  END LOOP;

  INSERT INTO muutosehdotukset (
    tyyppi, hanke_id, ehdottaja_tyyppi, ehdottaja_tunniste, sisalto,
    tila, perustelu, lahde_url, kasitelty_pvm, kasittelija
  )
  VALUES (
    'maaraaja', v_vanha.hanke_id, 'agentti', 'korjaa_maaraaja',
    jsonb_build_object(
      'kentat', '{}'::jsonb,
      'maaraaja', jsonb_build_object(
        'tyyppi', v_vanha.tyyppi,
        'alkaa_pvm', p_alkaa_pvm,
        'paattyy_pvm', p_paattyy_pvm,
        'menettely_id', v_vanha.menettely_id,
        'lahteet', '[]'::jsonb
      ),
      'maaraaja_korjaus', jsonb_build_object(
        'maaraaja_id', p_maaraaja_id,
        'vanha', to_jsonb(v_vanha),
        'vanhat_lahteet', v_vanhat_lahteet
      )
    ),
    'hyvaksytty', v_perustelu, v_url, now(), v_kasittelija
  )
  RETURNING id INTO v_ehdotus_id;

  RETURN v_ehdotus_id;
END;
$$;

COMMENT ON FUNCTION korjaa_maaraaja(uuid, date, date, date, text, text, integer, text, text, text, text) IS
  'Korjaa julkaistun määräajan päivämäärät lähteineen. Vain ihmisen luvalla. Vanhat arvot jäävät muutosehdotukseen.';

REVOKE ALL ON FUNCTION korjaa_maaraaja(uuid, date, date, date, text, text, integer, text, text, text, text)
  FROM PUBLIC, anon, authenticated, agentti;
GRANT EXECUTE ON FUNCTION korjaa_maaraaja(uuid, date, date, date, text, text, integer, text, text, text, text)
  TO service_role;

NOTIFY pgrst, 'reload schema';
