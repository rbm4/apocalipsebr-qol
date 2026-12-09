-- KINETICS - Parkour - Mod Options (Build 42 PZAPI.ModOptions): Options > Mods > KINETICS - Parkour
-- Every setting of KJLC.cfg (KJLC_Core.lua) is here.
require "KineticsParkour/KJLC_Core"

if not (PZAPI and PZAPI.ModOptions and PZAPI.ModOptions.create) then return end

local L = KJLC.L
local o = PZAPI.ModOptions:create("KineticsParkour", "KINETICS - Parkour")

-- 1.2.8: the "Needs" of one run-triggered move (KJLC.cfg.<move>Need: 1 general, 2 running or sprinting, 3 sprinting only)
local function needCombo(id, label)
    local c = o:addComboBox(id, label, L(
        "How fast you must be going for this move to start by itself. General setting: the \"Needs\" option under \"Automatic climb\".",
        "A que velocidade voce precisa estar para este movimento comecar sozinho. Opcao geral: a opcao \"Exige\" em \"Escalada automatica\"."))
    c:addItem(L("General setting", "Opcao geral"), true)
    c:addItem(L("Running or sprinting", "Correr ou disparar"), false)
    c:addItem(L("Sprinting only", "So disparando"), false)
end

o:addDescription(L(
    "Climb a wall onto the flat top behind it, 1 floor high: jump straight to the edge, grab it, pull up, stand one level up. Run into the wall, or press the climb key / controller button next to it.",
    "Escale uma parede ate o topo plano atras dela, de 1 andar: pula direto ate a borda, agarra, sobe e fica um andar acima. Corra contra a parede, ou aperte a tecla / botao do controle perto dela."))
o:addTickBox("enabled", L("Enable ledge climbing", "Ativar escalada"), true, "")
o:addTickBox("skillLevels", L("Skill levels (Balance edition)", "Niveis de habilidade (Balance edition)"), false, L(
    "On: the harder moves need a Nimble level. Nimble 0 (anyone): low climb, hood slide, object slide, door barge. Nimble 2: ledge up, ledge-off, roof gap of 1 tile, window jump. Nimble 3: edge leap and railing vault of 1 level, roof gap of 2 tiles. Nimble 4: edge leap and railing vault of 2 levels, roof gap of 3 tiles. Without the level the move does not start: at a run the game behaves as usual, and a key press shows the level needed. Off: every move is available to every character.",
    "Ligado: os movimentos mais dificeis exigem um nivel de Nimble (Agilidade). Nimble 0 (qualquer um): subir em objeto baixo, deslize no capo, deslize em objeto, arrombar porta. Nimble 2: escalada, descida pela borda, vao de 1 tile entre telhados, pulo pela janela. Nimble 3: salto da borda e salto por cima da grade de 1 andar, vao de 2 tiles. Nimble 4: salto da borda e salto por cima da grade de 2 andares, vao de 3 tiles. Sem o nivel o movimento nao comeca: correndo, o jogo se comporta como sempre, e pela tecla aparece o nivel exigido. Desligado: todos os movimentos liberados para qualquer personagem."))

-- ---------------------------------------------------------------- how to start
o:addTitle(L("How to climb", "Como escalar"))
-- id "trigger" (was "mode" in 0.1/0.2, default key only): a new id so the new default applies
local mode = o:addComboBox("trigger", L("Trigger", "Gatilho"), L(
    "Key or button: press the climb key or controller button next to the wall. Automatic: run into the wall. Both: either one.",
    "Tecla ou botao: aperte a tecla ou o botao do controle perto da parede. Automatico: corra contra a parede. Ambos: qualquer um."))
mode:addItem(L("Key or button press", "Tecla ou botao"), false)
mode:addItem(L("Automatic (run into the wall)", "Automatico (correr contra a parede)"), false)
mode:addItem(L("Both", "Ambos"), true)

