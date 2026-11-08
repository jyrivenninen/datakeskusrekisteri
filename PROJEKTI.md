# Datakeskushankkeiden kansallinen rekisteri

> **Cursor: tämä on toimeksianto — hae vain tehtävään liittyvä osio, älä lue
> tiedostoa kokonaan etukäteen.** Sitovat säännöt: `.cursor/rules/`
> (`ydin.mdc` aina; migraatiot/agentit/UI globilla).

---

## 1. Mitä rakennetaan

Julkinen, kansallinen verkkosivusto, jonne kootaan Suomessa vireillä olevat
datakeskushankkeet, niiden eteneminen, määräajat ja niihin liittyvä tietotaito.

Tavoitteena on, että hankealueiden asukkaat ympäri Suomen voivat
- nähdä mitä missäkin on vireillä ja missä vaiheessa,
- saada ajoissa tiedon vaikuttamisen määräajoista (YVA-mielipiteet,
  kaavamuistutukset, valitusajat),
- löytää yhteyshenkilöitä, järjestöjä ja viranomaistahoja,
- hyödyntää muiden jo tekemää selvitystyötä.

### Positiointi — tämä ohjaa kaikkia ratkaisuja

Sivusto on **avoin hanketietokanta ja prosessiopas**, ei kampanjasivu.
Sävy on neutraali, havaintopohjainen ja lähteistetty. Sivuston pitää olla
sellainen, että toimittaja, tutkija, virkamies ja hankkeen edustaja voivat
kaikki käyttää sitä pitämättä sitä propagandana. Neutraalius on tässä
strateginen valinta, ei kompromissi.

### Ei-tavoitteet

- Ei mielipidekirjoituksia, ei kannanottoja, ei "vastustajien foorumi"
- Ei väitteitä yksittäisten virkamiesten tai luottamushenkilöiden aikeista
- Ei keskustelupalstaa (moderointitaakka tappaisi projektin)

---

## 2. Tekninen pino

| Osa | Valinta |
|---|---|
| Sovellus | Next.js (App Router, TypeScript) |
| Tietokanta | Supabase (Postgres) |
| Hosting | Vercel, kytkettynä GitHub-repoon |
| Kartta | MapLibre GL + Maanmittauslaitoksen avoin taustakartta |
| Agenttiajot | TypeScript-skriptit `/agents`, ajossa GitHub Actions (cron) |
| Malli agenteille | Anthropic API (Claude) + web search -työkalu |

Julkaisu tapahtuu automaattisesti `git push` → Vercel. Ei erillistä
julkaisuvaihetta.

### Koodi vs. sisältö — pidä raja ehdottomana

- **Koodi** (rakenne, ulkoasu, agenttiskriptit, skeemamigraatiot) → git-repo
- **Sisältö** (hanketiedot, määräajat, yhteyshenkilöt) → Postgres

Hanketietoja **ei** koskaan tallenneta markdown-tiedostoiksi repoon, vaikka se
olisi Cursorin kannalta kätevää. Muut ylläpitäjät eivät käytä gitiä,
ilmoituslomake ei voi kirjoittaa repoon, ja agenttien muutosehdotukset
tarvitsevat tietokantatason lukituksen.

---

## 3. Tietomallin periaatteet

Nämä ovat projektin tärkein osa. Jälkikäteen korjaaminen on kallista.

1. **Kentät ovat atomisia ja koneluettavia.** Ei vapaata tekstiä muotoa
   "noin 40 generaattoria, teho epäselvä". Luku omaan kenttäänsä,
   epävarmuus omaan kenttäänsä.

2. **Jokainen faktaväite kantaa lähteensä.** URL, sivunumero jos
   dokumentti, vahvistuspäivämäärä ja luottamustaso. Väite ilman lähdettä
   ei mene tietokantaan — tämä pakotetaan tietokantatasolla, ei
   käyttöliittymässä.

