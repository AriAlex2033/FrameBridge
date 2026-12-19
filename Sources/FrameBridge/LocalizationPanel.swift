extension L10n {
    // Only the marketing version belongs in the panel, in every language.
    static func versionLabel(_ info: [String: Any]?) -> String {
        let version = (info?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text("映桥") + " " + (version.isEmpty ? text("开发版") : version)
    }

    static let panelStrings: [String: [String]] = [
        "映桥": [
            "FrameBridge", "映橋", "FrameBridge", "FrameBridge",
            "FrameBridge", "FrameBridge", "FrameBridge", "FrameBridge", "FrameBridge"
        ],
        "切换时保留扩展屏": [
            "Keep extended desktop between modes", "切換時保留延伸顯示器",
            "切り替え時に拡張画面を維持", "모드 전환 시 확장 화면 유지",
            "Conserver le bureau étendu entre les modes", "Conservar el escritorio ampliado al cambiar",
            "Erweiterten Schreibtisch beim Wechsel behalten", "Manter a tela estendida ao alternar", "Mantieni la scrivania estesa al cambio di modalità"
        ],
        "减少切换时的闪黑。未显示扩展屏时，指针和窗口仍可移入。": [
            "Reduce black flashes. The pointer and windows can still enter the hidden desktop.",
            "減少切換時的閃黑。指標和視窗仍可移入未顯示的延伸桌面。",
            "暗転を軽減します。非表示の拡張画面にもポインタとウインドウを移動できます。",
            "화면 깜박임을 줄입니다. 숨겨진 화면에도 포인터와 창이 이동할 수 있습니다.",
            "Réduit les écrans noirs. Le pointeur et les fenêtres peuvent toujours entrer sur le bureau masqué.",
            "Reduce los parpadeos. El puntero y las ventanas pueden entrar en el escritorio oculto.",
            "Reduziert Schwarzblenden. Zeiger und Fenster können weiterhin auf den ausgeblendeten Schreibtisch gelangen.",
            "Reduz flashes pretos. O cursor e as janelas ainda podem entrar na tela oculta.",
            "Riduce i lampi neri. Il puntatore e le finestre possono ancora entrare nella scrivania nascosta."
        ],
        "开发版": [
            "Development", "開發版", "開発版", "개발 버전",
            "Version de développement",
            "Versión de desarrollo",
            "Entwicklungsversion",
            "Versão de desenvolvimento",
            "Versione di sviluppo"
        ],
        "色彩设置": [
            "Color Settings", "色彩設定", "カラー設定", "색상 설정",
            "Réglages des couleurs", "Ajustes de color", "Farbeinstellungen", "Ajustes de cor", "Impostazioni colore"
        ],
        "映桥输出 · 1920 × 1080 SDR": [
            "Output · 1920 × 1080 SDR", "映橋輸出 · 1920 × 1080 SDR", "出力 · 1920 × 1080 SDR", "출력 · 1920 × 1080 SDR",
            "Sortie · 1920 × 1080 SDR",
            "Salida · 1920 × 1080 SDR",
            "Ausgabe · 1920 × 1080 SDR",
            "Saída · 1920 × 1080 SDR",
            "Uscita · 1920 × 1080 SDR"
        ],
        "未连接上屏卡": [
            "No device connected", "未連接輸出裝置", "デバイス未接続", "연결된 장치 없음",
            "Aucun appareil connecté",
            "Ningún dispositivo conectado",
            "Kein Gerät verbunden",
            "Nenhum dispositivo conectado",
            "Nessun dispositivo collegato"
        ],
        "等待镜像 · %@": [
            "Waiting to mirror · %@", "等待鏡像 · %@", "ミラーリング待機中 · %@", "미러링 대기 중 · %@",
            "Recopie en attente · %@", "Duplicación en espera · %@", "Spiegelung ausstehend · %@",
            "Espelhamento em espera · %@", "Duplicazione in attesa · %@"
        ],
        "取消等待镜像": [
            "Cancel pending mirroring", "取消等待鏡像", "ミラーリングの待機を取り消す", "미러링 대기 취소",
            "Annuler la recopie en attente", "Cancelar duplicación pendiente", "Ausstehende Spiegelung abbrechen",
            "Cancelar espelhamento pendente", "Annulla duplicazione in attesa"
        ],
        "本次输出 · 迟到 %@ · 丢帧 %@ · 跳过 %@": [
            "Session · Late %@ · Dropped %@ · Skipped %@",
            "本次輸出 · 遲到 %@ · 掉幀 %@ · 略過 %@",
            "今回の出力 · 遅延 %@ · 欠落 %@ · スキップ %@",
            "현재 출력 · 지연 %@ · 누락 %@ · 건너뜀 %@",
            "Session · En retard %@ · Perdues %@ · Sautées %@",
            "Sesión · Tardíos %@ · Perdidos %@ · Omitidos %@",
            "Sitzung · Verspätet %@ · Verworfen %@ · Übersprungen %@",
            "Sessão · Atrasados %@ · Perdidos %@ · Ignorados %@",
            "Sessione · In ritardo %@ · Persi %@ · Saltati %@"
        ],
        "%@（其中启动 %@）": [
            "%@ (%@ at startup)", "%@（其中啟動 %@）", "%@（うち開始時 %@）", "%@ (시작 시 %@ 포함)",
            "%@ (dont %@ au démarrage)", "%@ (%@ al iniciar)", "%@ (davon %@ beim Start)",
            "%@ (%@ ao iniciar)", "%@ (di cui %@ all’avvio)"
        ],
        "打开面板": [
            "Open Panel", "打開面板", "パネルを開く", "패널 열기",
            "Ouvrir le panneau", "Abrir panel", "Fenster öffnen", "Abrir painel", "Apri pannello"
        ],
        "关闭面板": [
            "Close Panel", "關閉面板", "パネルを閉じる", "패널 닫기",
            "Fermer le panneau", "Cerrar panel", "Fenster schließen", "Fechar painel", "Chiudi pannello"
        ],
        "关闭窗口后，映桥仍在菜单栏运行。点击菜单栏图标可重新打开，拖动窗口顶部可移动窗口。": [
            "FrameBridge stays in the menu bar when you close this window. Click the menu bar icon to reopen it. Drag the top of the window to move it.",
            "關閉視窗後，映橋仍會在選單列執行。按一下選單列圖像即可重新開啟視窗。拖移視窗頂端即可移動視窗。",
            "ウインドウを閉じても、FrameBridge はメニューバーで動作し続けます。メニューバーのアイコンをクリックすると再び開きます。ウインドウの上部をドラッグすると移動できます。",
            "윈도우를 닫아도 FrameBridge는 메뉴 막대에서 계속 실행됩니다. 메뉴 막대 아이콘을 클릭하면 윈도우가 다시 열립니다. 윈도우 상단을 드래그하면 위치를 옮길 수 있습니다.",
            "FrameBridge reste actif dans la barre des menus quand vous fermez la fenêtre. Cliquez sur son icône pour rouvrir la fenêtre. Faites glisser le haut de la fenêtre pour la déplacer.",
            "Al cerrar la ventana, FrameBridge sigue activo en la barra de menús. Haz clic en su icono para abrirla de nuevo. Arrastra la parte superior de la ventana para moverla.",
            "Nach dem Schließen des Fensters läuft FrameBridge in der Menüleiste weiter. Klicke dort auf das Symbol, um das Fenster wieder zu öffnen. Ziehe das Fenster am oberen Rand, um es zu verschieben.",
            "Ao fechar a janela, o FrameBridge continua ativo na barra de menus. Clique no ícone da barra de menus para reabri-la. Arraste a janela pela parte superior para movê-la.",
            "Quando chiudi la finestra, FrameBridge rimane attivo nella barra dei menu. Fai clic sull’icona nella barra dei menu per riaprirla. Trascina la finestra dalla parte superiore per spostarla."
        ],
        "知道了": [
            "Got It", "知道了", "了解", "확인",
            "Compris", "Entendido", "Verstanden", "Entendi", "Ho capito"
        ],
        "出现黑帧时请关闭": [
            "Turn off if black frames appear", "若出現黑幀，請關閉此選項", "黒いフレームが出る場合はオフにしてください", "검은 프레임이 나타나면 끄세요",
            "Désactivez cette option si des images noires apparaissent",
            "Desactiva esta opción si ves fotogramas negros",
            "Bei schwarzen Einzelbildern deaktivieren",
            "Desative se aparecerem quadros pretos",
            "Disattiva se compaiono fotogrammi neri"
        ],
        "语言…": [
            "Language…", "語言…", "言語…", "언어…",
            "Langue…", "Idioma…", "Sprache…", "Idioma…", "Lingua…"
        ],
        "关闭面板，保留菜单栏图标": [
            "Close the panel and keep the menu bar icon", "關閉面板，保留選單列圖像", "メニューバーのアイコンを残してパネルを閉じます", "메뉴 막대 아이콘을 유지하고 패널 닫기",
            "Fermer le panneau et garder l’icône dans la barre des menus",
            "Cerrar el panel y mantener el icono en la barra de menús",
            "Fenster schließen und Symbol in der Menüleiste behalten",
            "Fechar o painel e manter o ícone na barra de menus",
            "Chiudi il pannello e mantieni l’icona nella barra dei menu"
        ],
        "更多选项": [
            "More Options", "更多選項", "その他のオプション", "추가 옵션",
            "Plus d’options", "Más opciones", "Weitere Optionen", "Mais opções", "Altre opzioni"
        ],
        "设置与测试": [
            "Settings and tests", "設定與測試", "設定とテスト", "설정 및 테스트",
            "Réglages et tests", "Ajustes y pruebas", "Einstellungen und Tests", "Ajustes e testes", "Impostazioni e test"
        ],
        "语言": [
            "Language", "語言", "言語", "언어",
            "Langue", "Idioma", "Sprache", "Idioma", "Lingua"
        ],
        "跟随系统": [
            "System Default", "跟隨系統", "システムに合わせる", "시스템 설정 따르기",
            "Langue du système", "Idioma del sistema", "Systemsprache", "Idioma do sistema", "Lingua di sistema"
        ],
        "随达芬奇启动和退出自动切换": [
            "Switch automatically with Resolve", "隨達芬奇啟動和結束自動切換", "Resolve の起動と終了に合わせて切り替える", "Resolve 실행 및 종료 시 자동 전환",
            "Changer de mode automatiquement avec Resolve",
            "Cambiar de modo automáticamente con Resolve",
            "Automatisch mit Resolve umschalten",
            "Alternar automaticamente com o Resolve",
            "Cambia modalità automaticamente con Resolve"
        ],
        "优先低延迟": [
            "Prefer Low Latency", "優先低延遲", "低遅延を優先", "낮은 지연 시간 우선",
            "Privilégier une faible latence",
            "Priorizar baja latencia",
            "Geringe Latenz bevorzugen",
            "Priorizar baixa latência",
            "Dai priorità alla bassa latenza"
        ],
        "50 fps 及以上减少一帧缓冲。画质不变，高负载下可能出现卡顿。": [
            "Uses one fewer buffered frame at 50 fps and above. Image quality stays the same. Heavy workloads may cause stutter.",
            "50 fps 以上減少一幀緩衝。畫質不變，高負載時可能出現頓挫。",
            "50 fps 以上ではバッファを 1 フレーム減らします。画質は変わりませんが、高負荷時にコマ落ちする場合があります。",
            "50 fps 이상에서 버퍼를 한 프레임 줄입니다. 화질은 유지되지만 부하가 높으면 끊길 수 있습니다.",
            "À partir de 50 i/s, une image de moins est mise en mémoire tampon. La qualité reste identique. Une charge élevée peut provoquer des saccades.",
            "A partir de 50 fps, el búfer almacena un fotograma menos. La calidad de imagen se mantiene. Con mucha carga, la imagen puede dar saltos.",
            "Ab 50 fps wird ein Bild weniger gepuffert. Die Bildqualität bleibt gleich. Bei hoher Auslastung kann das Bild ruckeln.",
            "A partir de 50 fps, o buffer armazena um quadro a menos. A qualidade da imagem é mantida. Sob carga intensa, a imagem pode travar brevemente.",
            "Da 50 fps in su, il buffer contiene un fotogramma in meno. La qualità rimane invariata. Con carichi elevati, il video potrebbe procedere a scatti."
        ],
        "扩展屏 HiDPI（960 × 540）": [
            "HiDPI for Extended Display (960 × 540)", "延伸顯示器 HiDPI（960 × 540）", "拡張画面の HiDPI（960 × 540）", "확장 화면 HiDPI (960 × 540)",
            "HiDPI sur l’écran étendu (960 × 540)",
            "HiDPI en pantalla ampliada (960 × 540)",
            "HiDPI für erweitertes Display (960 × 540)",
            "HiDPI na tela estendida (960 × 540)",
            "HiDPI sullo schermo esteso (960 × 540)"
        ],
        "以两倍像素渲染，界面放大，信号仍为 1920 × 1080。切换时扩展屏会重连。": [
            "Enlarge the interface at 2× while keeping 1920 × 1080 output. The display will reconnect.",
            "以兩倍像素算繪，介面放大，訊號仍為 1920 × 1080。切換時延伸顯示器會重新連接。",
            "表示を 2 倍に拡大し、出力は 1920 × 1080 に保ちます。切り替えると画面が再接続されます。",
            "화면을 2배로 확대하고 1920 × 1080 출력을 유지합니다. 전환 시 화면이 다시 연결됩니다.",
            "Agrandit l’interface à 2× tout en conservant la sortie en 1920 × 1080. L’écran étendu se reconnecte au changement de réglage.",
            "Amplía la interfaz al doble y mantiene la salida en 1920 × 1080. La pantalla ampliada se vuelve a conectar al cambiar este ajuste.",
            "Vergrößert die Oberfläche auf das Doppelte. Die Ausgabe bleibt bei 1920 × 1080. Beim Umschalten wird das erweiterte Display neu verbunden.",
            "Amplia a interface em 2× e mantém a saída em 1920 × 1080. A tela estendida é reconectada ao alterar este ajuste.",
            "Ingrandisce l’interfaccia di 2× mantenendo l’uscita a 1920 × 1080. Lo schermo esteso si ricollega quando cambi l’impostazione."
        ],
        "全屏菜单栏": [
            "Menu Bar in Full Screen", "全螢幕選單列", "フルスクリーン時のメニューバー", "전체 화면 메뉴 막대",
            "Barre des menus en plein écran", "Barra de menús en pantalla completa", "Menüleiste im Vollbild",
            "Barra de menus em tela cheia", "Barra dei menu a tutto schermo"
        ],
        "全屏时自动隐藏": [
            "Automatically Hide in Full Screen", "全螢幕時自動隱藏", "フルスクリーン時に自動的に隠す", "전체 화면에서 자동으로 가리기",
            "Masquer automatiquement en plein écran", "Ocultar automáticamente en pantalla completa",
            "Im Vollbild automatisch ausblenden", "Ocultar automaticamente em tela cheia",
            "Nascondi automaticamente a tutto schermo"
        ],
        "此设置适用于所有显示器上的全屏窗口。将指针移到屏幕最顶边显示菜单栏，移出菜单区域后自动收起。": [
            "This setting applies to full-screen windows on all displays. Move the pointer to the top edge of the screen to show the menu bar. It hides when the pointer leaves the menu area.",
            "此設定適用於所有顯示器上的全螢幕視窗。將指標移到螢幕最上緣即可顯示選單列，移出選單區域後會自動隱藏。",
            "すべてのディスプレイのフルスクリーンウインドウに適用されます。ポインタを画面の上端に移動するとメニューバーが表示され、メニュー領域から離すと自動的に隠れます。",
            "모든 디스플레이의 전체 화면 윈도우에 적용됩니다. 포인터를 화면 맨 위 가장자리로 옮기면 메뉴 막대가 나타나고 메뉴 영역을 벗어나면 자동으로 사라집니다.",
            "Ce réglage s’applique aux fenêtres en plein écran sur tous les écrans. Placez le pointeur au bord supérieur de l’écran pour afficher la barre des menus. Elle se masque dès que le pointeur quitte la zone des menus.",
            "Este ajuste afecta a las ventanas a pantalla completa en todas las pantallas. Lleva el puntero al borde superior para mostrar la barra de menús. Se oculta al salir de la zona de menús.",
            "Diese Einstellung gilt für Vollbildfenster auf allen Displays. Bewege den Zeiger an den oberen Bildschirmrand, um die Menüleiste einzublenden. Sie verschwindet, wenn der Zeiger den Menübereich verlässt.",
            "Este ajuste vale para as janelas em tela cheia em todos os monitores. Mova o ponteiro até a borda superior da tela para mostrar a barra de menus. Ela se oculta quando o ponteiro sai da área dos menus.",
            "L’impostazione vale per le finestre a tutto schermo su tutti gli schermi. Sposta il puntatore sul bordo superiore per mostrare la barra dei menu. La barra si nasconde quando il puntatore esce dall’area dei menu."
        ],
        "重新载入菜单栏…": [
            "Reload Menu Bar…", "重新載入選單列…", "メニューバーを再読み込み…", "메뉴 막대 다시 로드…",
            "Recharger la barre des menus…", "Volver a cargar la barra de menús…", "Menüleiste neu laden…",
            "Recarregar a barra de menus…", "Ricarica la barra dei menu…"
        ],
        "重新载入菜单栏？": [
            "Reload the menu bar?", "要重新載入選單列嗎？", "メニューバーを再読み込みしますか？", "메뉴 막대를 다시 로드하시겠습니까?",
            "Recharger la barre des menus ?", "¿Volver a cargar la barra de menús?", "Menüleiste neu laden?",
            "Recarregar a barra de menus?", "Vuoi ricaricare la barra dei menu?"
        ],
        "如果菜单栏卡在顶部，可以重新载入。所有屏幕的菜单栏会短暂消失，打开的菜单会关闭。": [
            "If the menu bar stays at the top of the screen, you can reload it. The menu bar will briefly disappear on all displays, and any open menus will close.",
            "如果選單列停在螢幕頂端無法隱藏，可以重新載入。所有螢幕的選單列會短暫消失，已打開的選單會關閉。",
            "メニューバーが画面上部に表示されたままの場合は、再読み込みできます。すべての画面でメニューバーが一時的に消え、開いているメニューが閉じます。",
            "메뉴 막대가 화면 상단에서 사라지지 않으면 다시 로드할 수 있습니다. 모든 화면에서 메뉴 막대가 잠시 사라지고 열려 있는 메뉴가 닫힙니다.",
            "Si la barre des menus reste bloquée en haut de l’écran, vous pouvez la recharger. Elle disparaîtra brièvement de tous les écrans et les menus ouverts se fermeront.",
            "Si la barra de menús se queda fija en la parte superior, puedes volver a cargarla. Desaparecerá unos instantes de todas las pantallas y se cerrarán los menús abiertos.",
            "Wenn die Menüleiste am oberen Bildschirmrand sichtbar bleibt, kannst du sie neu laden. Sie verschwindet kurz auf allen Displays und geöffnete Menüs werden geschlossen.",
            "Se a barra de menus ficar presa no topo da tela, você pode recarregá-la. Ela desaparecerá por alguns instantes de todas as telas e os menus abertos serão fechados.",
            "Se la barra dei menu rimane bloccata in alto, puoi ricaricarla. Scomparirà per un attimo da tutti gli schermi e i menu aperti si chiuderanno."
        ],
        "重新载入": [
            "Reload", "重新載入", "再読み込み", "다시 로드",
            "Recharger", "Volver a cargar", "Neu laden", "Recarregar", "Ricarica"
        ],
        "取消": [
            "Cancel", "取消", "キャンセル", "취소",
            "Annuler", "Cancelar", "Abbrechen", "Cancelar", "Annulla"
        ],
        "菜单栏已重新载入。请重新进入全屏。": [
            "The menu bar has reloaded. Enter full screen again.",
            "已重新載入選單列。請重新進入全螢幕模式。",
            "メニューバーを再読み込みしました。もう一度フルスクリーンにしてください。",
            "메뉴 막대를 다시 로드했습니다. 전체 화면 모드로 다시 전환하세요.",
            "La barre des menus a été rechargée. Repassez en plein écran.",
            "Se ha vuelto a cargar la barra de menús. Vuelve al modo de pantalla completa.",
            "Die Menüleiste wurde neu geladen. Wechsle erneut in den Vollbildmodus.",
            "A barra de menus foi recarregada. Entre novamente no modo de tela cheia.",
            "La barra dei menu è stata ricaricata. Torna alla modalità a tutto schermo."
        ],
        "无法重新载入菜单栏。请稍后重试。": [
            "Couldn’t reload the menu bar. Try again later.",
            "無法重新載入選單列。請稍後再試。",
            "メニューバーを再読み込みできませんでした。しばらくしてからもう一度お試しください。",
            "메뉴 막대를 다시 로드할 수 없습니다. 나중에 다시 시도하세요.",
            "Impossible de recharger la barre des menus. Réessayez plus tard.",
            "No se ha podido volver a cargar la barra de menús. Inténtalo de nuevo más tarde.",
            "Die Menüleiste konnte nicht neu geladen werden. Versuche es später erneut.",
            "Não foi possível recarregar a barra de menus. Tente novamente mais tarde.",
            "Impossibile ricaricare la barra dei menu. Riprova più tardi."
        ],
        "未能更新设置。请在系统设置中检查菜单栏选项。": [
            "Couldn’t update the setting. Check the Menu Bar options in System Settings.",
            "無法更新設定。請在「系統設定」中檢查「選單列」選項。",
            "設定を更新できませんでした。「システム設定」で「メニューバー」のオプションを確認してください。",
            "설정을 업데이트할 수 없습니다. 시스템 설정에서 메뉴 막대 옵션을 확인하세요.",
            "Impossible de modifier ce réglage. Vérifiez les options de la barre des menus dans Réglages Système.",
            "No se ha podido actualizar el ajuste. Revisa las opciones de la barra de menús en Ajustes del Sistema.",
            "Die Einstellung konnte nicht geändert werden. Prüfe die Optionen für die Menüleiste in den Systemeinstellungen.",
            "Não foi possível atualizar o ajuste. Confira as opções da barra de menus nos Ajustes do Sistema.",
            "Impossibile aggiornare l’impostazione. Controlla le opzioni della barra dei menu in Impostazioni di Sistema."
        ],
        "结束双屏延迟测试": [
            "End Latency Test", "結束雙螢幕延遲測試", "遅延テストを終了", "지연 시간 테스트 종료",
            "Terminer le test de latence",
            "Finalizar prueba de latencia",
            "Latenztest beenden",
            "Encerrar teste de latência",
            "Termina test di latenza"
        ],
        "双屏延迟测试…": [
            "Dual-Display Latency Test…", "雙螢幕延遲測試…", "2 画面の遅延テスト…", "두 화면 지연 시간 테스트…",
            "Test de latence sur deux écrans…",
            "Prueba de latencia en dos pantallas…",
            "Latenztest mit zwei Displays…",
            "Teste de latência com duas telas…",
            "Test di latenza su due schermi…"
        ],
        "双屏延迟测试（需开启扩展屏）": [
            "Latency Test (Extend required)", "雙螢幕延遲測試（需開啟延伸顯示器）", "遅延テスト（拡張画面が必要）", "지연 시간 테스트(확장 화면 필요)",
            "Test de latence (écran étendu requis)",
            "Prueba de latencia (requiere ampliar la pantalla)",
            "Latenztest (erweitertes Display erforderlich)",
            "Teste de latência (requer tela estendida)",
            "Test di latenza (richiede schermo esteso)"
        ],
        "测试图": [
            "Test Pattern", "測試圖", "テストパターン", "테스트 패턴",
            "Mire", "Patrón de prueba", "Testbild", "Padrão de teste", "Monoscopio"
        ],
        "排列显示器…": [
            "Arrange Displays…", "排列顯示器…", "ディスプレイを配置…", "디스플레이 정렬…",
            "Organiser les écrans…", "Organizar pantallas…", "Displays anordnen…", "Organizar telas…", "Disponi schermi…"
        ],
        "刷新设备状态": [
            "Refresh Device Status", "重新整理裝置狀態", "デバイスの状態を更新", "장치 상태 새로 고침",
            "Actualiser l’état de l’appareil",
            "Actualizar estado del dispositivo",
            "Gerätestatus aktualisieren",
            "Atualizar estado do dispositivo",
            "Aggiorna stato del dispositivo"
        ],
        "退出映桥": [
            "Quit FrameBridge", "結束映橋", "FrameBridge を終了", "FrameBridge 종료",
            "Quitter FrameBridge", "Salir de FrameBridge", "FrameBridge beenden", "Encerrar FrameBridge", "Esci da FrameBridge"
        ],
        "工作模式": [
            "Output Mode", "輸出模式", "出力モード", "출력 모드",
            "Mode de sortie", "Modo de salida", "Ausgabemodus", "Modo de saída", "Modalità di uscita"
        ],
        "扩展屏": [
            "Extend", "延伸", "拡張", "확장",
            "Étendre", "Ampliar", "Erweitern", "Estender", "Estendi"
        ],
        "镜像": [
            "Mirror", "鏡像", "ミラー", "미러링",
            "Recopier", "Duplicar", "Spiegeln", "Espelhar", "Duplica"
        ],
        "达芬奇": [
            "Resolve", "達芬奇", "Resolve", "Resolve",
            "Resolve", "Resolve", "Resolve", "Resolve", "Resolve"
        ],
        "手动输出独立扩展屏": [
            "Use an independent desktop", "使用獨立延伸顯示器", "独立した拡張画面を使用します", "독립된 확장 화면 사용",
            "Utiliser un bureau indépendant",
            "Usar un escritorio independiente",
            "Eigenen Schreibtisch verwenden",
            "Usar uma mesa independente",
            "Usa una scrivania separata"
        ],
        "停止扩展并释放上屏卡": [
            "Stop output and release the device for Resolve",
            "停止輸出，讓達芬奇使用裝置",
            "出力を停止して Resolve にデバイスを明け渡します",
            "출력을 중지하고 Resolve에서 장치를 사용하도록 허용",
            "Arrêter la sortie et libérer l’appareil pour Resolve",
            "Detener la salida y liberar el dispositivo para Resolve",
            "Ausgabe stoppen und Gerät für Resolve freigeben",
            "Parar a saída e liberar o dispositivo para o Resolve",
            "Interrompi l’uscita e libera il dispositivo per Resolve"
        ],
        "选择要镜像的屏幕": [
            "Choose a display to mirror", "選擇要鏡像的螢幕", "ミラーリングする画面を選択", "미러링할 화면 선택",
            "Choisir l’écran à recopier",
            "Elegir la pantalla que se va a duplicar",
            "Display zum Spiegeln auswählen",
            "Escolher a tela a espelhar",
            "Scegli lo schermo da duplicare"
        ],
        "没有可用的显示器": [
            "No displays available", "沒有可用的顯示器", "使用可能な画面がありません", "사용 가능한 디스플레이 없음",
            "Aucun écran disponible",
            "No hay pantallas disponibles",
            "Keine Displays verfügbar",
            "Nenhuma tela disponível",
            "Nessuno schermo disponibile"
        ],
        "显示器设置…": [
            "Display Settings…", "顯示器設定…", "ディスプレイ設定…", "디스플레이 설정…",
            "Réglages Moniteurs…", "Ajustes de pantallas…", "Displayeinstellungen…", "Ajustes de telas…", "Impostazioni schermi…"
        ],
        "扩展屏帧率": [
            "Frame Rate", "延伸顯示器影格率", "フレームレート", "프레임률",
            "Fréquence d’images", "Frecuencia de fotogramas", "Bildrate", "Taxa de quadros", "Frequenza fotogrammi"
        ],
        "输出时显示上屏卡状态。": [
            "The signal format appears during output.", "輸出時顯示訊號格式。", "出力中は信号形式が表示されます。", "출력 중에 신호 형식이 표시됩니다.",
            "Le format du signal s’affiche pendant la sortie.",
            "El formato de la señal se muestra durante la salida.",
            "Bei aktiver Ausgabe wird das Signalformat angezeigt.",
            "O formato do sinal aparece durante a saída.",
            "Il formato del segnale è visibile quando l’uscita è attiva."
        ],
        "自动": [
            "Auto", "自動", "自動", "자동",
            "Auto", "Auto", "Auto", "Auto", "Auto"
        ],
        "达芬奇启动时让出设备，退出后恢复扩展屏。": [
            "Release the device when Resolve opens and restore the extended display when it quits.",
            "達芬奇啟動時讓出裝置，結束後恢復延伸顯示器。",
            "Resolve の起動時にデバイスを解放し、終了時に拡張画面を復元します。",
            "Resolve가 실행되면 장치를 해제하고 종료되면 확장 화면을 복원합니다.",
            "Libérer l’appareil à l’ouverture de Resolve et rétablir l’écran étendu à sa fermeture.",
            "Liberar el dispositivo al abrir Resolve y restaurar la pantalla ampliada al salir.",
            "Gerät beim Start von Resolve freigeben und erweitertes Display beim Beenden wiederherstellen.",
            "Liberar o dispositivo ao abrir o Resolve e restaurar a tela estendida ao encerrá-lo.",
            "Libera il dispositivo all’avvio di Resolve e ripristina lo schermo esteso all’uscita."
        ],
        "设置屏幕录制权限…": [
            "Set Up Screen Recording…", "設定螢幕錄製權限…", "画面収録の権限を設定…", "화면 기록 권한 설정…",
            "Autoriser l’enregistrement de l’écran…",
            "Configurar grabación de pantalla…",
            "Bildschirmaufnahme erlauben…",
            "Permitir gravação da tela…",
            "Consenti registrazione schermo…"
        ],
        "向 UltraStudio 输出实时画面": [
            "Live output to UltraStudio", "即時輸出到 UltraStudio", "UltraStudio にライブ出力中", "UltraStudio로 실시간 출력",
            "Sortie en direct vers UltraStudio",
            "Salida en directo a UltraStudio",
            "Live-Ausgabe an UltraStudio",
            "Saída ao vivo para o UltraStudio",
            "Uscita in tempo reale su UltraStudio"
        ]
    ]
}
