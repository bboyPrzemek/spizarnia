# Logowanie i udostępnianie spiżarni — konfiguracja Firebase

Dane spiżarni są teraz w chmurze (Cloud Firestore), a konta w Firebase Authentication.
Plan darmowy (Spark) wystarcza do użytku domowego. Karta płatnicza nie jest potrzebna.

## 1. Projekt w Firebase (przeglądarka)
1. https://console.firebase.google.com → "Create a project" (Analytics możesz wyłączyć).
2. Build → Authentication → Get started → Sign-in method → włącz **Email/Password**.
3. Build → Firestore Database → Create database → wybierz region w Europie
   (np. eur3 albo europe-west) → tryb produkcyjny.
4. Firestore → zakładka **Rules** → wklej całą zawartość pliku `firestore.rules` → **Publish**.

## 2. Pakiety w projekcie
W katalogu projektu:
  flutter pub remove sqflite sqflite_common_ffi sqflite_common_ffi_web sqlite3_flutter_libs path_provider path
  flutter pub add firebase_core firebase_auth cloud_firestore
(jeśli któryś pakiet z pierwszej komendy nie jest w projekcie, pomiń go)

## 3. Połączenie aplikacji z projektem (flutterfire)
  npm install -g firebase-tools          (wymaga Node.js)
  firebase login
  dart pub global activate flutterfire_cli
  flutterfire configure
Wybierz swój projekt i platformę Android (opcjonalnie iOS).
Komenda utworzy `lib/firebase_options.dart` (nadpisze mój plik zastępczy) i doda
`google-services.json` oraz potrzebne wpisy w plikach Gradle.
Gdy Windows nie zna komendy `flutterfire`, dodaj do PATH:
  %LOCALAPPDATA%\Pub\Cache\bin

WAŻNE: najpierw wgraj `lib/` z paczki, DOPIERO POTEM uruchom `flutterfire configure`,
żeby wygenerowany firebase_options.dart nie został nadpisany.

## 4. Android
- minSdk w android/app/build.gradle(.kts) musi wynosić co najmniej 23.
- Uprawnienia INTERNET i CAMERA w AndroidManifest.xml zostają jak były.

## 5. Uruchomienie
  flutter clean
  flutter pub get
  flutter run -d <id_telefonu>

## Jak działa udostępnianie
- Każdy zakłada konto (e-mail + hasło).
- Właściciel spiżarni: menu (☰) → "Udostępnianie i członkowie" → wpisuje e-mail drugiej osoby
  (ta osoba musi najpierw założyć konto w aplikacji).
- Dodani członkowie widzą tę samą spiżarnię na żywo i mogą dodawać, edytować i usuwać produkty
  oraz kategorie. Osoby dodaje i usuwa tylko właściciel. Członek może opuścić spiżarnię.
- Jedno konto może należeć do wielu spiżarni (przełączanie w menu ☰).

## Uwagi
- Dotychczasowe dane z lokalnej bazy (sqflite) nie są przenoszone. Nowa spiżarnia startuje
  z kategoriami domyślnymi. 
- Zdjęcia robione aparatem są zmniejszane i zapisywane w dokumencie produktu,
  dzięki czemu widzą je wszyscy członkowie (Firebase Storage nie jest potrzebny).
- Bez internetu aplikacja działa na pamięci podręcznej Firestore na telefonie,
  a zmiany wyślą się po odzyskaniu połączenia.

## Potwierdzanie adresu e-mail
- Po rejestracji aplikacja wysyła link potwierdzający i wylogowuje użytkownika.
  Zalogować się można dopiero po kliknięciu linku.
- Reguły Firestore (`firestore.rules`) wymagają potwierdzonego adresu, więc nawet
  obejście aplikacji nie da dostępu do danych. PO ZMIANIE wklej reguły ponownie
  (Firestore → Rules → Publish).
- Wygląd wiadomości zmienisz w konsoli: Authentication → Templates → Email address verification.
- Konta założone przed tą zmianą też muszą potwierdzić adres (zobaczą ekran z prośbą o potwierdzenie).
