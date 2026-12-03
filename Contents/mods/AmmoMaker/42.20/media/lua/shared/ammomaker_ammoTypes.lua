

--TEBFP - last checked 2026-04-06
--TAF - last checked 2026-04-06
--TIHFPA3R - last checked 2026-04-06
--TNFPB42 - last checked 2026-04-06

ammoMakerAmmoTypes = {

    --46x30             4.6x30mm - 2001
    --545x39            5.45x39mm - 1974
    ["Base.545x39Bullets"] = {
        modIds                  = {"TEBFP",},
        ammoTypes               = {"545x39",},
    },
    --545x39AP          5.45x39mm AP armour piercing - 1974
    --545x39TR          5.45x39mm TR tracer - 1974
    --223Rem            .223 Remington (aka. 5.7x45mm) - 1957
    --556x45NATO        5.56x45mm NATO (aka. 5.56 NATO) - 1980
    ["Base.556Bullets"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"556x45NATO",},
    },
    --556x45AP          5.56x45mm NATO AP armour piercing - 1980
    --556x45HP          5.56x45mm NATO HP hollow point - 1980
    --556x45OP          5.56x45mm NATO OP over pressured - 1980
    --556x45SS          5.56x45mm NATO SS sub sonic - 1980
    --556x45TR          5.56x45mm NATO TR tracer - 1980
    --57x28             5.7x28mm (aka. FN 5.7x28mm NATO) - 1990
    --22LR              .22 long rifle (aka. 5.7x15mmR) - 1887
    --22LRAP            .22 long rifle AP armour piercing - 1887
    --22LRTR            .22 long rifle TR tracer - 1887
    --58x42             5.8x42mm (aka. DBP87) - 1987
    --25ACP             .25 ACP (aka. 6.35x16mmSR or .25 Auto) - 1905
    --65x50SRAris       6.5x50mmSR Arisaka (aka. 6.5x51 R) - 1897
    --65x52Carc         6.5x52mm Carcano round - 1891
    --3030Win           .30-30 Winchester (aka. 7.8x51mmR or .30 WCF) - 1895
    ["Base.3030Bullets"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"3030Win"},
    },
    --30Carbine         .30 Carbine (aka. 7.62x33mm) - 1942
    ["Base.Bullets30Cal"] = {
        modIds                  = {"TNFPB42", "TAF",},
        ammoTypes               = {"30Carbine", "30Carbine",},
    },
    --762x38RNag        7.62x38mmR (aka. 7.62mm Nagant) - 1895
    --762x51NATO        7.62x51mm NATO (aka. 7.62 NATO) - 1954
    ["Base.308Bullets"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"762x51NATO",},
    },
    --75x54             7.5x54mm (aka. 7.5 French or 7.5 MAS) - 1924
    ["Base.75x54_French_Bullets"] = {
        modIds                  = {"TIHFPA3R",},
        ammoTypes               = {"75x54",},
    },
    --3006Spring        .30-06 Springfield (aka. 7.62x63mm) - 1906
    ["Base.Bullets3006"] = {
        modIds                  = {"TAF",},
        ammoTypes               = {"3006Spring",},
    },
    --3006SpringAP      .30-06 Springfield AP armour piercing - 1906
    --3006SpringTR      .30-06 Springfield TR tracer - 1906
    --308Win            .308 Winchester (aka. 7.82x51mm) - 1952
    --308WinAP          .308 Winchester AP armour piercing - 1952
    --308WinTR          .308 Winchester TR tracer - 1952
    --762x25Tok         7.62x25mm Tokarev - 1930
    --765x21Para        7.65x21mm Parabellum (aka. .30 Luger) - 1898
    --762x39            7.62x39mm (aka. 7.62 Soviet or .30 Russian Short) - 1945
    ["Base.762Bullets"] = { 
        modIds                  = {"TEBFP",}, 
        ammoTypes               = {"762x39",},
    },
    --762x39AP          7.62x39mm AP armour piercing - 1945
    --762x39TR          7.62x39mm TR tracer - 1945
    --303British        .303 British (aka. 7.7x56mmR) - 1889
    --303BritishAP      .303 British AP armour piercing - 1889
    --303BritishTR      .303 British TR tracer - 1889
    --762x54R           7.62x54mmR - 1891
    ["Base.762x54Bullets"] = { 
        modIds                  = {"TEBFP",}, 
        ammoTypes               = {"762x54R",},
    }, 
    --762x54RAP         7.62x54mmR AP armour piercing - 1891
    --762x54RTR         7.62x54mmR TR tracer - 1891
    --32ACP             .32 ACP (aka. 7.65x17mmSR or .32 Auto) - 1899
    ["Base.Bullets32"] = {
        modIds                  = {"TEBFP", "TIHFPA3R",},
        ammoTypes               = {"32ACP", "32ACP",},
    },
    --32ACPAP           .32 ACP AP armour piercing - 1899
    --32ACPTR           .32 ACP TR tracer - 1899
    --792x33Kurz        7.92x33mm Kurz (aka. 7.9mm Kurz or 8x33 Polte) - 1942
    --792x57Maus        7.92x57mm Mauser (aka. 8mm Mauser or 8x57mm) - 1905
    --792x57MausAP      7.92x57mm Mauser AP armour piercing - 1905
    --792x57MausTR      7.92x57mm Mauser TR tracer - 1905
    --8x50RLeb          8x50mmR Lebel (aka. 8mm Lebel) - 1886
    ["Base.8mmLEBEL_Bullets"] = {
        modIds                  = {"TIHFPA3R",},
        ammoTypes               = {"8x50RLeb",},
    },
    --8x27RLeb          8x27mmR Lebel (aka. 8mm French Ordnance) - 1892
    ["Base.Bullets8mmFO"] = {
        modIds                  = {"TIHFPA3R",},
        ammoTypes               = {"8x27RLeb",},
    },
    --86x43BLK          8.6mm Blackout (aka. 8.6x43mm or 8.6 BLK) - 2022
    --338Lapua          .338 Lapua Magnum (aka. 8.6x70mm or 8.58x70mm) - 1989
    --380ACP            .380 ACP (aka. 9x17mm or .380 Auto) - 1908
    --9x25Maus          9x25mm Mauser (aka. 9mm Mauser Export) - 1904
    --9x19Para          9mm Luger (aka. 9x19mm Parabellum) - 1901
    ["Base.Bullets9mm"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"9x19Para",},
    },
    --9x19ParaAP        9mm Luger AP armour piercing - 1901
    --9x19ParaTR        9mm Luger TR tracer - 1901
    --38SP              .38 Special (aka. 9x29mmR or .38 Spl or .38 Spc) - 1898
    ["Base.Bullets38"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"38SP",},
    },
    --38SPAP            .38 Special AP armour piercing - 1898
    --38SPTR            .38 Special TR tracer - 1898
    --357Mag            .357 Magnum (aka. 9x33mmR) - 1934
    ["Base.Bullets357"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"357Mag"},
    },
    --357MagAP          .357 Magnum AP armour piercing - 1934
    --357MagTR          .357 Magnum TR tracer - 1934
    --9x39              9x39mm round - 1980
    ["Base.9x39mmBullets"] = {
        modIds                  = {"TEBFP",},
        ammoTypes               = {"9x39",},
    },
    --9x39AP            9x39mm round AP armour piercing - 1980
    --9x39TR            9x39mm round TR tracer - 1980
    --9x18Mak           9x18mm Makarov (aka. 9x18mm PM) - 1946
    ["Base.Bullets9x18mm"] = { 
        modIds                  = {"TEBFP",}, 
        ammoTypes               = {"9x18Mak",},
    },
    --410Buck00         .410 bore 00 buckshot - 10.4mm - 1874
    --10x25Auto         10mm Auto (aka. 10x25mm) - 1983
    --40SW              .40 S&W (aka. 10.2x22mm) - 1990
    --4440WCF           .44-40 Winchester (aka. 10.8x33mmR or .44 WCF) - 1873
    --44Mag             .44 Magnum (aka. 10.9x33mmR) - 1950
    ["Base.Bullets44"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"44Mag",},
    },
    --44MagAP           .44 Magnum AP armour piercing - 1950
    --44MagTR           .44 Magnum TR tracer - 1950
    --45ACP             .45 ACP (aka. 11.43x23mm or .45 Auto) - 1904
    ["Base.Bullets45"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"45ACP",},
    },
    --45ACPAP           .45 ACP AP armour piercing - 1904
    --45ACPTR           .45 ACP TR tracer - 1904
    --45LC              .45 Colt (aka. 11.43x33mmR or .45 Long Colt) - 1872
    --4570Gov           .45-70 Government (aka. 11.6x53mmR) - 1872
    --50AE              .50 Action Express (aka. 12.7x33mmRB or .50 AE) - 1988
    --500SWMag          .500 S&W Magnum (aka. 12.7x41mmSR) - 2003
    --500SWMagAP        .500 S&W Magnum AP armour piercing - 2003
    --500SWMagTR        .500 S&W Magnum TR tracer - 2003
    --50BMG             .50 BMG (aka. 12.7x99mm NATO or .50 Browning) - 1921
    --50BMGAP           .50 BMG AP armour piercing - 1921
    --50BMGTR           .50 BMG TR tracer - 1921
    --127x108AP         12.7x108mm AP armour piercing (aka. B-32) - 1935
    --127x55            12.7x55mm (aka. STs-130 or PS-12) - 2002
    --20Buck00          20 bore 00 buckshot (aka. 20-gauge) - 15.6mm - 1870
    --12Buck00          12 bore 00 buckshot (aka. 12-gauge) - 18.5mm - 1860
    ["Base.ShotgunShells"] = {
        modIds                  = {"Base",},
        ammoTypes               = {"12Buck00",},
    },
    --12Dragon          12 bore dragon breath (aka. 12-gauge) - 18.5mm - 1860
    --12Slug            12 bore slug (aka. 12-gauge) - 18.5mm - 1860
    --10Buck00          10 bore 00 buckshot (aka. 10-gauge) - 19.7mm - 1830
    --4Buck00           4 bore 00 buckshot (aka. 4-gauge) - 26.7mm - 1975
    --40mmHE            40mm HE high explosive grenade - 1961
    --40mmINC           40mm INC incendiary grenade - 1961
    --40mmMPB           40mm MPB multi projectile 00 buckshot - 1961
    --PG7V              PG-7V high explosive anti tank grenade - 1961

};