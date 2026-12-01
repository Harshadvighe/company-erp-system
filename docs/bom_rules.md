# Master BOM Calculation & SKU Rules Specification
## Primary Reference: Google Sheet (`auto panel BOQ and Price calcul` & `FINAL UPDATE SHEET PRICE`)

This document establishes the single source of truth for the Saark ERP Material & Labor Calculator.
Every formula, input dependency, lookup table, quantity calculation, and SKU selection rule is extracted directly from the reference Google Sheet.

---

## 1. Input Parameter Definitions (RED SECTION - Columns A to R)

| Col | Field Name | Type | Allowed Values / Validation | Default / Formula | Description |
|:---:|:---|:---:|:---|:---:|:---|
| **A** | `Product type` | Dropdown | `HYPN`, `STP`, `WTP`, `DEWATRING` | `STP` | Target panel application domain |
| **B** | `PUMP TYPE` | Dropdown | `Vertical Inline Pump`, `Horizontal Pump`, `Dewatering Pump`, `Submersible Pump`, `Booster Pump`, `Sump Pump`, `Sewage Pump`, `Drainage Pump`, `Monoblock Pump`, `Openwell Submersible Pump`, `Borewell Submersible Pump` | `Vertical Inline Pump` | Mechanical pump configuration |
| **C** | `SWTICHGARE MAKE` | Dropdown | `Schneider`, `L&T`, `SIMENS` | `Schneider` | Preferred primary switchgear vendor |
| **D** | `PANEL TYPE` | Dropdown | `INDUSTRIAL`, `DOMESTIC` | `INDUSTRIAL` | Standard duty vs Industrial duty enclosure/wiring |
| **E** | `VFD MAKE` | Dropdown | `Delta`, `Danfoss`, `Schneider Electric`, `Siemens`, `ABB`, `Yaskawa`, `Mitsubishi Electric`, `Fuji Electric`, `L&T`, `CG Power`, `Inovance` | `Delta` | Frequency inverter manufacturer |
| **F** | `PUMP TYPE 3PH/1PH` | Dropdown | `3PH`, `1PH` | `1PH` | Electrical supply phase system |
| **G** | `Pump Current` | Numeric | FLC in Amperes ($>0$) | User input (e.g. 80A or 30A) | Full Load Current per motor |
| **H** | `Pump HP` | Numeric | Horsepower ($>0$) | User input (e.g. 50 HP) | Motor mechanical rating |
| **I** | `Kilo Watt` | Numeric | Auto-calculated | `=IF(H2="","",ROUND(H2*0.7457,1))` | Metric power conversion |
| **J** | `Number Of Pump` | Integer | 1 to 6 | 2 | Total number of installed pumps |
| **K** | `Stater Type` | Dropdown | `DOL`, `STARDELTA`, `Automatic Selector` | `DOL` | Motor starter method |
| **L** | `Number of VFD` | Integer | $0 \le L2 \le J2$ | 1 | Dedicated VFD inverter count |
| **M** | `IF MULTIVFD THEN BYPASS PROVISON NEEDED OR NOT` | Dropdown | `YES`, `NO` | `NO` | Multi-inverter bypass contactor provision |
| **N** | `OLR REQUIRMENT` | Dropdown | `NO`, `YES`, `Automatic Selector` | `NO` | Overload relay thermal protection requirement |
| **O** | `INDICTOR NEEDED OR NOT` | Dropdown | `YES`, `NO` | `NO` | Door pilot indicator lamp requirement |
| **P** | `PANEL TYPE` | Dropdown | `INDOOR`, `OUTDOOR`, `RITAL` | `INDOOR` | Ingress and enclosure construction type |
| **Q** | `Thermal protection` | Dropdown | `YES`, `NO` | `NO` | High-temperature cutoff thermostat sensor |
| **R** | `Humidity protection` | Dropdown | `YES`, `NO` | `NO` | Enclosure space heater & hygrostat |

---

## 2. Calculated Quantities & Engineering Logic (BLUE SECTION - Columns S to BL)

Every blue column in Row 2 computes an electrical or quantity requirement based on the inputs.

### Column S (19): `INDIVISAL PUMP CURRENT `
- **Quantity Formula (Row 2)**: `=IF(G2<>"", G2, IF(OR(B2="Vertical Inline Pump", B2="Horizontal Pump", B2="Booster Pump"), H2*1.5, H2*2))`
- **Sample Value (Row 2)**: `30`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column T (20): `TOTAL CURRENT `
- **Quantity Formula (Row 2)**: `=IF(G2<>"", G2*L2, IF(OR(B2="Vertical Inline Pump", B2="Horizontal Pump", B2="Booster Pump"), H2*1.5*J2, H2*2*J2))`
- **Sample Value (Row 2)**: `30`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column U (21): `CONTROLLER TYPE`
- **Quantity Formula (Row 2)**: `=IF(L2>0," HMI" ,"DLC")`
- **Sample Value (Row 2)**: ` HMI`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
LET(
  ctrl_type, UPPER(TRIM(U2)),
  q_val, UPPER(TRIM(Q2)),
  r_val, UPPER(TRIM(R2)),
  target_desc, IFS(
    AND(ctrl_type="DLC", q_val="NO", r_val="NO"), "Regular",
    AND(ctrl_type="DLC", q_val="YES", r_val="YES"), "Thermal",
    AND("&"ctrl_type="DLC", q_val="YES", r_val="NO"), "Thermal",
    AND(ctrl_type="DLC", q_val="NO", r_val="YES"), "Thermal",
    AND(ctrl_type="HMI", J2=1, H2<=3), "HMI FOR LESS THAN 3 HP SVFD",
    AND(ctrl_type="HMI", J2=1, H2>3), "HMI FOR"&" GRETER THAN 3 HP SVFD",
    AND(ctrl_type="HMI", J2>1, H2<=10), "HMI FOR LESS THAN 10 HP MVFD",
    AND(ctrl_type="HMI", J2>1, H2>10, H2<=25), "HMI FOR GRETER THAN 10 HP MVFD",
    AND(ctrl_type="HMI", J2>1, H2>25), "HMI FOR GRETER THAN 25 HP"&" MVFD",
    TRUE, ""
  ),
  IF(target_desc="", "NOT FOUND",
    IFERROR(
      INDEX(
        FILTER(
          'FINAL UPDATE SHEET PRICE'!$A$2:$A$303,
          (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$B$2:$B$303))="CONTROLLER") *
          (UPPE"&"R(TRIM('FINAL UPDATE SHEET PRICE'!$C$2:$C$303))="SAARK") *
          (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$D$2:$D$303))=ctrl_type) *
          ((UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$E$2:$E$303))=UPPER(target_desc)) + (UPPER(TRIM('FINAL UPDATE SHEET "&"PRICE'!$E$2:$E$303))=SUBSTITUTE(UPPER(target_desc), "GRETER", "GREATER")))
        ),
        1
      ),
      "NOT FOUND"
    )
  )
)
```

### Column V (22): `POWER SUPPLY `
- **Quantity Formula (Row 2)**: `=IF(M2>0," HMI POWER SUPPLY" ,"DLC POWER SUPPLY")`
- **Sample Value (Row 2)**: ` HMI POWER SUPPLY`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IFERROR(
  LET(
    ctrl_type, UPPER(TRIM(U2)),
    IF(
      OR(ctrl_type="DLC", ctrl_type="HMI"),
      INDEX(
        FILTER(
          'FINAL UPDATE SHEET PRICE'!$A$2:$A$303,
          (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$B$2:$B$303))="POWER S"&"UPPLY") *
          (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$C$2:$C$303))="SAARK") *
          (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$D$2:$D$303))=ctrl_type)
        ),
        1
      ),
      "NOT FOUND"
    )
  ),
  "NOT FOUND"
)
```

