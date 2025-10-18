#!/bin/bash

echo "🧪 Test Automatique - Cache AXUIElement"
echo "========================================"
echo ""

# Clear log
rm -f /tmp/zaplr-debug.log
echo "✅ Log nettoyé"
echo ""

# Activate Finder
echo "1️⃣ Activation du Finder..."
osascript <<EOF
tell application "Finder"
    activate
end tell
delay 0.5
EOF

# First trigger - should create AXUIElement
echo "2️⃣ Premier déclenchement (création AXUIElement)..."
osascript <<EOF
tell application "System Events"
    key code 3 using {command down, option down, control down, shift down}
end tell
delay 2
EOF

# Close overlay with ESC
echo "3️⃣ Fermeture de l'overlay..."
osascript <<EOF
tell application "System Events"
    key code 53
end tell
delay 0.5
EOF

# Second trigger - should use cache
echo "4️⃣ Deuxième déclenchement (cache hit attendu)..."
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
    echo "🔍 Cache Status:"
    grep -E "(🆕 AXUIElement created|💾 AXUIElement cache hit)" /tmp/zaplr-debug.log
    echo ""

    echo "⏱️  Performance 5d_ax_window_fetch:"
    grep "5d_ax_window_fetch" /tmp/zaplr-debug.log
    echo ""

    echo "📈 Performance Reports:"
    grep -A 20 "PERFORMANCE REPORT" /tmp/zaplr-debug.log | tail -45
else
    echo "❌ Aucun log trouvé"
fi