3. **Julkaistu tieto ja ehdotettu tieto ovat eri tauluissa.**
   `hankkeet` = julkaistu tieto (näkyy sivustolla).
   `muutosehdotukset` = sisääntuleva (lomake, agentti, ylläpitäjä).
   **Varmennettu** tieto (`kentta_lahteet.merkitty = ihmisen_vahvistama`) on erillinen
   käsite julkaistusta. Agentti saa julkaista uutta tietoa automaattisesti tietyin
   ehdoin; varmennettu merkintä ja `luottamus = vahvistettu` ovat aina ihmisen
   kädessä. Tarkat säännöt: `PROJEKTI-lisays-agentti-julkaisu.md`.

4. **Kaikki muutokset ovat jäljitettäviä.** Kuka/mikä ehdotti, milloin,
   millä lähteellä, kuka hyväksyi.

---

## 4. Agenttiperiaate

Tarkennettu: `PROJEKTI-lisays-vaihe7.md` ja `PROJEKTI-lisays-agentti-julkaisu.md`.

**Agentti julkaisee uutta tietoa automaattisesti vain sääntöjen mukaan. Muutokset
samalla luottamustasolla ja varmennetun tiedon ylikirjoitus vaativat ihmisen.**

Agentti kirjoittaa `muutosehdotukset`-tauluun ja kutsuu `julkaise_agentti_ehdotus`.
Automaattijulkaisu merkitsee aina `koneen_ehdottama`; varmennettu tieto on vain
ihmiseltä. Ei suoraa kirjoitusta julkaistuihin tauluihin, ei poistoa, ei sähköpostia
eikä ulkoisia kutsuja sivuvaikutuksilla.

**Älä käytä mallia siihen mikä hoituu koodilla.** Jos tarkistuksen voi
ilmaista SQL:llä, HTTP-pyyntönä tai merkkijonovertailuna, se ei saa
kutsua kielimallia.

Mallia vaativille agenteille kysytään todennettavaa: lähdekohta tai
`ei_loydy`. Tyhjä kenttä on parempi kuin arvattu.

---

## 5. Avoin data

Kaikki julkaistu tieto on saatavilla koneluettavasti alusta asti:
- JSON-endpoint hankekohtaisesti
- Koko rekisterin lataus CSV-, JSON- ja GeoPackage-muodossa

Tämä palvelee kolmea asiaa yhtä aikaa: omia agentteja, toimittajia ja
tutkijoita, sekä sitä että sivusto on aidosti avointa dataa eikä vain
väitä olevansa.

---

## 6. Toteutusjärjestys

Tee tässä järjestyksessä. Älä hyppää agentteihin ennen kuin vaiheet 1–5
ovat valmiit — ne ovat helppo osa, kun tietomalli on kunnossa.

### Vaihe 1 — Pohja
- [x] Next.js + TypeScript + Tailwind, Supabase-kytkentä, Vercel-deploy
- [x] Ympäristömuuttujat `.env.local` (ei koskaan gitiin)

### Vaihe 2 — Skeema
- [x] Migraatio `supabase/migrations/`: `hankkeet`, `kentta_lahteet`,
      `muutosehdotukset`, `maaraajat`, `yhteyshenkilot`, `organisaatiot`
- [x] Tietokantatason pakotteet: `NOT NULL`, `CHECK`-ehdot, ei lähteetöntä
      faktakenttää
- [x] Row Level Security: julkinen luku vain julkaistuun tietoon
- **Huom. migraatioversiot:** Kun migraatio ajetaan Supabase MCP:n
  `apply_migration`-työkalulla, etähistorian versio on ajohetken aikaleima
  (esim. `20261012182111`), ei välttämättä repon tiedostonimen etuliite
  (esim. `20261017200000_…sql`). `supabase migration list` / `db push`
  vertaa näitä; uudet paikalliset versiot pidetään suurempina kuin etähistorian
  suurin, eikä vanhoja tiedostonimiä nimetä uudelleen pelkän MCP-eron takia.
  Esim. B2 `tehohavainnot_b2` sai MCP-version `20261013000423` (repon tiedosto
  samanniminen); ajohetken leima voi olla pienempi kuin aiempi
  `20261014100000`.

### Vaihe 3 — Ensimmäinen hanke käsin
- [x] Jokelan (Tuusula) hanke syötettynä loppuun asti
- [x] Tämä paljastaa skeeman puutteet ennen kuin mitään on rakennettu päälle