o:addKeyBind("key", L("Climb key", "Tecla de escalar"), Keyboard.KEY_K, "")
local pad = o:addComboBox("padButton", L("Controller climb button", "Botao do controle para escalar"), "")
pad:addItem("A", true)
pad:addItem("Y", false)
pad:addItem("X", false)
pad:addItem("B", false)
pad:addItem(L("None", "Nenhum"), false)
o:addSlider("keyDist", L("Key/button: reach to the wall (tiles)", "Tecla/botao: alcance ate a parede (tiles)"), 0.4, 1.0, 0.05, 0.95, L(
    "Farthest distance between you and the wall face when you press the key or button. 1 tile = the whole tile next to the wall.",
    "Maior distancia entre voce e a face da parede ao apertar a tecla ou o botao. 1 tile = o tile inteiro ao lado da parede."))
o:addSlider("keyAngle", L("Key/button: largest angle to the wall (degrees)", "Tecla/botao: maior angulo com a parede (graus)"), 10, 90, 5, 90, L(
    "How far you may be turned away from the wall. 90 = any wall you are not turned away from.",
    "Quanto voce pode estar virado para longe da parede. 90 = qualquer parede para a qual voce nao esta de costas."))

-- ---------------------------------------------------------------- automatic
o:addTitle(L("Automatic climb (running into the wall)", "Escalada automatica (correndo contra a parede)"))
local auto = o:addComboBox("autoNeed", L("Needs", "Exige"), "")
auto:addItem(L("Running or sprinting", "Correr ou disparar"), true)
auto:addItem(L("Sprinting only", "So disparando"), false)
o:addSlider("autoDist", L("Trigger distance (tiles)", "Distancia para disparar (tiles)"), 0.3, 0.95, 0.05, 0.70, L(
    "The climb starts once you are this close to the wall face. Running into a wall stops you at about 0.3 tile.",
    "A escalada comeca quando voce esta a esta distancia da face da parede. Correndo contra a parede voce para a cerca de 0,3 tile."))
o:addSlider("autoAngle", L("Largest angle to the wall (degrees)", "Maior angulo com a parede (graus)"), 10, 60, 1, 37, L(
    "Running along a wall does not climb it: the run must point at the wall within this angle.",
    "Correr ao longo da parede nao escala: a corrida precisa apontar para a parede dentro deste angulo."))
o:addSlider("runGrace", L("Keep checking after the run stops (seconds)", "Continuar verificando depois de parar (segundos)"), 0.0, 1.5, 0.1, 0.7, L(
    "Bumping into the wall ends the run; the check keeps going this long after.",
    "Bater na parede encerra a corrida; a verificacao continua por este tempo depois."))

-- ---------------------------------------------------------------- what can be climbed
o:addTitle(L("What can be climbed", "O que pode ser escalado"))
local tops = o:addComboBox("tops", L("Climbable tops", "Topos escalaveis"), L(
    "Open sky only: nothing built above the top (single-storey roofs). Any open ledge: also tops with a floor higher up, such as the first roof of a taller building.",
    "So ceu aberto: nada construido em cima do topo (telhados de um andar). Qualquer beirada livre: tambem topos com piso mais acima, como o primeiro telhado de um predio mais alto."))