### Column W (23): `RELAY CARD`
- **Quantity Formula (Row 2)**: `=IF(N2>0," HMI RELAY CARD" ,"DLC RELAY CARD")`
- **Sample Value (Row 2)**: ` HMI RELAY CARD`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IFERROR(
  IF(
    UPPER(TRIM(U2))="HMI",
    INDEX(
      FILTER(
        'FINAL UPDATE SHEET PRICE'!$A$2:$A$303,
        (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$B$2:$B$303))="SWITCH") *
        (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$C$2:$C$303))=""&"SAARK") *
        (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$D$2:$D$303))="HMI") *
        (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$E$2:$E$303))="MANUAL")
      ),
      1
    ),
    "NOT REQUIRED"
  ),
  "NOT FOUND"
)
```

### Column X (24): `ISOLATOR FOR MULTI VFD `
- **Quantity Formula (Row 2)**: `=IF(O2>0," HMI" ,"DLC")`
- **Sample Value (Row 2)**: ` HMI`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(
  NOT(AND(UPPER(TRIM(U2))="HMI", N(L2)>1)),
  "NOT REQUIRED",
  IFERROR(
    INDEX(
      FILTER(
        'FINAL UPDATE SHEET PRICE'!$A$2:$A$346,
        (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$B$2:$B$346))="ISOLATOR") *
        (UPPER(TRIM('FIN"&"AL UPDATE SHEET PRICE'!$C$2:$C$346))="MULTISPAN") *
        (UPPER(TRIM('FINAL UPDATE SHEET PRICE'!$D$2:$D$346))="4-20MA")
      ),
      1
    ),
    "NOT FOUND"
  )
)
```

### Column Y (25): `NUMBER OF VFD`
- **Quantity Formula (Row 2)**: `=L2`
- **Sample Value (Row 2)**: `1`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(L2<1, "NOT REQUIRED", IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A:$A, 'FINAL UPDATE SHEET PRICE'!$B:$B="VFD", TRIM('FINAL UPDATE SHEET PRICE'!$C:$C)=TRIM(E2), ('FINAL UPDATE SHEET PRICE'!$G:$G=H2) + ('FINAL UPDATE SHEET PRICE'!$G:$G=TEXT(H2,"&" "0"))), 1), "NOT FOUND"))
```

### Column Z (26): `MAIN INCOMER TYPE `
- **Quantity Formula (Row 2)**: `=IF(OR(D2="", T2=""), "", IF(ISNUMBER(SEARCH("DLC", U2)), IF(T2>63, IF(ISNUMBER(SEARCH("DOMESTIC", D2)), "THREE POLE MCCB", "FOUR POLE MCCB"), "NOT REQUIRED"), IF(ISNUMBER(SEARCH("DOMESTIC", D2)), IF(T2<=63, "THREE POLE YELLOW SWITCH", "THREE POLE MCCB"), IF(ISNUMBER(SEARCH("INDUST", D2)), IF(T2<=63, "FOUR POLE YELLOW SWITCH", "FOUR POLE MCCB"), ""))))`
- **Sample Value (Row 2)**: `FOUR POLE YELLOW SWITCH`
- **Helper / Sub-header (Row 3)**: `CURRENT FOR INCOMER `
- **Sizing Formula / Value (Row 4)**: `30A`
- **Blue Specification**: Make=`25KA`, Spec=`Breaking Capacity`, BreakingCapacity=`Product Name `, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AA (27): `SPADAER `
- **Quantity Formula (Row 2)**: `=SWITCH(TRIM(Z2), "FOUR POLE MCCB", Z2, "THREE POLE MCCB", Z2, "NOT REQ")`
- **Sample Value (Row 2)**: `NOT REQ`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(OR(TRIM(AA2)="NOT REQUIRED", AA2=""), "NOT REQ", IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A:$A, ISNUMBER(SEARCH("MCCB", 'FINAL UPDATE SHEET PRICE'!$B:$B)), ISNUMBER(SEARCH(TRIM(C2), 'FINAL UPDATE SHEET PRICE'!$C:$C)), ISNUMBER(SEARCH(""&"SPREADER", 'FINAL UPDATE SHEET PRICE'!$D:$D)), ISNUMBER(SEARCH(IF(ISNUMBER(SEARCH("FOUR", AA2)), "4", "3"), 'FINAL UPDATE SHEET PRICE'!$E:$E))), 1), "NOT FOUND"))
```

