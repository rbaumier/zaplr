use zaplr_ax::label_placement::{LabelPlacer, LabelInput, LabelPosition};
use std::fs::File;
use std::io::Write;

fn main() {
    println!("🦀 Test de l'algorithme de placement de labels\n");

    // Taille de l'écran de test
    let screen_width = 800.0;
    let screen_height = 600.0;

    let mut placer = LabelPlacer::new(screen_width, screen_height);

    // Test : icônes plus petites pour mieux voir les labels
    let icon_w = 32.0;
    let icon_h = 32.0;
    let label_h = 21.0;

    // Calculer la largeur du label en fonction du texte
    // Approximation : ~7px par caractère + 12px de padding
    let calc_label_width = |text: &str| -> f64 {
        (text.len() as f64 * 7.0) + 12.0
    };

    let labels_data = vec![
        // Rangée du haut (y=300, icônes plus petites et espacées)
        ("Document Settings", 350.0, 300.0),   // 18 chars → 138px
        ("Edit Preferences", 386.0, 300.0),    // 16 chars → 124px (350 + 32 + 4)
        ("View Options Panel", 422.0, 300.0),  // 18 chars → 138px
        ("Help Documentation", 458.0, 300.0),  // 18 chars → 138px
        // Rangée du bas (y = 332, collée à la rangée du haut: 300 + 32)
        ("System Preferences", 350.0, 332.0),  // 18 chars → 138px
        ("Advanced Settings", 386.0, 332.0),   // 17 chars → 131px
        ("Network Configuration", 422.0, 332.0), // 21 chars → 159px
        ("Security Options", 458.0, 332.0),    // 16 chars → 124px
    ];

    let test_icons: Vec<(&str, f64, f64, f64, f64, f64, f64)> = labels_data
        .iter()
        .map(|(text, x, y)| {
            let label_w = calc_label_width(text);
            (*text, *x, *y, icon_w, icon_h, label_w, label_h)
        })
        .collect();

    println!("📍 Ajout de {} icônes:", test_icons.len());
    for (text, anchor_x, anchor_y, icon_w, icon_h, label_w, label_h) in &test_icons {
        println!("  - '{}' à ({:.1}, {:.1})", text, anchor_x, anchor_y);
        placer.add_label(LabelInput {
            anchor_x: *anchor_x,
            anchor_y: *anchor_y,
            icon_width: *icon_w,
            icon_height: *icon_h,
            label_width: *label_w,
            label_height: *label_h,
            text: text.to_string(),
        });
    }

    println!("\n🧮 Calcul des positions...\n");
    let positions = placer.compute_positions();

    println!("✅ Résultats du placement:");
    for (i, pos) in positions.iter().enumerate() {
        let (text, icon_x, icon_y, _, _, _, _) = test_icons[i];
        println!("  Label #{}: '{}' → ({:.1}, {:.1})", i, text, pos.x, pos.y);
        println!("    Distance de l'icône: {:.1}px",
            ((pos.x - icon_x).powi(2) + (pos.y - icon_y).powi(2)).sqrt());
    }

    // Génération du HTML
    generate_html(&test_icons, &positions, screen_width, screen_height);

    println!("\n✅ HTML généré: /tmp/label-test-results.html");
    println!("📋 Logs détaillés: /tmp/zaplr-label-placement.log");
    println!("💡 Pour visualiser: open /tmp/label-test-results.html");
}

