#!/bin/bash

echo "🧪 Test Cache AXUIElement - Changement de Fenêtre (Même App)"
echo "============================================================="
echo ""

# Clear log
rm -f /tmp/zaplr-debug.log
echo "✅ Log nettoyé"
echo ""

# First trigger on Finder window 1
echo "1️⃣ Activation Finder + Premier déclenchement..."
osascript <<EOF
tell application "Finder"
    activate
    open home
end tell
delay 1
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

# Open new Finder window
echo "3️⃣ Ouverture NOUVELLE fenêtre Finder (même PID)..."
osascript <<EOF
tell application "Finder"
    activate
    open computer
end tell
delay 1
EOF

# Second trigger - same PID, different window = AXUIElement cache should be used
echo "4️⃣ Deuxième déclenchement sur NOUVELLE fenêtre (💾 cache AXUIElement attendu)..."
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
    echo "🔍 Cache AXUIElement Status (💾 attendu au 2ème déclenchement):"
    grep -E "(🆕 AXUIElement created|💾 AXUIElement cache hit)" /tmp/zaplr-debug.log
    echo ""

    echo "⏱️  Temps 5d_ax_window_fetch (devrait être similaire grâce au cache):"
    grep "5d_ax_window_fetch" /tmp/zaplr-debug.log
    echo ""

    echo "📈 Cache UI Elements (devrait être cleared puis hit):"
    grep -E "(🗑️ Cache cleared|♻️ Cache preserved)" /tmp/zaplr-debug.log
else
    echo "❌ Aucun log trouvé"
fi