### Column AB (28): `CONTROL MCB `
- **Quantity Formula (Row 2)**: `=U2`
- **Sample Value (Row 2)**: ` HMI`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(TRIM(AB2)="HMI", IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A:$A, 'FINAL UPDATE SHEET PRICE'!$B:$B="MCB", TRIM('FINAL UPDATE SHEET PRICE'!$C:$C)=TRIM(C2), TRIM('FINAL UPDATE SHEET PRICE'!$D:$D)="1P", ('FINAL UPDATE SHEET PRICE'!$G:$G=6) + ("&"'FINAL UPDATE SHEET PRICE'!$G:$G="6") + ('FINAL UPDATE SHEET PRICE'!$G:$G="6.0")), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AC (29): `BUSBAS REQ `
- **Quantity Formula (Row 2)**: `=IF(T2>100, "YES", "NO")`
- **Sample Value (Row 2)**: `NO`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AD (30): `BUSBAS SLEVE`
- **Quantity Formula (Row 2)**: ``
- **Sample Value (Row 2)**: `None`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(UPPER(TRIM(AC2))="YES", TEXTJOIN(", ", TRUE, FILTER("""" & 'FINAL UPDATE SHEET PRICE'!$A$2:$A$503 & """:""1.0""", ('FINAL UPDATE SHEET PRICE'!$B$2:$B$503="SLEEVE") * ('FINAL UPDATE SHEET PRICE'!$C$2:$C$503="BUSBAR") * (('FINAL UPDAT"&"E SHEET PRICE'!$D$2:$D$503="RED") + ('FINAL UPDATE SHEET PRICE'!$D$2:$D$503="YELLOW") + ('FINAL UPDATE SHEET PRICE'!$D$2:$D$503="BLUE") + ('FINAL UPDATE SHEET PRICE'!$D$2:$D$503="BLACK")))), "NOT REQUIRED")
```

### Column AE (31): `BUSBAR ISOLATOR `
- **Quantity Formula (Row 2)**: ``
- **Sample Value (Row 2)**: `None`
- **Blue Specification**: Make=`Z TYPE INSULATOR`, Spec=`WHICH TYPE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF('auto panel BOQ and Price calcul'!AC2="YES", IFERROR(FILTER('FINAL UPDATE SHEET PRICE'!A:A, 'FINAL UPDATE SHEET PRICE'!B:B="INSULATOR", 'FINAL UPDATE SHEET PRICE'!C:C='auto panel BOQ and Price calcul'!AE7), "NOT FOUND"), "NOT REQUIRED")
```

### Column AF (32): `BUSBAS ARIKLIC `
- **Quantity Formula (Row 2)**: ``
- **Sample Value (Row 2)**: `None`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AG (33): `Number of MCB OR MCCB  FOR INDIVISUAL PUMP `
- **Quantity Formula (Row 2)**: `=IF(U2="","",IF(ISNUMBER(SEARCH("DLC",U2)),J2,IF(OR(ISNUMBER(SEARCH("AI",U2)),ISNUMBER(SEARCH("HMI",U2))),IF(L2<2,J2+1,J2),J2)))`
- **Sample Value (Row 2)**: `3`
- **Helper / Sub-header (Row 3)**: `CURRENT `
- **Sizing Formula / Value (Row 4)**: `30`
- **Blue Specification**: Make=`MCB`, Spec=`MCB OR MCCB REQ `, BreakingCapacity=`Breaking Capacity`, Type=`25KA`
- **SKU Selection Rule (Row 5)**:
```excel
IF('auto panel BOQ and Price calcul'!AG7="MCB", INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$130:$A$180, ('FINAL UPDATE SHEET PRICE'!$C$130:$C$180='auto panel BOQ and Price calcul'!C2) * ('FINAL UPDATE SHEET PRICE'!$D$130:$D$180=IF(ISNUMBER(SEARCH("3", "&"'auto panel BOQ and Price calcul'!F2)), "3P", "2P")) * (VALUE('FINAL UPDATE SHEET PRICE'!$G$130:$G$180)>=MAX(10, 'auto panel BOQ and Price calcul'!AG4))), 1), INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$23:$A$110, ('FINAL UPDATE SHEET PRICE'!$C$23:$C$1"&"10='auto panel BOQ and Price calcul'!C2) * ('FINAL UPDATE SHEET PRICE'!$D$23:$D$110="MCCB 3P") * (ISNUMBER(SEARCH('auto panel BOQ and Price calcul'!AG9, 'FINAL UPDATE SHEET PRICE'!$E$23:$E$110))) * (VALUE(SUBSTITUTE(UPPER('FINAL UPDATE SHEET PRICE'!$F$2"&"3:$F$110), "A", ""))>='auto panel BOQ and Price calcul'!AG4)), 1))
```

### Column AH (34): `STATER TYPE `
- **Quantity Formula (Row 2)**: `=IF(ISNUMBER(SEARCH("Automatic Selector", K2)), IF(H2>7.5, "STARDELTA", "DOL"), K2)`
- **Sample Value (Row 2)**: `DOL`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AI (35): `SD TIMMER `
- **Quantity Formula (Row 2)**: `=IF(OR(AJ2=0, AJ2=""), 0, IF(ISNUMBER(SEARCH("STARDELTA", AH2)), J2, 0))`
- **Sample Value (Row 2)**: `0`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(AI2>=1, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!A:A, ISNUMBER(SEARCH("TIMER", 'FINAL UPDATE SHEET PRICE'!B:B)), ISNUMBER(SEARCH("MULTISPAN", 'FINAL UPDATE SHEET PRICE'!C:C)), ISNUMBER(SEARCH("30S", 'FINAL UPDATE SHEET PRICE'!D:D))), 1), "&""NOT FOUND"), "NOT REQUIRED")
```

### Column AJ (36): `HOW MANY CONTACTOR NEEDED `
- **Quantity Formula (Row 2)**: `=IFS(
  AND(ISNUMBER(SEARCH("DLC", U2)), AH2="DOL"), J2*1,
  AND(ISNUMBER(SEARCH("DLC", U2)), AH2="STARDELTA"), J2*3,
  AND(OR(ISNUMBER(SEARCH("HMI", U2)), ISNUMBER(SEARCH("PCU", U2))), L2>1, M2="NO"), 0,
  AND(OR(ISNUMBER(SEARCH("HMI", U2)), ISNUMBER(SEARCH("PCU", U2))), AH2="DOL"), J2*2,
  AND(OR(ISNUMBER(SEARCH("HMI", U2)), ISNUMBER(SEARCH("PCU", U2))), AH2="STARDELTA"), J2*5,
  TRUE, ""
)`
- **Sample Value (Row 2)**: `4`
- **Helper / Sub-header (Row 3)**: `CURRENT `
- **Sizing Formula / Value (Row 4)**: `30`
- **Blue Specification**: Make=`M7`, Spec=`COIL TYPE `, BreakingCapacity=`CONTACTOR TYPE `, Type=`NC`
- **SKU Selection Rule (Row 5)**:
```excel
IF(OR(AJ2=0, AJ2="0", AJ2=""), "NOT REQUIRED",IFERROR(ARRAYFORMULA(LET(
  coil, IF(ISNUMBER(SEARCH("M7", 'auto panel BOQ and Price calcul'!AJ6 & 'auto panel BOQ and Price calcul'!AJ7)), "M7", "N5"),
  aux, IF(ISNUMBER(SEARCH("NO", 'auto pane"&"l BOQ and Price calcul'!AJ9)), "NO", "NC"),
  curr, 'auto panel BOQ and Price calcul'!AJ4,
  is_dol, ISNUMBER(SEARCH("DOL", 'auto panel BOQ and Price calcul'!AH2)),
  skus, 'FINAL UPDATE SHEET PRICE'!$A$205:$A$244,
  makes, 'FINAL UPDATE SHEET PRICE"&"'!$C$205:$C$244,
  coils, 'FINAL UPDATE SHEET PRICE'!$D$205:$D$244,
  auxs, 'FINAL UPDATE SHEET PRICE'!$I$205:$I$244,
  ratings, VALUE(SUBSTITUTE(SUBSTITUTE(UPPER('FINAL UPDATE SHEET PRICE'!$F$205:$F$244), "A", ""), " ", "")),
  valid_main, (makes"&"='auto panel BOQ and Price calcul'!C2) * (coils=coil) * (ISNUMBER(SEARCH("NO", auxs))),
  valid_star, (makes='auto panel BOQ and Price calcul'!C2) * (coils=coil) * (ISNUMBER(SEARCH("NC", auxs))),
  valid_dol, (makes='auto panel BOQ and Price calcul'!C"&"2) * (coils=coil) * (ISNUMBER(SEARCH(aux, auxs))),
  dol_target, 1.2 * curr,
  dol_rating, MIN(FILTER(ratings, valid_dol * (ratings >= dol_target))),
  dol_sku, INDEX(FILTER(skus, valid_dol * (ratings = dol_rating)), 1),
  sd_main_target, 0.58 * curr,
  s"&"d_main_rating, MIN(FILTER(ratings, valid_main * (ratings >= sd_main_target))),
  sd_main_sku, INDEX(FILTER(skus, valid_main * (ratings = sd_main_rating)), 1),
  sd_star_rating, IFERROR(MAX(FILTER(ratings, valid_star * (ratings < sd_main_rating))), sd_main"&"_rating),
  sd_star_sku, INDEX(FILTER(skus, valid_star * (ratings = sd_star_rating)), 1),
  IF(is_dol,
    """" & dol_sku & """:""" & 'auto panel BOQ and Price calcul'!AJ2 & """",
    """" & sd_main_sku & """:""" & ('auto panel BOQ"&" and Price calcul'!AJ2 - 'auto panel BOQ and Price calcul'!J2) & """,""" & sd_star_sku & """:""" & 'auto panel BOQ and Price calcul'!J2 & """"
  )
)), "NOT FOUND"))
```

### Column AK (37): `HOW MANY OLR REQ`
- **Quantity Formula (Row 2)**: `=IF(AJ2=0, 0,IF(AND(ISNUMBER(SEARCH("INDUST", D2)), OR(TRIM(N2)="YES", TRIM(N2)="AUTOMATIC SELECTOR")), J2, 0))`
- **Sample Value (Row 2)**: `0`
- **Helper / Sub-header (Row 3)**: `CURRENT `
- **Sizing Formula / Value (Row 4)**: `30`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(LET(
  olr_req, UPPER(TRIM('auto panel BOQ and Price calcul'!N2)),
  olr_qty, 'auto panel BOQ and Price calcul'!AK2,
  IF(OR(olr_req="NO", olr_qty<=0, ISBLANK(olr_qty)), "NOT REQUIRED",
    LET(
      curr, 'auto panel BOQ and Price calcu"&"l'!AK4,
      skus, 'FINAL UPDATE SHEET PRICE'!$A$250:$A$279,
      cats, 'FINAL UPDATE SHEET PRICE'!$B$250:$B$279,
      makes, 'FINAL UPDATE SHEET PRICE'!$C$250:$C$279,
      mins, VALUE(REGEXREPLACE(SUBSTITUTE(SUBSTITUTE('FINAL UPDATE SHEET PRICE'!$E$2"&"50:$E$279, "A", ""), " ", ""), "^\.", "")),
      maxs, VALUE(REGEXREPLACE(SUBSTITUTE(SUBSTITUTE('FINAL UPDATE SHEET PRICE'!$F$250:$F$279, "A", ""), " ", ""), "^\.", "")),
      valid, (cats="OLR") * (makes='auto panel BOQ and Pr"&"ice calcul'!C2) * (mins <= curr) * (curr <= maxs),
      centers, (mins + maxs) / 2,
      diffs, ABS(curr - centers),
      IFERROR(INDEX(SORT(FILTER({skus, diffs}, valid), 2, TRUE), 1, 1), "NOT FOUND")
    )
  )
))
```

