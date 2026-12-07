# HelpLink

HelpLink je Flutter aplikacija za prevenciju nasilja nad ženama i brzu pomoć u hitnim situacijama. Radi na **Androidu** i **iOS-u** iz jednog koda.

## Funkcije

| Funkcija | Gdje | Opis |
|---|---|---|
| SOS dugme | SOS | Šalje SMS sa GPS lokacijom svim hitnim kontaktima (do 5). |
| Kontinuirano SMS praćenje | Zaštita | Nakon SOS-a, svakih 5 min šalje novu lokaciju ako se osoba pomjerila > 30 m, dok se SOS ne deaktivira (PIN). |
| Detekcija pada/udarca | Zaštita | Akcelerometar + žiroskop. Odbrojavanje 15 s, zatim automatsko slanje lokacije. |
| Tajni okidač | Zaštita | 5 pritisaka tipke za zvuk (gore ili dolje) u 4 s → tihi SOS, potvrda vibracijom. |
| Dead man's switch | Zaštita / SOS | Tajmer; ako se PIN ne unese do isteka, posljednja poznata lokacija ide odabranim kontaktima. Podsjetnik 5 min prije isteka. |
| PIN pod prisilom | Profil | Lažno "gašenje" SOS-a/tajmera: UI izgleda ugašeno, a kontakti tiho dobijaju upozorenje. |
| Offline mape | Mape | Bolnice, policija, apoteke (OpenStreetMap), keširana mapa i sačuvane pješačke rute u krugu od 15 km. |
| Morse SOS alarm | SOS / Zaštita | Maksimalna jačina zvuka + blicanje lampe i ekrana u ritmu ··· ‒‒‒ ···. |
| Medicinska kartica | Profil / SOS | Krvna grupa, alergije, bolesti, terapija; prikaz na zaključanom ekranu kao stalna notifikacija. |
| Blog | Blog | Članci o prepoznavanju nasilja, sigurnosnom planu, digitalnoj sigurnosti i pomoći u BiH. Rade offline. |

## Struktura

```
lib/
  main.dart                     # aplikacija, navigacija, povezivanje senzora sa SOS-om
  data/blog_articles.dart       # sadržaj bloga
  screens/                      # SOS, Zaštita, Mape, Blog, Profil, odbrojavanje, alarm, med. kartica
  services/
    app_settings.dart           # kontakti, PIN, postavke, medicinski podaci
    sos_service.dart            # slanje SOS-a, stanje, tekstovi poruka
    background_service.dart     # foreground servis: tajmer i SMS praćenje u pozadini
    fall_detection_service.dart # algoritam detekcije pada
    secret_trigger_service.dart # tipke za zvuk
    dead_mans_switch_service.dart
    morse_alarm_service.dart    # generator zvuka, lampa
    offline_map_service.dart    # Overpass mjesta, keš pločica, rute
    notification_service.dart   # lock-screen kartica i upozorenja
  widgets/common.dart           # zajednički UI, PIN dijalozi
```

## Pokretanje

```bash
flutter pub get
flutter run
```

Pri prvom pokretanju dozvolite SMS, lokaciju i obavještenja. U Profilu dodajte kontakte, postavite PIN i uključite **Dozvoli rad u pozadini**.

## Ograničenja platforme

- **iOS ne dozvoljava tiho slanje SMS-a.** Na iOS-u se otvara aplikacija Poruke sa pripremljenom porukom; automatsko SMS praćenje i slanje dok je aplikacija u pozadini nisu mogući bez serverskog SMS servisa (npr. Twilio).
- **Detekcija pada i tajni okidač** rade dok proces aplikacije radi (na Androidu ga foreground servis drži živim). Ako se aplikacija prisilno ugasi, ove funkcije staju; tajmer i SMS praćenje nastavljaju u servisu.
- **Tipke za zvuk** se pouzdano čitaju dok je aplikacija otvorena. Dok je ekran zaključan, neki telefoni tipkama mijenjaju jačinu zvona umjesto medija, pa okidač ne mora reagovati.
- **Lock-screen kartica** je stalna notifikacija; korisnica mora u postavkama telefona dozvoliti prikaz sadržaja obavještenja na zaključanom ekranu.
- **Offline rute** su sačuvane za mjesto gdje je paket preuzet (do 1,5 km od te tačke). Dalje od toga aplikacija bez interneta prikazuje smjer i zračnu udaljenost.
- Pločice mape dolaze sa `tile.openstreetmap.org`, a rute sa `routing.openstreetmap.de`. Za objavu u produkciji pređite na vlastiti ili komercijalni tile/routing servis (pravila korištenja OSM servera).

## Tehnologije

Flutter (Dart), sensors_plus, flutter_map, flutter_foreground_task, flutter_local_notifications, audioplayers, torch_light, volume_controller, geolocator.
