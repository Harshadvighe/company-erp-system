# LOGIC_SPEC — "auto panel BOQ and Price calcul" (derived from AUTO_PRICE_CALCULATOR_4.xlsx)

Source of truth. Tabs in the xlsx: `FINAL UPDATE SHEET PRICE` (product/price master), `auto panel BOQ and Price calcul` (calculator), `Sheet4` (static reference, no formulas).
Layout of calculator tab: **row 2 = inputs (A–R, AM) + quantities (S–BL)**, **row 5 = SKU per column**, **row 7 = MAKE / size constants**, row 4 = helper values (current for sizing, wire size, etc.).
Quantity rule: for a column, qty = row-2 value of the same column. Where row-5 holds a JSON-like string (`"359":"2.5","362":"2.5"`), qty is inside the string. Columns with text in row 2 (U,V,W,X,Z,AA,AB) = qty 1 (VFD column Y = qty L).
Important: SKU row 5 uses Google-only functions (FILTER, LET, ARRAYFORMULA, XLOOKUP in `__xludf.DUMMYFUNCTION`). Excel cannot recalculate them, so the xlsx only has cached values; that is why changing inputs in Excel changes nothing in rows 5.

## 1. Inputs (row 2)
A product type · B pump type · C switchgear make (Schneider/L&T/SIMENS) · D panel type (INDUSTRIAL/DOMESTIC) · E VFD make · F 3PH/1PH · G pump current (A, optional) · H HP · I kW = ROUND(H*0.7457,1) · J number of pumps · K starter (DOL/STARDELTA/Automatic Selector) · L number of VFD (validation L<=J) · M bypass YES/NO · N OLR YES/NO/Automatic Selector · O indicator YES/NO · P panel (INDOOR/OUTDOOR/RITAL) · Q thermal · R humidity · AM input wire text e.g. "5 meter".
Row-7 constants (makes) used in SKU lookups: AL7 MULTISPAN, AM7/AN7/AO7 POLYCAB, AP7/AR7/AY7 A, AU7 S, AV7/AW7 CONNECTWELL, AZ7/BA7/BB7 TNI, BD7 Mrugesh Engravers, BE7 SAARK, BG7 20, AJ7 M7 (coil), AJ9 NC (aux), Z7/AG9 25KA (breaking capacity), AE7 Z TYPE INSULATOR. Keep these as config.

## 2. Quantity formulas (row 2)
| Col | Item | Formula |
|---|---|---|
| S | individual pump current | G if G≠"" else (pump type in {Vertical Inline, Horizontal, Booster} ? H*1.5 : H*2) |
| T | total current | G≠"" ? **G*L** (VFD count, not pump count) : (H*1.5*J or H*2*J) |
| U | controller | L>0 ? "HMI" : "DLC" (value has leading space; always TRIM) |
| V,W,X | labels | text only (compare text>0 is always TRUE) → "HMI POWER SUPPLY / HMI RELAY CARD / HMI"; do not use for logic |
| Y | VFD qty | L |
| Z | main incomer type | see §3 |
| AA | spreader | Z is THREE/FOUR POLE MCCB ? Z : "NOT REQ" |
| AB | control MCB | = U |
| AC | busbar req | T>100 ? YES : NO |
| AG | MCB/MCCB per pump | DLC: J · HMI/AI: (L<2 ? J+1 : J) · else J |
| AH | starter | "Automatic Selector" → (H>7.5 ? STARDELTA : DOL) else K |
| AI | SD timer | AJ>0 and STARDELTA ? J : 0 |
| AJ | contactors | DLC&DOL: J · DLC&SD: 3J · HMI/PCU & L>1 & M="NO": **0** · HMI & DOL: 2J · HMI & SD: 5J |
| AK | OLR | AJ=0 → 0; INDUSTRIAL and N in (YES, AUTOMATIC SELECTOR) → J else 0 |
| AL | SPP | same condition → 1 else 0 |
| AN | output wire metres | J*9 |
| AO | control wire (0.5 sqmm) | HMI: AJ*20 · DLC: AJ*13 |
| AP | air filter | L>0 ? (L>1 ? 4 : 2) : 0 |
| AQ | door limit switch | HMI 1 else 0 (no SKU in sheet) |
| AR | fan | L<=0:0 · L=1:1 · else 2 |
| AS | tube light | HMI 1 else 0 (no SKU in sheet) |
| AU | lugs for input | AJ*8 |
| AV | CTS power output | DOL: 3J · SD: 6J |
| AW | endlock | 2+2J+J+4 |
| AX | cable tray (m) | H>7.5 ? 2J : J |
| AY | din rail (m) | H>7.5 ? J : J/2 |
| AZ / BA / BB | selector / NO / NC | J / 2J / J |
| BC | indicators | O=YES ? J+AK+(3PH?3:0) : 0 |
| BD | aluminium plate | BC+J |
| BE | CT coil | J |
| BF / BG | door key / door lock | 1 / 2 |
| BH | cascade | 4 (no SKU in sheet) |
| BI | ferrule | H>7.5 ? 2J : J |
| BJ / BK | Z clamp / sticker | 2 / 1 |
| BL | labour | **(L + (Z is MCCB ?1:0) + (AC=YES ?1:0) + AJ) × 450** |