### Column AL (38): `SPP REQ `
- **Quantity Formula (Row 2)**: `=IF(AJ2=0, 0, IF(AND(ISNUMBER(SEARCH("INDUST", D2)), OR(TRIM(N2)="YES", TRIM(N2)="AUTOMATIC SELECTOR")), 1, 0))`
- **Sample Value (Row 2)**: `0`
- **Blue Specification**: Make=`MULTISPAN `, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF('auto panel BOQ and Price calcul'!AL2>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$496, (ISNUMBER(SEARCH("SPP", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$496))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!AL7), 'FINAL UPDATE SHEE"&"T PRICE'!$C$2:$C$496)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AM (39): `Input Wire Type Requirment `
- **Quantity Formula (Row 2)**: `5 meter`
- **Sample Value (Row 2)**: `5 meter`
- **Helper / Sub-header (Row 3)**: `OD- SQMM`
- **Sizing Formula / Value (Row 4)**: `4 sqmm`
- **Blue Specification**: Make=`POLYCAB`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(IF(IFERROR(VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AM2 & "", "[0-9.]+")), 0)<=0, "NOT REQUIRED",
LET(
  is_3ph, ISNUMBER(SEARCH("3", 'auto panel BOQ and Price calcul'!F2)),
  tot_len, VALUE(REGEXEXTRACT('auto panel BOQ an"&"d Price calcul'!AM2 & "", "[0-9.]+")),
  sqmm, VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AM4 & "", "[0-9.]+")),
  make_in, TRIM('auto panel BOQ and Price calcul'!AM7),
  len_per_color, IF(is_3ph, ROUND(tot_len / 3, 2), ROUND(tot_len / 2"&", 2)),
  skus, 'FINAL UPDATE SHEET PRICE'!$A$402:$A$445,
  cats, 'FINAL UPDATE SHEET PRICE'!$B$402:$B$445,
  makes, 'FINAL UPDATE SHEET PRICE'!$C$402:$C$445,
  colors, 'FINAL UPDATE SHEET PRICE'!$D$402:$D$445,
  sqmms, 'FINAL UPDATE SHEET PRICE'!$F$402:$F"&"$445,
  valid_base, (cats="WIRE") * (IF(make_in="", 1, ISNUMBER(SEARCH(make_in, makes)))) * (sqmms=sqmm),
  sku_red, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("RED", colors)))), 1), "NOT FOUND"),
  sku_yel, IFERROR(INDEX(FILTER(skus"&", valid_base * (ISNUMBER(SEARCH("YELLOW", colors)))), 1), "NOT FOUND"),
  sku_blu, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("BLUE", colors)))), 1), "NOT FOUND"),
  sku_blk, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("&""BLACK", colors)))), 1), "NOT FOUND"),
  IF(is_3ph,
    IF(OR(sku_red="NOT FOUND", sku_yel="NOT FOUND", sku_blu="NOT FOUND"), "NOT FOUND",
      """" & sku_red & """:""" & len_per_color & """,""" & sku_yel & """:""" & len"&"_per_color & """,""" & sku_blu & """:""" & len_per_color & """"),
    IF(OR(sku_red="NOT FOUND", sku_blk="NOT FOUND"), "NOT FOUND",
      """" & sku_red & """:""" & len_per_color & """,""" & sku_blk & """:""" & "&"len_per_color & """")
  )
)))
```

### Column AN (40): `INDIVISAL PUMP OUTPUT WIRE (METER)`
- **Quantity Formula (Row 2)**: `=J2*9`
- **Sample Value (Row 2)**: `18`
- **Helper / Sub-header (Row 3)**: `OD-SQMM `
- **Sizing Formula / Value (Row 4)**: `4 sqmm`
- **Blue Specification**: Make=`POLYCAB`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(IF(IFERROR(VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AN2 & "", "[0-9.]+")), 0)<=0, "NOT REQUIRED",
LET(
  is_3ph, ISNUMBER(SEARCH("3", 'auto panel BOQ and Price calcul'!F2)),
  pumps, IFERROR(VALUE('auto panel BOQ and Price"&" calcul'!J2), 1),
  tot_len, VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AN2 & "", "[0-9.]+")),
  sqmm, VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AN4 & "", "[0-9.]+")),
  make_in, TRIM('auto panel BOQ and Price calcul'!AN7),
  "&"len_per_color, IF(is_3ph, tot_len / (pumps * 3), tot_len / (pumps * 2)),
  skus, 'FINAL UPDATE SHEET PRICE'!$A$402:$A$430,
  cats, 'FINAL UPDATE SHEET PRICE'!$B$402:$B$430,
  makes, 'FINAL UPDATE SHEET PRICE'!$C$402:$C$430,
  colors, 'FINAL UPDATE SHEET P"&"RICE'!$D$402:$D$430,
  sqmms, 'FINAL UPDATE SHEET PRICE'!$F$402:$F$430,
  valid_base, (cats="WIRE") * (IF(make_in="", 1, ISNUMBER(SEARCH(make_in, makes)))) * (sqmms=sqmm),
  sku_red, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("RED", co"&"lors)))), 1), "NOT FOUND"),
  sku_yel, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("YELLOW", colors)))), 1), "NOT FOUND"),
  sku_blu, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("BLUE", colors)))), 1), "NOT FOUND"),
  s"&"ku_blk, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("BLACK", colors)))), 1), "NOT FOUND"),
  IF(is_3ph,
    """" & sku_red & """:""" & len_per_color & """,""" & sku_yel & """:""" & len_per_color & """,""" & sku"&"_blu & """:""" & len_per_color & """",
    """" & sku_red & """:""" & len_per_color & """,""" & sku_blk & """:""" & len_per_color & """"
  )
)))
```

