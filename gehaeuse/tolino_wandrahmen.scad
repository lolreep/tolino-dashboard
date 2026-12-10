// =====================================================================
//  Tolino Shine 4 – Wandrahmen fürs Haus-Dashboard
//  Parametrisches OpenSCAD-Modell, Version 0.4
//
//  Aufbau (2 Druckteile + 1 Testteil):
//    1. RAHMEN     – Front mit Displayfenster und Tasche für das Tolino.
//                    Das Gerät wird von hinten eingelegt. Gedruckt mit der
//                    Front nach unten (keine Stützen nötig).
//    2. RUECKWAND  – wird an die Wand geschraubt. Der Rahmen wird darüber
//                    gestülpt und von unten mit 2 Schrauben fixiert.
//    3. TESTRAHMEN – nur die 1,6 mm dünne Front, um das Displayfenster in
//                    ~10 Minuten gegen das echte Gerät zu prüfen.
//
//  Kabel: USB-C sitzt (Annahme!) unten mittig. Gerader Stecker zeigt nach
//  unten, das Kabel läuft durch einen Schlitz unten aus dem Rahmen
//  (kabel_ausgang="unten") oder durch ein Loch in der Rückwand direkt in
//  die Wand / Unterputzdose (kabel_ausgang="hinten").
//
//  Ausgabe wählen:  openscad -D 'teil="rahmen"' -o rahmen.stl tolino_wandrahmen.scad
//  teil = "rahmen" | "rahmen_akzent" | "rueckwand" | "testrahmen"
//         | "standfuss" | "rueckwand_stand" | "zusammenbau" | "explosion" | "standpanel"
// =====================================================================

teil = "zusammenbau";

/* ---------- Gerät: Tolino Shine 4 ---------------------------------- */
// Offizielle Herstellerangabe: ca. 112,1 x 158,8 x 8,3 mm, 172 g
geraet_b = 112.1;   // Breite
geraet_h = 158.8;   // Höhe
geraet_t = 8.3;     // Dicke
geraet_r = 6;       // ANNAHME: Eckradius des Geräts

// Display: 6" E-Ink Carta 1200, 1072 x 1448 px @ 300 ppi
//  -> aktive Fläche 90,8 x 122,6 mm (berechnet)
display_b = 1072 / 300 * 25.4;
display_h = 1448 / 300 * 25.4;
// ANNAHME: Lage des Displays auf der Front (vor dem Druck nachmessen!)
//  Abstand aktive Fläche -> Oberkante Gerät
display_oben = 11.5;
//  seitlicher Versatz aus der Mitte (0 = zentriert)
display_x_versatz = 0;

// USB-C-Buchse unten, NICHT mittig (Testdruck 2026-12-10).
// Von vorne gesehen rechts der Mitte. Aus Messfoto: Buchse ~23 mm neben
// der Gerätemitte (= ~33 mm vom rechten Rand), Kammer hat +-6,5 mm Luft.
// Negatives x = von vorne gesehen rechts.
usb_rand_rechts = 33;   // Abstand rechter Geräterand -> Mitte USB-C (von vorne), aus Messfoto
usb_x_versatz = -(geraet_b/2 - usb_rand_rechts);

/* ---------- Rahmen ------------------------------------------------- */
spiel        = 0.6;   // Luft rund um das Gerät (pro Seite)
spiel_tiefe  = 0.6;   // Luft in der Tiefe (wird mit Schaumstoff-Pads gefüllt)
wand_seite   = 8;     // Rahmenbreite links/rechts
wand_oben    = 10;    // Rahmenbreite oben
kinn         = 30;    // Rahmenbreite unten (Platz für geraden USB-C-Stecker)
front_dicke  = 1.6;   // Materialstärke vor dem Gerät (dünn = Touch bis zum Rand)
fenster_rand = 1.5;   // Fenster ist so viel grösser als die aktive Fläche
fenster_fase = 1.2;   // 45°-Fase am Fenster (Finger erreichen den Rand besser)
aussen_r     = 7;     // Eckradius aussen
kante_fase   = 1.2;   // Fase an der vorderen Aussenkante

/* ---------- Rückwand ----------------------------------------------- */
rueck_dicke  = 4;     // Dicke der Rückwand
rueck_spiel  = 0.3;   // Luft zwischen Rückwand und Rahmen-Innenkante
pad_hoehe    = 1.0;   // 4 Noppen drücken das Gerät sanft nach vorne
schraube_d   = 4.5;   // Wandschrauben (Senkkopf, 4 mm)
schraube_kopf= 8.5;
fix_schraube = 2.6;   // Kernloch für 2 Fixierschrauben von unten (M3 selbstschneidend)
fix_schraube_frei = 3.4;

