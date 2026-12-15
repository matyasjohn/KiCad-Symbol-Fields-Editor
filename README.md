# KiCad Symbol Fields Editor

Tabulkový editor polí v knihovnách symbolů KiCadu (`.kicad_sym`), podobný oknu *Symbol Fields Table* ve schématu, ale pro celou knihovnu.

## Co umí

- všechny symboly knihovny v jedné tabulce, každé pole jako sloupec
- „elektrotechnické“ řazení podle hodnot: `4n7` < `100n` < `1u`, `470` < `4k7` < `10k`
- přepisování hodnot, kopírování bloků (i z/do Excelu), vyplnění dolů, zpět/znovu
- přejmenování symbolů (včetně vnitřních jednotek a odkazů odvozených symbolů)
- přidání, přejmenování a smazání polí v celé knihovně
- vytváření odvozených symbolů (`extends`) – např. z jednoho `R` hromadně `R_10k`, `R_4k7`…
- mazání symbolů
- náhled grafiky vybraného symbolu (jednotky, De Morgan); grafiku needituje
- ukládá jen změněná místa – zbytek souboru zůstane beze změny; symboly řadí v souboru stejně jako KiCad (základní, pak odvozené, podle názvu), takže střídání s KiCadem nedělá zbytečné změny
- před prvním uložením vytvoří zálohu `<knihovna>.kicad_sym.bak`
- hlídá změny souboru na disku a umí ho znovu načíst (F5), takže jde používat souběžně s KiCadem
- pamatuje si poslední knihovny a rozložení sloupců

## Požadavky

- Windows 10 / 11 (PowerShell 5.1 je součástí systému)
- Microsoft Edge nebo Google Chrome
- knihovny ve formátu KiCad 6 a novějším (testováno na KiCad 10)

## Použití

1. Stáhni repozitář (*Code → Download ZIP* nebo `git clone`), rozbal ho a spusť `KiCad Symbol Fields Editor.cmd` dvojklikem. Složka `app` musí zůstat vedle něj.
2. Otevře se okno aplikace; knihovnu otevři tlačítkem **Otevřít…** (Ctrl+O).
3. Uprav a ulož (Ctrl+S).

Tlačítkem **Zástupce…** si aplikace vytvoří zástupce s ikonou na ploše nebo v nabídce Start (lze ho připnout na hlavní panel). Po přesunutí složky s aplikací zástupce vytvoř znovu.

Windows může u souborů stažených z internetu zobrazit varování SmartScreen – u staženého ZIPu ho předejdeš tím, že před rozbalením dáš *Vlastnosti → Odblokovat*.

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

`KiCad Symbol Fields Editor.cmd` spustí skrytý PowerShell se skriptem `app/server.ps1`. Ten běží jako malý lokální HTTP server jen na `localhost` s náhodným klíčem v adrese, posílá do okna Edge/Chrome soubory ze složky `app`, otevírá a ukládá knihovny přes běžné dialogy Windows a ukončí se po zavření okna aplikace. Nic se nesestavuje ani neinstaluje.

```
KiCad Symbol Fields Editor.cmd   spouštěč
app/
  server.ps1      lokální server (soubory, dialogy, zálohy, nastavení, zástupce)
  index.html      rozvržení okna
  styles.css      vzhled
  icon.ico        ikona
  js/
    sexpr.js      parser formátu .kicad_sym
    model.js      datový model, zpět/znovu, přejmenování, odvozené symboly
    sort.js       elektrotechnické řazení
    save.js       ukládání – mění jen upravená místa souboru
    files.js      načítání a otevírání knihoven
    grid.js       tabulka, editace, schránka, přesun sloupců
    ui.js         lišta, správa polí, dialogy
    preview.js    náhled symbolu
    server.js     komunikace se serverem, nedávné knihovny, hlídání změn
```

Skripty v `js/` jsou obyčejné skripty načítané v tomto pořadí a sdílejí společné proměnné.

**Úpravy:** změň soubor v `app/` a v okně aplikace stiskni **Ctrl+Shift+R** (F5 je v aplikaci vyhrazené pro znovunačtení knihovny). Změny v `server.ps1` se projeví až po novém spuštění aplikace. `server.ps1` musí zůstat v čistém ASCII (Windows PowerShell 5.1 čte soubory bez BOM v kódování systému).

Nastavení (poslední knihovny, rozložení sloupců, ikona pro zástupce, profil okna prohlížeče) je v `%APPDATA%\KiCadSymbolFieldsEditor\`.

## Licence

[MIT](LICENSE) – používej, upravuj a šiř volně.