### Column AO (41): `CONTROL WIRE (0.5SQMM)`
- **Quantity Formula (Row 2)**: `=IFS(TRIM(U2)="HMI", AJ2*20, TRIM(U2)="DLC", AJ2*13, TRUE, "NOT REQ")`
- **Sample Value (Row 2)**: `80`
- **Blue Specification**: Make=`POLYCAB`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(AO2>=1, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!A:A, 'FINAL UPDATE SHEET PRICE'!B:B="Wire", TRIM('FINAL UPDATE SHEET PRICE'!C:C)=TRIM(AO7), TRIM('FINAL UPDATE SHEET PRICE'!D:D)="GREY", ('FINAL UPDATE SHEET PRICE'!F:F=0.5) + ('FINAL UPDATE S"&"HEET PRICE'!F:F="0.5")), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AP (42): `AIR FILTER`
- **Quantity Formula (Row 2)**: `=IF(L2>0," "&IF(L2>1,"4","2"),"O")`
- **Sample Value (Row 2)**: ` 2`
- **Blue Specification**: Make=`A`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!AP2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$552, (ISNUMBER(SEARCH("AIR FILTER", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$552))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul"&"'!AP7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$552)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AQ (43): `DOORLIMIT SWITCH `
- **Quantity Formula (Row 2)**: `=IF(TRIM(U2)="HMI", 1, IF(TRIM(U2)="DLC", 0, 0))`
- **Sample Value (Row 2)**: `1`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AR (44): `FAN  `
- **Quantity Formula (Row 2)**: `=IF(L2<=0, 0, IF(L2=1, 1, 2))`
- **Sample Value (Row 2)**: `1`
- **Blue Specification**: Make=`A`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!AR2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$552, (ISNUMBER(SEARCH("FAN", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$552))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!AR7),"&" 'FINAL UPDATE SHEET PRICE'!$C$2:$C$552)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AS (45): `TUBELIGTH `
- **Quantity Formula (Row 2)**: `=IF(TRIM(U2)="HMI", 1, IF(TRIM(U2)="DLC", 0, 0))`
- **Sample Value (Row 2)**: `1`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AT (46): `panel size `
- **Quantity Formula (Row 2)**: ``
- **Sample Value (Row 2)**: `None`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column AU (47): `lugs  for input `
- **Quantity Formula (Row 2)**: `=AJ2*8`
- **Sample Value (Row 2)**: `32`
- **Helper / Sub-header (Row 3)**: `for output `
- **Blue Specification**: Make=`S`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!AU2), 0)<=0, "NOT REQUIRED",
LET(
  tot_qty, VALUE('auto panel BOQ and Price calcul'!AU2),
  sqmm, VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AN4 & "", "[0-9.]+")),
  make_in,"&" TRIM('auto panel BOQ and Price calcul'!AU7),
  qty_single, ROUND(tot_qty * 0.7, 0),
  qty_twin, tot_qty - qty_single,
  skus, 'FINAL UPDATE SHEET PRICE'!$A$430:$A$465,
  cats, 'FINAL UPDATE SHEET PRICE'!$B$430:$B$465,
  makes, 'FINAL UPDATE SHEET PRICE'!"&"$C$430:$C$465,
  types, 'FINAL UPDATE SHEET PRICE'!$E$430:$E$465,
  sqmms, 'FINAL UPDATE SHEET PRICE'!$F$430:$F$465,
  valid_base, (ISNUMBER(SEARCH("Lugs", cats))) * (IF(make_in="", 1, ISNUMBER(SEARCH(make_in, makes)))) * (sqmms=sqmm),
  sku_single, I"&"FERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("SINGLE", types)))), 1), "NOT FOUND"),
  sku_twin, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("TWIN", types)))), 1), "NOT FOUND"),
  IF(OR(sku_single="NOT FOUND", sku_twin="N"&"OT FOUND"), "NOT FOUND",
    """" & sku_single & """:""" & qty_single & """,""" & sku_twin & """:""" & qty_twin & """"
  )
)))
```

### Column AV (48): `CTS  POWER  OUTPUT `
- **Quantity Formula (Row 2)**: `=IF(TRIM(AH2)="DOL", J2 * 3, IF(OR(TRIM(AH2)="STARDELTA", TRIM(AH2)="STAR DELTA"), J2 * 6, ""))`
- **Sample Value (Row 2)**: `6`
- **Helper / Sub-header (Row 3)**: `CTS CONTROL `
- **Sizing Formula / Value (Row 4)**: `12`
- **Blue Specification**: Make=`CONNECTWELL `, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(LET(
  pwr_qty, IFERROR(VALUE('auto panel BOQ and Price calcul'!AV2), 0),
  ctrl_qty, IFERROR(VALUE('auto panel BOQ and Price calcul'!AV4), 0),
  curr, IFERROR(VALUE('auto panel BOQ and Price calcul'!S2), 0),
  pumps, IFERROR(VALUE('auto pane"&"l BOQ and Price calcul'!J2), 1),
  is_sd, ISNUMBER(SEARCH("STARDELTA", 'auto panel BOQ and Price calcul'!AH2)),
  qty_per_color, IF(pwr_qty>0, ROUND(pwr_qty / 3, 0), IF(is_sd, 2 * pumps, 1 * pumps)),
  model_tag, IF(curr<=41, " 6U", IF(curr<=57, " 10"&"U", IF(curr<=76, " 16U", "CBB"))),
  make_in, TRIM('auto panel BOQ and Price calcul'!AV7),
  skus, 'FINAL UPDATE SHEET PRICE'!$A$322:$A$400,
  cats, TRIM('FINAL UPDATE SHEET PRICE'!$B$322:$B$400),
  makes, TRIM('FINAL UPDATE SHEET PRICE'!$C$322:$C$40"&"0),
  colors, 'FINAL UPDATE SHEET PRICE'!$D$322:$D$400,
  names, UPPER('FINAL UPDATE SHEET PRICE'!$N$322:$N$400),
  valid_base, (cats="Terminal") * (IF(make_in="", 1, IF(makes="", 1, ISNUMBER(SEARCH(make_in, makes))))),
  sku_red, IFERROR(INDEX(FILT"&"ER(skus, valid_base * (ISNUMBER(SEARCH(model_tag, names))) * (ISNUMBER(SEARCH("RED", colors)))), 1), "NOT FOUND"),
  sku_yel, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH(model_tag, names))) * (ISNUMBER(SEARCH("YELLOW", colors)))), 1), "&""NOT FOUND"),
  sku_blu, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH(model_tag, names))) * (ISNUMBER(SEARCH("BLUE", colors)))), 1), "NOT FOUND"),
  sku_grey, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH(" 4U", names))) * ("&"ISNUMBER(SEARCH("GREY", colors)))), 1), "349"),
  out_pwr, IF(qty_per_color>0, """" & sku_red & """:""" & qty_per_color & """,""" & sku_yel & """:""" & qty_per_color & """,""" & sku_blu & """:""" & qty_per_color & ""&"""", ""),
  out_ctrl, IF(ctrl_qty>0, """" & sku_grey & """:""" & ctrl_qty & """", ""),
  IF(AND(qty_per_color<=0, ctrl_qty<=0), "NOT REQUIRED",
    IF(AND(qty_per_color>0, ctrl_qty>0), out_pwr & "," & out_ctrl, IF(qty_per_color>0,"&" out_pwr, out_ctrl))
  )
))
```

