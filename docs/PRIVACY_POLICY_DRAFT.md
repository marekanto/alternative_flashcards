# AltCards — polityka prywatności (projekt do uzupełnienia)

> **STATUS: WEWNĘTRZNY PROJEKT — NIE PUBLIKOWAĆ.** Dokument odzwierciedla przegląd kodu i aktualnej konfiguracji Supabase z 5 grudnia 2026 r. Nie jest opinią prawną. Pola oznaczone **[DECYZJA WYDAWCY]** lub **[WERYFIKACJA]** muszą zostać uzupełnione i sprawdzone przed publikacją. Nie należy traktować tego tekstu jako potwierdzenia zgodności z RODO ani politykami sklepów.

**Wersja:** 0.1-draft  
**Data wejścia w życie:** [DECYZJA WYDAWCY: data publikacji]  
**Administrator / wydawca:** [DANE POTWIERDZONE PRYWATNIE — wstawić do publicznej wersji przed publikacją; wartości celowo pominięte w roboczym repozytorium]  
**Kontakt w sprawach prywatności:** [KONTAKT POTWIERDZONY I ZATWIERDZONY PRYWATNIE — wstawić do publicznej wersji przed publikacją; wartość pominięta w roboczym repozytorium]  
**Inspektor ochrony danych:** [WSTĘPNA OCENA: przy obecnej skali nie stwierdzono przesłanek wskazujących na obowiązek wyznaczenia IOD; decyzja o dobrowolnym powołaniu pozostaje po stronie administratora. Dane kontaktowe należy podać tylko, jeśli IOD zostanie powołany lub wyznaczenie stanie się wymagane.]  
**Publiczny adres tej polityki:** [DECYZJA WYDAWCY: stabilny URL]

## 1. Kogo i czego dotyczy ta polityka

Ta polityka opisuje przetwarzanie danych w aplikacji AltCards — narzędziu do nauki z fiszek, zapisywania postępów i opcjonalnego udostępniania talii innym użytkownikom. Dotyczy wersji internetowej oraz aplikacji mobilnych opartych na Capacitor, o ile dana funkcja jest w nich dostępna.

Administratorem jest właściciel AltCards prowadzący potwierdzoną przez siebie polską jednoosobową działalność gospodarczą. Właściciel przekazał prywatnie dane firmy i adres oraz zatwierdził ich publikację w finalnej polityce; wartości celowo pominięto w tym wewnętrznym pliku repozytorium i należy je wstawić do wersji publicznej przed publikacją. Rzeczywisty sposób określania celów i środków przetwarzania należy jeszcze potwierdzić przy finalnej ocenie administratora. Dostawcy infrastruktury i usług zewnętrznych nie są automatycznie administratorami ani podmiotami przetwarzającymi w rozumieniu RODO tylko dlatego, że aplikacja wysyła do nich żądania — ich role i warunki umowne wymagają weryfikacji.

## 2. Dane przetwarzane przez AltCards

### Konto i profil
- Adres e-mail używany do rejestracji, logowania i obsługi konta przez Supabase Auth.
- Identyfikator konta Supabase.
- Pseudonim wybrany przez użytkownika i data utworzenia profilu.
- Dane sesji i informacje techniczne niezbędne do uwierzytelnienia i synchronizacji — zakres i retencję po stronie dostawcy należy potwierdzić.

W aktualnej bazie tabela profili zawiera identyfikator, pseudonim i datę utworzenia. Obecna polityka RLS oraz uprawnienia Data API pozwalają rolom anon i authenticated odczytywać wszystkie rekordy profili. Oznacza to, że publicznie dostępne są nie tylko pseudonimy używane przy talii lub rankingu, ale także identyfikatory profili i daty ich utworzenia. **To ustawienie wymaga przeglądu i decyzji przed publicznym uruchomieniem; nie należy zakładać, że pseudonim jest jedyną publiczną informacją.**

### Nauka i ustawienia
- Talie, fiszki, teksty na obu stronach, kontekst, adresy obrazów, harmonogram powtórek, historia nauki, postępy i ustawienia.
- Dane są zapisywane lokalnie na urządzeniu w pamięci przeglądarki / WebView. Dla zalogowanego użytkownika stan aplikacji jest także synchronizowany z Supabase w tabeli app_states.
- Zdarzenia XP są zapisywane w xp_logs. Aplikacja udostępnia także ranking pokazujący pseudonimy i sumy XP.

Nie należy umieszczać w fiszkach haseł, danych logowania ani informacji poufnych. Użytkownik sam decyduje, jakie treści zapisuje w prywatnych taliach.

### Publiczne talie i moderacja
Udostępnienie talii jest działaniem dobrowolnym. Przekazywane są jej nazwa, język i zawartość fiszek, w tym tekst, kontekst i zapisane adresy obrazów, wraz z identyfikatorem autora i danymi technicznymi potrzebnymi do obsługi biblioteki.

Nowe i edytowane talie przechodzą ograniczony, automatyczny filtr regułowy po stronie serwera. Jeśli filtr ich nie zablokuje, stają się publiczne od razu i mogą być wyświetlane oraz kopiowane w bibliotece; pseudonim autora może być pokazywany przy talii. Administrator nie zatwierdza każdej talii przed publikacją. Filtr nie wykrywa wszystkich naruszeń. Użytkownicy mogą zgłaszać publiczne talie i blokować autorów; moderator może po zgłoszeniu ukryć lub usunąć talię albo zawiesić możliwość publikowania. Zgłoszenia i historia działań moderatora nie są publiczne.

W związku z bezpieczeństwem i moderacją przetwarzane mogą być:
- identyfikatory autora, osoby zgłaszającej i moderatora;
- treść talii, status moderacji i powód decyzji;
- kategoria zgłoszenia i opcjonalny opis zgłoszenia;
- informacja o zablokowaniu użytkownika;
- informacja o zawieszeniu możliwości publikowania;
- notatki z przeglądu oraz historia działań moderatora.

Dostęp do raportów i danych moderacyjnych jest realizowany przez kontrolowane po stronie serwera funkcje Supabase; nie jest to publiczna lista zgłoszeń.

### Opinie i kontakt z zespołem
Po świadomym wysłaniu opinii formularz przekazuje do Web3Forms treść wiadomości oraz adres e-mail zalogowanego użytkownika; jeśli użytkownik nie jest zalogowany, formularz przekazuje tekst „Anonim”. Wiadomość może zawierać dane osobowe, jeżeli użytkownik sam umieści je w treści. Nie należy przesyłać haseł, danych płatniczych ani informacji poufnych.

Formularz jest technicznie obsługiwany przez Web3Forms. Test produkcyjny z 5 grudnia 2026 r. potwierdził, że wiadomość wysłana z działającej wersji GitHub Pages dociera do skonfigurowanego odbiorcy. Właściciel potwierdził plan Free i retencję formularza 3 lata; 30-dniowa historia w panelu jest odrębnym limitem widoczności. Funkcja `Restrict to Domain` jest dostępna wyłącznie w planie Pro, a obecny przepływ z GitHub Pages działa bez niej. Przed publikacją pozostaje potwierdzić zastosowanie DPA do konkretnego konta oraz praktyczną procedurę eksportu i usunięcia zgłoszenia.

### Formalne zgłoszenia dotyczące nielegalnych treści (Akt o usługach cyfrowych)

