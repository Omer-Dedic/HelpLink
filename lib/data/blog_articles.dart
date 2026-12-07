/// Članci bloga. Sadržaj je ugrađen u aplikaciju pa je dostupan i bez interneta.
///
/// Format teksta: red koji počinje sa "## " je podnaslov, red koji počinje
/// sa "- " je stavka liste, prazan red odvaja pasuse.
class BlogArticle {
  final String id;
  final String title;
  final String category;
  final String summary;
  final int readMinutes;
  final String body;

  const BlogArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
    required this.readMinutes,
    required this.body,
  });
}

const blogCategories = ['Sve', 'Prepoznaj', 'Sigurnost', 'Pomoć', 'Digitalno', 'HelpLink'];

const blogArticles = <BlogArticle>[
  BlogArticle(
    id: 'kome-se-obratiti',
    title: 'Kome se obratiti u Bosni i Hercegovini',
    category: 'Pomoć',
    readMinutes: 4,
    summary: 'Besplatni SOS brojevi, policija, centri za socijalni rad i sigurne kuće - gdje potražiti pomoć.',
    body: '''
Niste sami. U Bosni i Hercegovini postoje besplatne linije i institucije koje su dužne da vam pomognu - danju i noću.

## Hitni brojevi
- Policija: 122
- Hitna medicinska pomoć: 124
- Vatrogasci: 123
- SOS telefon za žrtve nasilja u porodici - Federacija BiH: 1265 (besplatno, 24/7)
- SOS telefon za žrtve nasilja - Republika Srpska: 1264 (besplatno, 24/7)

Pozivi na SOS linije su besplatni, a ako želite, mogu biti i anonimni. Operaterke vas mogu saslušati, objasniti vaša prava, pomoći da napravite plan i povezati vas sa sigurnom kućom.

## Policija
Ako ste u neposrednoj opasnosti, zovite 122. Policija je dužna izaći na lice mjesta, zaštititi vas i evidentirati nasilje. Zakoni o zaštiti od nasilja u porodici u oba entiteta predviđaju zaštitne mjere, poput udaljenja nasilnika iz stana i zabrane približavanja i uznemiravanja.

## Centar za socijalni rad
Centar za socijalni rad u vašoj općini pruža savjetovanje, pomoć oko smještaja i zaštite djece, te koordinira rad drugih službi.

## Sigurne kuće
Sigurne kuće pružaju privremeni, siguran smještaj ženama i djeci, uz psihološku i pravnu podršku. Adresa sigurne kuće se ne objavljuje - do njih se dolazi preko SOS linije, policije ili centra za socijalni rad.

## Zdravstvena i pravna pomoć
Ako ste povrijeđeni, javite se ljekaru i tražite da se povrede evidentiraju - taj nalaz je važan dokaz. Za pravne savjete se možete obratiti službama za besplatnu pravnu pomoć i nevladinim organizacijama koje rade sa ženama žrtvama nasilja.
''',
  ),
  BlogArticle(
    id: 'oblici-nasilja',
    title: 'Kako prepoznati nasilje: nije samo udarac',
    category: 'Prepoznaj',
    readMinutes: 5,
    summary: 'Fizičko, psihičko, ekonomsko, seksualno i digitalno nasilje - znakovi na koje treba obratiti pažnju.',
    body: '''
Nasilje u vezi ili porodici je obrazac ponašanja kojim jedna osoba stiče moć i kontrolu nad drugom. Često počinje postepeno, pa ga je teško prepoznati.

## Fizičko nasilje
Guranje, šamaranje, davljenje, udaranje, bacanje predmeta, zaključavanje ili sprečavanje da izađete. Davljenje je posebno opasan znak - istraživanja pokazuju da značajno povećava rizik od teškog nasilja u budućnosti.

## Psihičko nasilje
- Stalno omalovažavanje, vrijeđanje i ponižavanje
- Prijetnje vama, djeci, kućnim ljubimcima ili samoubistvom
- Izolacija od porodice i prijatelja
- Ljubomora i kontrola kretanja
- Uvjeravanje da ste vi krivi ili da "umišljate" (gaslighting)

## Ekonomsko nasilje
Oduzimanje plate, zabrana zaposlenja, kontrola svakog troška, uzimanje kredita na vaše ime ili uskraćivanje novca za osnovne potrebe.

## Seksualno nasilje
Svaki seksualni čin bez slobodnog pristanka je nasilje - i u braku i u vezi.

## Digitalno nasilje
Provjeravanje telefona, traženje lozinki, praćenje lokacije, prijetnje porukama, objavljivanje ili prijetnja objavljivanjem intimnih fotografija.

## Važno
Nasilje nikada nije vaša krivica. Ako prepoznajete neke od ovih znakova, razgovarajte sa nekim kome vjerujete ili nazovite SOS liniju 1265 (FBiH) ili 1264 (RS).
''',
  ),
  BlogArticle(
    id: 'sigurnosni-plan',
    title: 'Sigurnosni plan korak po korak',
    category: 'Sigurnost',
    readMinutes: 6,
    summary: 'Kako se pripremiti unaprijed: torba za hitni odlazak, dogovoreni signali i sigurni putevi.',
    body: '''
Sigurnosni plan je unaprijed promišljen plan šta ćete uraditi ako se nađete u opasnosti. Napravite ga kada ste mirni - u stresu je teško razmišljati.

## Kod kuće
- Uočite prostorije iz kojih možete izaći i izbjegavajte kuhinju, kupatilo i garažu tokom svađe (oštri predmeti, nema izlaza).
- Dogovorite tajnu riječ ili signal sa komšinicom, prijateljicom ili djecom koji znači "zovi policiju".
- Naučite djecu kako da pozovu 122 i da se sklone.

## Torba za hitni odlazak
Pripremite torbu i ostavite je kod osobe od povjerenja:
- Lične dokumente (lična karta, pasoš, izvodi, zdravstvene knjižice) ili njihove kopije
- Nešto novca, rezervni ključevi, punjač za telefon
- Lijekove i recepte
- Kopije dokaza o nasilju (fotografije, ljekarski nalazi)

## Na putu i u javnosti
- Mijenjajte rute i vrijeme kretanja ako vas neko prati.
- Javite osobi od povjerenja kuda idete i kada očekujete da stignete.
- U HelpLinku uključite sigurnosni tajmer (Dead man's switch) - ako ne potvrdite PIN-om da ste dobro, lokacija se šalje vašim kontaktima.

## Odlazak iz veze
Period odlaska je statistički najopasniji. Ako planirate otići, javite se SOS liniji - pomoći će vam da to uradite što sigurnije.
''',
  ),
  BlogArticle(
    id: 'digitalna-sigurnost',
    title: 'Digitalna sigurnost: zaštitite telefon i lokaciju',
    category: 'Digitalno',
    readMinutes: 5,
    summary: 'Kako provjeriti da li vas neko prati preko telefona i kako sigurno koristiti aplikacije.',
    body: '''
Telefon može biti vaš najveći saveznik - ali i alat za praćenje, ako ga neko drugi kontroliše.

## Znakovi da je telefon kompromitovan
- Osoba zna gdje ste bili ili šta ste pisali, a niste joj rekli
- Baterija se neobično brzo prazni, telefon je topao i kad ga ne koristite
- Pojavile su se nepoznate aplikacije ili profili za upravljanje uređajem

## Šta možete uraditi
- Promijenite PIN telefona i lozinke (e-mail, Google/Apple račun, društvene mreže) sa uređaja kojem vjerujete.
- Uključite dvostepenu provjeru.
- Provjerite dijeljenje lokacije (Google Maps, Find My, WhatsApp) i uređaje prijavljene na vaš račun.
- Pregledajte instalirane aplikacije i administratore uređaja.

## Pažnja
Ako nasilnik primijeti da ste odjednom sve promijenili, to može povećati opasnost. Ponekad je sigurnije nabaviti drugi, jeftini telefon za komunikaciju sa službama podrške. Savjetujte se sa SOS linijom.

## HelpLink i privatnost
Postavite PIN u HelpLinku i, ako je potrebno, PIN pod prisilom: ako vas neko natjera da ugasite uzbunu, unesite PIN pod prisilom - aplikacija će izgledati kao da je ugašena, a vaši kontakti će dobiti upozorenje.
''',
  ),
  BlogArticle(
    id: 'kako-pomoci',
    title: 'Kako pomoći prijateljici koja trpi nasilje',
    category: 'Pomoć',
    readMinutes: 4,
    summary: 'Šta reći, a šta izbjegavati kada vam se neko povjeri.',
    body: '''
Ako vam se prijateljica, sestra ili kolegica povjeri, vaša reakcija može biti presudna.

## Šta pomaže
- Slušajte bez osuđivanja i vjerujte joj.
- Recite jasno: "Nisi ti kriva. Ne zaslužuješ ovo."
- Pitajte šta joj treba, umjesto da odlučujete umjesto nje.
- Ponudite konkretnu pomoć: čuvanje torbe za hitni odlazak, smještaj, pratnju do policije ili ljekara.
- Dogovorite tajni signal ili poruku koja znači da treba pozvati pomoć.

## Šta izbjegavati
- "Zašto ga jednostavno ne ostaviš?" - odlazak je složen i često najopasniji trenutak.
- Suočavanje sa nasilnikom - to može ugroziti nju.
- Pritisak i ultimatumi.

## Kada odmah zvati 122
Ako čujete ili vidite nasilje u toku, ili ako postoji prijetnja oružjem ili smrću - zovite policiju odmah.

Podršku i savjet za sebe, kao osobu koja pomaže, možete dobiti i na SOS linijama 1265 (FBiH) i 1264 (RS).
''',
  ),
  BlogArticle(
    id: 'nakon-nasilja',
    title: 'Nakon nasilja: dokumentujte i potražite pomoć',
    category: 'Pomoć',
    readMinutes: 4,
    summary: 'Kako sačuvati dokaze, zašto je ljekarski pregled važan i koja vam prava pripadaju.',
    body: '''
Nakon nasilnog događaja važno je da se prvo pobrinete za svoju sigurnost i zdravlje.

## Zdravlje
Javite se hitnoj pomoći (124) ili ljekaru čak i ako povrede ne izgledaju ozbiljno - posebno nakon davljenja ili udarca u glavu, jer posljedice mogu nastupiti kasnije. Tražite da se u nalaz upiše kako su povrede nastale.

## Dokazi
- Fotografišite povrede i oštećene stvari, sa datumom.
- Sačuvajte prijeteće poruke i pozive (snimci ekrana).
- Vodite kratke bilješke: datum, vrijeme, šta se desilo, svjedoci.
- Kopije čuvajte na sigurnom mjestu ili kod osobe od povjerenja.

## Vaša prava
Imate pravo prijaviti nasilje policiji, tražiti zaštitne mjere, besplatnu pravnu pomoć i smještaj u sigurnoj kući. Imate pravo i na podršku tokom cijelog postupka.

## Briga o sebi
Strah, stid, ljutnja i zbunjenost su normalne reakcije. Razgovor sa psihologinjom ili savjetnicom na SOS liniji može pomoći.
''',
  ),
  BlogArticle(
    id: 'vodic-helplink',
    title: 'Vodič: zaštitne funkcije HelpLinka',
    category: 'HelpLink',
    readMinutes: 6,
    summary: 'Kako podesiti tihi SOS, detekciju pada, sigurnosni tajmer, praćenje, offline mape i medicinsku karticu.',
    body: '''
HelpLink je napravljen da vam pomogne i kada ne možete gledati u ekran ili nemate internet. Podesite ga unaprijed i isprobajte.

## 1. Kontakti i PIN
U kartici Profil dodajte do 5 osoba od povjerenja i postavite PIN. Po želji postavite i PIN pod prisilom.

## 2. Tihi SOS (tipke za zvuk)
Pritisnite tipku za pojačavanje ili smanjivanje zvuka 5 puta brzo zaredom (unutar 4 sekunde). Aplikacija tiho šalje lokaciju kontaktima i potvrđuje kratkom vibracijom - bez alarma i bez potrebe da gledate u ekran. Najpouzdanije radi dok je HelpLink otvoren na ekranu; u pozadini rad zavisi od uređaja, pa ga isprobajte unaprijed. Ako je zvuk već na maksimumu, koristite tipku za smanjivanje.

## 3. Detekcija pada i udarca
Kada telefon registruje pad ili snažan udarac, počinje odbrojavanje od 15 sekundi. Ako ne otkažete, lokacija se automatski šalje kontaktima.

## 4. Sigurnosni tajmer (Dead man's switch)
Postavite vrijeme, npr. 60 minuta, kad idete na rizičan sastanak ili putujete. Ako do isteka ne unesete PIN, posljednja poznata lokacija se šalje odabranim kontaktima. 5 minuta prije isteka dobit ćete podsjetnik.

## 5. Kontinuirano SMS praćenje
Nakon slanja SOS-a, dok se ne deaktivira, aplikacija svakih 5 minuta provjerava lokaciju i šalje novu ako ste se pomjerili.

## 6. Offline mape
U kartici Mape, dok imate internet, preuzmite paket za svoju okolinu. Tada ćete i bez interneta vidjeti najbližu bolnicu, policiju i apoteku, sa sačuvanim rutama.

## 7. Morse SOS alarm
Maksimalna jačina zvuka i blicanje lampe u ritmu SOS (... --- ...) - za privlačenje pažnje u mraku ili ruševinama.

## 8. Medicinska kartica
Unesite krvnu grupu, alergije, bolesti i terapiju. Uključite prikaz na zaključanom ekranu da bi spasioci mogli vidjeti podatke bez otključavanja telefona.
''',
  ),
];