### Column AW (49): `endlock end plat`
- **Quantity Formula (Row 2)**: `=2+J2*2+J2+4`
- **Sample Value (Row 2)**: `12`
- **Blue Specification**: Make=`CONNECTWELL `, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!AW2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$552, (ISNUMBER(SEARCH("ENDLOCK", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$552))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!A"&"W7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$552)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AX (50): `cable tray`
- **Quantity Formula (Row 2)**: `=IF(H2>7.5, J2*2, J2)`
- **Sample Value (Row 2)**: `4`
- **Blue Specification**: Make=`None`, Spec=`WHICH SIZE `, BreakingCapacity=`MAKE `, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(IF(IFERROR(VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AX2 & "", "[0-9.]+")), 0)<=0, "NOT REQUIRED",
LET(
  tot_len, VALUE(REGEXEXTRACT('auto panel BOQ and Price calcul'!AX2 & "", "[0-9.]+")),
  is_sd, ISNUMBER(SEARCH("STA"&"RDELTA", 'auto panel BOQ and Price calcul'!AH2)),
  has_ctrl, OR(ISNUMBER(SEARCH("DLC", 'auto panel BOQ and Price calcul'!U2)), ISNUMBER(SEARCH("HMI", 'auto panel BOQ and Price calcul'!U2))),
  make_in, TRIM('auto panel BOQ and Price calcul'!AX7),
  "&"skus, 'FINAL UPDATE SHEET PRICE'!$A$474:$A$480,
  cats, 'FINAL UPDATE SHEET PRICE'!$B$474:$B$480,
  makes, 'FINAL UPDATE SHEET PRICE'!$C$474:$C$480,
  sizes, SUBSTITUTE(UPPER('FINAL UPDATE SHEET PRICE'!$D$474:$D$480), " ", ""),
  valid_base, (ISNUMBER"&"(SEARCH("CABLE TRAY", UPPER(cats)))) * (IF(make_in="", 1, ISNUMBER(SEARCH(make_in, makes)))),
  sku_25x45, IFERROR(INDEX(FILTER(skus, valid_base * (sizes="25X45")), 1), "425"),
  sku_25x60, IFERROR(INDEX(FILTER(skus, valid_base * (sizes="25X60")"&"), 1), "424"),
  sku_45x60, IFERROR(INDEX(FILTER(skus, valid_base * (sizes="45X60")), 1), "426"),
  sku_main, IF(is_sd, sku_45x60, sku_25x60),
  IF(has_ctrl,
    """" & sku_25x45 & """:""1"",""" & sku_main & """:""" & tot_len & "&""""",
    """" & sku_main & """:""" & tot_len & """"
  )
)))
```

### Column AY (51): `Din Rail`
- **Quantity Formula (Row 2)**: `=IF(H2>7.5, J2, J2/2)`
- **Sample Value (Row 2)**: `2`
- **Blue Specification**: Make=`A`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!AY2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$552, (ISNUMBER(SEARCH("Din Rail", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$552))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!"&"AY7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$552)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column AZ (52): `SELECTOR SWITCH `
- **Quantity Formula (Row 2)**: `=J2`
- **Sample Value (Row 2)**: `2`
- **Helper / Sub-header (Row 3)**: ` `
- **Blue Specification**: Make=`TNI`, Spec=`make`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!AZ2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$551, (ISNUMBER(SEARCH("Switch", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$551))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!AZ"&"7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$551))) * (ISNUMBER(SEARCH("3", 'FINAL UPDATE SHEET PRICE'!$D$2:$D$551))) * (ISNUMBER(SEARCH("WAY", 'FINAL UPDATE SHEET PRICE'!$D$2:$D$551)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column BA (53): `NO ELEMENT`
- **Quantity Formula (Row 2)**: `=AZ2*2`
- **Sample Value (Row 2)**: `4`
- **Blue Specification**: Make=`TNI`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!BA2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$551, (ISNUMBER(SEARCH("Switch", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$551))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!BA"&"7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$551))) * (TRIM('FINAL UPDATE SHEET PRICE'!$D$2:$D$551)="NO")), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column BB (54): `NC ELEMENT `
- **Quantity Formula (Row 2)**: `=AZ2*1`
- **Sample Value (Row 2)**: `2`
- **Blue Specification**: Make=`TNI`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!BB2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$551, (ISNUMBER(SEARCH("Switch", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$551))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!BB"&"7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$551))) * (TRIM('FINAL UPDATE SHEET PRICE'!$D$2:$D$551)="NC")), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column BC (55): `indicator (ALL SUM )`
- **Quantity Formula (Row 2)**: `=IF(TRIM(O2)="YES", J2 + AK2 + IF(ISNUMBER(SEARCH("3PH", F2)), 3, 0), 0)`
- **Sample Value (Row 2)**: `0`
- **Blue Specification**: Make=`None`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
ARRAYFORMULA(IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!BC2), 0)<=0, "NOT REQUIRED",
LET(
  is_3ph, ISNUMBER(SEARCH("3", 'auto panel BOQ and Price calcul'!F2)),
  make_in, TRIM('auto panel BOQ and Price calcul'!BC7),
  qty_amber, IFERROR(VALUE"&"('auto panel BOQ and Price calcul'!AK2), 0),
  qty_green, IFERROR(VALUE('auto panel BOQ and Price calcul'!J2), 0),
  skus, 'FINAL UPDATE SHEET PRICE'!$A$2:$A$551,
  cats, 'FINAL UPDATE SHEET PRICE'!$B$2:$B$551,
  makes, 'FINAL UPDATE SHEET PRICE'!$C$2:$C$"&"551,
  types, 'FINAL UPDATE SHEET PRICE'!$D$2:$D$551,
  colors, 'FINAL UPDATE SHEET PRICE'!$E$2:$E$551,
  valid_base, (ISNUMBER(SEARCH("Switch", cats))) * (IF(make_in="", 1, ISNUMBER(SEARCH(make_in, makes)))) * (ISNUMBER(SEARCH("INDICATOR", types)))"&",
  sku_red, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("RED", colors)))), 1), "NOT FOUND"),
  sku_yel, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("YELLOW", colors)))), 1), "NOT FOUND"),
  sku_blu, IFERROR(INDEX(FILTER("&"skus, valid_base * (ISNUMBER(SEARCH("BLUE", colors)))), 1), "NOT FOUND"),
  sku_amb, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARCH("AMBER", colors)))), 1), "NOT FOUND"),
  sku_grn, IFERROR(INDEX(FILTER(skus, valid_base * (ISNUMBER(SEARC"&"H("GREEN", colors)))), 1), "NOT FOUND"),
  IF(is_3ph,
    """" & sku_red & """:""1"",""" & sku_yel & """:""1"",""" & sku_blu & """:""1""" &
    IF(qty_amber>0, ",""" & sku_amb & """:""" & qty_amber & """","&" "") &
    IF(qty_green>0, ",""" & sku_grn & """:""" & qty_green & """", ""),
    MID(
      IF(qty_amber>0, ",""" & sku_amb & """:""" & qty_amber & """", "") &
      IF(qty_green>0, ",""" & sku_grn & """:""" & "&"qty_green & """", ""),
      2, 999
    )
  )
)))
```

