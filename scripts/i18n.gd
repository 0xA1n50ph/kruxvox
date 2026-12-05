extends RefCounted
## Idiomas da interface. Os textos do código estão em português e servem de chave
## (msgid); aqui fica a tradução para inglês, registrada no TranslationServer.
## Controles (Label, Button, abas, opções, tooltips, placeholder) traduzem o próprio
## texto automaticamente e se atualizam ao trocar o idioma. Textos montados com `%`
## ou concatenação precisam de tr()/TranslationServer.translate() no template.
## Texto novo na interface: adicione o par [pt, en] em PAIRS.

const LANGUAGES := ["English", "Português"]
const LOCALES := ["en", "pt_BR"]

static var _installed := false


static func set_language(idx: int) -> void:
	_install()
	TranslationServer.set_locale(LOCALES[clampi(idx, 0, LOCALES.size() - 1)])


static func _install() -> void:
	if _installed:
		return
	_installed = true
	var en := Translation.new()
	en.locale = "en"
	# Português também é registrado (identidade): sem isso o Godot cairia no
	# idioma de fallback (inglês) para qualquer chave.
	var pt := Translation.new()
	pt.locale = "pt_BR"
	for pair: Array in PAIRS:
		en.add_message(pair[0], pair[1])
		pt.add_message(pair[0], pair[0])
	TranslationServer.add_translation(en)
	TranslationServer.add_translation(pt)


