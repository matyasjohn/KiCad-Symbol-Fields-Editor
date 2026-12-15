# KiCad Symbol Fields Editor

Tabulkový editor polí v knihovnách symbolů KiCadu (`.kicad_sym`), podobný oknu *Symbol Fields Table* ve schématu, ale pro celou knihovnu.

## Co umí

- všechny symboly knihovny v jedné tabulce, každé pole jako sloupec
- přepisování hodnot, kopírování bloků (i z/do Excelu), vyplnění dolů, zpět/znovu
- přejmenování symbolů (včetně vnitřních jednotek a odkazů odvozených symbolů)
- přidání, přejmenování a smazání polí v celé knihovně
- vytváření odvozených symbolů (`extends`) – např. z jednoho `R` hromadně `R_10k`, `R_4k7`…
- mazání symbolů
- náhled grafiky vybraného symbolu (jednotky, De Morgan); grafiku needituje
- ukládá jen změněná místa – zbytek souboru zůstane beze změny
- před prvním uložením vytvoří zálohu `<knihovna>.kicad_sym.bak`
- hlídá změny souboru na disku a umí ho znovu načíst (F5), takže jde používat souběžně s KiCadem
- pamatuje si poslední knihovny a rozložení sloupců

## Požadavky

- Windows 10 / 11 (PowerShell 5.1 je součástí systému)
- Microsoft Edge nebo Google Chrome
- knihovny ve formátu KiCad 6 a novějším (testováno na KiCad 10)

## Použití

1. Stáhni `KiCad Symbol Fields Editor.cmd` a spusť ho dvojklikem.
2. Otevře se okno aplikace; knihovnu otevři tlačítkem **Otevřít…** (Ctrl+O).
3. Uprav a ulož (Ctrl+S).

Tlačítkem **Zástupce…** si aplikace vytvoří zástupce s ikonou na ploše nebo v nabídce Start (lze ho připnout na hlavní panel). Po přesunutí `.cmd` zástupce vytvoř znovu.

Windows může u souboru staženého z internetu zobrazit varování SmartScreen – v *Vlastnosti → Odblokovat* ho lze povolit trvale.

| Klávesa | Akce |
|---|---|
| Enter / F2 / dvojklik | upravit buňku |
| Ctrl+C / Ctrl+V | kopírovat / vložit blok |
| Ctrl+D | vyplnit dolů |
| Delete | smazat hodnotu (u vlastních polí smaže celé pole) |
| Ctrl+Z / Ctrl+Y | zpět / znovu |
| Ctrl+S / Ctrl+O | uložit / otevřít |
| F5 | znovu načíst z disku |

Pravé tlačítko na záhlaví sloupce = správa pole. Sloupce lze přesouvat tažením (jen v zobrazení, pořadí v souboru se nemění).

## Upozornění

- **Přejmenování nebo smazání symbolu** rozbije odkazy ve schématech, která ho už používají (stejně jako v KiCadu).
- Při souběžné práci s KiCadem po uložení v jednom programu dej v druhém *znovu načíst*. Jinak může KiCad uložit starou verzi přes tvoje změny.
- Před větší úpravou je dobré mít knihovnu v gitu.

## Jak to funguje

Celá aplikace je jeden soubor `.cmd`. Prvních pár řádků spustí skrytý PowerShell, který z téhož souboru načte malý lokální HTTP server a webové rozhraní (HTML/JS). Server běží jen na `localhost` s náhodným klíčem v adrese, otevírá a ukládá soubory přes běžné dialogy Windows a ukončí se po zavření okna aplikace.

Nastavení (poslední knihovny, rozložení sloupců, ikona pro zástupce, profil okna prohlížeče) je v `%APPDATA%\KiCadSymbolFieldsEditor\`.

Soubor `.cmd` musí mít konce řádků CRLF a kódování UTF-8 (viz `.gitattributes`).

## Licence

[MIT](LICENSE) – používej, upravuj a šiř volně.