/* ---------- Zweifarbig (Bambu X2D / AMS) -------------------------- */
akzent        = true;  // farbiger Ring ums Displayfenster (eigenes STL)
akzent_breite = 2.5;   // Breite des Rings auf der Front
akzent_tiefe  = 0.6;   // = 3 Schichten à 0,2 mm (liegen beim Druck unten)

/* ---------- Standfuss ---------------------------------------------- */
stand_neigung = 15;    // Neigung nach hinten in Grad
stand_tiefe   = 100;   // Tiefe des Fusses (vorne -> hinten)
stand_rand    = 6;     // Überstand links/rechts
stand_boden   = 9;     // Höhe Unterkante Schlitz (Platz für Kabelkanal)
stand_halt    = 22;    // so tief steckt der Rahmen im Fuss
stand_spiel   = 0.4;   // Luft im Schlitz
fuss_pads_d   = 10;    // Vertiefungen für Silikon-Gummifüsse (0 = keine)

/* ---------- Kabel -------------------------------------------------- */
kabel_ausgang = "unten";  // "unten" oder "hinten"
kabel_d       = 4.5;      // Kabeldurchmesser + Luft
stecker_b     = 13;       // USB-C-Stecker mit Knickschutz (Breite)
stecker_t     = 7.5;      // ... (Dicke)
stecker_l     = 26;       // ... Länge inkl. Knickschutz ab Gerätekante

$fn = 64;

/* ================== abgeleitete Grössen ============================ */
tasche_b = geraet_b + 2*spiel;
tasche_h = geraet_h + 2*spiel;
tasche_t = geraet_t + spiel_tiefe + pad_hoehe;

aussen_b = tasche_b + 2*wand_seite;
aussen_h = tasche_h + wand_oben + kinn;
tiefe    = front_dicke + tasche_t + rueck_dicke;

// Koordinaten: Ursprung = Mitte unten-vorne des Rahmens, Front liegt bei z=0
// y zeigt nach oben (Wand-Ansicht), z nach hinten (Richtung Wand).
tasche_y0 = kinn;                       // Unterkante der Tasche
geraet_y0 = tasche_y0 + spiel;          // Unterkante des Geräts
fenster_b = display_b + 2*fenster_rand;
fenster_h = display_h + 2*fenster_rand;
fenster_y0 = geraet_y0 + geraet_h - display_oben - display_h - fenster_rand;

/* ================== Hilfsmodule ==================================== */
module rrect(b, h, r) {               // abgerundetes Rechteck, unten-mittig
    translate([-b/2 + r, r]) offset(r) square([b - 2*r, h - 2*r]);
}

module rbox(b, h, t, r, fase=0) {     // abgerundeter Quader mit Front-Fase
    hull() {
        translate([0, fase, 0]) linear_extrude(0.01) rrect(b - 2*fase, h - 2*fase, max(r - fase, 0.5));
        translate([0, 0, fase]) linear_extrude(t - fase) rrect(b, h, r);
    }
}

/* ================== Rahmen ========================================= */
module rahmen(nur_front=false) {
    t = nur_front ? front_dicke : tiefe;
    difference() {
        rbox(aussen_b, aussen_h, t, aussen_r, kante_fase);

        if (akzent) akzent_form();

        // Displayfenster mit Fase zur Front hin
        fenster_form();

        if (!nur_front) {
            // Tasche fürs Gerät
            translate([0, tasche_y0, front_dicke])
                linear_extrude(tasche_t + rueck_dicke + 1)
                    rrect(tasche_b, tasche_h, geraet_r + spiel);

            // Aussparung für die Rückwand (umlaufend etwas grösser als die Tasche)
            translate([0, rueck_y0(), front_dicke + tasche_t])
                linear_extrude(rueck_dicke + 1)
                    rrect(rueck_b() + 2*rueck_spiel, rueck_h() + 2*rueck_spiel, 3);

            // Steckerkammer unterhalb des Geräts (nach hinten offen)
            translate([usb_x_versatz - stecker_b/2, tasche_y0 - stecker_l, front_dicke + tasche_t/2 - stecker_t/2 - pad_hoehe/2])
                cube([stecker_b, stecker_l + 1, tiefe]);

            // Kabelschlitz nach unten
            if (kabel_ausgang == "unten")
                translate([usb_x_versatz - kabel_d/2, -1, front_dicke + tasche_t/2 - kabel_d/2 - pad_hoehe/2])
                    cube([kabel_d, tasche_y0 + 1, tiefe]);

            // 2 Fixierschrauben von unten (Durchgang)
            for (sx = [-1, 1])
                translate([sx * fix_x(), -1, fix_z()])
                    rotate([-90, 0, 0]) cylinder(d = fix_schraube_frei, h = rueck_y0() + 2);
        }
    }
}