const PAIRS := [
	# --- Abertura (ui/intro.gd) ---
	["KRUXVOX é um oscilador de vídeo 3D procedural guiado pelo som. "
		+ "Cada frequência da música vira forma, luz e movimento em tempo real: "
		+ "orbes que respiram com o grave, túneis que pulsam no bumbo, terrenos "
		+ "esculpidos pelo espectro e estruturas em raymarch que surgem conforme a "
		+ "música fica mais densa.",
		"KRUXVOX is a procedural 3D video oscillator driven by sound. "
		+ "Every frequency in the music becomes shape, light and motion in real time: "
		+ "orbs that breathe with the bass, tunnels that pulse with the kick, terrain "
		+ "carved by the spectrum and raymarched structures that emerge as the "
		+ "music gets denser."],
	["Arraste um .wav/.ogg/.mp3 para a janela ou pressione M para usar o que "
		+ "está tocando no PC.  R gera uma cena aleatória, Tab abre o painel de controle "
		+ "e Esc, as configurações.",
		"Drop a .wav/.ogg/.mp3 onto the window or press M to use whatever is "
		+ "playing on the PC.  R creates a random scene, Tab opens the control panel "
		+ "and Esc, the settings."],
	["COMEÇAR", "START"],
	["ou clique em qualquer lugar fora do painel", "or click anywhere outside the panel"],

	# --- Configurações (ui/settings_menu.gd, app_settings.gd) ---
	["CONFIGURAÇÕES", "SETTINGS"],
	["Esc para voltar", "Esc to go back"],
	["Geral", "General"],
	["Vídeo", "Video"],
	["Gráficos", "Graphics"],
	["Áudio", "Audio"],
	["Idioma", "Language"],
	["Restaurar padrões da aba", "Restore tab defaults"],
	["Sair do KRUXVOX", "Quit KRUXVOX"],
	["Voltar", "Back"],
	["Sair", "Quit"],
	["Fechar o KRUXVOX?", "Close KRUXVOX?"],
	["Cancelar", "Cancel"],
	["DISPOSITIVOS", "DEVICES"],
	["Saída de som", "Sound output"],
	["Entrada (microfone)", "Input (microphone)"],
	["ANÁLISE DO SOM (COMO O VISUAL REAGE)", "SOUND ANALYSIS (HOW THE VISUALS REACT)"],
	["Janela", "Windowed"],
	["Janela maximizada", "Maximized window"],
	["Tela cheia", "Fullscreen"],
	["Tela cheia exclusiva", "Exclusive fullscreen"],
	["Automático", "Automatic"],
	["Sem limite", "Unlimited"],
	["Modo de exibição", "Display mode"],
	["Resolução da janela", "Window resolution"],
	["Usada no modo Janela.", "Used in Windowed mode."],
	["Sincronização vertical", "V-Sync"],
	["Desligada", "Off"],
	["Ligada", "On"],
	["Adaptativa", "Adaptive"],
	["Ligada evita cortes na imagem; Desligada reduz a latência.", "On prevents screen tearing; Off reduces latency."],
	["Limite de FPS", "FPS limit"],
	["Mostrar informações na tela (H)", "Show on-screen info (H)"],
	["Escala da renderização 3D", "3D render scale"],
	["Abaixo de 100% renderiza a cena 3D em menos pixels e amplia.", "Below 100% renders the 3D scene with fewer pixels and upscales it."],
	["Ampliação", "Upscaler"],
	["Como a escala abaixo de 100% é ampliada.", "How a scale below 100% is upscaled."],
	["Nitidez do FSR", "FSR sharpness"],
	["0 = mais nítido, 2 = mais suave.", "0 = sharpest, 2 = softest."],
	["Antisserrilhado MSAA", "MSAA anti-aliasing"],
	["Desligado", "Off"],
	["Antisserrilhado de tela", "Screen-space anti-aliasing"],
	["Antisserrilhado temporal (TAA)", "Temporal anti-aliasing (TAA)"],
	["Resolução do pós-processamento", "Post-processing resolution"],
	["Resolução do feedback / caleidoscópio. Menos = mais leve.", "Feedback / kaleidoscope resolution. Lower = lighter."],
	["Volume geral", "Master volume"],
	["Só o som tocado; o visual continua reagindo igual.", "Only the sound you hear; the visuals keep reacting the same."],
	["Sem som (o visual continua reagindo)", "Mute (the visuals keep reacting)"],

	# --- HUD e mensagens (main.gd, audio_analyzer.gd) ---
	["AO VIVO: saída do Windows", "LIVE: Windows output"],
	["  — helper de captura parou (pressione M de novo)", "  — capture helper stopped (press M again)"],
	["  — aguardando som...", "  — waiting for sound..."],
	["AO VIVO: entrada %s", "LIVE: input %s"],
	["  [pausado]", "  [paused]"],
	["Nenhum áudio — pressione M para usar o que está tocando no PC, ou arraste um .wav/.ogg/.mp3",
		"No audio — press M to use whatever is playing on the PC, or drop a .wav/.ogg/.mp3"],
	["Cena: %s   |   Camadas: %s   |   Câmera: %s", "Scene: %s   |   Layers: %s   |   Camera: %s"],
	["nenhuma", "none"],
	["Resposta ao som [%s] %.2f   (complexidade %.2f)%s", "Sound response [%s] %.2f   (complexity %.2f)%s"],
	["   — silêncio: nada a mostrar", "   — silence: nothing to show"],
	["ERRO: %s", "ERROR: %s"],
	["[Esc] configurações   [Tab] painel de controle   [R] RANDOM   [T] mutar   [Z] desfazer   [V] resposta ao som   [1-9] cenas prontas   [H] esconder",
		"[Esc] settings   [Tab] control panel   [R] RANDOM   [T] mutate   [Z] undo   [V] sound response   [1-9] built-in scenes   [H] hide"],
	[" (desfeito)", " (undone)"],
	["colada", "pasted"],
	["Não foi possível abrir: %s (use .wav, .ogg ou .mp3)", "Could not open: %s (use .wav, .ogg or .mp3)"],
	["Helper não encontrado. Compile com: dotnet publish helper/LoopbackCapture -c Release -o tools/loopback",
		"Helper not found. Build it with: dotnet publish helper/LoopbackCapture -c Release -o tools/loopback"],
	["Não foi possível abrir a porta UDP %d (erro %d)", "Could not open UDP port %d (error %d)"],
	["Falha ao iniciar %s", "Failed to start %s"],

	# --- Camadas e cenas prontas ---
	["Camada", "Layer"],
	["Orbe", "Orb"],
	["Túnel Osc", "Osc Tunnel"],
	["Grade", "Grid"],
	["Formas", "Shapes"],
	["Espectrograma", "Spectrogram"],
	["Instâncias", "Instances"],
	["Instâncias A", "Instances A"],
	["Instâncias B", "Instances B"],
	["Galáxia", "Galaxy"],
	["Catedral", "Cathedral"],

	# --- Painel de controle (ui/control_panel.gd) ---
	["GERADOR", "GENERATOR"],
	["Nova combinação aleatória (R). Respeita as travas.", "New random combination (R). Respects the locks."],
	["Mutar", "Mutate"],
	["Pequena variação da cena atual (T).", "Small variation of the current scene (T)."],
	["Desfazer", "Undo"],
	["Volta para a cena anterior (Z).", "Back to the previous scene (Z)."],
	["Mesma seed + mesmas travas = mesma cena.", "Same seed + same locks = same scene."],
	["Gerar desta seed", "Generate from seed"],
	["Travar:", "Lock:"],
	["Camadas", "Layers"],
	["Paleta", "Palette"],
	["Câmera", "Camera"],
	["Pós", "Post"],
	["Ambiente", "Environment"],
	["Travado: o RANDOM e o Mutar não mexem nesta parte.", "Locked: RANDOM and Mutate leave this part alone."],
	["Random automático a cada", "Auto random every"],
	["batidas", "beats"],
	["0 = desligado", "0 = off"],
	["Força da mutação", "Mutation strength"],
	["Resposta ao som", "Sound response"],
	["Em silêncio nada aparece; quanto mais complexo o som, mais elementos surgem. Cada camada tem \"Surge com complexidade\" para entrar em sequência.",
		"In silence nothing shows; the more complex the sound, the more elements appear. Each layer has \"Appears at complexity\" to come in sequence."],
	["Presença", "Presence"],
	["Complexidade", "Complexity"],
	["Distribuir camadas ativas em sequência", "Stagger active layers in sequence"],
	["espalhamento %.2f · bandas ativas %.2f · fluxo %.2f · batidas %.2f", "spread %.2f · active bands %.2f · flux %.2f · beats %.2f"],
	["Cenas", "Scenes"],
	["Carregar", "Load"],
	["nome da cena", "scene name"],
	["Salvar", "Save"],
	["Salva: %s", "Saved: %s"],
	["Não foi possível salvar", "Could not save"],
	["Excluir", "Delete"],
	["Excluída: %s", "Deleted: %s"],
	["Copiar JSON", "Copy JSON"],
	["Receita copiada para a área de transferência", "Recipe copied to the clipboard"],
	["Colar JSON", "Paste JSON"],
	["Receita colada", "Recipe pasted"],
	["A área de transferência não tem uma receita válida", "The clipboard doesn't hold a valid recipe"],
	["Dica: arraste um .json de receita para a janela para carregá-lo.", "Tip: drop a recipe .json onto the window to load it."],
	["Camadas 3D", "3D Layers"],
	["Ativar camada", "Enable layer"],
	["Sortear só esta camada", "Randomize only this layer"],
	["Voltar esta camada ao padrão", "Reset this layer to defaults"],
	["Sortear só esta parte", "Randomize only this part"],
	["Pós-processamento (Hydra)", "Post-processing (Hydra)"],
	["— paletas prontas —", "— built-in palettes —"],
	["Abrir arquivo", "Open file"],
	["Saída do Windows", "Windows output"],
	["Microfone", "Microphone"],
	["Trocar entrada", "Switch input"],

	# --- Câmera (camera_rig.gd) ---
	["Órbita", "Orbit"],
	["Frontal", "Front"],
	["Voo", "Fly"],
	["Aérea", "Aerial"],
	["Deriva", "Drift"],
	["Modo", "Mode"],
	["Distância", "Distance"],
	["Altura", "Height"],
	["Altura do alvo", "Target height"],
	["Velocidade", "Speed"],
	["Balanço", "Sway"],
	["Campo de visão", "Field of view"],
	["Rolagem", "Roll"],
	["Tremor na batida", "Shake on beat"],
	["Zoom na batida", "Zoom on beat"],
	["Aproximar nos graves", "Push in on bass"],

	# --- Pós, ambiente, paleta, resposta, análise (scene_schema.gd) ---
	["Pós-processamento ativo", "Post-processing on"],
	["Feedback (rastro)", "Feedback (trail)"],
	["Zoom do rastro", "Trail zoom"],
	["Zoom pelos graves", "Zoom with bass"],
	["Giro do rastro", "Trail rotation"],
	["Matiz do rastro", "Trail hue"],
	["Auto-modulação do rastro", "Trail self-modulation"],
	["Deriva vertical", "Vertical drift"],
	["Mistura do rastro", "Trail blend"],
	["Máximo", "Max"],
	["Soma", "Add"],
	["Diferença", "Difference"],
	["Caleidoscópio (lados)", "Kaleidoscope (sides)"],
	["Giro do caleidoscópio", "Kaleidoscope spin"],
	["Espelho", "Mirror"],
	["Nenhum", "None"],
	["Ambos", "Both"],
	["Modulação", "Modulation"],
	["Modulação pelos agudos", "Modulation with highs"],
	["Frequência da modulação", "Modulation frequency"],
	["Pixelizar (células)", "Pixelate (cells)"],
	["Separação RGB", "RGB split"],
	["Separação na batida", "RGB split on beat"],
	["Anti-estouro (brilho automático)", "Anti-whiteout (auto brightness)"],
	["Nível do anti-estouro", "Anti-whiteout level"],
	["Posterizar (níveis)", "Posterize (levels)"],
	["Brilho", "Brightness"],
	["Contraste", "Contrast"],
	["Saturação", "Saturation"],
	["Inverter", "Invert"],
	["Vinheta", "Vignette"],
	["Cor de fundo", "Background color"],
	["Força do glow", "Glow strength"],
	["Limiar do glow", "Glow threshold"],
	["Névoa", "Fog"],
	["Exposição", "Exposure"],
	["Cor A", "Color A"],
	["Cor B", "Color B"],
	["Cor C (destaque)", "Color C (accent)"],
	["Velocidade da transição", "Transition speed"],
	["Ativar resposta ao som", "Enable sound response"],
	["Limiar de silêncio", "Silence threshold"],
	["Sensibilidade", "Sensitivity"],
	["Presença mínima", "Minimum presence"],
	["Vel. de surgimento", "Appear speed"],
	["Vel. de desaparecer", "Fade speed"],
	["Faixa por camada", "Range per layer"],
	["Ganho (dB)", "Gain (dB)"],
	["Sensibilidade da batida", "Beat sensitivity"],
	["Nível mínimo da batida", "Beat floor"],
	["Ataque", "Attack"],
	["Decaimento", "Release"],
	["Duração do impacto", "Kick duration"],

	# --- Parâmetros comuns das camadas (visuals/visual.gd) ---
	["Ativa", "Enabled"],
	["Intensidade", "Intensity"],
	["Reatividade", "Reactivity"],
	["Surge com complexidade", "Appears at complexity"],
	["Escala", "Scale"],
	["Posição Y", "Position Y"],
	["Posição Z", "Position Z"],
	["Giro", "Spin"],
	["Inclinação", "Tilt"],

	# --- Orbe ---
	["Esfera", "Sphere"],
	["Tamanho da esfera", "Sphere size"],
	["Deformação", "Deformation"],
	["Detalhe do ruído", "Noise detail"],
	["Anéis", "Rings"],
	["Barras do espectro", "Spectrum bars"],
	["Altura das barras", "Bar height"],
	["Raio das barras", "Bar radius"],
	["Largura das barras", "Bar width"],
	["Fragmentos", "Shards"],
	["Raio dos fragmentos", "Shard radius"],
	["Explosões na batida", "Bursts on beat"],
	["Poeira", "Dust"],

	# --- Túnel ---
	["Raio", "Radius"],
	["Repetições", "Repetitions"],
	["Frequência do osc", "Osc frequency"],
	["Modulação (noise)", "Modulation (noise)"],
	["Torção das listras", "Stripe twist"],
	["Listras claras", "Bright stripes"],
	["Rotação", "Rotation"],
	["Molduras", "Frames"],
	["Lados das molduras", "Frame sides"],
	["Tamanho das molduras", "Frame size"],

	# --- Grade ---
	["Cubos por lado", "Cubes per side"],
	["Espaçamento", "Spacing"],
	["Tamanho do cubo", "Cube size"],
	["Mapa do espectro", "Spectrum map"],
	["Graves no centro", "Bass in the center"],
	["Agudos no centro", "Highs in the center"],
	["Esquerda→direita", "Left→right"],
	["Ângulo", "Angle"],
	["Frequência da onda", "Wave frequency"],
	["Velocidade da onda", "Wave speed"],
	["Ruído", "Noise"],
	["Escala do ruído", "Noise scale"],

	# --- Formas ---
	["Quantidade", "Count"],
	["Distância entre anéis", "Ring spacing"],
	["Espessura", "Thickness"],
	["Lados (mín.)", "Sides (min)"],
	["Lados (máx.)", "Sides (max)"],
	["Semente das formas", "Shape seed"],
	["Orientação", "Orientation"],
	["De frente (Z)", "Facing (Z)"],
	["Deitado (Y)", "Lying (Y)"],
	["Velocidade de giro", "Spin speed"],
	["Profundidade", "Depth"],
	["Núcleo", "Core"],
	["Tamanho do núcleo", "Core size"],

	# --- Espectrograma ---
	["Largura", "Width"],
	["Comprimento", "Length"],
	["Velocidade (linhas/s)", "Speed (lines/s)"],
	["Densidade da malha", "Mesh density"],
	["Preenchimento", "Fill"],
	["Relevo de ruído", "Noise relief"],
	["Mapa", "Map"],
	["Graves à esquerda", "Bass on the left"],

	# --- Raymarch ---
	["Forma", "Shape"],
	["Auto (médios)", "Auto (mids)"],
	["Toro", "Torus"],
	["Caixa", "Box"],
	["Octaedro", "Octahedron"],
	["Cruz", "Cross"],
	["Tamanho da célula", "Cell size"],
	["Densidade", "Density"],
	["Tamanho das formas", "Shape size"],
	["Ondulação", "Ripple"],
	["Brilho de borda", "Edge glow"],
	["Velocidade do voo", "Flight speed"],
	["Corredor central livre", "Clear central corridor"],
	["Zona livre (raio)", "Clear zone (radius)"],

	# --- Instâncias ---
	["Cubo", "Cube"],
	["Prisma", "Prism"],
	["Cilindro", "Cylinder"],
	["Cápsula", "Capsule"],
	["Placa", "Plate"],
	["Anel", "Ring"],
	["Espiral", "Spiral"],
	["Grade 3D", "3D grid"],
	["Hélice dupla", "Double helix"],
	["Caos", "Chaos"],
	["Cubo oco", "Hollow cube"],
	["Flor", "Flower"],
	["Por altura", "By height"],
	["Por ângulo", "By angle"],
	["Aleatório", "Random"],
	["Por distância", "By distance"],
	["Por ordem", "By order"],
	["Primitivo", "Primitive"],
	["Padrão", "Pattern"],
	["Voltas / torção", "Turns / twist"],
	["Desordem", "Disorder"],
	["Semente", "Seed"],
	["Banda por", "Band by"],
	["Tamanho", "Size"],
	["Pulso pelo som", "Pulse with sound"],
	["Alongar pelo som", "Stretch with sound"],
	["Giro das peças", "Piece spin"],
	["Piscar", "Flicker"],
	["Ciclo de cor", "Color cycle"],
]
