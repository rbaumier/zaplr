#!/bin/bash

echo "🧪 Test Cache AXUIElement - Fenêtres Différentes"
echo "================================================"
echo ""

# Clear log
rm -f /tmp/zaplr-debug.log
echo "✅ Log nettoyé"
echo ""

# Open two Finder windows
echo "📂 Ouverture de 2 fenêtres Finder..."
osascript <<EOF
tell application "Finder"
    activate
    open home
    delay 0.5
    open computer
    delay 0.5
end tell
EOF

# First trigger on first window
echo "1️⃣ Premier déclenchement (création AXUIElement pour Finder)..."
osascript <<EOF
tell application "System Events"
    key code 3 using {command down, option down, control down, shift down}
end tell
delay 2
EOF

# Close overlay
echo "2️⃣ Fermeture overlay..."
osascript <<EOF
tell application "System Events"
    key code 53
end tell
delay 0.3
EOF

# Switch to other Finder window (Cmd+Tab or click)
echo "3️⃣ Changement vers autre fenêtre Finder..."
osascript <<EOF
tell application "Finder"
    activate
end tell
tell application "System Events"
    keystroke "\`" using {command down}
end tell
delay 0.5
EOF

# Second trigger - same PID but different window (should use AXUIElement cache)
echo "4️⃣ Deuxième déclenchement sur AUTRE fenêtre (cache AXUIElement attendu)..."
osascript <<EOF
tell application "System Events"
    key code 3 using {command down, option down, control down, shift down}
end tell
delay 2
EOF

# Close overlay
echo "5️⃣ Fermeture finale..."
osascript <<EOF
tell application "System Events"
    key code 53
end tell
EOF

echo ""
echo "📊 RÉSULTATS DU TEST"
echo "===================="
echo ""

if [ -f /tmp/zaplr-debug.log ]; then
    echo "🔍 Cache AXUIElement Status:"
    grep -E "(🆕 AXUIElement created|💾 AXUIElement cache hit)" /tmp/zaplr-debug.log
    echo ""

    echo "⏱️  Temps 5d_ax_window_fetch (devrait diminuer):"
    grep "5d_ax_window_fetch" /tmp/zaplr-debug.log
    echo ""

    echo "📈 Comparaison des 2 extractions:"
    grep -B 1 "5_extraction_async" /tmp/zaplr-debug.log | grep "⏱️"
else
    echo "❌ Aucun log trouvé"
fi