### Column BD (56): `ALUMINIUM INDICATOR PLAT`
- **Quantity Formula (Row 2)**: `=BC2+J2`
- **Sample Value (Row 2)**: `2`
- **Blue Specification**: Make=`Mrugesh Engravers`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!BD2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$551, (ISNUMBER(SEARCH("Label", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$551))) * (IF('FINAL UPDATE SHEET PRICE'!$C$2:$C$551="", 1, ISNUMBE"&"R(SEARCH(TRIM('auto panel BOQ and Price calcul'!BD7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$551)))) * (ISNUMBER(SEARCH("ALUMINIUM", 'FINAL UPDATE SHEET PRICE'!$D$2:$D$551))) * (ISNUMBER(SEARCH("PLATE", 'FINAL UPDATE SHEET PRICE'!$D$2:$D$551)))), 1), "NO"&"T FOUND"), "NOT REQUIRED")
```

### Column BE (57): `CT COIL `
- **Quantity Formula (Row 2)**: `=J2`
- **Sample Value (Row 2)**: `2`
- **Helper / Sub-header (Row 3)**: `POLE `
- **Sizing Formula / Value (Row 4)**: `3 POLE`
- **Blue Specification**: Make=`SAARK`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!BE2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$48, (ISNUMBER(SEARCH("CT COIL", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$48))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!BE7"&"), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$48))) * (ISNUMBER(SEARCH(TRIM('auto panel BOQ and Price calcul'!BE4), 'FINAL UPDATE SHEET PRICE'!$E$2:$E$48))) * (ISNUMBER(SEARCH(IF(ISNUMBER(SEARCH("STARDELTA", 'auto panel BOQ and Price calcul'!AH2)), "60", IF('"&"auto panel BOQ and Price calcul'!S2<25, "30", "60")), 'FINAL UPDATE SHEET PRICE'!$F$2:$F$48)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column BF (58): `DOOR KEY`
- **Quantity Formula (Row 2)**: `1.0`
- **Sample Value (Row 2)**: `1.0`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(BF2>=1, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!A:A, ISNUMBER(SEARCH("KEY", 'FINAL UPDATE SHEET PRICE'!B:B)), (ISNUMBER(SEARCH("LOCK", 'FINAL UPDATE SHEET PRICE'!F:F))) + (ISNUMBER(SEARCH("LOCK", 'FINAL UPDATE SHEET PRICE'!D:D)))), 1), ""&"NOT FOUND"), "NOT REQ")
```