module fenster_form() {
    translate([display_x_versatz, fenster_y0, -0.01])
        hull() {
            translate([0, -fenster_fase, 0]) linear_extrude(0.01)
                rrect(fenster_b + 2*fenster_fase, fenster_h + 2*fenster_fase, 1.5 + fenster_fase);
            translate([0, 0, fenster_fase]) linear_extrude(front_dicke + 1)
                rrect(fenster_b, fenster_h, 1.5);
        }
}

/* ================== Akzentring (2. Farbe) ========================== */
module akzent_form() {
    translate([display_x_versatz, fenster_y0, -0.01])
        linear_extrude(akzent_tiefe + 0.01)
            difference() {
                translate([0, -fenster_fase - akzent_breite])
                    rrect(fenster_b + 2*(fenster_fase + akzent_breite), fenster_h + 2*(fenster_fase + akzent_breite), 1.5 + fenster_fase + akzent_breite);
                // innen etwas in die Fase hinein, damit keine Kanten zusammenfallen
                translate([0, -(fenster_fase - akzent_tiefe - 0.2)])
                    rrect(fenster_b + 2*(fenster_fase - akzent_tiefe - 0.2), fenster_h + 2*(fenster_fase - akzent_tiefe - 0.2), 1.5);
            }
}
module akzent_teil() {   // nur der Ring, exakt dort wo er im Rahmen fehlt
    difference() {
        intersection() { akzent_form(); translate([-500, -500, 0]) cube([1000, 1000, akzent_tiefe]); }
        fenster_form();
    }
}

/* ================== Rückwand ======================================= */
function rueck_b()  = tasche_b + wand_seite;           // ragt seitlich unter den Rahmen
function rueck_h()  = aussen_h - 2*3.5;
function rueck_y0() = 3.5;
function fix_x()    = tasche_b/2 - 8;
function fix_z()    = front_dicke + tasche_t + rueck_dicke/2;

module rueckwand(wand = true) {
    // Lage wie im Zusammenbau (Ursprung wie Rahmen)
    difference() {
        union() {
            translate([0, rueck_y0(), front_dicke + tasche_t])
                linear_extrude(rueck_dicke) rrect(rueck_b(), rueck_h(), 3);
            // Noppen, die das Gerät nach vorne drücken
            for (px = [-1, 1], py = [0.2, 0.8])
                translate([px * tasche_b * 0.3, geraet_y0 + geraet_h * py, front_dicke + tasche_t - pad_hoehe])
                    cylinder(d = 10, h = pad_hoehe + 0.01);
        }
        // Wandschrauben (Senkkopf von vorne)
        if (wand) for (py = [0.3, 0.8])
            translate([0, geraet_y0 + geraet_h * py, front_dicke + tasche_t - 0.01]) {
                cylinder(d = schraube_d, h = rueck_dicke + 1);
                cylinder(d1 = schraube_kopf, d2 = schraube_d, h = (schraube_kopf - schraube_d) / 2);
            }
        // Kernlöcher für die Fixierschrauben von unten
        for (sx = [-1, 1])
            translate([sx * fix_x(), rueck_y0() - 1, fix_z()])
                rotate([-90, 0, 0]) cylinder(d = fix_schraube, h = 14);
        // Steckerkammer frei lassen
        translate([usb_x_versatz - stecker_b/2 - 1, tasche_y0 - stecker_l - 1, front_dicke + tasche_t - 1])
            cube([stecker_b + 2, stecker_l + 2, rueck_dicke + 2]);
        // Kabel nach hinten in die Wand
        if (wand && kabel_ausgang == "hinten")
            translate([usb_x_versatz, tasche_y0 - stecker_l + 6, front_dicke + tasche_t - 1])
                cylinder(d = 10, h = rueck_dicke + 2);
        // Lüftungs-/Spar-Schlitze (spart Material, Gerät bleibt kühl)
        for (i = [0:3])
            translate([0, geraet_y0 + 38 + i * 25, front_dicke + tasche_t - 1])
                linear_extrude(rueck_dicke + 2) rrect(tasche_b * 0.6, 6, 2.5);
    }
}

/* ================== Standfuss ====================================== */
// Koordinaten: x = Breite, y = vorne(0) -> hinten, z = oben. Rahmen steht im
// Schlitz, nach hinten geneigt. Schlitz-Vorderkante unten bei y = schlitz_y.
schlitz_y = 22;
function stand_b() = aussen_b + 2*stand_rand + 2*stand_spiel;

module schlitz_form(extra = 0) {   // Platzhalter für den Rahmen im Fuss
    translate([0, schlitz_y, stand_boden])
        rotate([-stand_neigung, 0, 0])
            translate([-(aussen_b + 2*stand_spiel)/2, -extra, 0])
                cube([aussen_b + 2*stand_spiel, tiefe + 2*stand_spiel + 2*extra, 300]);
}