Helper row 4: Z4 = T&"A"; AG4 = S; AJ4 = S; AK4 = DOL? S : SD? S*0.5 : S; AV4 (CTS control) = DLC: 5+2J · HMI: 8+2J; BE4 = HMI "3 POLE" / DLC "2 POLE"; AG7 = S>=60 ? "MCCB" : "MCB".
Wire size table (AM4 uses T, AN4 uses S, or S/2 for STARDELTA): ≤22→2.5, ≤30→4, ≤44→6, ≤55→10, ≤70→16, ≤95→25, ≤120→35, ≤150→50, ≤185→70, ≤230→95, ≤270→120, ≤310→150, ≤360→185, ≤430→240, ≤500→300, else "Busbar Required".

## 3. Main incomer type (Z)
DLC: T>63 ? (DOMESTIC? THREE POLE MCCB : FOUR POLE MCCB) : NOT REQUIRED.
Otherwise: DOMESTIC → T<=63 ? THREE POLE YELLOW SWITCH : THREE POLE MCCB; INDUSTRIAL → T<=63 ? FOUR POLE YELLOW SWITCH : FOUR POLE MCCB.

## 4. SKU rules (row 5). Master columns: A SKU, B category, C make, D..M sub-category 1..10, N item name, R list price, S DP discount %, T **DP = R − R*S/100**, V LP.
All text compares are UPPER(TRIM()). "First match" = first master row in sheet order that satisfies the filter.
- U controller: DLC → Regular/Thermal (thermal if Q or R = YES); HMI → J=1: H<=3 "HMI FOR LESS THAN 3 HP SVFD" else "HMI FOR GRETER THAN 3 HP SVFD"; J>1: H<=10 "…LESS THAN 10 HP MVFD", H<=25 "…GRETER THAN 10 HP MVFD", else "…GRETER THAN 25 HP MVFD" (note uses **J** pumps, not L). Filter cat=Controller, make=SAARK, D=ctrl type, E=desc (GRETER/GREATER both accepted).
- V: cat POWER SUPPLY, SAARK, D=HMI/DLC. W: HMI only → cat Switch, SAARK, HMI, MANUAL; else NOT REQUIRED.
- X isolator: only if HMI and L>1 → ISOLATOR/MULTISPAN/4-20MA else NOT REQUIRED.
- Y VFD: L<1 → NOT REQUIRED; else cat VFD, make=E, HP (master col G) = H → else NOT FOUND. (Master has no "Delta" VFD → NOT FOUND today.)
- Z main incomer: **no SKU formula (Z5 empty). Z9 = XLOOKUP(Z5, …) therefore empty.** See open questions.
- AA spreader: if AA≠NOT REQUIRED/"" (note: "NOT REQ" does not equal "NOT REQUIRED" → lookup still runs) → category contains MCCB, make contains C, D contains SPREADER, E contains "4" if "FOUR" in AA else "3".
- AB: HMI → MCB, make C, D="1P", rating col G = 6 (SKU 132); else NOT REQUIRED.
- AD busbar sleeve: AC=YES → SLEEVE/BUSBAR red,yellow,blue,black each "1.0" else NOT REQUIRED. AE: AC=YES → INSULATOR with C = AE7.
- AG per-pump breaker: AG7=MCB → master rows 130-180, make C, D = (F contains "3" ? "3P":"2P"), rating(G) >= MAX(10, AG4), first match; else MCCB → rows 23-110, make C, D="MCCB 3P", E contains AG9 (25KA), rated current (F) >= AG4, first match. Qty AG2.
- AI: AI>=1 → TIMER/MULTISPAN/30S else NOT REQUIRED.
- AJ contactors (master rows 205-244, make=C, coil D = "M7" if AJ6&AJ7 contains M7 else "N5", aux I contains AJ9→NO/NC): DOL → smallest rating >= 1.2*S (first sku with that rating). STARDELTA → main: smallest >=0.58*S with NO aux, qty AJ−J; star: largest rating < main rating with NC aux, qty J. No rating >= target (S>79.2 on M7 list, max 95A) → "NOT FOUND" (sheet then still counts contactors in labour).
- AK OLR: N=NO or AK<=0 → NOT REQUIRED; else cat OLR, make C, rating range [E,F] contains AK4, pick closest to range centre.
- AL SPP: AL>0 → category contains SPP, make contains AL7.
- AM input wire: needs digits in AM text (tot_len = number in text); size=AM4; each colour length = 1PH: tot_len/2 (rounded 2dp) with RED + BLACK; 3PH: tot_len/3 with RED+YELLOW+BLUE. Master rows 402-445, cat WIRE, make contains AM7, size (F)=sqmm. Output `"sku":"len",…`.
- AN output wire: tot_len = AN2 (=9J); length per colour = tot_len/(J*2 or J*3) (no rounding); size = AN4; same lookup (rows 402-430).
- AO: AO>=1 → cat Wire, make AO7, colour GREY, size 0.5. AP: air filter, make AP7. AR: fan, make AR7. AW: ENDLOCK, make AW7. AY: Din Rail, make AY7.
- AU lugs: qty_single = ROUND(AU*0.7,0), qty_twin = AU − single; master rows 430-465, cat contains Lugs, make contains AU7, size (F)=sqmm of AN4, type (E) SINGLE / TWIN.
- AV terminals: model_tag by S: <=41 " 6U", <=57 " 10U", <=76 " 16U", else "CBB"; qty per colour = ROUND(AV/3,0) for RED/YELLOW/BLUE (cat Terminal, make AV7, name contains tag, rows 322-400); plus GREY 4U terminal qty = AV4 (fallback sku 349). 
- AX cable tray (rows 474-480): has controller (DLC/HMI) → 25x45 qty 1 (fallback 425) + main tray qty AX; main = STARDELTA ? 45x60 (426) : 25x60 (424).
- AZ selector: cat contains Switch, make AZ7, D contains "3" and "WAY". BA: Switch, make, D="NO". BB: D="NC".
- BC indicators: only if O=YES … (RED,YELLOW,BLUE qty 1 each for 3PH, + AMBER qty AK + GREEN qty J).
- BD: cat Label, D contains ALUMINIUM and PLATE. BE CT coil: cat CT COIL (rows 2-48), make BE7, E contains BE4 (3 POLE/2 POLE), F contains ("60" if STARDELTA else (S<25 ? "30":"60")).
- BF key: cat contains KEY ... (resolves to SKU 475). BG lock: cat Lock, D contains Door, size BG7 (resolves to 475 today).
- BI ferrule: cat Ferrule, D contains PRINT. BJ: first row with category "Z Clamp". BK: first row where category matches "*sticker*".

