import Foundation

extension L10n {
    static let colorStrings: [String: [String]] = [
        // Profile controls. ICC files and their stored curve names are language independent.
        "描述文件": [
            "Profile", "描述檔", "プロファイル", "프로파일",
            "Profil", "Perfil", "Profil", "Perfil", "Profilo"
        ],
        "映桥自定": [
            "FrameBridge Custom", "映橋自訂", "FrameBridge カスタム", "FrameBridge 사용자화",
            "FrameBridge personnalisé",
            "FrameBridge a medida",
            "FrameBridge (eigen)",
            "FrameBridge personalizado",
            "FrameBridge su misura"
        ],
        "映桥 · FrameBridge": [
            "FrameBridge", "映橋 · FrameBridge", "FrameBridge", "FrameBridge",
            "FrameBridge", "FrameBridge", "FrameBridge", "FrameBridge", "FrameBridge"
        ],
        "映桥 · FrameBridge（系统默认）": [
            "FrameBridge (System Default)", "映橋 · FrameBridge（系統預設）", "FrameBridge（システムのデフォルト）", "FrameBridge(시스템 기본값)",
            "FrameBridge (par défaut du système)",
            "FrameBridge (por omisión del sistema)",
            "FrameBridge (Systemstandard)",
            "FrameBridge (padrão do sistema)",
            "FrameBridge (predefinito di sistema)"
        ],
        "系统默认": [
            "Default", "系統預設", "デフォルト", "기본값",
            "Par défaut", "Por omisión", "Standard", "Padrão", "Predefinito"
        ],
        "系统 ICC": [
            "System ICC", "系統 ICC", "システム ICC", "시스템 ICC",
            "ICC système", "ICC del sistema", "System-ICC", "ICC do sistema", "ICC di sistema"
        ],
        "色彩空间": [
            "Color Space", "色彩空間", "色空間", "색상 공간",
            "Espace couleur", "Espacio de color", "Farbraum", "Espaço de cor", "Spazio colore"
        ],
        "由 ICC 定义": [
            "Defined by ICC", "由 ICC 定義", "ICC で定義", "ICC에서 정의",
            "Défini par le profil ICC", "Según el perfil ICC", "Laut ICC-Profil", "Segundo o perfil ICC", "Da profilo ICC"
        ],
        "Gamma": [
            "Gamma", "Gamma", "ガンマ", "감마",
            "Gamma", "Gamma", "Gamma", "Gama", "Gamma"
        ],
        "匹配色彩空间 · %@": [
            "Match Color Space · %@", "符合色彩空間 · %@", "色空間に合わせる · %@", "색상 공간에 맞추기 · %@",
            "Selon l’espace couleur · %@",
            "Según el espacio de color · %@",
            "Wie im Farbraum · %@",
            "Conforme o espaço de cor · %@",
            "Come nello spazio colore · %@"
        ],
        "sRGB 分段": [
            "sRGB (piecewise)", "sRGB 分段", "sRGB（区分関数）", "sRGB(구간별)",
            "sRGB (par morceaux)", "sRGB (por tramos)", "sRGB (stückweise)", "sRGB (por partes)", "sRGB (a tratti)"
        ],
        "BT.709 分段": [
            "BT.709 (piecewise)", "BT.709 分段", "BT.709（区分関数）", "BT.709(구간별)",
            "BT.709 (par morceaux)", "BT.709 (por tramos)", "BT.709 (stückweise)", "BT.709 (por partes)", "BT.709 (a tratti)"
        ],
        "BT.2020 分段": [
            "BT.2020 (piecewise)", "BT.2020 分段", "BT.2020（区分関数）", "BT.2020(구간별)",
            "BT.2020 (par morceaux)", "BT.2020 (por tramos)", "BT.2020 (stückweise)", "BT.2020 (por partes)", "BT.2020 (a tratti)"
        ],
        "白点": [
            "White Point", "白點", "ホワイトポイント", "화이트 포인트",
            "Point blanc", "Punto blanco", "Weißpunkt", "Ponto branco", "Punto di bianco"
        ],
        "正在同步系统描述文件…": [
            "Applying the profile in macOS…", "正在同步系統描述檔…", "システムのプロファイルを同期中…", "시스템 프로파일 동기화 중…",
            "Application du profil dans macOS…",
            "Aplicando el perfil en macOS…",
            "Profil wird in macOS angewendet…",
            "Aplicando o perfil no macOS…",
            "Applicazione del profilo in macOS…"
        ],
        "系统已应用此描述文件": [
            "macOS has applied this profile.", "系統已套用此描述檔", "システムに適用されました。", "시스템에 이 프로파일이 적용되었습니다.",
            "macOS a appliqué ce profil.",
            "macOS ha aplicado este perfil.",
            "macOS hat das Profil angewendet.",
            "O macOS aplicou este perfil.",
            "macOS ha applicato questo profilo."
        ],
        "开启扩展屏后同步到系统设置": [
            "Extend to sync with System Settings.", "開啟延伸顯示器後同步至系統設定", "画面を拡張するとシステム設定と同期します。",
            "화면 확장 시 시스템 설정과 동기화됩니다.", "Étendez l’écran pour synchroniser les réglages.",
            "Amplía la pantalla para sincronizar los ajustes.", "Zum Synchronisieren die Anzeige erweitern.",
            "Estenda a tela para sincronizar os ajustes.", "Estendi lo schermo per sincronizzare le impostazioni."
        ],
        "仅转换镜像输出，来源屏幕颜色不变": [
            "Only the mirrored output is converted.", "僅轉換鏡像輸出，來源螢幕顏色不變", "ミラー出力の色のみ変換します。",
            "미러링 출력 색상만 변환됩니다.", "Seule la sortie recopiée est convertie.",
            "Solo se convierte la salida duplicada.", "Nur das Spiegelbild wird konvertiert.",
            "Apenas a saída espelhada é convertida.", "Viene convertita solo l’uscita duplicata."
        ],
        "选择色彩空间即可自定 Gamma 和白点。": [
            "Choose a color space to adjust gamma and white point.",
            "選擇色彩空間即可自訂 Gamma 和白點。",
            "色空間を選ぶとガンマとホワイトポイントを調整できます。",
            "색상 공간을 선택하면 감마와 화이트 포인트를 조절할 수 있습니다.",
            "Choisissez un espace couleur pour régler le gamma et le point blanc.",
            "Elige un espacio de color para ajustar la gamma y el punto blanco.",
            "Wähle einen Farbraum, um Gamma und Weißpunkt anzupassen.",
            "Escolha um espaço de cor para ajustar a gama e o ponto branco.",
            "Scegli uno spazio colore per regolare la gamma e il punto di bianco."
        ],
        "请将监视器设为 BT.2020 NCL · SDR。": [
            "Set the monitor to BT.2020 NCL · SDR.",
            "請將監視器設為 BT.2020 NCL · SDR。",
            "モニターを BT.2020 NCL · SDR に設定してください。",
            "모니터를 BT.2020 NCL · SDR로 설정하세요.",
            "Réglez le moniteur sur BT.2020 NCL · SDR.",
            "Configura el monitor en BT.2020 NCL · SDR.",
            "Stelle den Monitor auf BT.2020 NCL · SDR ein.",
            "Ajuste o monitor para BT.2020 NCL · SDR.",
            "Imposta il monitor su BT.2020 NCL · SDR."
        ],
        "请匹配监视器色域，视频矩阵为 BT.709。": [
            "Match the monitor’s color gamut. The video matrix is BT.709.",
            "請配合監視器的色域設定，視訊矩陣為 BT.709。",
            "モニターの色域に合わせてください。映像のマトリクスは BT.709 です。",
            "모니터의 색영역에 맞추세요. 비디오 매트릭스는 BT.709입니다.",
            "Choisissez le gamut du moniteur. La matrice vidéo est BT.709.",
            "Ajusta la gama de colores a la del monitor. La matriz de vídeo es BT.709.",
            "Gleiche den Farbumfang an den Monitor an. Die Videomatrix ist BT.709.",
            "Use a mesma gama de cores do monitor. A matriz de vídeo é BT.709.",
            "Usa la stessa gamma cromatica del monitor. La matrice video è BT.709."
        ],
        "恢复 709": [
            "Reset 709", "還原 709", "709 に戻す", "709 복원",
            "Rétablir 709", "Restaurar 709", "709 zurücksetzen", "Restaurar 709", "Ripristina 709"
        ],
        "Rec.709 · Gamma 2.4 · D65": [
            "Rec.709 · Gamma 2.4 · D65", "Rec.709 · Gamma 2.4 · D65", "Rec.709 · ガンマ 2.4 · D65", "Rec.709 · 감마 2.4 · D65",
            "Rec.709 · Gamma 2,4 · D65",
            "Rec.709 · Gamma 2,4 · D65",
            "Rec.709 · Gamma 2,4 · D65",
            "Rec.709 · Gama 2,4 · D65",
            "Rec.709 · Gamma 2,4 · D65"
        ],
        "系统设置…": [
            "Settings…", "系統設定…", "システム設定…", "시스템 설정…",
            "Réglages…", "Ajustes…", "Einstellungen…", "Ajustes…", "Impostazioni…"
        ],
        "完成": [
            "Done", "完成", "完了", "완료",
            "Terminé", "Listo", "Fertig", "OK", "Fine"
        ],

        // DisplayColor keeps the original errors so they can be translated at display time.
        "该 RGB 描述文件已不可用，请重新选择。": [
            "This RGB profile is unavailable. Choose another profile.",
            "此 RGB 描述檔已無法使用，請重新選擇。",
            "この RGB プロファイルは使用できません。別のものを選んでください。",
            "이 RGB 프로파일을 사용할 수 없습니다. 다른 프로파일을 선택하세요.",
            "Ce profil RVB n’est plus disponible. Choisissez-en un autre.",
            "El perfil RGB ya no está disponible. Elige otro.",
            "Dieses RGB-Profil ist nicht mehr verfügbar. Wähle ein anderes aus.",
            "Este perfil RGB não está mais disponível. Escolha outro.",
            "Questo profilo RGB non è più disponibile. Scegline un altro."
        ],
        "macOS 未能解析生成的色彩描述文件。": [
            "macOS couldn’t read the generated color profile.",
            "macOS 無法讀取產生的色彩描述檔。",
            "macOS が生成されたカラープロファイルを読み取れませんでした。",
            "macOS에서 생성된 색상 프로파일을 읽을 수 없습니다.",
            "macOS n’a pas pu lire le profil de couleur créé.",
            "macOS no ha podido leer el perfil de color generado.",
            "macOS konnte das erstellte Farbprofil nicht lesen.",
            "O macOS não conseguiu ler o perfil de cor gerado.",
            "macOS non ha potuto leggere il profilo colore generato."
        ],
        "映桥正在切换显示器，稍后请重试。": [
            "FrameBridge is switching displays. Try again shortly.",
            "映橋正在切換顯示器，請稍後再試。",
            "FrameBridge がディスプレイを切り替えています。しばらくしてからもう一度お試しください。",
            "FrameBridge에서 디스플레이를 전환하고 있습니다. 잠시 후 다시 시도하세요.",
            "FrameBridge change d’écran. Réessayez dans un instant.",
            "FrameBridge está cambiando de pantalla. Vuelve a intentarlo en unos instantes.",
            "FrameBridge wechselt gerade das Display. Versuche es gleich erneut.",
            "O FrameBridge está alternando entre telas. Tente novamente em instantes.",
            "FrameBridge sta cambiando schermo. Riprova tra poco."
        ],
        "无法为映桥扩展屏切换描述文件，请重试。": [
            "Couldn’t change the FrameBridge display profile. Try again.",
            "無法切換映橋延伸顯示器的描述檔，請再試一次。",
            "FrameBridge の拡張ディスプレイのプロファイルを変更できません。もう一度お試しください。",
            "FrameBridge 확장 디스플레이의 프로파일을 변경할 수 없습니다. 다시 시도하세요.",
            "Impossible de changer le profil de l’écran FrameBridge. Réessayez.",
            "No se ha podido cambiar el perfil de la pantalla de FrameBridge. Inténtalo de nuevo.",
            "Das Profil des FrameBridge-Displays konnte nicht geändert werden. Versuche es erneut.",
            "Não foi possível alterar o perfil da tela do FrameBridge. Tente novamente.",
            "Impossibile cambiare il profilo dello schermo di FrameBridge. Riprova."
        ],
        "无法读取映桥的色彩描述文件。": [
            "Couldn’t read the FrameBridge color profile.",
            "無法讀取映橋的色彩描述檔。",
            "FrameBridge のカラープロファイルを読み取れません。",
            "FrameBridge 색상 프로파일을 읽을 수 없습니다.",
            "Impossible de lire le profil de couleur de FrameBridge.",
            "No se ha podido leer el perfil de color de FrameBridge.",
            "Das FrameBridge-Farbprofil konnte nicht gelesen werden.",
            "Não foi possível ler o perfil de cor do FrameBridge.",
            "Impossibile leggere il profilo colore di FrameBridge."
        ],
        "系统尚未应用所选色彩描述文件。请重试或恢复 Rec.709。": [
            "macOS hasn’t applied the selected profile. Try again or reset to Rec.709.",
            "系統尚未套用所選的色彩描述檔。請再試一次或還原為 Rec.709。",
            "選択したカラープロファイルはまだ適用されていません。もう一度試すか、Rec.709 に戻してください。",
            "선택한 색상 프로파일이 아직 적용되지 않았습니다. 다시 시도하거나 Rec.709로 복원하세요.",
            "macOS n’a pas appliqué le profil choisi. Réessayez ou rétablissez Rec.709.",
            "macOS no ha aplicado el perfil elegido. Inténtalo de nuevo o restaura Rec.709.",
            "macOS hat das gewählte Profil nicht angewendet. Versuche es erneut oder setze das Profil auf Rec.709 zurück.",
            "O macOS não aplicou o perfil selecionado. Tente novamente ou restaure o Rec.709.",
            "macOS non ha applicato il profilo scelto. Riprova o ripristina Rec.709."
        ],
        "系统另选了描述文件，现已跟随系统。": [
            "FrameBridge is now using the profile selected by macOS.",
            "系統另選了描述檔，映橋已套用系統的選擇。",
            "システムが別のプロファイルを選んだため、FrameBridge もそれに切り替えました。",
            "시스템에서 다른 프로파일을 선택하여 FrameBridge에도 적용했습니다.",
            "FrameBridge utilise désormais le profil choisi par macOS.",
            "FrameBridge usa ahora el perfil elegido por macOS.",
            "FrameBridge verwendet jetzt das von macOS gewählte Profil.",
            "O FrameBridge agora usa o perfil escolhido pelo macOS.",
            "FrameBridge ora usa il profilo scelto da macOS."
        ],

        // Dual-display latency test
        "主屏": [
            "Main Display", "主螢幕", "メイン画面", "메인 화면",
            "Écran principal", "Pantalla principal", "Hauptdisplay", "Tela principal", "Schermo principale"
        ],
        "监视器": [
            "Monitor", "監視器", "モニター", "모니터",
            "Moniteur", "Monitor", "Monitor", "Monitor", "Monitor"
        ],
        "%@  ·  毫秒 (ms)": [
            "%@  ·  Milliseconds (ms)", "%@  ·  毫秒 (ms)", "%@  ·  ミリ秒 (ms)", "%@  ·  밀리초 (ms)",
            "%@  ·  Millisecondes (ms)",
            "%@  ·  Milisegundos (ms)",
            "%@  ·  Millisekunden (ms)",
            "%@  ·  Milissegundos (ms)",
            "%@  ·  Millisecondi (ms)"
        ],
        "同框拍照    主屏读数 − 监视器读数 ≈ 延迟 (ms)": [
            "Photograph both screens together.    Main display − monitor ≈ latency (ms)",
            "同時拍下兩個螢幕    主螢幕讀數 − 監視器讀數 ≈ 延遲 (ms)",
            "両画面を一緒に撮影　 メイン画面の値 − モニターの値 ≈ 遅延 (ms)",
            "두 화면을 한 사진에 담으세요.    메인 화면 값 − 모니터 값 ≈ 지연 시간(ms)",
            "Photographiez les deux écrans ensemble.    Écran principal − moniteur ≈ latence (ms)",
            "Fotografía ambas pantallas juntas.    Pantalla principal − monitor ≈ latencia (ms)",
            "Fotografiere beide Displays zusammen.    Hauptdisplay − Monitor ≈ Latenz (ms)",
            "Fotografe as duas telas juntas.    Tela principal − monitor ≈ latência (ms)",
            "Fotografa i due schermi insieme.    Schermo principale − monitor ≈ latenza (ms)"
        ],
        "结束测试": [
            "End Test", "結束測試", "テストを終了", "테스트 종료",
            "Terminer le test", "Finalizar prueba", "Test beenden", "Encerrar teste", "Termina test"
        ],
        "结束两块屏幕上的测试（Esc）": [
            "End the test on both displays (Esc)", "結束兩個螢幕上的測試（Esc）", "両画面のテストを終了（Esc）", "두 화면의 테스트 종료(Esc)",
            "Terminer le test sur les deux écrans (Échap)",
            "Finalizar la prueba en ambas pantallas (Esc)",
            "Test auf beiden Displays beenden (Esc)",
            "Encerrar o teste nas duas telas (Esc)",
            "Termina il test su entrambi gli schermi (Esc)"
        ],
        "请先切换到独立的映桥扩展屏，再开始延迟测试。": [
            "Switch to the independent FrameBridge extended display before starting the latency test.",
            "請先切換到獨立的映橋延伸顯示器，再開始延遲測試。",
            "遅延テストを始める前に、FrameBridge の独立した拡張ディスプレイに切り替えてください。",
            "지연 시간 테스트를 시작하려면 먼저 FrameBridge의 독립된 확장 디스플레이로 전환하세요.",
            "Passez à l’écran étendu indépendant de FrameBridge avant de lancer le test de latence.",
            "Antes de iniciar la prueba de latencia, cambia a la pantalla ampliada independiente de FrameBridge.",
            "Wechsle vor dem Latenztest zum unabhängigen erweiterten Display von FrameBridge.",
            "Mude para a tela estendida independente do FrameBridge antes de iniciar o teste de latência.",
            "Prima del test di latenza, passa allo schermo esteso indipendente di FrameBridge."
        ],
        "无法将计时画面分别放到主屏和映桥扩展屏，请检查显示器排列。": [
            "Couldn’t place a timer on each display. Check the display arrangement.",
            "無法將計時畫面分別放在主螢幕和映橋延伸顯示器上，請檢查顯示器排列。",
            "メイン画面と FrameBridge の拡張ディスプレイにタイマーを配置できません。ディスプレイの配置を確認してください。",
            "메인 화면과 FrameBridge 확장 디스플레이에 타이머를 각각 표시할 수 없습니다. 디스플레이 정렬을 확인하세요.",
            "Impossible d’afficher un chronomètre sur chaque écran. Vérifiez la disposition des écrans.",
            "No se ha podido colocar un cronómetro en cada pantalla. Comprueba la disposición de las pantallas.",
            "Die Stoppuhren konnten nicht auf beide Displays verteilt werden. Prüfe die Anordnung der Displays.",
            "Não foi possível exibir um cronômetro em cada tela. Verifique a disposição das telas.",
            "Impossibile mostrare un cronometro su ciascuno schermo. Controlla la disposizione degli schermi."
        ],
        "无法生成计时画面。": [
            "Couldn’t render the timer.", "無法產生計時畫面。", "タイマーを描画できません。", "타이머를 표시할 수 없습니다.",
            "Impossible d’afficher le chronomètre.",
            "No se ha podido mostrar el cronómetro.",
            "Die Stoppuhr konnte nicht angezeigt werden.",
            "Não foi possível exibir o cronômetro.",
            "Impossibile mostrare il cronometro."
        ]
    ]
}