tops:addItem(L("Open sky only", "So ceu aberto"), true)
tops:addItem(L("Any open ledge", "Qualquer beirada livre"), false)
o:addTickBox("heavyUp", L("Wall climb: refuse when over the weight limit", "Escalada: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))

-- ---------------------------------------------------------------- ledge-off
o:addTitle(L("Ledge-off (hang and drop)", "Descer pela borda (pendurar e cair)"))
o:addTickBox("ledgeOff", L("Enable ledge-off", "Ativar descida pela borda"), true, L(
    "On a roof or ledge one level up, facing an open edge: the climb key or button turns you around, lowers you over the edge, hangs from it with the feet on the wall, then drops you to the ground below (about 4.5 seconds). Needs ground exactly one level down, outdoors, and a wall under the edge. Never automatic.",
    "Em um telhado ou borda um andar acima, de frente para uma beirada livre: a tecla ou o botao de escalar vira voce de costas, desce pela borda, fica pendurado com os pes na parede e cai no chao embaixo (cerca de 4,5 segundos). Precisa de chao exatamente um andar abaixo, ao ar livre, e de uma parede sob a borda. Nunca e automatico."))
o:addTickBox("heavyOff", L("Ledge-off: refuse when over the weight limit", "Descida pela borda: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addSlider("ledgeOffCost", L("Endurance cost per ledge-off", "Resistencia gasta por descida"), 0.0, 0.3, 0.01, 0.05, L(
    "Endurance removed when the ledge-off ends (0 to 1 scale).",
    "Resistencia removida ao fim da descida (escala de 0 a 1)."))

-- ---------------------------------------------------------------- edge leap
o:addTitle(L("Edge leap (jump off and roll)", "Salto da borda (pular e rolar)"))
o:addTickBox("edgeLeap", L("Enable edge leap", "Ativar salto da borda"), true, L(
    "On a roof or ledge, running at an open edge: the character takes two steps, jumps off, falls in an arc and lands with a forward roll, one or two levels down, without taking any damage (2.6 to 2.9 seconds). Needs free outdoor ground along the jump: 8 tiles past the edge for one level, 9 for two, with no vehicle, fence or wall on them. At a run the edge is accepted up to 60 degrees off; with the key, the ledge-off is used first where it is possible.",
    "Em um telhado ou borda, correndo contra uma beirada livre: o personagem da dois passos, pula, cai em arco e aterrissa com um rolamento, um ou dois andares abaixo, sem tomar dano (2,6 a 2,9 segundos). Precisa de chao livre ao ar livre ao longo do salto: 8 tiles depois da borda para um andar, 9 para dois, sem veiculo, cerca ou parede neles. Correndo, a beirada e aceita ate 60 graus de desvio; com a tecla, a descida pela borda e usada primeiro onde for possivel."))
o:addTickBox("roofGap", L("Enable roof gap jump", "Ativar pulo entre telhados"), true, L(
    "Running at an open edge with another roof or ledge at the same level 1, 2 or 3 tiles away: the character jumps across and lands in a crouch on the other side (1.6 to 1.7 seconds). The landing tile and the one after it must be free, and the far edge must be open. A gap jump is used before a leap down.",
    "Correndo contra uma beirada livre com outro telhado ou borda no mesmo nivel a 1, 2 ou 3 tiles: o personagem pula o vao e aterrissa agachado do outro lado (1,6 a 1,7 segundos). O tile de aterrissagem e o seguinte precisam estar livres, e a borda do outro lado precisa estar aberta. O pulo de vao e usado antes do salto para baixo."))
o:addTickBox("railVault", L("Vault over railings", "Pular por cima de grades"), true, L(
    "An edge with a low wall or railing on it can still be leapt from: the character vaults over it, tucked, and lands with the same roll. Tall fences, walls, doors and windows still refuse the leap. Off: a railing refuses it, as before.",
    "Uma beirada com mureta ou grade ainda pode ser usada para o salto: o personagem pula por cima encolhido e aterrissa com o mesmo rolamento. Cercas altas, paredes, portas e janelas continuam recusando. Desligado: a grade recusa, como antes."))
needCombo("leapNeed", L("Edge leap and railing vault: needs", "Salto da borda e por cima da grade: exige"))
needCombo("gapNeed", L("Roof gap jump: needs", "Pulo entre telhados: exige"))
o:addTickBox("heavyLeap", L("Edge leap and railing vault: refuse when over the weight limit", "Salto da borda e por cima da grade: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addTickBox("heavyGap", L("Roof gap jump: refuse when over the weight limit", "Pulo entre telhados: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addSlider("leapCost", L("Endurance cost per leap", "Resistencia gasta por salto"), 0.0, 0.3, 0.01, 0.08, L(
    "Endurance removed when the leap ends (0 to 1 scale).",
    "Resistencia removida ao fim do salto (escala de 0 a 1)."))

-- ---------------------------------------------------------------- window jump
o:addTitle(L("Window jump", "Pulo pela janela"))
o:addTickBox("windowJump", L("Enable window jump", "Ativar pulo pela janela"), true, L(
    "Sprinting at a window goes through it and lands in a forward roll (about 2.2 seconds). Sprint only, whatever the Needs setting says, so a run past a window never triggers it. The glass is smashed on the way through, at the door barge's volume setting; an open window or an empty frame is gone through as it is. The floor on the other side must be at the SAME level as you and free for four tiles (the roll); something further on ends the move before it. A window with a drop behind it is never used, so the move cannot throw you off a storey. Barricaded windows are refused. Never on a key press.",
    "Em sprint contra uma janela, atravessa e aterrissa com um rolamento (cerca de 2,2 segundos). So em sprint, qualquer que seja a opcao Exige, para uma corrida passando por uma janela nunca disparar o pulo. O vidro quebra na passagem, no volume do arrombamento de porta; janela aberta ou moldura vazia e atravessada como esta. O chao do outro lado precisa estar no MESMO nivel que voce e livre por quatro tiles (o rolamento); algo mais adiante encerra o movimento antes dele. Uma janela com queda atras nunca e usada, entao o movimento nao pode te jogar de um andar. Janelas com barricada sao recusadas. Nunca pela tecla."))
o:addTickBox("heavyWindow", L("Window jump: refuse when over the weight limit", "Pulo pela janela: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addSlider("windowCost", L("Endurance cost per window jump", "Resistencia gasta por pulo de janela"), 0.0, 0.3, 0.01, 0.07, L(
    "Endurance removed when the jump ends (0 to 1 scale).",
    "Resistencia removida ao fim do pulo (escala de 0 a 1)."))

-- ---------------------------------------------------------------- low climb
o:addTitle(L("Climb onto low objects", "Subir em objetos baixos"))
o:addTickBox("lowClimb", L("Enable climbing onto low objects", "Ativar subir em objetos baixos"), true, L(
    "The climb key or button next to a waist-high object (counter, crate, air conditioning unit) climbs on top of it (about 1.7 seconds). The character is held up there and steps back down when moved or when the key is pressed again. Nothing in the game can really stand on a tile object, so this is for looking around and for show: zombies on the same tile can still reach you. Key or button only; running at the same object slides across it instead.",
    "A tecla ou o botao de escalar ao lado de um objeto na altura da cintura (balcao, caixote, ar condicionado) sobe em cima dele (cerca de 1,7 segundos). O personagem fica la em cima e desce ao se mover ou ao apertar a tecla de novo. Nada no jogo realmente fica em pe sobre um objeto de tile, entao isso e para olhar em volta e para exibicao: zumbis no mesmo tile ainda te alcancam. So tecla ou botao; correr contra o mesmo objeto desliza por cima."))
o:addTickBox("heavyLow", L("Low climb: refuse when over the weight limit", "Subir em objeto baixo: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addSlider("lowClimbCost", L("Endurance cost per low climb", "Resistencia gasta por subida"), 0.0, 0.3, 0.01, 0.05, L(
    "Endurance removed when the climb ends (0 to 1 scale).",
    "Resistencia removida ao fim da subida (escala de 0 a 1)."))

-- ---------------------------------------------------------------- hood slide
o:addTitle(L("Hood slide", "Deslizar no capo"))
o:addTickBox("hoodSlide", L("Enable hood slide", "Ativar deslize no capo"), true, L(
    "Run into the side of a parked vehicle's hood, or press the climb key or button there: the character plants a hand, slides across the hood and lands on the other side (about 1.3 seconds). The vehicle must be standing still with nobody driving, and the square on the other side must be free. Uses the same trigger setting as the climb.",
    "Corra contra a lateral do capo de um veiculo parado, ou aperte a tecla ou o botao de escalar ali: o personagem apoia a mao, desliza pelo capo e cai do outro lado (cerca de 1,3 segundo). O veiculo precisa estar parado e sem motorista, e o quadrado do outro lado precisa estar livre. Usa o mesmo gatilho da escalada."))
o:addSlider("hoodShare", L("Hood length (share of the vehicle)", "Comprimento do capo (parte do veiculo)"), 0.15, 0.45, 0.01, 0.26, L(
    "How much of the vehicle's length, measured from the bumper on the engine end, counts as the hood. Raise it if slides are refused next to long hoods, lower it if the character slides over windshields.",
    "Quanto do comprimento do veiculo, a partir do para-choque do lado do motor, conta como capo. Aumente se o deslize for recusado em capos longos, diminua se o personagem deslizar por cima do para-brisa."))
o:addTickBox("objectSlide", L("Slide over low objects (running)", "Deslizar sobre objetos baixos (correndo)"), true, L(
    "Running or sprinting at a waist-high object such as a counter, desk or crate: the character slides across it with the hood-slide move. Never on a key press (the key climbs onto the object instead). Follows the \"Needs\" setting above. The object can be at most the number of tiles below deep, and the two squares behind it must be free.",
    "Correndo ou em sprint contra um objeto na altura da cintura, como balcao, mesa ou caixa: o personagem desliza por cima com o movimento do capo. Nunca pela tecla (a tecla sobe no objeto). Segue a opcao \"Exige\" acima. O objeto pode ter no maximo a profundidade abaixo em tiles, e os dois quadrados atras dele precisam estar livres."))
o:addSlider("objectSlideTiles", L("Deepest object to slide over (tiles)", "Objeto mais fundo para deslizar (tiles)"), 1, 2, 1, 2, L(
    "Objects deeper than this are not slid over.",
    "Objetos mais fundos que isto nao sao atravessados."))
needCombo("hoodNeed", L("Hood slide: needs", "Deslize no capo: exige"))
needCombo("objectNeed", L("Object slide: needs", "Deslize em objeto: exige"))
o:addTickBox("heavyHood", L("Hood slide: refuse when over the weight limit", "Deslize no capo: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addTickBox("heavyObject", L("Object slide: refuse when over the weight limit", "Deslize em objeto: recusar acima do limite de peso"), true, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addSlider("hoodSlideCost", L("Endurance cost per hood slide", "Resistencia gasta por deslize"), 0.0, 0.3, 0.01, 0.04, L(
    "Endurance removed when the slide ends (0 to 1 scale).",
    "Resistencia removida ao fim do deslize (escala de 0 a 1)."))

-- ---------------------------------------------------------------- door barge
o:addTitle(L("Door barge", "Arrombar porta com o ombro"))
o:addTickBox("doorBarge", L("Enable door barge", "Ativar arrombamento de porta"), true, L(
    "Running or sprinting at a closed door: the character hits it with the shoulder and goes through, and the door opens on the hit (about 1.4 seconds). Any door the interact key would open is barged, so a locked one works from inside or with its key. Barricaded and garage doors are never barged. Never on a key press. Follows the \"Needs\" setting above. Needs two free squares behind the door. Without ZombieBuddy the door swings to the side its sprite was drawn on.",
    "Correndo ou em sprint contra uma porta fechada: o personagem bate com o ombro e atravessa, e a porta abre na batida (cerca de 1,4 segundo). Qualquer porta que a tecla de interagir abriria e arrombada, entao uma trancada funciona por dentro ou com a chave. Portas com barricada e de garagem nunca sao arrombadas. Nunca pela tecla. Segue a opcao \"Exige\" acima. Precisa de dois quadrados livres atras da porta. Sem o ZombieBuddy a porta abre para o lado em que o sprite dela foi desenhado."))
needCombo("doorNeed", L("Door barge: needs", "Arrombar porta: exige"))
o:addTickBox("heavyDoor", L("Door barge: refuse when over the weight limit", "Arrombar porta: recusar acima do limite de peso"), false, L(
    "Carrying more than your weight limit refuses this move. Only while \"Refuse when over the weight limit\" (Body and speed) is on.",
    "Carregar mais que o seu limite de peso recusa este movimento. So vale com \"Recusar acima do limite de peso\" (Corpo e velocidade) ligado."))
o:addSlider("bargeVolume", L("Impact sound volume", "Volume do som do impacto"), 0.0, 1.0, 0.05, 0.35, L(
    "Loudness of the shoulder hit, as a share of the sound's normal volume. 0 = silent. Also used for the window jump's glass. The game's own door-opening sound plays as usual.",
    "Volume da batida do ombro, como parte do volume normal do som. 0 = sem som. Tambem usado para o vidro do pulo pela janela. O som normal de abrir porta do jogo toca como sempre."))

-- ---------------------------------------------------------------- transitions
o:addTitle(L("Transitions", "Transicoes"))
o:addTickBox("directStart", L("Start moves without stopping", "Comecar os movimentos sem parar"), true, L(
    "Slides, leaps, the door barge and the window jump play inside the run or sprint itself: the clip blends in from the running stride, the input is held for its length, and when it ends the character is still running, so there is no stop before and no standing pose after. Off: the character stops first and settles afterwards, as in earlier versions. Turn it off if a move fails to play.",
    "Deslizes, saltos, o arrombamento de porta e o pulo pela janela tocam dentro da propria corrida ou sprint: o clipe entra a partir da passada, o controle fica segurado durante ele, e ao terminar o personagem continua correndo, sem parada antes e sem pose parada depois. Desligado: o personagem para antes e se acomoda depois, como nas versoes anteriores. Desligue se algum movimento nao tocar."))

-- ---------------------------------------------------------------- body
o:addTitle(L("Body and speed", "Corpo e velocidade"))
o:addSlider("speed", L("Move speed", "Velocidade dos movimentos"), 0.75, 1.5, 0.05, 1.0, L(
    "Animation speed of every move. 1.0 = the mod's own pace: 5.0 seconds for a climb, 4.5 for a ledge-off, 2.2 for a window jump, 1.4 for a door barge.",
    "Velocidade da animacao de todos os movimentos. 1.0 = o ritmo do mod: 5,0 segundos para a escalada, 4,5 para a descida, 2,2 para o pulo de janela, 1,4 para o arrombamento de porta."))
o:addSlider("minEndurance", L("Minimum endurance", "Resistencia minima"), 0.0, 0.5, 0.05, 0.20, L(
    "Below this endurance (0 to 1) the climb is refused.",
    "Abaixo desta resistencia (0 a 1) a escalada e recusada."))
o:addSlider("enduranceCost", L("Endurance cost per climb", "Resistencia gasta por escalada"), 0.0, 0.3, 0.01, 0.10, L(
    "Endurance removed when the climb ends (0 to 1 scale).",
    "Resistencia removida ao fim da escalada (escala de 0 a 1)."))
o:addTickBox("heavyBlocks", L("Refuse when over the weight limit", "Recusar acima do limite de peso"), true, L(
    "Master switch. On: each move follows its own weight setting (all on, except the door barge). Off: weight never refuses a move.",
    "Chave geral. Ligado: cada movimento segue a sua propria opcao de peso (todas ligadas, menos o arrombamento de porta). Desligado: o peso nunca recusa um movimento."))
-- id "xpSpot" (was "xpPerMove" 1.5 in 1.2.8 to 1.2.10, "xpFirst" 2.5 in 1.2.11): a new id so the new default applies
o:addSlider("xpSpot", L("Nimble XP per move (first time at a spot)", "XP de Nimble por movimento (primeira vez no lugar)"), 0.0, 10.0, 0.5, 4.5, L(
    "Every finished move gives Nimble XP, less each time it is repeated at the same spot: 4.5 the first time, then 2.5, then 0.5 from the third time on (2 less per repeat, never under 0.5). The same spot is the same vehicle, or the same kind of move within 2 tiles of an earlier one; a spot counts as new again after 24 game hours. 17 moves at new spots reach Nimble 1, 34 more reach Nimble 2. Not changed by profession, traits or the sandbox XP multiplier. 0 = no XP.",
    "Cada movimento concluido da XP de Nimble, menos a cada repeticao no mesmo lugar: 4,5 na primeira vez, depois 2,5, depois 0,5 da terceira em diante (2 a menos por repeticao, nunca abaixo de 0,5). O mesmo lugar e o mesmo veiculo, ou o mesmo tipo de movimento a ate 2 tiles de um anterior; o lugar volta a contar como novo depois de 24 horas de jogo. 17 movimentos em lugares novos chegam ao Nimble 1, mais 34 ao Nimble 2. Nao muda com profissao, tracos ou o multiplicador de XP do sandbox. 0 = sem XP."))
o:addSlider("cooldown", L("Time between attempts (seconds)", "Tempo entre tentativas (segundos)"), 0.2, 3.0, 0.1, 0.8, L(
    "After a climb or a refused attempt, the next one waits this long.",
    "Depois de uma escalada ou tentativa recusada, a proxima espera este tempo."))
o:addSlider("chainLock", L("Pause after a move (seconds)", "Pausa depois de um movimento (segundos)"), 0.0, 4.0, 0.1, 2.0, L(
    "After any move ends, no other move starts for this long, so a slide that lands in front of another object does not chain straight into a second slide.",
    "Depois que qualquer movimento termina, nenhum outro comeca por este tempo, para um slide que cai na frente de outro objeto nao emendar direto num segundo slide."))

-- ---------------------------------------------------------------- feedback
o:addTitle(L("Messages", "Mensagens"))
o:addTickBox("notify", L("Say why a climb is refused", "Mostrar por que a escalada foi recusada"), true, "")
o:addTickBox("notifyPad", L("...also when playing with a controller", "...tambem jogando no controle"), false,
    L("Off: a player on a controller never sees these messages (the climb button is shared with other actions).",
      "Desligado: quem joga no controle nunca ve essas mensagens (o botao de escalar e dividido com outras acoes)."))
o:addTickBox("debug", L("Write climb checks to console.txt", "Gravar as verificacoes no console.txt"), true, L(
    "Each key or button press writes what was checked on every side to Zomboid/console.txt (lines starting with [KineticsParkour]); running into a wall that does not qualify writes why. Send those lines when reporting a wall that does not work.",
    "Cada tecla ou botao grava o que foi verificado em cada lado no Zomboid/console.txt (linhas com [KineticsParkour]); correr contra uma parede que nao serve grava o motivo. Mande essas linhas ao reportar uma parede que nao funciona."))

-- PZ calls option:onChangeApply(newValue) BEFORE it stores the new value, so getValue() still
-- returns the old one for the option being changed: that call's value goes in fresh[id].
local fresh = {}
local function val(id, default)
    if fresh[id] ~= nil then return fresh[id] end
    local opt = o:getOption(id)
    if not opt or not opt.getValue then return default end
    local v = opt:getValue()
    if v == nil then return default end
    return v
end
local function num(id, default) return tonumber(val(id, default)) or default end
local function bool(id, default) return val(id, default) == true end

function KJLC.applyOptions()
    local c = KJLC.cfg
    c.enabled = bool("enabled", true)
    c.mode = num("trigger", 3)
    c.key = num("key", Keyboard.KEY_K)
    c.padButton = num("padButton", 1)
    c.keyDist = num("keyDist", 0.95)
    c.keyAngle = num("keyAngle", 90)
    c.autoNeed = num("autoNeed", 1)
    c.autoDist = num("autoDist", 0.70)
    c.autoAngle = num("autoAngle", 37)
    c.runGrace = num("runGrace", 0.7)
    c.tops = num("tops", 1)
    c.speed = num("speed", 1.0)
    c.minEndurance = num("minEndurance", 0.20)
    c.enduranceCost = num("enduranceCost", 0.10)
    c.heavyBlocks = bool("heavyBlocks", true)
    c.cooldown = num("cooldown", 0.8)
    c.chainLock = num("chainLock", 2.0)
    c.ledgeOff = bool("ledgeOff", true)
    c.ledgeOffCost = num("ledgeOffCost", 0.05)
    c.edgeLeap = bool("edgeLeap", true)
    c.roofGap = bool("roofGap", true)
    c.railVault = bool("railVault", true)
    c.windowJump = bool("windowJump", true)
    c.windowCost = num("windowCost", 0.07)
    c.lowClimb = bool("lowClimb", true)
    c.lowClimbCost = num("lowClimbCost", 0.05)
    c.leapCost = num("leapCost", 0.08)
    c.hoodSlide = bool("hoodSlide", true)
    c.objectSlide = bool("objectSlide", true)
    c.doorBarge = bool("doorBarge", true)
    c.directStart = bool("directStart", true)
    c.bargeVolume = num("bargeVolume", 0.35)
    c.objectSlideTiles = num("objectSlideTiles", 2)
    c.hoodShare = num("hoodShare", 0.26)
    c.hoodSlideCost = num("hoodSlideCost", 0.04)
    c.notify = bool("notify", true)
    c.notifyPad = bool("notifyPad", false)
    c.debug = bool("debug", true)
    c.skillLevels = bool("skillLevels", false)
    c.leapNeed, c.gapNeed, c.hoodNeed = num("leapNeed", 1), num("gapNeed", 1), num("hoodNeed", 1)
    c.objectNeed, c.doorNeed = num("objectNeed", 1), num("doorNeed", 1)
    c.heavyUp, c.heavyOff, c.heavyLeap = val("heavyUp", true) ~= false, val("heavyOff", true) ~= false, val("heavyLeap", true) ~= false
    c.heavyGap, c.heavyWindow, c.heavyLow = val("heavyGap", true) ~= false, val("heavyWindow", true) ~= false, val("heavyLow", true) ~= false
    c.heavyHood, c.heavyObject = val("heavyHood", true) ~= false, val("heavyObject", true) ~= false
    c.heavyDoor = bool("heavyDoor", false)
    c.xpPerMove = num("xpSpot", 4.5)
    pcall(function()
        KJLC.log(string.format("settings: enabled=%s trigger=%d key=%s (%s) pad=%d keyDist=%.2f keyAngle=%d auto=%d dist=%.2f angle=%d grace=%.1f tops=%d speed=%.2f minEndu=%.2f cost=%.2f heavy=%s cooldown=%.1f ledgeOff=%s offCost=%.2f hood=%s hoodShare=%.2f leap=%s",
            tostring(c.enabled), c.mode, tostring(c.key), tostring(Keyboard.getKeyName(c.key)), c.padButton, c.keyDist, c.keyAngle,
            c.autoNeed, c.autoDist, c.autoAngle, c.runGrace, c.tops,
            c.speed, c.minEndurance, c.enduranceCost, tostring(c.heavyBlocks), c.cooldown, tostring(c.ledgeOff), c.ledgeOffCost, tostring(c.hoodSlide), c.hoodShare, tostring(c.edgeLeap)))
        KJLC.log(string.format("settings: skillLevels=%s xpPerMove=%.1f needs leap=%d gap=%d hood=%d object=%d door=%d heavyDoor=%s",
            tostring(c.skillLevels), c.xpPerMove, c.leapNeed, c.gapNeed, c.hoodNeed, c.objectNeed, c.doorNeed, tostring(c.heavyDoor)))
    end)
end

for _, opt in ipairs(o.data) do
    if opt.id then
        local id = opt.id
        opt.onChangeApply = function(_, newValue)
            fresh[id] = newValue
            local ok, err = pcall(KJLC.applyOptions)
            fresh[id] = nil
            if not ok then KJLC.log("options: " .. tostring(err)) end
        end
    end
end

Events.OnGameStart.Add(function() pcall(KJLC.applyOptions) end)
Events.OnMainMenuEnter.Add(function() pcall(KJLC.applyOptions) end)