## 5. Price / total (NOT in sheet — app-defined)
Item price must be master column **T (DP)**. Line total = qty × DP. Total material cost = Σ line totals; **grand total = material + labour (BL)**. Items with SKU "NOT FOUND"/"NOT REQUIRED"/"NOT REQ" are skipped (VFD "NOT FOUND" is shown with 0 price). Items that have qty but no SKU formula in the sheet (door limit switch AQ, tube light AS, panel size AT, cascade BH) are NOT priced.

## 6. Verified against app output (case 2: Booster, Schneider/Delta, 1PH, 30A, 50HP, 2 pumps, DOL, 1 VFD, INDUSTRIAL, INDOOR)
Sheet == app for: U/V/W/AB/AG/AJ/AM/AN/AO/AP/AR/AU/AV/AW/AX/AY/AZ/BA/BB/BD/BE/BF/BG/BI/BJ/BK SKUs and quantities, labour 2250 (=(1+0+0+4)*450).
Differences: (a) app unit price uses List Price (col R) instead of DP (col T): app material total ₹1,42,522 vs ₹67,083 with DP. (b) app adds SKU 472 (32A door-mount switch) as main incomer; sheet has no incomer SKU. (c) sheet gives AA5 = 111 (3P spreader) because AA2 = "NOT REQ"; app omits it. (d) app shows extra text (Neutral protection, MCCB make, 25kA/36kA, "63A") that is not in the sheet.
Case 1 (xlsx cached values) golden values: see golden_case1.json.
Earlier worry (240A / 0 contactors / 2250 labour for 3 pumps + 3 VFD) was a wrong comparison; those values are consistent with the formulas above (T=G*L, AJ=0 when HMI, L>1, bypass NO, labour=(3+1+1+0)*450).