fn generate_html(
    icons: &[(&str, f64, f64, f64, f64, f64, f64)],
    positions: &[LabelPosition],
    screen_width: f64,
    screen_height: f64,
) {
    let mut html = String::from(r#"<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>Label Test</title>
    <style>
        body {
            background: #1e1e1e;
            margin: 20px;
            display: flex;
            justify-content: center;
            align-items: center;
            min-height: 100vh;
        }
        .container {
            position: relative;
            width: "#);
    html.push_str(&format!("{}px", screen_width as i32));
    html.push_str(r#";
            height: "#);
    html.push_str(&format!("{}px", screen_height as i32));
    html.push_str(r#";
            background: #2d2d2d;
            border: 2px solid #4a90e2;
        }
        .icon {
            position: absolute;
            background: #e74c3c;
            border: 2px solid #fff;
            box-sizing: border-box;
        }
        .label {
            position: absolute;
            background: rgba(255, 193, 7, 0.8);
            color: #000;
            padding: 2px 6px;
            border-radius: 4px;
            font-size: 12px;
            font-weight: bold;
            border: 1px solid rgba(255, 152, 0, 0.8);
            box-sizing: border-box;
            white-space: nowrap;
        }
        svg {
            position: absolute;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            pointer-events: none;
            z-index: 10;
        }
        .arrow {
            stroke: rgba(74, 144, 226, 1.0);
            stroke-width: 2px;
            fill: none;
            marker-end: url(#arrowhead);
        }
        .label.overlap {
            border: 3px solid red !important;
            box-shadow: 0 0 10px red;
        }
    </style>
</head>
<body>
    <div class="container" id="canvas">
        <svg>
            <defs>
                <marker id="arrowhead" markerWidth="10" markerHeight="7" refX="9" refY="3.5" orient="auto">
                    <polygon points="0 0, 10 3.5, 0 7" fill="rgba(74, 144, 226, 1.0)" />
                </marker>
            </defs>
"#);

    // Ajouter les flèches reliant labels aux icônes (sauf si position par défaut)
    for ((text, anchor_x, anchor_y, icon_w, icon_h, label_w, label_h), pos) in
        icons.iter().zip(positions.iter())
    {
        // Ne créer la flèche que si le label n'est pas à sa position par défaut (centrée)
        if !pos.is_default_position {
            // Centre de l'icône (coordonnées web)
            let icon_center_x = *anchor_x;
            let icon_center_y = screen_height - anchor_y;

            // Centre du label (coordonnées web)
            let label_center_x = pos.x + label_w / 2.0;
            let label_center_y = screen_height - (pos.y + label_h / 2.0);

            html.push_str(&format!(
                r#"            <line class="arrow" x1="{:.1}" y1="{:.1}" x2="{:.1}" y2="{:.1}" />
"#,
                label_center_x, label_center_y, icon_center_x, icon_center_y
            ));
        }
    }

    html.push_str(r#"        </svg>
"#);

    // Ajouter les icônes et labels
    for (i, ((text, anchor_x, anchor_y, icon_w, icon_h, label_w, label_h), pos)) in
        icons.iter().zip(positions.iter()).enumerate()
    {
        let icon_x = anchor_x - icon_w / 2.0;
        let icon_y = screen_height - (anchor_y + icon_h / 2.0); // Convert to web coordinates
        let label_y = screen_height - (pos.y + label_h); // Convert to web coordinates

        html.push_str(&format!(
            r#"        <!-- Icon #{}: {} -->
        <div class="icon" style="left: {:.1}px; top: {:.1}px; width: {:.0}px; height: {:.0}px;">
            #{}
        </div>
        <div class="label" data-label-id="{}" style="left: {:.1}px; top: {:.1}px; width: {:.0}px; height: {:.0}px;">
            {}
        </div>

"#,
            i, text, icon_x, icon_y, icon_w, icon_h,
            i,
            i, pos.x, label_y, label_w, label_h,
            text
        ));
    }

    html.push_str(r#"    </div>
    <script>
        // Détection automatique des chevauchements
        const labels = document.querySelectorAll('.label');
        labels.forEach((label, i) => {
            const rect1 = label.getBoundingClientRect();
            labels.forEach((other, j) => {
                if (i < j) {
                    const rect2 = other.getBoundingClientRect();
                    if (!(rect1.right < rect2.left ||
                          rect1.left > rect2.right ||
                          rect1.bottom < rect2.top ||
                          rect1.top > rect2.bottom)) {
                        label.classList.add('overlap');
                        other.classList.add('overlap');
                    }
                }
            });
        });
    </script>
</body>
</html>
"#);

    let mut file = File::create("/tmp/label-test-results.html")
        .expect("Unable to create HTML file");
    file.write_all(html.as_bytes())
        .expect("Unable to write HTML file");
}
