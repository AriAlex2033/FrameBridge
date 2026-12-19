import Foundation

extension L10n {
    // Keep the original state and errors intact so a language change can also
    // update messages that were published before the change.
    static func status(_ raw: String) -> String {
        for format in statusFormats where raw.hasPrefix(format.prefix) && raw.hasSuffix(format.suffix) {
            let value = String(raw.dropFirst(format.prefix.count).dropLast(format.suffix.count))
            // Display names, system diagnostics and error codes are supplied verbatim.
            let argument = format.key == "镜像 · %@" && value == "所选显示器" ? text(value) : value
            return text(format.key, argument)
        }
        return text(raw)
    }

    private static let statusFormats: [(key: String, prefix: String, suffix: String)] = [
        "镜像 · %@",
        "设备停止时返回 %@，请刷新状态。",
        "Desktop Video 返回 %@。",
        "驱动返回 %@。请检查 Desktop Video 设置，或改选较低帧率。",
        "驱动没有确认 %@。请检查 Desktop Video 设置，或改选较低帧率。",
        "屏幕采集已停止。%@",
        "创建扩展屏失败（%@）。"
    ].map { key in
        let parts = key.components(separatedBy: "%@")
        return (key, parts[0], parts[1])
    }

    static let statusStrings: [String: [String]] = [
        "等待上屏卡释放": [
            "Waiting for video output", "等待視訊裝置釋出", "映像出力の解放待ち", "영상 출력 장치 대기 중",
            "En attente de la sortie vidéo", "Esperando la salida de vídeo", "Warten auf Videoausgabe",
            "Aguardando saída de vídeo", "In attesa dell’uscita video"
        ],
        "设备空闲后映桥会自动接手。要保持项目打开，请先在达芬奇中开启失焦释放。": [
            "FrameBridge will start when the device is free. To keep the project open, let Resolve release the device when it loses focus.",
            "裝置可用時映橋會自動接手。要保持專案開啟，請先讓達芬奇在失去焦點時釋出裝置。",
            "デバイスが空くと自動で開始します。プロジェクトを開いたまま使うには、Resolve が非アクティブのときにデバイスを解放する設定を有効にしてください。",
            "장치가 비면 자동으로 시작합니다. 프로젝트를 열어 둔 채 사용하려면 Resolve가 포커스를 잃을 때 장치를 해제하도록 설정하세요.",
            "FrameBridge démarrera dès que le périphérique sera libre. Pour garder le projet ouvert, autorisez Resolve à libérer le périphérique en arrière-plan.",
            "FrameBridge se iniciará cuando el dispositivo quede libre. Para mantener el proyecto abierto, permite que Resolve lo libere al perder el foco.",
            "FrameBridge startet, sobald das Gerät frei ist. Damit das Projekt geöffnet bleiben kann, muss Resolve das Gerät im Hintergrund freigeben.",
            "O FrameBridge iniciará quando o dispositivo estiver livre. Para manter o projeto aberto, permita que o Resolve libere o dispositivo ao perder o foco.",
            "FrameBridge si avvierà appena il dispositivo sarà libero. Per tenere aperto il progetto, consenti a Resolve di rilasciare il dispositivo in background."
        ],
        // Signal verification and frame statistics
        "核验中": [
            "Verifying", "驗證中", "確認中", "확인 중",
            "Vérification", "Verificando", "Prüfung läuft", "Verificando", "Verifica in corso"
        ],
        "未输出": [
            "No output", "未輸出", "出力なし", "출력 없음",
            "Aucune sortie", "Sin salida", "Keine Ausgabe", "Sem saída", "Nessuna uscita"
        ],
        "逐行配置 %@ · SDR": [
            "Configured for %@ · SDR", "逐行設定 %@ · SDR", "設定値 %@ · SDR", "설정 형식 %@ · SDR",
            "Format configuré %@ · SDR",
            "Formato configurado %@ · SDR",
            "Eingestellt auf %@ · SDR",
            "Formato configurado %@ · SDR",
            "Formato impostato %@ · SDR"
        ],
        "驱动回读 %@ · SDR": [
            "Driver reports %@ · SDR", "驅動程式回報 %@ · SDR", "ドライバの報告値 %@ · SDR", "드라이버 보고 형식 %@ · SDR",
            "Format signalé par le pilote %@ · SDR",
            "El controlador indica %@ · SDR",
            "Treiber meldet %@ · SDR",
            "O driver informa %@ · SDR",
            "Il driver indica %@ · SDR"
        ],
        "硬件时钟匹配，驱动未更新当前制式。请以监视器输入信息为准。": [
            "The hardware clock matches, but the driver hasn’t updated the format. Check the input format on your monitor.",
            "硬體時脈相符，但驅動程式尚未更新格式。請以監視器的輸入資訊為準。",
            "ハードウェアクロックは一致していますが、ドライバの形式情報は未更新です。モニターで入力形式を確認してください。",
            "하드웨어 클럭은 일치하지만 드라이버의 형식 정보가 갱신되지 않았습니다. 모니터에서 입력 형식을 확인하세요.",
            "L’horloge matérielle correspond, mais le pilote n’a pas actualisé le format. Vérifiez le format d’entrée sur le moniteur.",
            "El reloj del dispositivo coincide, pero el controlador no ha actualizado el formato. Comprueba el formato de entrada en el monitor.",
            "Der Hardwaretakt stimmt, aber der Treiber hat das Format noch nicht aktualisiert. Prüfe das Eingangsformat am Monitor.",
            "O relógio do hardware está sincronizado, mas o driver ainda não atualizou o formato. Confira o formato de entrada no monitor.",
            "Il clock hardware corrisponde, ma il driver non ha aggiornato il formato. Controlla il formato di ingresso sul monitor."
        ],
        "上屏卡已回报逐行制式，接收端以监视器为准。": [
            "The device reports progressive output. Check the input format on your monitor.",
            "輸出裝置已回報逐行掃描格式。請以監視器的輸入資訊為準。",
            "出力機器はプログレッシブ形式を報告しています。入力形式はモニターで確認してください。",
            "장치에서 프로그레시브 출력을 보고했습니다. 모니터에서 입력 형식을 확인하세요.",
            "L’appareil indique une sortie progressive. Vérifiez le format d’entrée sur le moniteur.",
            "El dispositivo indica una salida progresiva. Comprueba el formato de entrada en el monitor.",
            "Das Gerät meldet eine progressive Ausgabe. Prüfe das Eingangsformat am Monitor.",
            "O dispositivo indica saída progressiva. Confira o formato de entrada no monitor.",
            "Il dispositivo segnala un’uscita progressiva. Controlla il formato di ingresso sul monitor."
        ],
        "上屏卡每秒正常完成的测试图帧数。": [
            "Test pattern frames successfully output per second.",
            "輸出裝置每秒成功輸出的測試圖格數。",
            "機器が正常に出力したテストパターンの毎秒のフレーム数です。",
            "장치가 초당 정상적으로 출력한 테스트 패턴의 프레임 수입니다.",
            "Nombre d’images de la mire transmises correctement par seconde.",
            "Fotogramas del patrón de prueba enviados correctamente por segundo.",
            "Pro Sekunde erfolgreich ausgegebene Testbilder.",
            "Quadros do padrão de teste enviados com sucesso por segundo.",
            "Fotogrammi del monoscopio trasmessi correttamente al secondo."
        ],
        "上屏卡完成帧率包含重复帧。桌面送入约 %@ 帧/秒，静止时可能更低。": [
            "Output includes repeated frames. The desktop supplies about %@ fps, less when idle.",
            "輸出影格率包含重複影格。桌面每秒送入約 %@ 格，畫面靜止時可能更低。",
            "出力には重複フレームも含まれます。デスクトップの入力は約 %@ fps で、静止時には低下することがあります。",
            "출력 프레임률에는 중복 프레임도 포함됩니다. 데스크탑 입력은 약 %@ fps이며 화면이 정지하면 낮아질 수 있습니다.",
            "La sortie inclut les images répétées. Le bureau fournit environ %@ i/s, parfois moins si l’image est fixe.",
            "La salida incluye fotogramas repetidos. El escritorio envía unos %@ fps, a veces menos si la imagen no cambia.",
            "Die Ausgabe zählt auch wiederholte Bilder. Der Schreibtisch liefert etwa %@ fps, bei ruhendem Bild eventuell weniger.",
            "A saída inclui quadros repetidos. A mesa envia cerca de %@ fps, às vezes menos com a imagem estática.",
            "L’uscita include i fotogrammi ripetuti. La scrivania invia circa %@ fps, a volte meno se l’immagine è fissa."
        ],
        "当前输出缓冲 %@ 帧。": [
            "Buffered output frames · %@", "目前輸出緩衝區有 %@ 格。", "出力バッファに %@ フレームあります。", "현재 출력 버퍼에 %@프레임이 있습니다.",
            "Images en mémoire tampon de sortie · %@",
            "Fotogramas en el búfer de salida · %@",
            "Bilder im Ausgabepuffer · %@",
            "Quadros no buffer de saída · %@",
            "Fotogrammi nel buffer di uscita · %@"
        ],
        "从采集回调到上屏卡回执约 %@ ms，不含监视器。用「双屏延迟测试」测两屏差值。": [
            "About %@ ms from capture to device confirmation, excluding the monitor. Use the dual-display latency test to compare the screens.",
            "從擷取回呼到輸出裝置回報約 %@ ms，不含監視器延遲。使用「雙螢幕延遲測試」測量兩個螢幕的差值。",
            "キャプチャから機器の出力完了通知まで約 %@ ms です。モニターの遅延は含みません。2 画面の遅延テストで差を測定できます。",
            "캡처부터 장치의 출력 완료 응답까지 약 %@ ms가 걸립니다. 모니터 지연은 제외됩니다. 두 화면의 차이는 지연 시간 테스트에서 측정하세요.",
            "Environ %@ ms entre la capture et la confirmation de l’appareil, hors latence du moniteur. Utilisez le test de latence sur deux écrans pour mesurer l’écart.",
            "Unos %@ ms desde la captura hasta la confirmación del dispositivo, sin contar el monitor. Usa la prueba de latencia en dos pantallas para medir la diferencia.",
            "Etwa %@ ms von der Aufnahme bis zur Bestätigung durch das Gerät, ohne Monitorlatenz. Miss die Differenz mit dem Latenztest für zwei Displays.",
            "Cerca de %@ ms da captura à confirmação do dispositivo, sem incluir o monitor. Use o teste de latência com duas telas para medir a diferença.",
            "Circa %@ ms tra l’acquisizione e la conferma del dispositivo, esclusa la latenza del monitor. Usa il test di latenza su due schermi per misurare la differenza."
        ],

        // Source selection and output lifecycle
        "正在查找上屏卡": [
            "Looking for output device", "正在尋找輸出裝置", "出力機器を検索中", "출력 장치 찾는 중",
            "Recherche du périphérique de sortie",
            "Buscando dispositivo de salida",
            "Ausgabegerät wird gesucht",
            "Buscando dispositivo de saída",
            "Ricerca dispositivo di uscita"
        ],
        "启动时不占用设备。": [
            "FrameBridge leaves the device free at launch.",
            "映橋啟動時不會占用裝置。",
            "FrameBridge は起動時に機器を占有しません。",
            "FrameBridge는 시작할 때 장치를 점유하지 않습니다.",
            "FrameBridge laisse l’appareil libre au démarrage.",
            "FrameBridge deja libre el dispositivo al iniciarse.",
            "FrameBridge belegt das Gerät beim Start nicht.",
            "O FrameBridge deixa o dispositivo livre ao iniciar.",
            "FrameBridge lascia libero il dispositivo all’avvio."
        ],
        "扩展屏 · HiDPI": [
            "Extended · HiDPI", "延伸顯示器 · HiDPI", "拡張 · HiDPI", "확장 · HiDPI",
            "Étendu · HiDPI", "Ampliada · HiDPI", "Erweitert · HiDPI", "Estendida · HiDPI", "Esteso · HiDPI"
        ],
        "扩展屏输出中": [
            "Extended desktop", "正在輸出延伸桌面", "拡張画面を出力中", "확장 화면 출력 중",
            "Bureau étendu", "Escritorio ampliado", "Erweiterter Schreibtisch", "Mesa estendida", "Scrivania estesa"
        ],
        "镜像 · %@": [
            "Mirror · %@", "鏡像 · %@", "ミラーリング · %@", "미러링 · %@",
            "Recopie · %@", "Duplicación · %@", "Spiegelung · %@", "Espelhamento · %@", "Duplicazione · %@"
        ],
        "所选显示器": [
            "Selected display", "所選顯示器", "選択したディスプレイ", "선택한 디스플레이",
            "Écran sélectionné", "Pantalla elegida", "Gewähltes Display", "Tela selecionada", "Schermo selezionato"
        ],
        "返回达芬奇前，请先点上方「达芬奇」释放设备。": [
            "Click Resolve above to release the device before returning to Resolve.",
            "返回達芬奇前，請先按上方的「達芬奇」釋放裝置。",
            "Resolve に戻る前に、上の「Resolve」をクリックして機器を解放してください。",
            "Resolve로 돌아가기 전에 위의 ‘Resolve’를 클릭해 장치 사용을 종료하세요.",
            "Avant de revenir dans Resolve, cliquez sur « Resolve » ci-dessus pour libérer l’appareil.",
            "Antes de volver a Resolve, haz clic en «Resolve» arriba para liberar el dispositivo.",
            "Klicke oben auf „Resolve“, um das Gerät freizugeben, bevor du zu Resolve zurückkehrst.",
            "Antes de voltar ao Resolve, clique em “Resolve” acima para liberar o dispositivo.",
            "Prima di tornare a Resolve, fai clic su “Resolve” in alto per liberare il dispositivo."
        ],
        "切换失败，保留当前画面": [
            "Couldn’t switch. Current source kept.", "切換失敗，已保留目前畫面", "切り替えに失敗し、現在の画面を維持", "전환 실패, 현재 화면 유지",
            "Échec du changement. Source conservée.",
            "Error al cambiar. Se mantiene la fuente actual.",
            "Wechsel fehlgeschlagen. Quelle beibehalten.",
            "Falha na troca. Fonte atual mantida.",
            "Cambio non riuscito. Sorgente invariata."
        ],
        "所选显示器不可用，请在系统设置中检查连接。": [
            "The selected display is unavailable. Check its connection in System Settings.",
            "所選顯示器無法使用。請在「系統設定」中檢查連線。",
            "選択したディスプレイは使用できません。「システム設定」で接続を確認してください。",
            "선택한 디스플레이를 사용할 수 없습니다. 시스템 설정에서 연결을 확인하세요.",
            "L’écran choisi est indisponible. Vérifiez sa connexion dans Réglages Système.",
            "La pantalla elegida no está disponible. Comprueba su conexión en Ajustes del Sistema.",
            "Das gewählte Display ist nicht verfügbar. Prüfe die Verbindung in den Systemeinstellungen.",
            "A tela selecionada está indisponível. Verifique a conexão nos Ajustes do Sistema.",
            "Lo schermo scelto non è disponibile. Verifica il collegamento nelle Impostazioni di Sistema."
        ],
        "正在释放上屏卡": [
            "Releasing output device", "正在釋放輸出裝置", "出力機器を解放中", "출력 장치 사용 종료 중",
            "Libération du périphérique de sortie",
            "Liberando dispositivo de salida",
            "Ausgabegerät wird freigegeben",
            "Liberando dispositivo de saída",
            "Rilascio del dispositivo di uscita"
        ],
        "正在保留扩展桌面和窗口。": [
            "Keeping the extended desktop and its windows in place.", "正在保留延伸桌面和視窗。",
            "拡張デスクトップとウインドウを維持しています。", "확장 데스크톱과 창을 그대로 유지합니다.",
            "Le bureau étendu et ses fenêtres restent en place.", "Se mantienen el escritorio ampliado y sus ventanas.",
            "Der erweiterte Schreibtisch und seine Fenster bleiben erhalten.", "A mesa estendida e suas janelas serão mantidas.",
            "La scrivania estesa e le sue finestre restano al loro posto."
        ],
        "正在停止画面输出。": [
            "Stopping video output.", "正在停止影像輸出。", "映像出力を停止しています。", "영상 출력을 중지하는 중입니다.",
            "Arrêt de la sortie vidéo.", "Deteniendo la salida de vídeo.", "Die Videoausgabe wird beendet.",
            "Parando a saída de vídeo.", "Interruzione dell’uscita video."
        ],
        "设备停止时返回 %@，请刷新状态。": [
            "The device returned %@ when stopping. Refresh its status.",
            "裝置停止時回傳 %@。請重新整理裝置狀態。",
            "停止時に機器が %@ を返しました。機器の状態を更新してください。",
            "장치를 중지할 때 %@ 코드가 반환되었습니다. 장치 상태를 새로 고치세요.",
            "L’appareil a renvoyé %@ à l’arrêt. Actualisez son état.",
            "El dispositivo ha devuelto %@ al detenerse. Actualiza su estado.",
            "Das Gerät meldete beim Anhalten %@. Aktualisiere den Gerätestatus.",
            "O dispositivo retornou %@ ao parar. Atualize o estado do dispositivo.",
            "Il dispositivo ha restituito %@ all’arresto. Aggiorna lo stato del dispositivo."
        ],
        "输出已停止": [
            "Output stopped", "輸出已停止", "出力が停止しました", "출력 중지됨",
            "Sortie arrêtée", "Salida detenida", "Ausgabe gestoppt", "Saída interrompida", "Uscita interrotta"
        ],
        "需要屏幕录制权限": [
            "Screen recording access needed", "需要螢幕錄製權限", "画面収録の許可が必要です", "화면 기록 권한 필요",
            "Autorisez l’enregistrement de l’écran",
            "Se requiere permiso para grabar la pantalla",
            "Bildschirmaufnahme erlauben",
            "Permita a gravação da tela",
            "Consenti la registrazione dello schermo"
        ],
        "只采集映桥扩展屏或所选的镜像来源。授权后如未生效，请重新打开映桥。": [
            "FrameBridge captures only its extended display or the screen you choose to mirror. If access doesn’t take effect, reopen FrameBridge.",
            "只會擷取映橋延伸顯示器或所選鏡像來源的畫面。若授權後仍未生效，請重新開啟映橋。",
            "収録するのは FrameBridge の拡張画面または選択したミラーリング元のみです。許可が反映されない場合は FrameBridge を開き直してください。",
            "FrameBridge 확장 화면 또는 선택한 미러링 화면만 캡처합니다. 권한이 적용되지 않으면 FrameBridge를 다시 여세요.",
            "FrameBridge capture uniquement son écran étendu ou l’écran à recopier. Si l’autorisation reste sans effet, rouvrez FrameBridge.",
            "FrameBridge solo captura su pantalla ampliada o la que elijas duplicar. Si el permiso no surte efecto, vuelve a abrir FrameBridge.",
            "FrameBridge erfasst nur sein erweitertes Display oder das zur Spiegelung gewählte Display. Falls die Freigabe nicht wirkt, öffne FrameBridge erneut.",
            "O FrameBridge captura apenas a própria tela estendida ou a tela que você escolhe espelhar. Se a permissão não surtir efeito, reabra o FrameBridge.",
            "FrameBridge acquisisce solo il proprio schermo esteso o quello che scegli di duplicare. Se l’autorizzazione non ha effetto, riapri FrameBridge."
        ],
        "镜像来源已断开": [
            "Mirror source disconnected", "鏡像來源已中斷連線", "ミラーリング元が切断されました", "미러링 소스 연결 끊김",
            "Écran source déconnecté",
            "Pantalla de origen desconectada",
            "Gespiegeltes Display getrennt",
            "Tela de origem desconectada",
            "Schermo di origine scollegato"
        ],
        "请重新选择要镜像的屏幕，或点「扩展屏」启用独立桌面。": [
            "Choose a screen to mirror again, or click Extend for a separate desktop.",
            "請重新選擇要鏡像的螢幕，或按「延伸顯示器」啟用獨立桌面。",
            "ミラーリング元を選び直すか、「拡張」をクリックして独立したデスクトップを使用してください。",
            "미러링할 화면을 다시 선택하거나 ‘확장’을 클릭해 별도 데스크탑을 사용하세요.",
            "Choisissez à nouveau l’écran à recopier ou cliquez sur « Étendre » pour utiliser un bureau indépendant.",
            "Vuelve a elegir la pantalla que quieres duplicar o haz clic en «Ampliar» para usar un escritorio independiente.",
            "Wähle erneut ein Display zum Spiegeln oder klicke auf „Erweitern“, um einen eigenen Schreibtisch zu verwenden.",
            "Escolha de novo a tela a espelhar ou clique em “Estender” para usar uma mesa independente.",
            "Scegli di nuovo lo schermo da duplicare o fai clic su “Estendi” per usare una scrivania separata."
        ],
        "正在连接扩展屏": [
            "Connecting display", "正在連接延伸顯示器", "拡張画面に接続中", "확장 화면 연결 중",
            "Connexion de l’écran étendu",
            "Conectando pantalla ampliada",
            "Display wird verbunden",
            "Conectando tela estendida",
            "Collegamento schermo esteso"
        ],
        "正在连接镜像": [
            "Starting mirroring", "正在連接鏡像來源", "ミラーリングを開始中", "미러링 시작 중",
            "Démarrage de la recopie",
            "Iniciando duplicación",
            "Spiegelung wird gestartet",
            "Iniciando espelhamento",
            "Avvio duplicazione"
        ],
        "正在打开测试图": [
            "Starting test pattern", "正在開啟測試圖", "テストパターンを準備中", "테스트 패턴 준비 중",
            "Démarrage de la mire",
            "Iniciando patrón de prueba",
            "Testbild wird gestartet",
            "Iniciando padrão de teste",
            "Avvio monoscopio"
        ],
        "等待视频输出设备就绪。": [
            "Waiting for the video output device.", "正在等候影像輸出裝置就緒。", "映像出力機器の準備が整うのを待っています。", "비디오 출력 장치가 준비될 때까지 기다리는 중입니다.",
            "En attente du périphérique de sortie vidéo.",
            "Esperando a que el dispositivo de salida de vídeo esté listo.",
            "Warten auf das Videoausgabegerät.",
            "Aguardando o dispositivo de saída de vídeo ficar pronto.",
            "In attesa che il dispositivo di uscita video sia pronto."
        ],
        "达芬奇仍在前台": [
            "Resolve is still in front", "達芬奇仍在前景執行", "Resolve が最前面にあります", "Resolve가 아직 전면에 있음",
            "Resolve est encore au premier plan",
            "Resolve sigue en primer plano",
            "Resolve noch im Vordergrund",
            "Resolve ainda em primeiro plano",
            "Resolve è ancora in primo piano"
        ],
        "请切换到其他应用，等待达芬奇释放视频输出。": [
            "Switch to another app and wait for Resolve to release video output.",
            "請切換至其他 App，等候達芬奇釋放影像輸出。",
            "別のアプリに切り替え、Resolve が映像出力を解放するまでお待ちください。",
            "다른 앱으로 전환하고 Resolve가 비디오 출력을 중지할 때까지 기다리세요.",
            "Passez à une autre app et attendez que Resolve libère la sortie vidéo.",
            "Cambia a otra app y espera a que Resolve libere la salida de vídeo.",
            "Wechsle zu einer anderen App und warte, bis Resolve die Videoausgabe freigibt.",
            "Alterne para outro app e aguarde até o Resolve liberar a saída de vídeo.",
            "Passa a un’altra app e attendi che Resolve liberi l’uscita video."
        ],
        "画面未启动": [
            "Couldn’t start output", "無法開始輸出畫面", "映像出力を開始できません", "영상 출력 시작 실패",
            "Impossible de démarrer la sortie",
            "No se ha podido iniciar la salida",
            "Ausgabe konnte nicht starten",
            "Falha ao iniciar a saída",
            "Impossibile avviare l’uscita"
        ],
        "正在输出测试图": [
            "Test pattern active", "正在輸出測試圖", "テストパターンを出力中", "테스트 패턴 출력 중",
            "Mire active", "Patrón de prueba activo", "Testbild aktiv", "Padrão de teste ativo", "Monoscopio attivo"
        ],
        "彩条底部的青色短条会持续移动。关闭测试图可返回所选模式。": [
            "The cyan bar below the color bars keeps moving. Turn off the test pattern to return to the selected mode.",
            "彩條底部的青色短條會持續移動。關閉測試圖即可返回所選模式。",
            "カラーバーの下で水色の短いバーが動き続けます。テストパターンをオフにすると選択したモードに戻ります。",
            "색상 막대 아래에서 짧은 청록색 막대가 계속 움직입니다. 테스트 패턴을 끄면 선택한 모드로 돌아갑니다.",
            "La petite barre cyan sous les barres de couleur bouge en continu. Désactivez la mire pour revenir au mode choisi.",
            "La barra corta de color cian bajo las barras de color se mueve sin parar. Desactiva el patrón de prueba para volver al modo elegido.",
            "Der kurze cyanfarbene Balken unter den Farbbalken bewegt sich ständig. Deaktiviere das Testbild, um zum gewählten Modus zurückzukehren.",
            "A faixa ciano abaixo das barras coloridas se move continuamente. Desative o padrão de teste para voltar ao modo selecionado.",
            "La breve barra ciano sotto le barre colorate è sempre in movimento. Disattiva il monoscopio per tornare alla modalità scelta."
        ],

        // Device availability and format errors
        "已暂停": [
            "Paused", "已暫停", "一時停止中", "일시 정지됨",
            "En pause", "En pausa", "Pausiert", "Em pausa", "In pausa"
        ],
        "会话恢复后重新检查设备。": [
            "The device will be checked again when the session resumes.",
            "工作階段恢復後會重新檢查裝置。",
            "セッションの再開時に機器を再確認します。",
            "세션이 재개되면 장치를 다시 확인합니다.",
            "L’appareil sera vérifié à la reprise de la session.",
            "Se comprobará el dispositivo al reanudarse la sesión.",
            "Bei Fortsetzung der Sitzung wird das Gerät erneut geprüft.",
            "O dispositivo será verificado ao retomar a sessão.",
            "Il dispositivo verrà ricontrollato alla ripresa della sessione."
        ],
        "正在让出上屏卡": [
            "Releasing device for Resolve", "正在讓出輸出裝置", "Resolve に機器を引き渡し中", "Resolve에 장치 제어 넘기는 중",
            "Libération de l’appareil pour Resolve",
            "Liberando el dispositivo para Resolve",
            "Freigabe für Resolve läuft",
            "Liberando dispositivo para o Resolve",
            "Rilascio del dispositivo per Resolve"
        ],
        "等待达芬奇完成设备识别。": [
            "Waiting for Resolve to detect the device.", "正在等候達芬奇辨識裝置。", "Resolve が機器を認識するまでお待ちください。", "Resolve가 장치를 인식할 때까지 기다리는 중입니다.",
            "En attente de la détection de l’appareil par Resolve.",
            "Esperando a que Resolve detecte el dispositivo.",
            "Warten, bis Resolve das Gerät erkennt.",
            "Aguardando o Resolve detectar o dispositivo.",
            "In attesa che Resolve rilevi il dispositivo."
        ],
        "上屏卡已由其他应用使用": [
            "Device in use by another app", "其他 App 正在使用輸出裝置", "ほかのアプリが機器を使用中", "다른 앱이 출력 장치 사용 중",
            "Appareil utilisé par une autre app",
            "Dispositivo en uso por otra app",
            "Gerät von anderer App belegt",
            "Dispositivo em uso por outro app",
            "Dispositivo in uso da un’altra app"
        ],
        "映桥未占用输出。": [
            "FrameBridge isn’t using the output device.",
            "映橋未占用輸出裝置。",
            "FrameBridge は出力機器を使用していません。",
            "FrameBridge는 출력 장치를 사용하고 있지 않습니다.",
            "FrameBridge n’utilise pas le périphérique de sortie.",
            "FrameBridge no está usando el dispositivo de salida.",
            "FrameBridge belegt das Ausgabegerät nicht.",
            "O FrameBridge não está usando o dispositivo de saída.",
            "FrameBridge non sta usando il dispositivo di uscita."
        ],
        "已为达芬奇留出上屏卡": [
            "Device reserved for Resolve", "已為達芬奇保留輸出裝置", "Resolve 用に機器を解放済み", "Resolve용으로 장치 확보됨",
            "Appareil réservé à Resolve",
            "Dispositivo reservado para Resolve",
            "Gerät für Resolve reserviert",
            "Dispositivo reservado para o Resolve",
            "Dispositivo riservato a Resolve"
        ],
        "达芬奇退出后将恢复扩展屏。": [
            "The extended display will return when Resolve quits.",
            "達芬奇結束後會恢復延伸顯示器。",
            "Resolve が終了すると拡張画面に戻ります。",
            "Resolve를 종료하면 확장 화면이 복원됩니다.",
            "L’écran étendu sera rétabli à la fermeture de Resolve.",
            "La pantalla ampliada se restaurará al salir de Resolve.",
            "Beim Beenden von Resolve wird das erweiterte Display wiederhergestellt.",
            "A tela estendida será restaurada ao encerrar o Resolve.",
            "Lo schermo esteso verrà ripristinato all’uscita da Resolve."
        ],
        "上屏卡已释放": [
            "Output device released", "已釋放輸出裝置", "出力機器を解放しました", "출력 장치 사용 종료됨",
            "Périphérique de sortie libéré",
            "Dispositivo de salida libre",
            "Ausgabegerät freigegeben",
            "Dispositivo de saída liberado",
            "Dispositivo di uscita libero"
        ],
        "达芬奇可使用此设备。映桥不会自动打开项目。": [
            "Resolve can use the device. FrameBridge won’t open a project automatically.",
            "達芬奇可以使用此裝置。映橋不會自動開啟專案。",
            "Resolve で機器を使用できます。FrameBridge がプロジェクトを自動で開くことはありません。",
            "Resolve에서 장치를 사용할 수 있습니다. FrameBridge는 프로젝트를 자동으로 열지 않습니다.",
            "Resolve peut utiliser l’appareil. FrameBridge n’ouvrira aucun projet automatiquement.",
            "Resolve puede usar el dispositivo. FrameBridge no abrirá ningún proyecto automáticamente.",
            "Resolve kann das Gerät verwenden. FrameBridge öffnet kein Projekt automatisch.",
            "O Resolve pode usar o dispositivo. O FrameBridge não abrirá projetos automaticamente.",
            "Resolve può usare il dispositivo. FrameBridge non aprirà automaticamente alcun progetto."
        ],
        "未找到 Desktop Video": [
            "Desktop Video not found", "找不到 Desktop Video", "Desktop Video が見つかりません", "Desktop Video를 찾을 수 없음",
            "Desktop Video introuvable",
            "No se ha encontrado Desktop Video",
            "Desktop Video nicht gefunden",
            "Desktop Video não encontrado",
            "Desktop Video non trovato"
        ],
        "请安装 Blackmagic Desktop Video 驱动并重新打开映桥。": [
            "Install the Blackmagic Desktop Video driver, then reopen FrameBridge.",
            "請安裝 Blackmagic Desktop Video 驅動程式，再重新開啟映橋。",
            "Blackmagic Desktop Video ドライバをインストールしてから、FrameBridge を開き直してください。",
            "Blackmagic Desktop Video 드라이버를 설치한 후 FrameBridge를 다시 여세요.",
            "Installez le pilote Blackmagic Desktop Video, puis rouvrez FrameBridge.",
            "Instala el controlador Blackmagic Desktop Video y vuelve a abrir FrameBridge.",
            "Installiere den Treiber für Blackmagic Desktop Video und öffne FrameBridge erneut.",
            "Instale o driver Blackmagic Desktop Video e reabra o FrameBridge.",
            "Installa il driver Blackmagic Desktop Video e riapri FrameBridge."
        ],
        "未检测到上屏卡": [
            "No output device detected", "未偵測到輸出裝置", "出力機器が見つかりません", "출력 장치를 찾을 수 없음",
            "Aucun périphérique de sortie détecté",
            "No se detecta ningún dispositivo de salida",
            "Kein Ausgabegerät erkannt",
            "Nenhum dispositivo de saída detectado",
            "Nessun dispositivo di uscita rilevato"
        ],
        "请检查 UltraStudio Monitor 3G 的连接。": [
            "Check the connection to your UltraStudio Monitor 3G.",
            "請檢查 UltraStudio Monitor 3G 的連線。",
            "UltraStudio Monitor 3G の接続を確認してください。",
            "UltraStudio Monitor 3G 연결을 확인하세요.",
            "Vérifiez la connexion de votre UltraStudio Monitor 3G.",
            "Comprueba la conexión del UltraStudio Monitor 3G.",
            "Prüfe die Verbindung zum UltraStudio Monitor 3G.",
            "Verifique a conexão do UltraStudio Monitor 3G.",
            "Verifica il collegamento di UltraStudio Monitor 3G."
        ],
        "其他应用正在输出": [
            "Another app is using the output", "其他 App 正在輸出", "ほかのアプリが出力中", "다른 앱이 출력 중",
            "Sortie utilisée par une autre app",
            "Otra app está usando la salida",
            "Ausgabe von anderer App belegt",
            "Outro app está usando a saída",
            "Uscita in uso da un’altra app"
        ],
        "映桥不会抢占设备。请先释放输出，或在达芬奇中启用空闲时停止输出。": [
            "FrameBridge won’t take over the device. Stop output in the other app, or set Resolve to stop output when idle.",
            "映橋不會搶占裝置。請先停止其他 App 的輸出，或將達芬奇設為閒置時停止輸出。",
            "FrameBridge は使用中の機器を引き継ぎません。ほかのアプリの出力を停止するか、Resolve で待機中に出力を停止する設定を有効にしてください。",
            "FrameBridge는 사용 중인 장치를 강제로 가져오지 않습니다. 다른 앱에서 출력을 중지하거나 Resolve에서 유휴 시 출력을 중지하도록 설정하세요.",
            "FrameBridge ne prend pas le contrôle d’un appareil occupé. Arrêtez la sortie dans l’autre app ou configurez Resolve pour l’arrêter en cas d’inactivité.",
            "FrameBridge no tomará el control del dispositivo. Detén la salida en la otra app o configura Resolve para que la detenga cuando esté inactivo.",
            "FrameBridge übernimmt kein belegtes Gerät. Stoppe die Ausgabe in der anderen App oder stelle Resolve so ein, dass die Ausgabe bei Inaktivität stoppt.",
            "O FrameBridge não assume o controle de um dispositivo em uso. Pare a saída no outro app ou configure o Resolve para pará-la quando estiver ocioso.",
            "FrameBridge non assume il controllo di un dispositivo occupato. Interrompi l’uscita nell’altra app o configura Resolve per interromperla quando è inattivo."
        ],
        "设备不支持此格式": [
            "Unsupported output format", "裝置不支援此格式", "機器がこの形式に対応していません", "장치에서 지원하지 않는 형식",
            "Format de sortie non pris en charge",
            "Formato de salida no compatible",
            "Ausgabeformat nicht unterstützt",
            "Formato de saída incompatível",
            "Formato di uscita non supportato"
        ],
        "请尝试切换至 24 fps。": [
            "Try switching to 24 fps.", "請嘗試切換至 24 fps。", "24 fps に切り替えてみてください。", "24 fps로 전환해 보세요.",
            "Essayez de passer à 24 i/s.",
            "Prueba a cambiar a 24 fps.",
            "Versuche es mit 24 fps.",
            "Tente mudar para 24 fps.",
            "Prova a passare a 24 fps."
        ],
        "逐行输出未确认": [
            "Progressive output unverified", "未能確認逐行掃描輸出", "プログレッシブ出力を確認できません", "프로그레시브 출력 확인 실패",
            "Sortie progressive non confirmée",
            "Salida progresiva sin confirmar",
            "Progressive Ausgabe unbestätigt",
            "Saída progressiva não confirmada",
            "Uscita progressiva non confermata"
        ],
        "无法启用输出": [
            "Can’t enable output", "無法啟用輸出", "出力を有効にできません", "출력을 켤 수 없음",
            "Impossible d’activer la sortie",
            "No se puede activar la salida",
            "Ausgabe nicht aktivierbar",
            "Não foi possível ativar a saída",
            "Impossibile attivare l’uscita"
        ],
        "Desktop Video 返回 %@。": [
            "Desktop Video returned %@.", "Desktop Video 回傳 %@。", "Desktop Video が %@ を返しました。", "Desktop Video에서 %@ 코드를 반환했습니다.",
            "Desktop Video a renvoyé %@.",
            "Desktop Video ha devuelto %@.",
            "Desktop Video meldete %@.",
            "O Desktop Video retornou %@.",
            "Desktop Video ha restituito %@."
        ],
        "驱动返回 %@。请检查 Desktop Video 设置，或改选较低帧率。": [
            "The driver reported %@. Check Desktop Video settings or choose a lower frame rate.",
            "驅動程式回報 %@。請檢查 Desktop Video 設定，或選擇較低的影格率。",
            "ドライバが %@ を報告しました。Desktop Video の設定を確認するか、フレームレートを下げてください。",
            "드라이버가 %@ 형식을 보고했습니다. Desktop Video 설정을 확인하거나 프레임률을 낮추세요.",
            "Le pilote indique %@. Vérifiez les réglages de Desktop Video ou réduisez la fréquence d’images.",
            "El controlador indica %@. Comprueba los ajustes de Desktop Video o reduce la frecuencia de fotogramas.",
            "Der Treiber meldet %@. Prüfe die Einstellungen von Desktop Video oder wähle eine niedrigere Bildrate.",
            "O driver informa %@. Confira os ajustes do Desktop Video ou reduza a taxa de quadros.",
            "Il driver indica %@. Controlla le impostazioni di Desktop Video o riduci la frequenza dei fotogrammi."
        ],
        "上屏卡仍在使用 PsF。请检查 Desktop Video 设置，或改选较低帧率。": [
            "The device is still using PsF. Check Desktop Video settings or choose a lower frame rate.",
            "輸出裝置仍在使用 PsF。請檢查 Desktop Video 設定，或選擇較低的影格率。",
            "機器は引き続き PsF を使用しています。Desktop Video の設定を確認するか、フレームレートを下げてください。",
            "장치가 여전히 PsF를 사용하고 있습니다. Desktop Video 설정을 확인하거나 프레임률을 낮추세요.",
            "L’appareil utilise toujours le PsF. Vérifiez les réglages de Desktop Video ou réduisez la fréquence d’images.",
            "El dispositivo sigue usando PsF. Comprueba los ajustes de Desktop Video o reduce la frecuencia de fotogramas.",
            "Das Gerät verwendet weiterhin PsF. Prüfe die Einstellungen von Desktop Video oder wähle eine niedrigere Bildrate.",
            "O dispositivo ainda usa PsF. Confira os ajustes do Desktop Video ou reduza a taxa de quadros.",
            "Il dispositivo usa ancora PsF. Controlla le impostazioni di Desktop Video o riduci la frequenza dei fotogrammi."
        ],
        "未能确认高帧率输出。请检查 Desktop Video 设置，或改选较低帧率。": [
            "Couldn’t verify high frame rate output. Check Desktop Video settings or choose a lower frame rate.",
            "無法確認高影格率輸出。請檢查 Desktop Video 設定，或選擇較低的影格率。",
            "高フレームレート出力を確認できません。Desktop Video の設定を確認するか、フレームレートを下げてください。",
            "높은 프레임률의 출력을 확인할 수 없습니다. Desktop Video 설정을 확인하거나 프레임률을 낮추세요.",
            "Impossible de confirmer la sortie à fréquence d’images élevée. Vérifiez les réglages de Desktop Video ou réduisez la fréquence d’images.",
            "No se ha podido verificar la salida a alta frecuencia de fotogramas. Comprueba los ajustes de Desktop Video o reduce la frecuencia de fotogramas.",
            "Die Ausgabe mit hoher Bildrate konnte nicht bestätigt werden. Prüfe die Einstellungen von Desktop Video oder wähle eine niedrigere Bildrate.",
            "Não foi possível confirmar a saída com alta taxa de quadros. Confira os ajustes do Desktop Video ou reduza a taxa de quadros.",
            "Impossibile confermare l’uscita a frequenza di fotogrammi elevata. Controlla le impostazioni di Desktop Video o riduci la frequenza dei fotogrammi."
        ],
        "驱动没有确认 %@。请检查 Desktop Video 设置，或改选较低帧率。": [
            "The driver didn’t confirm %@. Check Desktop Video settings or choose a lower frame rate.",
            "驅動程式未確認 %@。請檢查 Desktop Video 設定，或選擇較低的影格率。",
            "ドライバで %@ を確認できません。Desktop Video の設定を確認するか、フレームレートを下げてください。",
            "드라이버에서 %@ 형식을 확인하지 못했습니다. Desktop Video 설정을 확인하거나 프레임률을 낮추세요.",
            "Le pilote n’a pas confirmé %@. Vérifiez les réglages de Desktop Video ou réduisez la fréquence d’images.",
            "El controlador no ha confirmado %@. Comprueba los ajustes de Desktop Video o reduce la frecuencia de fotogramas.",
            "Der Treiber hat %@ nicht bestätigt. Prüfe die Einstellungen von Desktop Video oder wähle eine niedrigere Bildrate.",
            "O driver não confirmou %@. Confira os ajustes do Desktop Video ou reduza a taxa de quadros.",
            "Il driver non ha confermato %@. Controlla le impostazioni di Desktop Video o riduci la frequenza dei fotogrammi."
        ],
        "未收到硬件的完成回调，请检查连接后刷新。": [
            "The device didn’t confirm frame completion. Check the connection and refresh the device status.",
            "未收到硬體的影格完成通知。請檢查連線後重新整理裝置狀態。",
            "機器からフレーム出力の完了通知がありません。接続を確認し、機器の状態を更新してください。",
            "장치에서 프레임 출력 완료 응답이 없습니다. 연결을 확인한 후 장치 상태를 새로 고치세요.",
            "L’appareil n’a pas confirmé la transmission de l’image. Vérifiez la connexion et actualisez l’état de l’appareil.",
            "El dispositivo no ha confirmado la salida del fotograma. Comprueba la conexión y actualiza el estado del dispositivo.",
            "Das Gerät hat die Bildausgabe nicht bestätigt. Prüfe die Verbindung und aktualisiere den Gerätestatus.",
            "O dispositivo não confirmou a saída do quadro. Verifique a conexão e atualize o estado do dispositivo.",
            "Il dispositivo non ha confermato l’uscita del fotogramma. Controlla il collegamento e aggiorna lo stato del dispositivo."
        ],

        // Screen capture, mirror source and virtual display errors
        "输出刷新率无效。": [
            "Invalid output refresh rate.", "輸出更新頻率無效。", "出力リフレッシュレートが無効です。", "출력 재생률이 올바르지 않습니다.",
            "Fréquence de rafraîchissement de sortie invalide.",
            "Frecuencia de actualización de salida no válida.",
            "Ungültige Bildwiederholrate für die Ausgabe.",
            "Taxa de atualização de saída inválida.",
            "Frequenza di aggiornamento in uscita non valida."
        ],
        "请在系统设置的「录屏与系统录音」中允许映桥录制屏幕。": [
            "In System Settings, allow FrameBridge under Screen & System Audio Recording.",
            "請在「系統設定」的「螢幕與系統音訊錄製」中允許映橋錄製螢幕。",
            "「システム設定」の「画面収録とシステムオーディオ録音」で FrameBridge に画面収録を許可してください。",
            "시스템 설정의 ‘화면 및 시스템 오디오 녹음’에서 FrameBridge에 화면 기록을 허용하세요.",
            "Dans Réglages Système, autorisez FrameBridge à enregistrer l’écran sous « Enregistrement de l’écran et de l’audio du système ».",
            "En Ajustes del Sistema, permite que FrameBridge grabe la pantalla en «Grabación de pantalla y del audio del sistema».",
            "Erlaube FrameBridge in den Systemeinstellungen unter „Aufnahme von Bildschirm und Systemaudio“ die Bildschirmaufnahme.",
            "Nos Ajustes do Sistema, permita que o FrameBridge grave a tela em “Gravação de Tela e Áudio do Sistema”.",
            "In Impostazioni di Sistema, consenti a FrameBridge di registrare lo schermo in “Registrazione schermo e audio di sistema”."
        ],
        "所选镜像来源不可用，请重新选择。": [
            "The selected mirror source is unavailable. Choose a screen again.",
            "所選鏡像來源無法使用，請重新選擇。",
            "選択したミラーリング元は使用できません。画面を選び直してください。",
            "선택한 미러링 소스를 사용할 수 없습니다. 화면을 다시 선택하세요.",
            "La source de recopie est indisponible. Choisissez à nouveau un écran.",
            "El origen de la duplicación no está disponible. Vuelve a elegir una pantalla.",
            "Die Quelle für die Spiegelung ist nicht verfügbar. Wähle erneut ein Display aus.",
            "A origem do espelhamento está indisponível. Escolha uma tela novamente.",
            "La sorgente della duplicazione non è disponibile. Scegli di nuovo uno schermo."
        ],
        "等待视频输出期间显示器发生变化，请重新连接。": [
            "The display changed while waiting for video output. Reconnect the display.",
            "等候影像輸出時顯示器發生變更。請重新連接。",
            "映像出力の待機中にディスプレイが変更されました。接続し直してください。",
            "비디오 출력을 기다리는 동안 디스플레이가 변경되었습니다. 다시 연결하세요.",
            "L’écran a changé pendant l’attente de la sortie vidéo. Reconnectez-le.",
            "La pantalla ha cambiado mientras se esperaba la salida de vídeo. Vuelve a conectarla.",
            "Das Display hat sich beim Warten auf die Videoausgabe geändert. Verbinde es erneut.",
            "A tela mudou enquanto o app aguardava a saída de vídeo. Reconecte-a.",
            "Lo schermo è cambiato durante l’attesa dell’uscita video. Ricollegalo."
        ],
        "macOS 未启用 960 × 540 的 2 倍 HiDPI。请关闭 HiDPI 后重试。": [
            "macOS didn’t enable 2× HiDPI at 960 × 540. Turn off HiDPI and try again.",
            "macOS 未啟用 960 × 540 的 2 倍 HiDPI。請關閉 HiDPI 後再試一次。",
            "macOS で 960 × 540 の 2 倍 HiDPI が有効になりませんでした。HiDPI をオフにしてやり直してください。",
            "macOS에서 960 × 540의 2배 HiDPI를 활성화하지 못했습니다. HiDPI를 끄고 다시 시도하세요.",
            "macOS n’a pas activé le mode HiDPI 2× en 960 × 540. Désactivez HiDPI et réessayez.",
            "macOS no ha activado HiDPI 2× a 960 × 540. Desactiva HiDPI e inténtalo de nuevo.",
            "macOS hat HiDPI mit 2× bei 960 × 540 nicht aktiviert. Deaktiviere HiDPI und versuche es erneut.",
            "O macOS não ativou o HiDPI 2× em 960 × 540. Desative o HiDPI e tente novamente.",
            "macOS non ha attivato HiDPI 2× a 960 × 540. Disattiva HiDPI e riprova."
        ],
        "映桥显示器尚未就绪，请检查所选显示器是否仍在线。": [
            "The FrameBridge display isn’t ready. Check that the selected display is still connected.",
            "映橋顯示器尚未就緒。請檢查所選顯示器是否仍在線上。",
            "FrameBridge のディスプレイが準備できていません。選択したディスプレイが接続されているか確認してください。",
            "FrameBridge 디스플레이가 준비되지 않았습니다. 선택한 디스플레이가 여전히 연결되어 있는지 확인하세요.",
            "L’écran FrameBridge n’est pas prêt. Vérifiez que l’écran choisi est toujours connecté.",
            "La pantalla de FrameBridge aún no está lista. Comprueba que la pantalla elegida siga conectada.",
            "Das FrameBridge-Display ist noch nicht bereit. Prüfe, ob das gewählte Display noch verbunden ist.",
            "A tela do FrameBridge ainda não está pronta. Confira se a tela selecionada continua conectada.",
            "Lo schermo di FrameBridge non è ancora pronto. Verifica che lo schermo scelto sia ancora collegato."
        ],
        "未收到画面，请检查显示器连接和屏幕录制权限。": [
            "No frames received. Check the display connection and screen recording permission.",
            "未收到畫面。請檢查顯示器連線和螢幕錄製權限。",
            "映像を受信できません。ディスプレイの接続と画面収録の許可を確認してください。",
            "영상을 받지 못했습니다. 디스플레이 연결과 화면 기록 권한을 확인하세요.",
            "Aucune image reçue. Vérifiez la connexion de l’écran et l’autorisation d’enregistrement de l’écran.",
            "No se han recibido fotogramas. Comprueba la conexión de la pantalla y el permiso para grabarla.",
            "Keine Bilder empfangen. Prüfe die Displayverbindung und die Berechtigung zur Bildschirmaufnahme.",
            "Nenhum quadro recebido. Verifique a conexão da tela e a permissão de gravação da tela.",
            "Nessun fotogramma ricevuto. Controlla il collegamento dello schermo e il permesso di registrarlo."
        ],
        "映桥显示器或所选镜像来源已断开。": [
            "The FrameBridge display or the selected mirror source disconnected.",
            "映橋顯示器或所選鏡像來源已中斷連線。",
            "FrameBridge のディスプレイまたは選択したミラーリング元が切断されました。",
            "FrameBridge 디스플레이 또는 선택한 미러링 소스의 연결이 끊어졌습니다.",
            "L’écran FrameBridge ou la source de recopie a été déconnecté.",
            "Se ha desconectado la pantalla de FrameBridge o la pantalla que se estaba duplicando.",
            "Die Verbindung zum FrameBridge-Display oder zur gewählten Spiegelungsquelle wurde getrennt.",
            "A tela do FrameBridge ou a origem do espelhamento foi desconectada.",
            "Lo schermo di FrameBridge o la sorgente della duplicazione si è scollegato."
        ],
        "拓屏镜像来源已断开，请重新选择显示器。": [
            "The phone display disconnected. Choose a display to mirror again.",
            "拓屏鏡像來源已中斷連線。請重新選擇顯示器。",
            "スマートフォンのミラーリング元が切断されました。ディスプレイを選び直してください。",
            "미러링 중인 휴대폰 화면의 연결이 끊어졌습니다. 디스플레이를 다시 선택하세요.",
            "L’écran du téléphone a été déconnecté. Choisissez à nouveau l’écran à recopier.",
            "La pantalla del teléfono se ha desconectado. Vuelve a elegir la pantalla que quieres duplicar.",
            "Das Telefondisplay wurde getrennt. Wähle erneut ein Display zum Spiegeln aus.",
            "A tela do celular foi desconectada. Escolha de novo a tela a espelhar.",
            "Lo schermo del telefono è stato scollegato. Scegli di nuovo lo schermo da duplicare."
        ],
        "屏幕采集已停止。%@": [
            "Screen capture stopped. %@", "螢幕擷取已停止。%@", "画面のキャプチャが停止しました。%@", "화면 캡처가 중지되었습니다. %@",
            "Capture d’écran arrêtée. %@",
            "Se ha detenido la captura de pantalla. %@",
            "Bildschirmaufnahme beendet. %@",
            "A captura de tela foi interrompida. %@",
            "Acquisizione dello schermo interrotta. %@"
        ],
        "扩展屏画面已中断。": [
            "The extended display feed was interrupted.", "延伸顯示器的畫面已中斷。", "拡張画面の映像が途切れました。", "확장 화면의 영상이 중단되었습니다.",
            "Le flux vidéo de l’écran étendu a été interrompu.",
            "Se ha interrumpido la imagen de la pantalla ampliada.",
            "Die Übertragung des erweiterten Displays wurde unterbrochen.",
            "A transmissão da tela estendida foi interrompida.",
            "Il flusso video dello schermo esteso si è interrotto."
        ],
        "扩展屏未提供 1920 × 1080 的 BGRA 画面。": [
            "The extended display didn’t supply 1920 × 1080 BGRA frames.",
            "延伸顯示器未提供 1920 × 1080 的 BGRA 畫面。",
            "拡張画面から 1920 × 1080 の BGRA 映像を取得できませんでした。",
            "확장 화면에서 1920 × 1080 BGRA 프레임을 받지 못했습니다.",
            "L’écran étendu n’a pas fourni d’images BGRA en 1920 × 1080.",
            "La pantalla ampliada no ha enviado fotogramas BGRA de 1920 × 1080.",
            "Das erweiterte Display hat keine BGRA-Bilder mit 1920 × 1080 geliefert.",
            "A tela estendida não forneceu quadros BGRA de 1920 × 1080.",
            "Lo schermo esteso non ha fornito fotogrammi BGRA a 1920 × 1080."
        ],
        "系统返回了另一块屏幕的画面，映桥已阻止输出。": [
            "FrameBridge blocked output because macOS sent frames from a different display.",
            "系統傳回另一個螢幕的畫面，映橋已阻止輸出。",
            "macOS が別の画面の映像を返したため、FrameBridge が出力をブロックしました。",
            "macOS가 다른 화면의 영상을 반환하여 FrameBridge가 출력을 차단했습니다.",
            "FrameBridge a bloqué la sortie car macOS a envoyé les images d’un autre écran.",
            "FrameBridge ha bloqueado la salida porque macOS ha enviado imágenes de otra pantalla.",
            "FrameBridge hat die Ausgabe blockiert, weil macOS Bilder von einem anderen Display gesendet hat.",
            "O FrameBridge bloqueou a saída porque o macOS enviou imagens de outra tela.",
            "FrameBridge ha bloccato l’uscita perché macOS ha inviato immagini di un altro schermo."
        ],
        "无法建立独立屏采集缓冲。": [
            "Couldn’t create the capture buffer for the extended display.",
            "無法建立獨立顯示器的擷取緩衝區。",
            "拡張画面のキャプチャ用バッファを作成できませんでした。",
            "확장 화면의 캡처 버퍼를 만들 수 없습니다.",
            "Impossible de créer la mémoire tampon de capture pour l’écran étendu.",
            "No se ha podido crear el búfer de captura de la pantalla ampliada.",
            "Der Aufnahmepuffer für das erweiterte Display konnte nicht erstellt werden.",
            "Não foi possível criar o buffer de captura da tela estendida.",
            "Impossibile creare il buffer di acquisizione per lo schermo esteso."
        ],
        "映桥扩展屏采集超时，正在重新连接。": [
            "Capture of the FrameBridge display timed out. Reconnecting.",
            "擷取映橋延伸顯示器時逾時，正在重新連線。",
            "FrameBridge の拡張画面のキャプチャがタイムアウトしました。再接続しています。",
            "FrameBridge 확장 화면 캡처 시간이 초과되었습니다. 다시 연결하고 있습니다.",
            "Délai de capture de l’écran FrameBridge dépassé. Reconnexion en cours.",
            "Se ha agotado el tiempo de captura de la pantalla de FrameBridge. Reconectando.",
            "Zeitlimit bei der Aufnahme des FrameBridge-Displays überschritten. Verbindung wird wiederhergestellt.",
            "O tempo de captura da tela do FrameBridge se esgotou. Reconectando.",
            "Tempo scaduto per l’acquisizione dello schermo di FrameBridge. Riconnessione in corso."
        ],
        "无法分配镜像输出缓冲区。": [
            "Couldn’t allocate the mirror output buffer.", "無法配置鏡像輸出緩衝區。", "ミラーリング出力用のバッファを確保できませんでした。", "미러링 출력 버퍼를 할당할 수 없습니다.",
            "Impossible d’allouer la mémoire tampon de sortie pour la recopie.",
            "No se ha podido asignar el búfer de salida para la duplicación.",
            "Der Ausgabepuffer für die Spiegelung konnte nicht reserviert werden.",
            "Não foi possível alocar o buffer de saída do espelhamento.",
            "Impossibile allocare il buffer di uscita per la duplicazione."
        ],
        "无法使用所选刷新率创建扩展屏。": [
            "Couldn’t create an extended display at the selected refresh rate.",
            "無法使用所選更新頻率建立延伸顯示器。",
            "選択したリフレッシュレートで拡張ディスプレイを作成できませんでした。",
            "선택한 재생률로 확장 디스플레이를 만들 수 없습니다.",
            "Impossible de créer un écran étendu à la fréquence de rafraîchissement choisie.",
            "No se ha podido crear una pantalla ampliada con la frecuencia de actualización elegida.",
            "Das erweiterte Display konnte mit der gewählten Bildwiederholrate nicht erstellt werden.",
            "Não foi possível criar a tela estendida com a taxa de atualização selecionada.",
            "Impossibile creare uno schermo esteso con la frequenza di aggiornamento scelta."
        ],
        "请先连接并启用 Mac 主显示器。": [
            "Connect and enable your Mac’s main display first.",
            "請先連接並啟用 Mac 的主顯示器。",
            "先に Mac のメインディスプレイを接続して有効にしてください。",
            "먼저 Mac의 메인 디스플레이를 연결하고 활성화하세요.",
            "Connectez et activez d’abord l’écran principal du Mac.",
            "Primero conecta y activa la pantalla principal del Mac.",
            "Verbinde und aktiviere zuerst das Hauptdisplay deines Mac.",
            "Primeiro, conecte e ative a tela principal do Mac.",
            "Prima collega e attiva lo schermo principale del Mac."
        ],
        "当前 macOS 的虚拟显示器接口与映桥不兼容。": [
            "FrameBridge can’t create a virtual display on this version of macOS.",
            "此版本 macOS 的虛擬顯示器功能與映橋不相容。",
            "このバージョンの macOS では FrameBridge の仮想ディスプレイを作成できません。",
            "이 macOS 버전에서 FrameBridge의 가상 디스플레이를 만들 수 없습니다.",
            "FrameBridge ne peut pas créer d’écran virtuel sur cette version de macOS.",
            "FrameBridge no puede crear una pantalla virtual en esta versión de macOS.",
            "FrameBridge kann unter dieser macOS-Version kein virtuelles Display erstellen.",
            "O FrameBridge não pode criar uma tela virtual nesta versão do macOS.",
            "FrameBridge non può creare uno schermo virtuale con questa versione di macOS."
        ],
        "macOS 无法建立 1080p 显示模式。": [
            "macOS couldn’t create a 1080p display mode.",
            "macOS 無法建立 1080p 顯示模式。",
            "macOS で 1080p 表示モードを作成できませんでした。",
            "macOS에서 1080p 디스플레이 모드를 만들 수 없습니다.",
            "macOS n’a pas pu créer de mode d’affichage 1080p.",
            "macOS no ha podido crear un modo de pantalla de 1080p.",
            "macOS konnte keinen 1080p-Anzeigemodus erstellen.",
            "O macOS não conseguiu criar um modo de exibição em 1080p.",
            "macOS non ha potuto creare una modalità di visualizzazione a 1080p."
        ],
        "macOS 未能启用映桥扩展屏，请稍后重试。": [
            "macOS couldn’t enable the FrameBridge display. Try again later.",
            "macOS 無法啟用映橋延伸顯示器。請稍後再試。",
            "macOS で FrameBridge の拡張画面を有効にできませんでした。しばらくしてからやり直してください。",
            "macOS에서 FrameBridge 확장 디스플레이를 활성화하지 못했습니다. 잠시 후 다시 시도하세요.",
            "macOS n’a pas pu activer l’écran étendu de FrameBridge. Réessayez plus tard.",
            "macOS no ha podido activar la pantalla ampliada de FrameBridge. Inténtalo más tarde.",
            "macOS konnte das erweiterte FrameBridge-Display nicht aktivieren. Versuche es später erneut.",
            "O macOS não conseguiu ativar a tela estendida do FrameBridge. Tente novamente mais tarde.",
            "macOS non ha potuto attivare lo schermo esteso di FrameBridge. Riprova più tardi."
        ],
        "创建扩展屏失败（%@）。": [
            "Couldn’t create the extended display (%@).", "建立延伸顯示器失敗（%@）。", "拡張ディスプレイを作成できませんでした（%@）。", "확장 디스플레이를 만들 수 없습니다(%@).",
            "Impossible de créer l’écran étendu (%@).",
            "No se ha podido crear la pantalla ampliada (%@).",
            "Das erweiterte Display konnte nicht erstellt werden (%@).",
            "Não foi possível criar a tela estendida (%@).",
            "Impossibile creare lo schermo esteso (%@)."
        ]
    ]
}