### Vaihe 4 — Julkinen näkymä
- [x] Hankelistaus: suodatus kunnan, vaiheen ja koon mukaan
- [x] Yksittäisen hankkeen sivu: kaikki kentät lähdeviitteineen näkyvissä
- [x] Kartta
- [x] Tulevat määräajat etusivulla
- [x] Etusivun suodatin, laskurit (lukumäärä, sähkönkäyttö vs. Suomen
      sähköntuotanto, verkkosähkön CO₂-arvio, teho, pinta-ala, generaattorit)
      ja kartta ennen hankeluetteloa

### Vaihe 5 — Ylläpito ja ilmoitus
- [x] Ilmoituslomake (uusi hanke / täydennys) → `muutosehdotukset`
- [x] Hankesivun kentästä «Päivitä»: ylläpitäjä julkaisee lähteineen,
      muu käyttäjä lähettää tarkistusjonoon
- [x] Hankesivun valokuvagalleria (URL, kuvateksti, kuvaaja); muut kuin
      ylläpitäjä hyväksynnän kautta
- [x] Ylläpitonäkymä: ehdotusten tarkistus ja hyväksyntä (myös
      `hanke_vaihtoehdot`)
- [x] Kirjautuminen ylläpitäjille (Supabase Auth)

### Vaihe 6 — Sisältö
- [x] "Näin teet YVA-mielipiteen" -opas: aikajana, mitä missäkin vaiheessa
      voi vielä vaikuttaa, mallipohja
- [x] Yhteyshenkilö- ja organisaatiohakemisto

### Vaihe 7 — Tarkistukset ja agentit
Tarkennettu: `PROJEKTI-lisays-vaihe7.md`. Luku 7A.5 ja uusi 7A.6:
`PROJEKTI-lisays-7A5-rajapinnat.md`.
- [x] 7A.1 Linkkitarkistus (`agents/tarkistukset/linkit.ts`)
- [x] 7A.2 Dokumenttien muutosvahti (`agents/tarkistukset/dokumentit.ts`)
- [x] 7A.3 Ristiriidat SQL:llä (`agents/tarkistukset/ristiriidat.ts`)
- [x] 7A.4 Vanhentumisvahti (`agents/tarkistukset/vanhentuneet.ts`)
- [x] 7A.5 Rakenteiset rajapinnat (`agents/lahteet/`)
- [x] 7A.5.1 Ryhti, avoin kaava-aineisto (`agents/lahteet/ryhti.ts`)
- [x] 7A.5.2 YTJ/PRH (`agents/lahteet/ytj.ts`)
- [x] 7A.5.3 MML geokoodaus (`agents/lahteet/mml.ts`)
- [x] 7A.5.4 Fingrid lahdeajot (`agents/lahteet/fingrid.ts`)
- [x] 7A.5.5 Syken hakemisto, kuntakoodisto (`agents/lahteet/hakemisto.ts`)
- [x] 7A.5.6 Syken kuulutukset — HTML-seuranta, ei RSS/API (`agents/lahteet/kuulutukset.ts`)
- [x] 7A.5.7 Tilastokeskus PxWeb väkiluvut (`agents/lahteet/pxweb.ts`)
- [x] 7A.5.8 avoindata.fi-haku (`scripts/etsi-kunta-avoindata.ts`)
- [x] Rajapintojen terveysvalvonta (`agents/tarkistukset/rajapinta-terveys.ts`)
- [x] 7A.6 Kuntien esityslistat (`agents/lahteet/kunnat/`) — 34+ lähdettä; avoindata-sovitin; Kouvola/Oulu/Helsinki
- [x] Mallirajapinta (`agents/malli.ts`) ennen 7B:tä
- [x] 7B.1 Lähteenvahvistaja (`agents/lahteenvahvistaja.ts`)
- [x] 7B.2 Esikäsittelijä (`agents/esikasittelija.ts`)
- [x] 7B.3 Muutosten tiivistäjä (`agents/tiivistaja.ts`)