## 7. Open questions for the owner
1. Main incomer SKU: Z5 is empty in the sheet. Should the material list contain the incomer? If yes, define rule (MCCB 3P/4P by Z, breaking capacity Z7, smallest rating >= T from master rows 23-110; yellow switch from Salzer rows by rating >= T).
2. AA5 returns a spreader (111) even when incomer is a yellow switch. Keep or fix (sheet bug)?
3. Delta VFD has no row in master (only Emotron, Schineder, Danfoss); VFD make dropdown E has names not in master (Delta, Schneider Electric…). Add master rows or map names.
4. Contactors NOT FOUND when S×1.2 > 95 A. Add rows or define fallback (e.g. contactor frame / MPCB).
5. Door lock & key both resolve to SKU 475 (Emergency stop push button). Master needs real rows.
6. Door limit switch, tube light, cascade, panel size have quantities but no SKU. Add SKUs or confirm unpriced.
7. T uses G*L when current is given but J when blank. Intended?
8. Tabs MASTER_INPUT / MASTER_OUTPUT exist in the online sheet but are not in the downloaded xlsx; confirm what they contain.

## 8. Update (app DB vs xlsx master, duplicates, 3PH case)
- App master differs from xlsx master: SKU 408 (app: PG 7 JIGO 1.62; xlsx: END LOCK CA802 DP 10.5), SKU 475 (app: Door Key 25; xlsx: Emergency stop 170). Diff the two masters by SKU before comparing outputs.
- The xlsx master has 32 duplicated SKU numbers (e.g. 253 = OLR 5.5-8A / relay / signal isolator). SKU alone is not a unique key.
- Case 3 (Submersible, DOMESTIC, 3PH, 30A, 50HP, 2 pumps, DOL, 2 VFD): expected per formulas S=30, T=60, THREE POLE YELLOW SWITCH, spreader 111, isolator 253, AG = MCB 3P >=30A -> SKU 163 x2, input wire 16 sqmm (363/364/365 @1.67), output wire 4 sqmm (375/376/377 @3), CT coil SKU 20 x2, contactors 0, labour 900. Status: computed from formulas, not yet confirmed in the Google Sheet.