AltCards udostępnia osobny [formularz zgłoszenia DSA](https://marekanto.github.io/alternative_flashcards/dsa-notice.html) dotyczący konkretnych treści w publicznej bibliotece talii, które zgłaszający uważa za nielegalne. Formularz wymaga wskazania dokładnej lokalizacji treści, przedstawienia dostatecznie uzasadnionego wyjaśnienia, podania imienia i nazwiska oraz adresu e-mail (z wyjątkiem określonym w art. 16 ust. 2 lit. c DSA dla informacji, które mogą dotyczyć przestępstw z art. 3–7 dyrektywy 2011/93/UE) oraz złożenia oświadczenia dobrej wiary. Zwykłe zgłoszenia naruszeń Zasad społeczności nadal można składać przez przycisk `Zgłoś talię` w aplikacji.

Formularz przekazuje zgłoszenie przez Web3Forms do monitorowanej skrzynki wydawcy. Właściciel potwierdził 6 grudnia 2026 r., że test wysłany z opublikowanej strony dotarł do tej skrzynki. Komunikat na stronie potwierdza jedynie techniczne przyjęcie zgłoszenia przez dostawcę formularza — nie jest automatycznym potwierdzeniem e-mail dla zgłaszającego. Właściciel osobiście monitoruje skrzynkę, ręcznie potwierdza odbiór i przekazuje uzasadnioną decyzję wraz z informacją o dostępnych środkach zaskarżenia. Gdy ma to zastosowanie, autor treści otrzymuje także uzasadnienie ograniczenia lub usunięcia zgodnie z art. 17 DSA. Web3Forms Free nie wysyła automatycznych wiadomości potwierdzających.

Wewnętrzny cel dla formalnych zgłoszeń DSA wynosi maksymalnie **14 dni kalendarzowych** na potwierdzenie odbioru i przekazanie uzasadnionej decyzji z informacją o dostępnych środkach zaskarżenia. Nie jest to termin ustawowy ani zgoda na zwłokę; obowiązek działania bez zbędnej zwłoki pozostaje, a sprawy pilne wymagają szybszej reakcji. Cel ten nie jest SLA dla zwykłych zgłoszeń „Zgłoś talię”.

Techniczne dostarczenie formularza do skrzynki zostało sprawdzone w środowisku produkcyjnym. Nadal wymagają potwierdzenia: praktyczne wykonanie ręcznego potwierdzenia i komunikacji decyzji/uzasadnienia, podstawa prawna i retencja zgłoszeń, finalne punkty kontaktowe i warunki usługi oraz kwalifikacja usługi na gruncie DSA. Projekt pozostaje wewnętrzny i nie może być publikowany przed zakończeniem tych decyzji oraz uzupełnieniem zatwierdzonych danych administratora i kontaktu.

## 3. Funkcje zewnętrzne uruchamiane przez użytkownika

### Wyszukiwanie obrazów — Wikimedia Commons
Gdy użytkownik uruchamia wyszukiwanie obrazu dla fiszki, aplikacja wysyła tekst strony przedniej do API Wikimedia Commons. W razie braku wyników może wysłać tekst strony tylnej, a następnie pierwszy wyraz tekstu strony przedniej. Zwrócony adres miniatury może zostać zapisany przy fiszce i zsynchronizowany jako część stanu nauki.

Nie ustalono retencji żądań ani metadanych technicznych po stronie Wikimedia. Przed publikacją należy sprawdzić aktualną politykę prywatności i warunki API tego dostawcy.

### Słownik PONS
W widoku tworzenia fiszki znajduje się link do PONS. Dopiero po jego otwarciu przez użytkownika tekst strony przedniej fiszki jest umieszczany w parametrze zapytania adresu PONS. Aplikacja nie wykonuje w tym miejscu własnego zapytania API. Po przejściu użytkownik korzysta z zewnętrznej strony i jej polityki prywatności.

W obecnej wersji AltCards nie oferuje sugestii AI i nie wysyła treści fiszek do dostawcy modeli AI. Funkcje AI są odłożone do czasu zakończenia podstawowego wydania mobilnego. Każda przyszła funkcja AI będzie wymagała osobnej oceny dostawcy, danych, podstawy prawnej i aktualizacji tej polityki przed wdrożeniem.

## 4. Dostawcy i lokalizacja danych

- **Supabase:** produkcyjny projekt AltCards działa w regionie `eu-north-1`, a organizacja korzysta z planu Free. Aktualna informacja regionalna Supabase mówi, że baza PostgreSQL, usługa Auth i obiekty Storage są hostowane w wybranym regionie. DPA wyraźnie obejmuje regionem bazę główną i jej kopie zapasowe; jednocześnie metadane projektu, logi systemowe/użytkowania, telemetria i obsługa klienta mogą być przetwarzane poza regionem projektu. Supabase Pte. Ltd. (Singapur) jest wskazana jako główny podmiot przetwarzający w ramach umów, a Supabase, Inc. (USA) zapewnia wsparcie i działania operacyjne, gdy jest to potrzebne. Supabase wskazuje SCC jako mechanizm transferów do Singapuru i USA. Aktualna lista podwykonawców: https://supabase.com/legal/customer-resources/subprocessor-list. Region `eu-north-1` nie oznacza, że wszystkie logi i operacje pozostają w tej lokalizacji. Według DPA Supabase działa jako podmiot przetwarzający dane projektu objęte DPA, a klient jako administrator; dla niektórych danych, które Supabase zbiera we własnych celach (np. dane konta/billingu i część telemetrii), może działać jako odrębny administrator na podstawie własnej polityki prywatności. Rola zależy więc od konkretnej kategorii danych i celu. Przed publikacją należy potwierdzić, że aktualne DPA jest częścią warunków zaakceptowanych dla konta właściciela.
- **Web3Forms:** obsługuje dobrowolne opinie i wiadomości. Opublikowana DPA Web3Creative (13 lipca 2026 r.) określa role dostawcy i klienta w odniesieniu do danych zgłoszeń oraz wymienia autoryzowanych podwykonawców: AWS, Cloudflare, Hetzner, CleanTalk, Automattic/Akismet, SparrowDesk, Microsoft Clarity i Web3Analytics/Umami. Właściciel potwierdził plan Free, jednego skonfigurowanego odbiorcę, retencję formularza 3 lata i brak widocznych w panelu opcjonalnych integracji. 30-dniowa historia w panelu jest odrębnym limitem widoczności. Test z działającej domeny GitHub Pages zakończył się dostarczeniem wiadomości. `Restrict to Domain` jest funkcją Pro i nie jest dostępna w planie Free; nie była potrzebna do przetestowanego przepływu. Dostawca działa z Indii i wskazuje SCC dla odpowiednich transferów z EOG. Opublikowana lista jest listą podwykonawców autoryzowanych przez dostawcę; nie dowodzi, że każdy z nich otrzymuje dane zgłoszeń AltCards. Właściciel odłożył kontakt z dostawcą w celu wyjaśniania dokładnych przepływów. Przed publikacją należy potwierdzić, czy DPA zostało przedstawione i zaakceptowane dla tego konta, oraz sprawdzić praktyczny eksport i usuwanie zgłoszeń. Nie należy twierdzić, że konkretny podwykonawca otrzymuje określone pola formularza bez potwierdzenia.
- **Wikimedia Commons:** otrzymuje zapytania tekstowe w momencie wyszukiwania obrazu. Retencja i transfery wymagają sprawdzenia według aktualnych dokumentów dostawcy.
- **PONS:** otrzymuje zapytanie dopiero po otwarciu linku słownikowego. Dalsze przetwarzanie podlega dokumentom PONS.
- **Capacitor i Supabase JavaScript:** są zależnościami aplikacji mobilnej / webowej, a nie samodzielnymi powodami do stwierdzenia, że konkretne dane trafiają do ich twórców. Należy zweryfikować praktyki SDK w finalnym archiwum iOS oraz raport prywatności Xcode.

Nie należy uzupełniać listy transferów, lokalizacji ani podwykonawców na podstawie domysłów. W szczególności lokalizacja bazy Supabase nie potwierdza automatycznie lokalizacji wszystkich usług i logów dostawcy.

## 5. Cele i podstawy prawne

Dane mogą być przetwarzane w celu:
- utworzenia i zabezpieczenia konta oraz uwierzytelnienia;
- zapisu, synchronizacji i przywracania nauki;
- udostępniania i kopiowania publicznych talii;
- wyświetlania pseudonimu i rankingu XP;
- zapobiegania nadużyciom za pomocą ograniczonego filtra regułowego, rozpatrywania zgłoszeń, blokowania autorów, usuwania treści i egzekwowania zasad społeczności;
- odpowiedzi na dobrowolnie wysłane opinie;
- realizacji wyszukiwania obrazów i słownika, gdy użytkownik uruchomi te funkcje.

**[DECYZJA WYDAWCY — WYMAGA ANALIZY PRAWNEJ]** Dla każdego celu należy ustalić i udokumentować właściwą podstawę z art. 6 RODO (np. wykonanie umowy, uzasadniony interes lub zgoda — zależnie od rzeczywistego celu, nie automatycznie). Nie publikować tej sekcji z przykładowymi podstawami bez decyzji administratora. Jeżeli opierasz przetwarzanie na uzasadnionym interesie, opisz konkretny interes i przeprowadź odpowiedni test równowagi.

## 6. Okresy przechowywania

Nie ustalono jeszcze kompletnych okresów retencji. Przed publikacją administrator musi przyjąć i udokumentować okres lub kryteria dla każdej kategorii:
- dane konta, profilu i stanu nauki;
- logi i dane sesji Supabase: w planie Free panel udostępnia logi API/bazy przez 1 dzień, a Auth Audit Logs przez 24 godziny. Są to okna dostępności logów dla klienta, a nie potwierdzenie całkowitego okresu przechowywania wszystkich wewnętrznych logów dostawcy;
- talie publiczne, odrzucone i usunięte;
- raporty moderacyjne, opis zgłoszenia i notatki;
- dziennik działań moderacyjnych;
- opinie wysłane przez Web3Forms: ustawiona retencja formularza wynosi 3 lata; panel Free pokazuje 30 dni historii, co jest odrębnym ustawieniem;
- dane techniczne i logi dostawców zewnętrznych.

Nie deklarować „przechowujemy tylko tak długo, jak to konieczne” bez określenia kryteriów, które można faktycznie wykonać. Aktualny model moderacji zachowuje raport po usunięciu konta zgłaszającego (identyfikator zgłaszającego jest ustawiany na NULL), a wpisy audytowe pozostają z odłączonymi identyfikatorami aktora i celu. To wymaga przyjęcia terminu przeglądu, retencji i ewentualnego usuwania/anonymizacji szczegółów.

## 7. Usuwanie konta i danych

Aplikacja udostępnia funkcję usunięcia konta, która wywołuje funkcję bazy delete_user_account. Przegląd definicji funkcji i kluczy obcych wskazuje, że usunięcie konta usuwa m.in. profil, stan aplikacji, XP, własne publiczne talie, powiązania kopii, blokady i zawieszenie dotyczące usuwanego konta. Sesje i tożsamości Supabase są usuwane zgodnie z relacjami Auth.

Jeżeli usuwana jest talia źródłowa, rekordy deck_copies odnoszące się do tej talii również są usuwane. Należy osobno potwierdzić, czy kopie fiszek zapisane już w stanie nauki innego użytkownika pozostają u tego użytkownika — w aktualnym modelu stanów aplikacji są kopiami danych w jego własnym app_states i nie są automatycznie usuwane przez samo skasowanie rekordu źródłowego.

Zgłoszenia pozostają w bazie, ale identyfikator zgłaszającego jest odłączany. Historia moderacji pozostaje, ale identyfikatory moderatora/aktora i celu są odłączane. Blokady i zawieszenia powiązane z usuwanym kontem są usuwane. Zachowanie to wynika z aktualnych kluczy obcych, ale test usunięcia na koncie testowym i kontrola wszystkich danych są nadal wymagane w issue #134. Nie używać głównego konta właściciela do testu usunięcia.

**[DECYZJA WYDAWCY]** Ustal, czy usunięcie konta ma powodować dodatkowe usunięcie lub anonimizację treści raportów, notatek i kopii nauki innych użytkowników, oraz określ okres retencji tych danych.

## 8. Prawa użytkownika

Z zastrzeżeniem warunków i ograniczeń wynikających z obowiązujących przepisów użytkownik może mieć prawo do dostępu do danych, sprostowania, usunięcia, ograniczenia przetwarzania, przenoszenia danych, sprzeciwu, a jeżeli podstawą jest zgoda — jej wycofania. Użytkownik może także wnieść skargę do właściwego organu nadzorczego.

**[DECYZJA WYDAWCY]** Uzupełnij procedurę przyjmowania i obsługi wniosków, kanał kontaktu, sposób weryfikacji tożsamości i właściwy organ nadzorczy. Nie należy obiecywać konkretnej procedury, której nie ma.

## 9. Dzieci i ocena wiekowa

Ostateczna kategoria wiekowa aplikacji nie została potwierdzona w tym dokumencie. Publiczne talie muszą pozostawać w granicach końcowej oceny wiekowej. Obecnie nie należy zbierać daty urodzenia ani wdrażać bramki wieku bez wykazanej potrzeby i osobnej decyzji o ochronie prywatności.

Apple Guideline 1.2 dotyczy aplikacji z treściami użytkowników. Wewnętrzna ocena AltCards traktuje Guideline 1.2.1 Creator Content jako istotne ryzyko klasyfikacyjne, ponieważ użytkownicy tworzą i udostępniają talie stające się częścią procesu nauki. Sam brak monetyzacji twórców nie przesądza, że wytyczna nie ma zastosowania. Kwestia powinna zostać przedstawiona w uwagach do App Review z prośbą o potwierdzenie Apple. Do czasu potwierdzenia końcowej oceny i wyniku weryfikacji publiczne talie muszą pozostawać w granicach końcowej kategorii wiekowej; obecne zasady zabraniają treści wykraczających poza tę kategorię.

## 10. Bezpieczeństwo

Aplikacja stosuje uwierzytelnianie Supabase, reguły Row Level Security dla tabel z danymi użytkownika oraz serwerowe funkcje moderacji. Dostęp do prywatnych danych moderacji jest ograniczony. Żaden środek nie gwarantuje jednak absolutnego bezpieczeństwa. Przed publikacją należy zamknąć znane ostrzeżenia bezpieczeństwa, zweryfikować ustawienia haseł i funkcje SECURITY DEFINER oraz sprawdzić finalny build i zależności.

## 11. Zmiany polityki

Aktualizacje polityki będą publikowane pod adresem [DECYZJA WYDAWCY: publiczny URL]. Należy wskazać datę aktualizacji i poinformować użytkowników o istotnych zmianach w sposób adekwatny do ich wpływu.

## 12. Elementy do uzupełnienia przed publikacją

1. Wstawić do publicznej wersji tożsamość administratora, adres i kontakt zatwierdzone prywatnie przez właściciela; przed publikacją potwierdzić monitorowanie kanału kontaktowego.
2. Wstępna ocena nie wskazuje na obowiązek powołania IOD przy obecnej skali; decyzja o dobrowolnym powołaniu należy do administratora. Dane kontaktowe należy podać tylko wtedy, gdy IOD zostanie powołany lub jego wyznaczenie stanie się wymagane.
3. Podstawa prawna dla każdego celu oraz udokumentowany uzasadniony interes, jeśli dotyczy.
4. Supabase: pełne regiony/usługi, podwykonawcy, transfery, DPA, ustawienia Auth, logi i backupy.
5. Web3Forms: potwierdzić zastosowanie DPA do konta i praktyczny eksport/usuwanie zgłoszeń; opisać autoryzowanych podwykonawców i transfery bez zakładania, że każdy otrzymuje dane AltCards.
6. Wikimedia i PONS: aktualne warunki, polityki, lokalizacje/transfery i retencja.
7. Okresy retencji i harmonogram przeglądu danych moderacyjnych/raportów.
8. Rozwiązanie kwestii publicznego odczytu całej tabeli profili.
9. Test usunięcia konta testowego i zasada dotycząca kopii fiszek zachowanych w stanie innych użytkowników.
10. Końcowa ocena wiekowa, ocena Apple 1.2.1 i wymagania privacy manifest/signature dla Capacitor.
11. Publiczny URL polityki, link w aplikacji i teksty w App Store Connect.

---

# AltCards — Privacy Policy (draft)

> **STATUS: INTERNAL DRAFT — DO NOT PUBLISH.** This draft reflects a review of the source code and current Supabase configuration on 5 December 2026. It is not legal advice. All items marked **[PUBLISHER DECISION]** or **[VERIFICATION]** must be completed and checked before publication.

**Version:** 0.1-draft  
**Effective date:** [PUBLISHER DECISION: publication date]  
**Controller / publisher:** [IDENTITY AND ADDRESS CONFIRMED PRIVATELY — insert into the public version before publication; values intentionally omitted from this internal repository draft]  
**Privacy contact:** [CONTACT CONFIRMED AND APPROVED PRIVATELY — insert into the public version before publication; value intentionally omitted from this internal repository draft]  
**Data Protection Officer:** [PRELIMINARY SCREEN: mandatory appointment does not appear to be triggered by the currently reviewed small-scale facts; controller's voluntary-appointment decision remains open. Add contact details only if appointed or subsequently required.]  
**Public policy URL:** [PUBLISHER DECISION: stable public URL]

## 1. Scope and controller

This policy describes data processing in AltCards, a flashcard learning app that stores learning progress and optionally allows users to share decks. It covers the web app and Capacitor-based mobile apps to the extent each feature is available.

The controller is the owner of AltCards operating through the Polish sole proprietorship confirmed by the owner. The owner has privately supplied the business identity/address and approved their publication in the final policy; values are intentionally omitted from this internal repository draft and must be inserted into the public version before publication. Confirm the factual allocation of purposes and means as part of the final controller assessment. A provider is not automatically a processor or independent controller merely because the app sends it a request; contractual roles and provider terms must be checked.

## 2. Data processed by AltCards

### Account and profile
- Email address used for registration, sign-in and account operations through Supabase Auth.
- Supabase account identifier.
- User-selected nickname and profile creation date.
- Session and technical data required for authentication and sync; the provider-side scope and retention must be confirmed.

The current profiles table contains an account ID, nickname and creation date. Its current RLS policy and Data API privileges allow anon and authenticated roles to read all profile rows. Therefore profile IDs and creation dates, not only nicknames displayed beside decks or leaderboard entries, are currently publicly readable. **This setting must be reviewed before public launch; do not assume the nickname is the only public profile field.**

### Learning and settings
- Decks, flashcards, front/back text, context, image URLs, review schedule, study history/progress and settings.
- Data is stored locally in browser/WebView storage. For signed-in accounts, app state is also synchronized to Supabase in app_states.
- XP events are stored in xp_logs. The app also provides a leaderboard displaying nicknames and XP totals.

Do not store passwords, credentials or confidential information in flashcards. Users decide what to put in private decks.

### Public decks and moderation
Sharing a deck is voluntary. The app sends its name, language and flashcard content, including text, context and stored image URLs, with the author identifier and technical fields needed to operate the library.

New and edited decks pass through a limited server-side rules-based filter. If the filter does not block them, they become public immediately and may be displayed and copied in the library; the author's nickname may be shown beside a deck. An administrator does not pre-approve every deck. The filter cannot detect every violation. Users can report public decks and block creators; a moderator may hide/remove a deck or suspend publishing after a report. Reports and moderator action history are not public.

Safety and moderation may involve:
- author, reporter and moderator identifiers;
- deck content, moderation status and decision reason;
- report category and optional report details;
- user-block information;
- public-contribution suspension information;
- review notes and moderation action history.

Reports and moderation data are accessed through server-controlled Supabase functions, not a public report list.

### Feedback and support
When a user deliberately submits feedback, the form sends the message and the signed-in user's email address to Web3Forms. If the user is signed out, it sends the literal value “Anonim”. The message may contain personal data if the user includes it. Do not send passwords, payment data or confidential information.

The form is technically handled by Web3Forms. A production test on 5 December 2026 confirmed that a message submitted from the live GitHub Pages app reached the configured recipient. The owner confirmed the Free plan and a three-year form-retention setting; the 30-day dashboard history is a separate visibility limit. `Restrict to Domain` is Pro-only and is not required for the currently working GitHub Pages flow. Before publication, verify whether the DPA was presented/accepted for this account and the practical submission export/deletion procedure.

### Formal notices of allegedly illegal content (Digital Services Act)

AltCards provides a separate [DSA notice form](https://marekanto.github.io/alternative_flashcards/dsa-notice.html) for specific items in the public deck library that the notifier believes are illegal. The form asks for the exact electronic location, a sufficiently substantiated explanation, the notifier's name and email address (subject to the narrow exception in DSA Article 16(2)(c) for information alleged to involve offences in Articles 3–7 of Directive 2011/93/EU), and a good-faith statement. Ordinary Community Rules reports remain available through the in-app `Report deck` function.

The form sends notices through Web3Forms to the publisher's monitored mailbox. On 6 December 2026, the owner confirmed that a test submitted through the live public page reached that mailbox. The on-page message confirms technical acceptance by the form provider only; it is not an automatic email acknowledgement to the notifier. The owner personally monitors the mailbox, manually acknowledges receipt and communicates a reasoned decision and available redress. Where applicable, the affected uploader also receives a statement of reasons under DSA Article 17. Web3Forms Free does not send automatic receipt emails.

The internal target for formal DSA notices is no more than **14 calendar days** to acknowledge receipt and communicate a reasoned decision with available redress. This is not a statutory deadline and does not permit undue delay; urgent cases are handled sooner. This target is not an SLA for ordinary in-app “Report deck” reports.

The production form-to-mailbox delivery path has been tested. The manual acknowledgement/decision/uploader-reasons workflow, legal basis and retention schedule for notices, final contact points and service Terms, and the final DSA service classification remain to be verified or decided. This draft remains internal and must not be published until those matters and the privately approved controller/contact details have been completed.

## 3. User-triggered third-party features

### Image search — Wikimedia Commons
When the user starts image search for a flashcard, the app sends the front text to the Wikimedia Commons API. If there are no results, it may send the back text, then the first word of the front text. A returned thumbnail URL may be stored with the flashcard and synchronized as part of the learning state.

Request retention and technical metadata handling by Wikimedia have not been verified. Check the provider's current privacy policy and API terms before publication.

### PONS dictionary
The add-card view contains a link to PONS. Only when the user opens it, the card's front text is included in the PONS URL query. The app does not make its own API request for this action. After opening the link, the user interacts with an external website and its privacy policy.

The current AltCards version does not offer AI suggestions and does not send flashcard content to an AI model provider. AI features are postponed until after the initial mobile release. Any future AI feature will require a separate assessment of the provider, data, legal basis and an updated privacy notice before implementation.

## 4. Providers and data locations

- **Supabase:** AltCards' production project runs in `eu-north-1`, and the organization is on the Free plan. Supabase's current regional FAQ says the PostgreSQL database, Auth service and Storage objects are hosted in the selected region. The DPA explicitly applies the selected region to the primary database and its backups, while project metadata, system/usage logs, telemetry and support may be processed outside the project region. Supabase Pte. Ltd. (Singapore) is identified as the primary processor under its agreements; Supabase, Inc. (US) provides support and operational services when needed. Supabase says transfers to Singapore and the US rely on SCCs incorporated into its DPA. Current subprocessor list: https://supabase.com/legal/customer-resources/subprocessor-list. `eu-north-1` does not mean all operations and logs remain in that location. Under the DPA, Supabase acts as processor for project data covered by the DPA and the customer acts as controller; for certain information Supabase collects for its own purposes (such as customer account/billing data and some telemetry), it may act as a separate controller under its own Privacy Policy. The role therefore depends on the data category and purpose. Before publication, confirm that the current DPA forms part of the terms accepted for the owner's account.
- **Web3Forms:** handles voluntary feedback/messages. Web3Creative's published DPA (13 July 2026) sets out the provider/customer roles for submission data and lists authorised subprocessors: AWS, Cloudflare, Hetzner, CleanTalk, Automattic/Akismet, SparrowDesk, Microsoft Clarity and Web3Analytics/Umami. The owner confirmed the Free plan, one configured recipient, a three-year form-retention setting and no optional integrations visible in the account panel. The 30-day dashboard history is a separate visibility limit. A live test from the GitHub Pages app reached the configured recipient. `Restrict to Domain` is a Pro-only feature and is not available on Free; it was not needed for the tested flow. Web3Creative operates from India and refers to SCCs for applicable EEA transfers. The published list is an authorised subprocessor list; it does not prove that every listed party receives AltCards submission data. The owner has deferred contacting the provider to clarify exact data routes. Before publication, verify whether the DPA was presented/accepted for this account and how submissions can be exported/deleted. Do not state that any particular subprocessor receives specific form fields without evidence.
- **Wikimedia Commons:** receives search terms when image search is used. Retention and transfers require review against current provider documentation.
- **PONS:** receives a query only when the user opens the dictionary link. Further processing is governed by PONS documentation.
- **Capacitor and Supabase JavaScript:** these are app/mobile dependencies, not by themselves proof that specific user data is sent to their publishers. Review SDK practices in the final iOS archive and Xcode privacy report.

Do not infer data transfer destinations or subprocessors. The Supabase database region does not automatically establish the location of every provider service, log or support system.

## 5. Purposes and legal bases

Data may be processed to:
- create and secure accounts and authenticate users;
- store, synchronize and restore learning progress;
- share and copy public decks;
- display nicknames and XP leaderboards;
- prevent abuse through a limited rules-based filter, handle reports, block creators, remove content and enforce community rules;
- answer feedback submitted by users;
- provide image search and dictionary features when the user activates them.

**[PUBLISHER DECISION — LEGAL REVIEW REQUIRED]** Select and document the appropriate Article 6 GDPR legal basis for each purpose (for example, contract performance, legitimate interests or consent, depending on the actual purpose). Do not publish illustrative bases without the controller's decision. If relying on legitimate interests, describe the specific interest and complete an appropriate balancing assessment.

## 6. Retention

Complete retention periods have not yet been established. Before publication, the controller must adopt and document a period or criteria for each category:
- account, profile and learning-state data;
- Supabase logs and session data: on the Free plan, API/database logs are available in the dashboard for 1 day and Auth Audit Logs for 24 hours. These are customer-accessible log windows, not confirmation of the total retention of all provider-internal logs;
- public, rejected and removed decks;
- moderation reports, report details and notes;
- moderation action history;
- feedback submitted through Web3Forms: the form is configured for 3-year data retention; the Free-plan dashboard shows 30 days of history, which is a separate setting;
- technical data and logs held by third-party providers.

Do not claim that data is kept “only as long as necessary” without criteria that can actually be implemented. The current moderation model retains a report after the reporter's account is deleted (the reporter identifier is set to NULL) and retains audit entries with actor/target identifiers detached. A review schedule, retention period and potential deletion/anonymization of details must be decided.

## 7. Account and data deletion

The app offers an account-deletion function that calls the database function delete_user_account. Inspection of the function definition and foreign keys indicates that account deletion removes the profile, app state, XP, the user's own public decks, copy relationships, blocks and suspension targeting that account. Supabase Auth identities and sessions are removed through Auth relationships.

If a source deck is deleted, deck_copies rows referencing that deck are also deleted. Separately confirm whether copies of flashcards already stored in another user's own learning state remain with that user. Under the current app-state model, those are copies in that user's app_states and are not automatically deleted merely because the source deck row is removed.

Reports remain, but the reporter identifier is detached. Moderation history remains, but moderator/actor and target identifiers are detached. Blocks and suspensions linked to the deleted account are removed. This behavior follows the current foreign keys, but a disposable-account deletion test and full data verification are still required in issue #134. Never use the owner's primary account for deletion testing.

**[PUBLISHER DECISION]** Decide whether account deletion should additionally remove or anonymize report text, moderation notes and copied learning content held in other users' accounts, and define the retention period for those records.

## 8. User rights

Subject to applicable legal conditions and limitations, users may have rights to access, rectify, erase, restrict processing, port data and object to processing. Where consent is the legal basis, users may withdraw it. Users may also lodge a complaint with the competent supervisory authority.

**[PUBLISHER DECISION]** Define a working request-handling procedure, contact route, identity-verification method and competent supervisory authority. Do not promise a procedure that does not exist.

## 9. Children and age rating

The app's final age rating is not confirmed in this draft. Public decks must remain within the final declared age rating. Do not collect date of birth or implement an age gate without a demonstrated need and a separate privacy decision.

Apple Guideline 1.2 applies to apps with user-generated content. The assessment recorded for AltCards treats Guideline 1.2.1 Creator Content as a material classification risk because users author and share decks that become part of the learning experience. The absence of creator monetisation does not by itself establish that the guideline is inapplicable. Raise the classification in App Review notes and ask Apple to confirm its application. Until the final rating and review outcome are known, public decks must remain within the app's final declared age rating; the current rules prohibit content above that rating.

## 10. Security

The app uses Supabase authentication, Row Level Security policies for user data and server-side moderation functions. Access to private moderation data is restricted. No measure guarantees absolute security. Before publication, review open security advisories, password settings, SECURITY DEFINER functions, the final build and its dependencies.

## 11. Changes

Policy updates will be published at [PUBLISHER DECISION: public URL]. Add an update date and notify users of material changes in a manner appropriate to their impact.

## 12. Publication checklist

1. Insert the controller identity, address and contact privately confirmed and approved by the owner into the public version; verify contact monitoring before publication.
2. Preliminary screening does not indicate a mandatory DPO appointment on current facts; record the controller's voluntary-appointment decision and add contact details only if appointed or later required.
3. Legal basis for each purpose and documented legitimate interests, if relied upon.
4. Supabase: all regions/services, subprocessors, transfers, DPA, Auth settings, logs and backups.
5. Web3Forms: verify DPA presentation/acceptance for the account and practical submission export/deletion; describe authorised subprocessors and transfers without assuming every provider receives AltCards data.
6. Wikimedia and PONS: current terms, privacy notices, locations/transfers and retention.
7. Retention periods and review schedule for moderation reports/actions.
8. Remediation decision for public read access to the entire profiles table.
9. Disposable-account deletion test and decision on copied decks retained by other users.
10. Final age rating, Apple 1.2.1 assessment and Capacitor privacy manifest/signature requirements.
11. Public policy URL, in-app link and App Store Connect privacy answers.

---

# AltCards — Política de privacidad (borrador)

> **ESTADO: BORRADOR INTERNO — NO PUBLICAR.** Este texto refleja una revisión del código y de la configuración actual de Supabase a 5 de diciembre de 2026. No constituye asesoramiento jurídico. Los campos marcados **[DECISIÓN DEL EDITOR]** o **[VERIFICACIÓN]** deben completarse y comprobarse antes de publicarse.

**Versión:** 0.1-draft  
**Fecha de entrada en vigor:** [DECISIÓN DEL EDITOR: fecha de publicación]  
**Responsable / editor:** [IDENTIDAD Y DIRECCIÓN CONFIRMADAS PRIVADAMENTE — insertar en la versión pública antes de su publicación; valores omitidos intencionalmente de este borrador interno del repositorio]  
**Contacto de privacidad:** [CONTACTO CONFIRMADO Y APROBADO PRIVADAMENTE — insertar en la versión pública antes de su publicación; valor omitido intencionalmente de este borrador interno del repositorio]  
**Delegado de protección de datos:** [EVALUACIÓN PRELIMINAR: los hechos actuales y la pequeña escala no parecen exigir su designación; sigue abierta la decisión del responsable de nombrarlo voluntariamente. Añadir datos de contacto solo si se designa o pasa a ser obligatorio.]  
**URL pública de esta política:** [DECISIÓN DEL EDITOR: URL estable]

## 1. Alcance y responsable

Esta política describe el tratamiento de datos en AltCards, una aplicación de aprendizaje con tarjetas que guarda el progreso y permite compartir mazos de forma opcional. Se aplica a la aplicación web y a las aplicaciones móviles basadas en Capacitor en la medida en que cada función esté disponible.

El responsable es el titular de AltCards, que opera mediante la empresa individual polaca confirmada por el titular. El titular ha facilitado y aprobado privadamente la publicación de la identidad empresarial y la dirección en la política definitiva; los valores se omiten intencionadamente de este borrador interno del repositorio y deben incorporarse a la versión pública antes de publicarla. La determinación efectiva de los fines y medios debe confirmarse en la evaluación final del responsable. Un proveedor no es automáticamente encargado o responsable independiente por el mero hecho de recibir solicitudes de la aplicación; deben comprobarse sus funciones contractuales y condiciones.

## 2. Datos tratados por AltCards

### Cuenta y perfil
- Dirección de correo electrónico utilizada para el registro, el inicio de sesión y la gestión de la cuenta mediante Supabase Auth.
- Identificador de la cuenta de Supabase.
- Apodo elegido por el usuario y fecha de creación del perfil.
- Datos de sesión y datos técnicos necesarios para autenticación y sincronización; el alcance y la conservación por parte del proveedor deben confirmarse.

La tabla actual de perfiles contiene un identificador de cuenta, apodo y fecha de creación. La política RLS y los permisos actuales de Data API permiten que los roles anon y authenticated lean todos los perfiles. Por tanto, actualmente son legibles públicamente los identificadores y las fechas de creación, no solo los apodos que se muestran junto a los mazos o en la clasificación. **Esta configuración debe revisarse antes del lanzamiento público; no debe suponerse que el apodo es el único dato público.**

### Aprendizaje y ajustes
- Mazos, tarjetas, texto del anverso y reverso, contexto, URL de imágenes, programación de repasos, historial/progreso de estudio y ajustes.
- Los datos se guardan localmente en el almacenamiento del navegador/WebView. Para usuarios con sesión iniciada, el estado también se sincroniza con Supabase en app_states.
- Los eventos XP se guardan en xp_logs. La aplicación también ofrece una clasificación con apodos y totales de XP.

No guardes contraseñas, credenciales ni información confidencial en las tarjetas. El usuario decide qué contenido introduce en sus mazos privados.

### Mazos públicos y moderación
Compartir un mazo es voluntario. La aplicación envía su nombre, idioma y contenido de las tarjetas, incluidos textos, contexto y URL de imágenes guardadas, junto con el identificador del autor y los datos técnicos necesarios para operar la biblioteca.

Los mazos nuevos y editados pasan por un filtro automático limitado basado en reglas en el servidor. Si el filtro no los bloquea, se hacen públicos inmediatamente y pueden mostrarse y copiarse en la biblioteca; el apodo del autor puede aparecer junto al mazo. Un administrador no aprueba previamente cada mazo. El filtro no detecta todas las infracciones. Los usuarios pueden denunciar mazos públicos y bloquear a sus autores; un moderador puede ocultar o retirar un mazo o suspender los permisos de publicación después de una denuncia. Las denuncias y el historial de acciones de moderación no son públicos.

Por motivos de seguridad y moderación pueden tratarse:
- identificadores del autor, informante y moderador;
- contenido del mazo, estado de moderación y motivo de la decisión;
- categoría del informe y detalles opcionales;
- información de bloqueo de usuarios;
- información sobre la suspensión de permisos de publicación;
- notas de revisión e historial de acciones de moderación.

Los informes y los datos de moderación se consultan mediante funciones de Supabase controladas por el servidor, no mediante una lista pública de informes.

### Comentarios y contacto
Cuando un usuario envía voluntariamente un comentario, el formulario transmite el mensaje y el correo electrónico del usuario autenticado a Web3Forms. Si no tiene sesión iniciada, transmite el texto literal “Anonim”. El mensaje puede contener datos personales si el usuario los incluye. No envíes contraseñas, datos de pago ni información confidencial.

El formulario está gestionado técnicamente por Web3Forms. Una prueba de producción del 5 de diciembre de 2026 confirmó que un mensaje enviado desde la aplicación publicada en GitHub Pages llegó al destinatario configurado. El titular confirmó el plan Free y una retención de tres años; el historial de 30 días del panel es un límite de visibilidad distinto. `Restrict to Domain` solo está disponible en Pro y no es necesario para el flujo actual de GitHub Pages. Antes de publicar, confirma si el DPA se presentó y aceptó para esta cuenta y el procedimiento práctico de exportación/eliminación de envíos.

### Avisos formales sobre contenido presuntamente ilegal (Ley de Servicios Digitales)

AltCards ofrece un [formulario de avisos del DSA](https://marekanto.github.io/alternative_flashcards/dsa-notice.html) independiente para identificar elementos concretos de la biblioteca pública que el notificante considera ilegales. El formulario solicita la ubicación electrónica exacta, una explicación suficientemente fundamentada, el nombre y el correo electrónico del notificante (salvo la excepción limitada del artículo 16(2)(c) del DSA para información presuntamente relacionada con delitos contemplados en los artículos 3–7 de la Directiva 2011/93/UE) y una declaración de buena fe. Las denuncias ordinarias de infracciones de las Normas de la comunidad siguen disponibles mediante la función «Denunciar mazo» de la aplicación.

El formulario envía los avisos a través de Web3Forms al buzón supervisado por el editor. El 6 de diciembre de 2026, el titular confirmó que una prueba enviada desde la página pública llegó a ese buzón. El mensaje en pantalla solo confirma la aceptación técnica por parte del proveedor del formulario; no es un acuse automático por correo electrónico al notificante. El titular supervisa personalmente el buzón, acusa recibo manualmente y comunica una decisión motivada y las vías de recurso disponibles. Cuando corresponda, el usuario que publicó el contenido también recibe una exposición de motivos conforme al artículo 17 del DSA. Web3Forms Free no envía acuses automáticos.

El objetivo interno para los avisos formales del DSA es acusar recibo y comunicar una decisión motivada con las vías de recurso disponibles en un máximo de **14 días naturales**. No es un plazo legal ni permite demoras indebidas; los asuntos urgentes se tramitan antes. Este objetivo no es un SLA para las denuncias ordinarias mediante «Denunciar mazo».

Se ha probado la entrega técnica desde el formulario de producción hasta el buzón. Todavía deben probarse el flujo manual de acuse/decisión/exposición de motivos al autor, y decidirse la base jurídica y el plazo de conservación de los avisos, los puntos de contacto definitivos, las condiciones del servicio y la clasificación del servicio conforme al DSA. Este borrador sigue siendo interno y no debe publicarse hasta completar esas cuestiones y añadir los datos del responsable y de contacto aprobados de forma privada.

## 3. Funciones de terceros iniciadas por el usuario

### Búsqueda de imágenes — Wikimedia Commons
Cuando el usuario inicia una búsqueda de imagen para una tarjeta, la aplicación envía el texto del anverso a la API de Wikimedia Commons. Si no hay resultados, puede enviar el texto del reverso y, después, la primera palabra del anverso. La URL de una miniatura devuelta puede guardarse con la tarjeta y sincronizarse como parte del estado de aprendizaje.

No se han verificado la conservación de las solicitudes ni el tratamiento de metadatos técnicos por parte de Wikimedia. Deben revisarse la política de privacidad y los términos actuales del proveedor antes de publicar.

### Diccionario PONS
La vista de creación de tarjetas contiene un enlace a PONS. Solo cuando el usuario lo abre se incluye el texto del anverso en el parámetro de consulta de la URL de PONS. La aplicación no realiza una solicitud API propia para esta acción. Tras abrir el enlace, el usuario interactúa con un sitio externo y su política de privacidad.

La versión actual de AltCards no ofrece sugerencias de IA ni envía el contenido de las tarjetas a un proveedor de modelos de IA. Las funciones de IA se aplazan hasta después del lanzamiento móvil inicial. Cualquier futura función de IA requerirá una evaluación independiente del proveedor, los datos, la base jurídica y una actualización del aviso de privacidad antes de su implementación.

## 4. Proveedores y ubicación de datos

- **Supabase:** el proyecto de producción de AltCards utiliza la región `eu-north-1` y la organización tiene el plan Free. La FAQ regional actual de Supabase indica que la base de datos PostgreSQL, el servicio Auth y los objetos Storage se alojan en la región seleccionada. El DPA aplica expresamente esa región a la base de datos principal y sus copias de seguridad, mientras que los metadatos del proyecto, los registros del sistema/uso, la telemetría y el soporte pueden tratarse fuera de la región del proyecto. Supabase Pte. Ltd. (Singapur) figura como encargado principal del tratamiento en sus acuerdos; Supabase, Inc. (EE. UU.) presta soporte y servicios operativos cuando es necesario. Supabase indica que las transferencias a Singapur y EE. UU. se amparan en las cláusulas contractuales tipo incorporadas al DPA. Lista actual de subencargados: https://supabase.com/legal/customer-resources/subprocessor-list. La región `eu-north-1` no significa que todas las operaciones y registros permanezcan en esa ubicación. Según el DPA, Supabase actúa como encargado del tratamiento de los datos del proyecto cubiertos por el DPA y el cliente como responsable; para cierta información que Supabase recopila con fines propios (por ejemplo, datos de cuenta/facturación y parte de la telemetría), puede actuar como responsable independiente conforme a su propia política de privacidad. El papel depende de la categoría de datos y de la finalidad. Antes de publicar, confirma que el DPA vigente forma parte de las condiciones aceptadas para la cuenta del propietario.
- **Web3Forms:** gestiona comentarios/mensajes voluntarios. El DPA publicado por Web3Creative (13 de julio de 2026) establece las funciones del proveedor y del cliente para los datos de los envíos y enumera subencargados autorizados: AWS, Cloudflare, Hetzner, CleanTalk, Automattic/Akismet, SparrowDesk, Microsoft Clarity y Web3Analytics/Umami. El titular confirmó el plan Free, un destinatario configurado, una retención de tres años y que no ve integraciones opcionales activadas en el panel. El historial de 30 días es un límite de visibilidad distinto. Una prueba desde la aplicación publicada en GitHub Pages llegó al destinatario configurado. `Restrict to Domain` es una función Pro y no está disponible en Free; no fue necesaria para la prueba. Web3Creative opera desde India y utiliza SCC para las transferencias aplicables desde el EEE. La lista publicada es de subencargados autorizados y no demuestra que todos reciban datos de los envíos de AltCards. El titular ha aplazado el contacto con el proveedor para aclarar los flujos exactos. Antes de publicar, confirma si el DPA se presentó y aceptó para esta cuenta y cómo se pueden exportar/eliminar los envíos. No afirmes que un subencargado concreto recibe campos específicos sin pruebas.
- **Wikimedia Commons:** recibe términos de búsqueda al utilizar la búsqueda de imágenes. La conservación y las transferencias deben revisarse según la documentación actual del proveedor.
- **PONS:** recibe una consulta solo cuando el usuario abre el enlace del diccionario. El tratamiento posterior se rige por la documentación de PONS.
- **Capacitor y Supabase JavaScript:** son dependencias de la aplicación web/móvil, no una prueba por sí mismas de que se envíen datos concretos de usuario a sus desarrolladores. Revisa las prácticas de los SDK en el archivo final de iOS y en el informe de privacidad de Xcode.

No infieras destinos de transferencias ni subencargados. La región de la base de datos de Supabase no demuestra automáticamente la ubicación de todos los servicios, registros o sistemas de soporte del proveedor.

## 5. Finalidades y bases jurídicas

Los datos pueden tratarse para:
- crear y proteger cuentas y autenticar usuarios;
- guardar, sincronizar y restaurar el progreso de aprendizaje;
- compartir y copiar mazos públicos;
- mostrar apodos y clasificaciones de XP;
- prevenir abusos mediante un filtro limitado basado en reglas, gestionar denuncias, bloquear autores, retirar contenido y aplicar las normas de la comunidad;
- responder a comentarios enviados por los usuarios;
- ofrecer búsqueda de imágenes y funciones de diccionario cuando el usuario las activa.

**[DECISIÓN DEL EDITOR — REVISIÓN JURÍDICA NECESARIA]** Selecciona y documenta la base jurídica adecuada del artículo 6 del RGPD para cada finalidad (por ejemplo, ejecución de un contrato, intereses legítimos o consentimiento, según la finalidad real). No publiques bases jurídicas ilustrativas sin una decisión del responsable. Si se utilizan intereses legítimos, describe el interés concreto y realiza la evaluación de ponderación correspondiente.

## 6. Conservación

Todavía no se han establecido todos los períodos de conservación. Antes de publicar, el responsable debe adoptar y documentar un plazo o criterios para cada categoría:
- datos de cuenta, perfil y estado de aprendizaje;
- registros y datos de sesión de Supabase: en el plan Free, los registros de API/base de datos están disponibles en el panel durante 1 día y los Auth Audit Logs durante 24 horas. Son ventanas de acceso para el cliente, no una confirmación del período total de conservación de todos los registros internos del proveedor;
- mazos públicos, rechazados y eliminados;
- informes de moderación, detalles y notas;
- historial de acciones de moderación;
- comentarios enviados mediante Web3Forms: el formulario está configurado para conservar los datos durante 3 años; el panel del plan Free muestra 30 días de historial, que es una configuración distinta;
- datos técnicos y registros conservados por proveedores externos.

No afirmes que los datos se conservan “solo durante el tiempo necesario” sin criterios que puedan aplicarse realmente. El modelo actual de moderación conserva un informe después de eliminar la cuenta del informante (el identificador del informante pasa a NULL) y conserva las entradas de auditoría con los identificadores del actor/destinatario desvinculados. Deben decidirse un calendario de revisión, un período de conservación y la posible eliminación/anonimización de los detalles.

## 7. Eliminación de cuenta y datos

La aplicación ofrece una función de eliminación de cuenta que llama a la función de base de datos delete_user_account. La inspección de la función y de las claves foráneas indica que al eliminar la cuenta se eliminan el perfil, el estado de la aplicación, los XP, los mazos públicos propios, las relaciones de copia, los bloqueos y la suspensión dirigida a esa cuenta. Las identidades y sesiones de Supabase Auth se eliminan mediante las relaciones de Auth.

Si se elimina un mazo de origen, también se eliminan las filas deck_copies que lo referencian. Debe confirmarse por separado si las copias de tarjetas ya guardadas en el estado de aprendizaje propio de otro usuario permanecen con ese usuario. En el modelo actual de estados, son copias dentro del app_states de ese usuario y no se eliminan automáticamente por el mero hecho de eliminar la fila del mazo original.

Los informes permanecen, pero el identificador del informante se desvincula. El historial de moderación permanece, pero se desvinculan los identificadores del moderador/actor y del objetivo. Se eliminan los bloqueos y suspensiones vinculados a la cuenta eliminada. Este comportamiento se desprende de las claves foráneas actuales, pero sigue siendo necesaria una prueba de eliminación con una cuenta desechable y una verificación completa en el issue #134. Nunca utilices la cuenta principal del propietario para probar la eliminación.

**[DECISIÓN DEL EDITOR]** Decide si la eliminación de la cuenta debe además borrar o anonimizar el texto de los informes, las notas de moderación y el contenido de aprendizaje copiado que conservan otros usuarios, y define el período de conservación correspondiente.

## 8. Derechos de los usuarios

Sujeto a las condiciones y limitaciones legales aplicables, los usuarios pueden tener derecho de acceso, rectificación, supresión, limitación del tratamiento, portabilidad y oposición. Cuando el consentimiento sea la base jurídica, pueden retirarlo. También pueden presentar una reclamación ante la autoridad de control competente.

**[DECISIÓN DEL EDITOR]** Define un procedimiento operativo para solicitudes, canal de contacto, método de verificación de identidad y autoridad de control competente. No prometas un procedimiento que no exista.

## 9. Menores y clasificación por edad

La clasificación final por edad de la aplicación no está confirmada en este borrador. Los mazos públicos deben mantenerse dentro de la clasificación final declarada. No recopiles fechas de nacimiento ni implementes un control de edad sin una necesidad demostrada y una decisión separada de privacidad.

La directriz 1.2 de Apple se aplica a las aplicaciones con contenido generado por usuarios. La evaluación documentada para AltCards considera que la directriz 1.2.1 sobre Creator Content supone un riesgo real de clasificación, porque los usuarios crean y comparten mazos que pasan a formar parte de la experiencia de aprendizaje. La ausencia de monetización para creadores no demuestra por sí sola que la directriz no sea aplicable. La cuestión debe plantearse en las notas de App Review y solicitarse la confirmación de Apple. Hasta conocer la clasificación final y el resultado de la revisión, los mazos públicos deben mantenerse dentro de la clasificación por edad declarada; las normas actuales prohíben el contenido que la supere.

## 10. Seguridad

La aplicación utiliza autenticación de Supabase, políticas Row Level Security para datos de usuario y funciones de moderación del servidor. El acceso a los datos privados de moderación está restringido. Ninguna medida garantiza seguridad absoluta. Antes de publicar, revisa las alertas de seguridad pendientes, los ajustes de contraseñas, las funciones SECURITY DEFINER, la compilación final y sus dependencias.

## 11. Cambios

Las actualizaciones de esta política se publicarán en [DECISIÓN DEL EDITOR: URL pública]. Añade la fecha de actualización e informa a los usuarios de los cambios materiales de manera adecuada a su impacto.

## 12. Lista de comprobación antes de publicar

1. Incorporar en la versión pública la identidad, dirección y contacto confirmados y aprobados privadamente por el titular; verificar que el canal esté supervisado antes de publicar.
2. La evaluación preliminar no indica que sea obligatorio nombrar un DPO con los hechos actuales; registrar la decisión del responsable sobre un nombramiento voluntario y añadir datos de contacto solo si se designa o pasa a ser obligatorio.
3. Base jurídica para cada finalidad e intereses legítimos documentados, si se utilizan.
4. Supabase: todas las regiones/servicios, subencargados, transferencias, DPA, Auth, registros y copias de seguridad.
5. Web3Forms: confirmar la presentación/aceptación del DPA para la cuenta y el procedimiento práctico de exportación/eliminación; describir subencargados autorizados y transferencias sin asumir que todos reciben datos de AltCards.
6. Wikimedia y PONS: condiciones actuales, avisos de privacidad, ubicaciones/transferencias y conservación.
7. Períodos de conservación y calendario de revisión de informes/acciones de moderación.
8. Decisión correctiva para el acceso de lectura público a toda la tabla de perfiles.
9. Prueba de eliminación con una cuenta desechable y decisión sobre mazos copiados que conservan otros usuarios.
10. Clasificación final por edad, evaluación Apple 1.2.1 y requisitos de manifiesto/firma de privacidad de Capacitor.
11. URL pública de la política, enlace dentro de la aplicación y respuestas de privacidad de App Store Connect.

## Uzupełnienie audytu przejrzystości (2026-12-05)

### Dane wymagane, dobrowolne i skutki ich niepodania — do potwierdzenia przed publikacją

- Adres e-mail i hasło są wymagane do utworzenia konta Supabase. Pseudonim jest wymagany do utworzenia profilu. Konto umożliwia synchronizację w chmurze oraz funkcje współdzielenia i biblioteki publicznej.
- Podstawowa nauka lokalna/offline jest dostępna bez synchronizacji konta; bez konta użytkownik nie ma jednak dostępu do funkcji serwerowych przypisanych do konta. [WERYFIKACJA] Potwierdzić dokładny przebieg na aktualnej wersji web, iOS i Android oraz opisać konsekwencje braku każdego pola formularza rejestracji.
- Udostępnianie talii, zgłoszenie talii, formularz opinii, wyszukiwanie obrazu i otwarcie PONS są działaniami dobrowolnymi. Tekst podany w tych funkcjach jest przekazywany odpowiedniemu odbiorcy tylko po uruchomieniu funkcji przez użytkownika.
- Jeżeli użytkownik nie poda danych wymaganych do utworzenia konta, nie utworzy konta ani nie skorzysta z funkcji wymagających konta; nie uniemożliwia to lokalnej nauki bez konta, o ile działa ona w danej wersji.

### Zautomatyzowane przetwarzanie

Kod aplikacji wyznacza terminy kolejnych powtórek i kolejkę nauki na podstawie ocen odpowiedzi oraz parametrów fiszki. Jest to automatyczne wsparcie procesu nauki, a nie decyzja o skutkach prawnych lub podobnie istotnych dla użytkownika. Nie stwierdzono w audytowanym kodzie profilowania prowadzącego do takich skutków. W obecnej wersji aplikacja nie oferuje funkcji AI ani nie przekazuje treści fiszek do dostawcy modeli AI.

### Dodatkowe ustalenia dotyczące dostawców (nie są deklaracją konfiguracji konta AltCards)

- **Supabase:** jego aktualny DPA stwierdza, że po wybraniu regionu projektu główna baza danych i jej kopie zapasowe są przechowywane w tym regionie. Jednocześnie metadane projektu, logi systemowe, telemetria i rekordy wsparcia mogą być przetwarzane w innych lokalizacjach. Dlatego eu-north-1 potwierdza region produkcyjnej bazy danych, ale nie oznacza, że wszystkie dane operacyjne Supabase pozostają w EOG. Szczegóły: https://supabase.com/legal/customer-resources/data-processing-addendum
- **Web3Forms:** opublikowana polityka prywatności opisuje logi zawierające m.in. IP, typ przeglądarki, ISP, czas i referrer, infrastrukturę AWS/Cloudflare/Hetzner oraz możliwe przekazywanie IP i e-maila do usług antyspamowych CleanTalk/Akismet. Opisuje też infrastrukturę wieloregionalną i zabezpieczenia transferów EOG, w tym SCC. W koncie AltCards właściciel potwierdził retencję formularza przez 3 lata; 30-dniowa historia planu Free to osobny limit panelu. Test z GitHub Pages potwierdził dostarczenie wiadomości. FAQ zawiera niejednoznaczne sformułowania dotyczące przechowywania treści formularza, dlatego przed publikacją należy jeszcze potwierdzić, czy DPA zostało przedstawione/zaakceptowane dla konta oraz sprawdzić procedurę eksportu/usunięcia zgłoszeń. Lista autoryzowanych podwykonawców nie dowodzi, że każdy z nich otrzymuje konkretne dane AltCards. Źródła: https://web3forms.com/privacy, https://web3forms.com/pricing, https://docs.web3forms.com/getting-started/faq
- **Wikimedia Commons:** polityka Wikimedia opisuje odbieranie metadanych żądania, takich jak IP i informacje o przeglądarce/urządzeniu, a dla większości danych osobowych wskazuje zwykle usunięcie, agregację lub deidentyfikację po 90 dniach; istnieją wyjątki i osobne zasady dla różnych kategorii logów. To nie potwierdza dokładnego czasu przechowywania tekstu wyszukiwania wysyłanego przez AltCards do API. Źródła: https://foundation.wikimedia.org/wiki/Policy:Privacy_policy/en, https://foundation.wikimedia.org/wiki/Legal:Wikimedia_Foundation_Data_Retention_Guidelines/en
- **PONS:** polityka PONS zawiera kategorie danych technicznych, takie jak IP, data/czas, przeglądarka, system operacyjny, referrer i odwiedzana strona. Jej szczegółowe zasady dla funkcji PONS Translate nie mogą być automatycznie przypisane do wyszukiwarki słownikowej, do której prowadzi AltCards. Dokładna retencja tekstu zapytania z linku słownikowego pozostaje niepotwierdzona. Źródło: https://en.pons.com/p/privacy-policy

## Additional transparency information (English)

### Required and optional information and consequences of not providing it — verify before publication

- An email address and password are required to create a Supabase account. A nickname is required to create a profile. An account enables cloud synchronization and account-based sharing/public-library features.
- Core local/offline study is available without account synchronization; without an account, the user cannot access server-side account features. [VERIFICATION] Confirm the exact flow on current web, iOS and Android versions and state the consequence of omitting each mandatory registration field.
- Sharing a deck, reporting a deck, sending feedback, searching for an image and opening PONS are optional user actions. Text entered into those features is sent to the relevant recipient only when the user triggers the feature.
- If the user does not provide information required to create an account, they cannot create that account or use account-required features; this does not prevent local study without an account where that mode is available.

### Automated processing

The app calculates review due dates and the study queue from answer ratings and flashcard parameters. This is automated support for learning, not a decision with legal or similarly significant effects on the user. No profiling producing such effects was identified in the audited code. The current version does not offer AI features or send flashcard content to an AI model provider.

### Additional provider findings (not a statement of AltCards account configuration)

- **Supabase:** its current DPA says that when a project region is selected, the project's primary database and database backups are stored in that region. Project metadata, system logs, telemetry and support records may be processed elsewhere. Thus eu-north-1 confirms the production database region, not that every operational data category remains in the EEA. See https://supabase.com/legal/customer-resources/data-processing-addendum
- **Web3Forms:** its public privacy policy describes logs that may contain IP, browser type, ISP, time and referrer; AWS/Cloudflare/Hetzner infrastructure; possible IP/email disclosure to CleanTalk/Akismet for spam prevention; multi-region infrastructure and EEA transfer safeguards including SCCs. For the AltCards account, the owner confirmed a three-year form-retention setting; the Free-plan 30-day dashboard history is a separate visibility limit. A live GitHub Pages test confirmed delivery to the configured recipient. The FAQ contains ambiguous wording about form-content storage, so before publication verify whether the DPA was presented/accepted for this account and the practical submission export/deletion process. The authorised subprocessor list does not prove that every listed provider receives AltCards data. Sources: https://web3forms.com/privacy, https://web3forms.com/pricing, https://docs.web3forms.com/getting-started/faq
- **Wikimedia Commons:** Wikimedia's policy describes request metadata such as IP and browser/device information, and says most personal information is usually deleted, aggregated or de-identified after 90 days, with exceptions and category-specific retention rules. This does not confirm the exact retention of the image-search text AltCards sends to the API. Sources: https://foundation.wikimedia.org/wiki/Policy:Privacy_policy/en, https://foundation.wikimedia.org/wiki/Legal:Wikimedia_Foundation_Data_Retention_Guidelines/en
- **PONS:** PONS' policy describes technical data categories such as IP, date/time, browser, operating system, referrer and accessed page. Detailed provisions for PONS Translate must not automatically be applied to the dictionary search that AltCards opens. Exact retention for the dictionary query text remains unverified. Source: https://en.pons.com/p/privacy-policy

## Información adicional sobre transparencia (español)

### Datos obligatorios y opcionales y consecuencias de no facilitarlos — verificar antes de publicar

- Para crear una cuenta de Supabase se requiere una dirección de correo electrónico y una contraseña. Para crear un perfil se requiere un apodo. La cuenta habilita la sincronización en la nube y las funciones de uso de cuenta para compartir y utilizar la biblioteca pública.
- El aprendizaje local/sin conexión está disponible sin sincronización de cuenta; sin cuenta, el usuario no puede acceder a las funciones de servidor vinculadas a la cuenta. [VERIFICACIÓN] Confirma el flujo exacto en las versiones web, iOS y Android actuales y explica las consecuencias de omitir cada campo obligatorio del registro.
- Compartir un mazo, denunciar un mazo, enviar comentarios, buscar una imagen y abrir PONS son acciones voluntarias. El texto introducido en estas funciones solo se envía al destinatario correspondiente cuando el usuario activa la función.
- Si el usuario no facilita los datos necesarios para crear una cuenta, no podrá crearla ni utilizar las funciones que requieren cuenta; esto no impide el aprendizaje local sin cuenta cuando esté disponible.

### Tratamiento automatizado

La aplicación calcula las fechas de los próximos repasos y la cola de estudio a partir de las valoraciones de las respuestas y de los parámetros de las tarjetas. Se trata de asistencia automatizada al aprendizaje, no de una decisión con efectos jurídicos o efectos significativamente similares para el usuario. En el código auditado no se identificó un perfilado que produzca dichos efectos. La versión actual no ofrece funciones de IA ni envía el contenido de las tarjetas a un proveedor de modelos de IA.

### Hallazgos adicionales sobre proveedores (no constituyen una declaración de la configuración de la cuenta AltCards)

- **Supabase:** su DPA actual establece que, al elegir una región para el proyecto, la base de datos principal y sus copias de seguridad se almacenan en esa región. Los metadatos del proyecto, registros del sistema, telemetría y registros de soporte pueden tratarse en otras ubicaciones. Por tanto, eu-north-1 confirma la región de la base de datos de producción, pero no que todos los datos operativos permanezcan en el EEE. Véase https://supabase.com/legal/customer-resources/data-processing-addendum
- **Web3Forms:** su política de privacidad pública describe registros que pueden incluir IP, navegador, ISP, hora y referrer; infraestructura AWS/Cloudflare/Hetzner; posible comunicación de IP/correo a CleanTalk/Akismet para protección contra spam; infraestructura en varias regiones y garantías para transferencias desde el EEE, incluidas SCC. Para la cuenta AltCards, el titular confirmó una configuración de conservación de tres años; el historial de 30 días del plan Free es un límite de visibilidad distinto. Una prueba desde GitHub Pages confirmó que el mensaje llega al destinatario configurado. La FAQ contiene expresiones ambiguas sobre el almacenamiento del contenido del formulario; antes de publicar, confirma si el DPA fue presentado/aceptado para esta cuenta y el procedimiento práctico de exportación/eliminación de envíos. La lista de subencargados autorizados no demuestra que todos reciban datos de AltCards. Fuentes: https://web3forms.com/privacy, https://web3forms.com/pricing, https://docs.web3forms.com/getting-started/faq
- **Wikimedia Commons:** la política de Wikimedia describe metadatos de solicitudes como IP e información del navegador/dispositivo, e indica que la mayoría de los datos personales suele eliminarse, agregarse o desidentificarse después de 90 días, con excepciones y reglas de conservación específicas por categoría. Esto no confirma el período exacto de conservación del texto de búsqueda de imágenes que AltCards envía a la API. Fuentes: https://foundation.wikimedia.org/wiki/Policy:Privacy_policy/en, https://foundation.wikimedia.org/wiki/Legal:Wikimedia_Foundation_Data_Retention_Guidelines/en
- **PONS:** la política de PONS describe categorías de datos técnicos como IP, fecha/hora, navegador, sistema operativo, referrer y página visitada. Las disposiciones detalladas de PONS Translate no deben aplicarse automáticamente a la búsqueda de diccionario que abre AltCards. La conservación exacta del texto de búsqueda del diccionario sigue sin verificarse. Fuente: https://en.pons.com/p/privacy-policy