### Vaihe 8 — Avoin data
- [x] JSON-endpointit (`/hankkeet/[id]/json`, `/data/hankkeet.json`)
- [x] CSV-lataus (`/data/hankkeet.csv`)
- [x] GeoPackage (`/data/hankkeet.gpkg`): pisteet, hankealueet, johtoreitit
- [x] Avoin data kootaan tauluittain yhdellä kyselyerällä; latauslinkki näyttää muodostuksen
- [x] Lisenssitieto CC BY 4.0 (`/tietoa`, JSON-metatiedot)

### Tuleva kehitys (ei vielä toteutuksjärjestyksessä)

Nämä nousivat käytön ja integraatioiden myötä; tarkennetaan ennen toteutusta.

**Ryhti / Syke**
- [x] OGC-sivukoko 1000 → 3000 (Syken sallima enimmäisraja)
- [x] Dokumentoi rakennus- ja osoitelatauspaketit (GeoJSON/CSV/GPKG `.gz`) `PROJEKTI-lisays-7A5-rajapinnat.md`:hen
- [x] Rakennus/osoite-vuorokausipaketit geokoodauksen tai rakennustunnistuksen tueksi (erillinen feature)

**Kartta ja energia**
- [x] Fingrid 7A.5.4 v1: kokonaistuotanto vs. valittujen hankkeiden teho kartalla
- [x] Fingrid-tuotanto tallennetaan `fingrid_tuotanto`-tauluun ja päivitetään tasatunnin ajossa; sivulataus ei kutsu rajapintaa
- [x] Fingrid v2: tuotantotyypit (tuuli/ydin/vesi) karttavalikossa
- [x] Hankkeiden teho maakunnittain karttakerroksena (Tilastokeskuksen rajat + Syke-koodisto)
- [x] Kartta vaihe 1: maakuntakerros valittavissa (hankkeet / IT-teho / sähkönkäyttö), erillinen sähkönkäyttö-yhteenveto
- [x] Maakuntakohtainen sähköntuotanto karttakerroksena (Energiateollisuus 2024, vuosittainen; Fingrid on valtakunnallista)
- [x] Kartta: IT-teho vs. dokumentoidun kulutuksen johdonmukaisuus (suuntaa-antava tarkistus)
- [x] Fingrid: liityntäpisteet kartalle (ei koneellista sijaintidataa avoimessa API:ssa)

**Muut**
- [x] 7A.4 Vanhentumisvahti
- [x] 7A.6 Kuntien esityslistat — uusia lähteitä kartoitetaan ajossa (RSS + avoindata.fi)

**Sähköliityntä (tietoryhmä, ei vielä skeemaa)**
- [ ] Kentät / näyttö: jännite, virtapiirien lkm, pituus, reitti (olemassa olevan johdon vieressä), päätepiste
- [ ] Esimerkki: Polarnode Kangasala, Ruutana — LVV-U/101946/2026: 2×400 kV, noin 5 km, Kangasalan sähköasemalta Tarasten kiertotalousalueelle (päätepiste kunnan alueella); YVA-menettelyä ei sovelleta. Kuulutus asiakirjoissa, ei kenttälähteenä.

**Rakentamisvaiheet**
- [ ] Vaiheitainen teho (esim. Compute Nordic Visulahti / Yle 50 MW): odottaa lähdettä, joka erittelee suureen (IT vs. kokonaisuus) ja kertoo vaiheen tilan.
- [ ] Greensky Lapinlahti, Alapitkä: tehoarvio muuttuu asiakirjoissa kuukausittain (huhti 2026 ~100 MW → syys ~200 MW → kaavatoimikunta § 28 ~300 MW). Odota Grokin § 28 -selvitystä ennen teho_mw-kirjausta. Mahdollinen teho_min/teho_max-kynnys (Halsua, Raisio, Greensky) tai erillinen «suunnitelma muuttuu ajan myötä».

---

## 7. Mitä Cursor tekee itse, mitä kysyy, mitä pyytää käyttäjältä

**Cursor tekee itse ilman kysymistä:**
koodin, migraatiot, komponentit, testit, tyylit, agenttiskriptit,
GitHub Actions -konfiguraatiot, dokumentaation.

**Cursor kysyy ennen etenemistä:**
- tietomallin muutokset, jotka poistavat tai uudelleennimeävät kenttiä
- uudet ulkoiset riippuvuudet, jotka maksavat rahaa
- mikä tahansa ratkaisu, joka poikkeaa `.cursor/rules/`-säännöistä
- sisällölliset sanamuodot, jotka koskevat hankkeita tai toimijoita