module rahmen_im_stand() {          // Rahmen (Wand-Koordinaten) in Stand-Lage bringen
    translate([0, schlitz_y + stand_spiel, stand_boden])
        rotate([-stand_neigung, 0, 0]) rotate([90, 0, 0]) mirror([0, 0, 1]) children();
}

module standfuss() {
    hoehe_hinten = stand_boden + stand_halt * cos(stand_neigung) + 2;
    difference() {
        // Profil (Seitenansicht) quer extrudiert, mit runden Kanten
        rotate([90, 0, 90]) translate([0, 0, -stand_b()/2])
            linear_extrude(stand_b())
                offset(r = 3) offset(delta = -3)
                    polygon([
                        [0, 0], [stand_tiefe, 0], [stand_tiefe, 7],
                        [schlitz_y + 40, hoehe_hinten],
                        [schlitz_y - 6, stand_boden + stand_halt * 0.75],
                        [0, 12]
                    ]);
        // Schlitz für den Rahmen
        schlitz_form();
        // Kabelkanal: unten offen, vom Schlitz bis hinten raus
        translate([usb_x_versatz - 4, schlitz_y + 2, -1])
            cube([8, stand_tiefe, stand_boden + 1.5]);
        // Platz für die 2 Fixierschraubenköpfe unter dem Rahmen
        for (sx = [-1, 1])
            translate([sx * fix_x(), schlitz_y, stand_boden])
                rotate([-stand_neigung, 0, 0]) translate([0, fix_z(), -4]) cylinder(d = 7, h = 5);
        // Vertiefungen für Gummifüsse
        if (fuss_pads_d > 0)
            for (px = [-1, 1], py = [10, stand_tiefe - 10])
                translate([px * (stand_b()/2 - 10), py, -0.01]) cylinder(d = fuss_pads_d + 0.4, h = 1.2);
    }
}

/* ================== Gerät (nur zur Vorschau) ======================= */
module geraet() {
    color("#2b2f36") translate([0, geraet_y0, front_dicke])
        linear_extrude(geraet_t) rrect(geraet_b, geraet_h, geraet_r);
    color("#d8d6cc") translate([display_x_versatz, geraet_y0 + geraet_h - display_oben - display_h, front_dicke - 0.05])
        linear_extrude(0.1) rrect(display_b, display_h, 0.5);
}

/* ================== Ausgabe ======================================== */
module farbe_rahmen() color("#f2efe6") children();
module farbe_akzent() color("#2e3440") children();

if (teil == "rahmen")
    // Druckausrichtung: Front nach unten
    rahmen();
else if (teil == "rahmen_akzent")
    // gleiche Lage wie "rahmen": in Bambu Studio beide zusammen laden
    // ("als ein Objekt mit mehreren Teilen") und je eine Farbe zuweisen
    akzent_teil();
else if (teil == "rueckwand_stand")
    translate([0, 0, rueck_dicke + front_dicke + tasche_t]) mirror([0, 0, 1]) rueckwand(wand = false);
else if (teil == "standfuss")
    farbe_akzent() standfuss();
else if (teil == "standpanel") {
    farbe_akzent() standfuss();
    rahmen_im_stand() { farbe_rahmen() rahmen(); farbe_akzent() translate([0, 0, -0.02]) akzent_teil(); geraet(); farbe_rahmen() rueckwand(wand = false); }
}
else if (teil == "testrahmen")
    rahmen(nur_front = true);
else if (teil == "rueckwand")
    // Druckausrichtung: flach, Noppen nach oben
    translate([0, 0, rueck_dicke + front_dicke + tasche_t]) mirror([0, 0, 1]) rueckwand();
else if (teil == "explosion") rotate([90, 0, 0]) {   // Ansicht: y = oben
    color("#f2efe6") rahmen();
    farbe_akzent() translate([0, 0, -0.02]) akzent_teil();
    translate([0, 0, 30]) geraet();
    color("#c9a27a") translate([0, 0, 60]) rueckwand();
} else if (teil == "rahmen_hinten") rotate([90, 0, 0]) {
    color("#f2efe6") rahmen();
} else rotate([90, 0, 0]) {
    color("#f2efe6") rahmen();
    farbe_akzent() translate([0, 0, -0.02]) akzent_teil();
    geraet();
    color("#c9a27a") rueckwand();
}

echo(str("Aussenmass Rahmen: ", aussen_b, " x ", aussen_h, " x ", tiefe, " mm"));
echo(str("Displayfenster: ", fenster_b, " x ", fenster_h, " mm"));