### Column BG (59): `DOOR LOCK `
- **Quantity Formula (Row 2)**: `=IF(TRIM(U2)="HMI", 2, IF(TRIM(U2)="DLC", 2, 0))`
- **Sample Value (Row 2)**: `2`
- **Blue Specification**: Make=`20.0`, Spec=`SIZE`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF('auto panel BOQ and Price calcul'!$BG$2>=1, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A:$A, ISNUMBER(SEARCH("Lock", 'FINAL UPDATE SHEET PRICE'!$B:$B)), ISNUMBER(SEARCH("Door", 'FINAL UPDATE SHEET PRICE'!$D:$D)), ('FINAL UPDATE SHEET PRICE'!$"&"E:$E='auto panel BOQ and Price calcul'!$BG$7) + ('FINAL UPDATE SHEET PRICE'!$E:$E=TEXT('auto panel BOQ and Price calcul'!$BG$7, "0.0")) + ('FINAL UPDATE SHEET PRICE'!$E:$E=TEXT('auto panel BOQ and Price calcul'!$BG$7, "0"))), 1), "NOT FOUND"), "NOT"&" REQ")
```

### Column BH (60): `CASCATE `
- **Quantity Formula (Row 2)**: `4.0`
- **Sample Value (Row 2)**: `4.0`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```

### Column BI (61): `
Ferrule`
- **Quantity Formula (Row 2)**: `=IF(H2>7.5, J2*2, J2)`
- **Sample Value (Row 2)**: `4`
- **Blue Specification**: Make=`None`, Spec=`MAKE `, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(IFERROR(VALUE('auto panel BOQ and Price calcul'!BI2), 0)>0, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A$2:$A$551, (ISNUMBER(SEARCH("Ferrule", 'FINAL UPDATE SHEET PRICE'!$B$2:$B$551))) * (IF('FINAL UPDATE SHEET PRICE'!$C$2:$C$551="", 1, ISNUM"&"BER(SEARCH(TRIM('auto panel BOQ and Price calcul'!BI7), 'FINAL UPDATE SHEET PRICE'!$C$2:$C$551)))) * (ISNUMBER(SEARCH("PRINT", 'FINAL UPDATE SHEET PRICE'!$D$2:$D$551)))), 1), "NOT FOUND"), "NOT REQUIRED")
```

### Column BJ (62): `Z CLAMP `
- **Quantity Formula (Row 2)**: `2.0`
- **Sample Value (Row 2)**: `2.0`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
IF(BJ2>=1, IFERROR(INDEX(FILTER('FINAL UPDATE SHEET PRICE'!$A:$A, ISNUMBER(SEARCH("Z Clamp", 'FINAL UPDATE SHEET PRICE'!$B:$B))), 1), "NOT FOUND"), "NOT REQ")
```

### Column BK (63): `Panel guide sticker `
- **Quantity Formula (Row 2)**: `1.0`
- **Sample Value (Row 2)**: `1.0`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
<openpyxl.worksheet.formula.ArrayFormula object at 0x000001EA60EA27B0>
```

### Column BL (64): `LABER COST`
- **Quantity Formula (Row 2)**: `=(L2 + IF(OR(TRIM(Z2)="THREE POLE MCCB", TRIM(Z2)="FOUR POLE MCCB"), 1, 0) + IF(TRIM(AC2)="YES", 1, 0) + AJ2) * 450`
- **Sample Value (Row 2)**: `2250`
- **Helper / Sub-header (Row 3)**: `TOTAL ADD`
- **Sizing Formula / Value (Row 4)**: `5`
- **Blue Specification**: Make=`None`, Spec=`None`, BreakingCapacity=`None`, Type=`None`
- **SKU Selection Rule (Row 5)**:
```excel
Value: None
```
