#!/bin/bash

echo "🧪 Test de Performance - Cache AXUIElement"
echo "==========================================="
echo ""
echo "Instructions:"
echo "1. Déclenche le hotkey (Cmd+Alt+Ctrl+Shift+F) sur Finder"
echo "2. Attends 2 secondes"
echo "3. Ferme l'overlay (ESC)"
echo "4. Redéclenche le hotkey sur Finder (dans les 30s)"
echo "5. Ce script affichera les résultats"
echo ""
echo "Appuie sur ENTER pour démarrer le monitoring..."
read

# Clear log
rm -f /tmp/zaplr-debug.log

echo "✅ Log nettoyé. Déclenche maintenant le hotkey 2 fois sur la même app..."
echo ""

# Wait for user to trigger twice
sleep 15

if [ -f /tmp/zaplr-debug.log ]; then
    echo "📊 RÉSULTATS DU TEST"
    echo "===================="
    echo ""

    echo "🔍 Cache Status:"
    grep -E "(🆕 AXUIElement created|💾 AXUIElement cache hit)" /tmp/zaplr-debug.log
    echo ""

    echo "⏱️  Performance 5d_ax_window_fetch:"
    grep "5d_ax_window_fetch" /tmp/zaplr-debug.log
    echo ""

    echo "📈 Performance Reports:"
    grep -A 20 "PERFORMANCE REPORT" /tmp/zaplr-debug.log | tail -45
else
    echo "❌ Aucun log trouvé. L'app n'a pas été déclenchée."
fi
