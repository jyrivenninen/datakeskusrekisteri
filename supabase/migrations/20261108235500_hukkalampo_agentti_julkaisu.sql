-- Hukkalämpökentät agentin automaattijulkaisuun samoilla ehdoin kuin muut kentät.
-- Aiemmin agentti_saako_julkaista_kentan palautti hukkalämmölle aina FALSE.

CREATE OR REPLACE FUNCTION public.agentti_saako_julkaista_kentan(
  p_hanke hankkeet,
  p_kentta text,
  p_uusi_arvo text,
  p_ehdotettu_luottamus text,
  p_uusi_hanke boolean DEFAULT false
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SET search_path = public, pg_temp
AS $$
DECLARE
  v_lahde_kentta text;
  v_uusi_luott text;
  v_tyhja boolean;
  v_nyky_arvo text;
  v_nyky_taso integer;
  v_uusi_taso integer;
BEGIN
  v_lahde_kentta := agentti_lahde_kentta(p_kentta);

  v_uusi_luott := agentti_kayta_luottamus(p_ehdotettu_luottamus);
  IF v_uusi_luott IS NULL THEN
    RETURN false;
  END IF;

  IF NULLIF(btrim(COALESCE(p_uusi_arvo, '')), '') IS NULL THEN
    RETURN false;
  END IF;

  IF p_uusi_hanke OR p_hanke.id IS NULL THEN
    RETURN true;
  END IF;

  IF kentta_on_ihmisen_vahvistama('hankkeet', p_hanke.id, v_lahde_kentta) THEN
    RETURN false;
  END IF;

  IF v_lahde_kentta = 'sijainti' THEN
    v_tyhja := hanke_kentta_on_tyhja(p_hanke, 'sijainti');
  ELSE
    v_tyhja := hanke_kentta_on_tyhja(p_hanke, p_kentta);
  END IF;

  IF v_tyhja IS TRUE THEN
    RETURN true;
  END IF;

  v_nyky_arvo := hanke_kentta_arvo(p_hanke, p_kentta);
  v_nyky_taso := kentta_paras_luottamus_taso('hankkeet', p_hanke.id, v_lahde_kentta);
  v_uusi_taso := luottamus_taso(v_uusi_luott);

  IF btrim(COALESCE(v_nyky_arvo, '')) = btrim(COALESCE(p_uusi_arvo, '')) THEN
    RETURN v_uusi_taso > v_nyky_taso;
  END IF;

  RETURN v_uusi_taso > v_nyky_taso;
END;
$$;

COMMENT ON FUNCTION public.agentti_saako_julkaista_kentan(hankkeet, text, text, text, boolean) IS
  'TRUE jos agentti saa julkaista kentän automaattisesti (myös hukkalämpö). Varmennettu kenttä on aina FALSE.';

REVOKE ALL ON FUNCTION public.agentti_saako_julkaista_kentan(hankkeet, text, text, text, boolean)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.agentti_saako_julkaista_kentan(hankkeet, text, text, text, boolean)
  TO service_role;