**Cursor pyytää käyttäjää tekemään (ei yritä itse):**
Nämä vaativat tilin, maksun tai selaimen. Cursor kirjoittaa
selkeän, numeroidun ohjeen ja odottaa vahvistusta:
- tilien luonti (GitHub, Supabase, Vercel, Anthropic Console)
- API-avainten haku ja liittäminen `.env.local`-tiedostoon
- domainin rekisteröinti ja DNS-asetukset
- salasanat ja maksutiedot

Cursor ei koskaan pyydä käyttäjää liittämään API-avainta chattiin — avaimet
menevät suoraan `.env.local`-tiedostoon tai Vercelin asetuksiin.

### Migraatio-oikeudet

Sitova yksityiskohta: `.cursor/rules/migraatiot.mdc`
(eksplisiittinen REVOKE/GRANT, DROP vanhalle allekirjoitukselle, RLS,
security_invoker, DO-katalogitesti, yksilöllinen versio, ei avaimia).

### Service role- ja sb_secret-avaimen kierrätys

`SUPABASE_SERVICE_ROLE_KEY` (ja mahdollinen `sb_secret`-muotoinen palvelinavain)
on täysi kirjoitus-/ohitusoikeus Postgresiin PostgREST:n kautta. Sitä ei
koskaan tulosteta chattiin eikä commitoida.

**Missä avainta käytetään**

1. **Vercel** — ympäristömuuttuja `SUPABASE_SERVICE_ROLE_KEY` (Production /
   Preview / Development). Server Actions (hyväksyntä, julkaisu) ja palvelin-
   renderöinti lukevat sen täältä.
2. **Paikallinen `.env.local`** — sama nimi. Käytössä `next dev`, ylläpito-
   polut ja `tsx`-skriptit (`scripts/*`, `agents/*`). Tiedosto on `.gitignore`ssa.
3. **Agenttiskriptit / cron** — lukevat `process.env.SUPABASE_SERVICE_ROLE_KEY`
   (GitHub Actions secrets, jos cron käytössä). Anon-avain ei riitä RPC-
   kirjoituksiin, joissa vaaditaan service_role.

**Kierrätys (kun avain vuotaa tai vuorotellaan)**

1. Supabase Dashboard → Project Settings → API → **Reset** service_role
   (tai luo uusi secret). Vanha avain lakkaa toimimasta heti.
2. Kopioi uusi arvo Verceliin (`vercel env` / Dashboard) kaikkiin ympäristöihin.
   Tee redeploy, jotta uudet arvot ovat runtime-muuttujissa.
3. Päivitä paikallinen `.env.local` (älä liitä avainta chattiin).
4. Päivitä GitHub Actions / muut cron-salaisuudet, jos käytössä.
5. Varmista: yksi hyväksyntä ylläpidosta ja yksi agenttiskriptin kuiva ajo
   (ei kirjoitusta) lukevat uuden avaimen ilman 401/JWT-virhettä.
6. Anon / `NEXT_PUBLIC_SUPABASE_ANON_KEY` ei yleensä kierrätetä samalla;
   jos sekin vuotaa, kierrätä erikseen ja päivitä Vercel + `.env.local`.

`sb_secret_*`-muotoiset avaimet noudattavat samaa listaa: jokainen paikka,
johon vanha arvo on tallennettu, vaihdetaan uuteen ennen kuin vanha
mitätöidään (tai heti mitätöinnin jälkeen, jos vuoto on jo tapahtunut).

---

## 8. Projektin ihmisorganisaatio (taustaksi)

- Projektilla tulee olla 2–3 ylläpitäjää ennen julkistusta. Yhden ihmisen
  projekti kuolee kuudessa kuukaudessa.
- Harkitaan yhdistysmuotoa tai olemassa olevan yhdistyksen alle menemistä
  ennen kasvua: rekisterinpitäjän vastuu, domainin omistus ja mahdolliset
  oikeudelliset yhteydenotot ovat helpompia yhdistyksenä kuin
  yksityishenkilönä.
