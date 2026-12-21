(in-package #:hexmaw)

(defclass main (org.shirakumo.fraf.trial.harmony:main)
  ()
  (:default-initargs
   :context '(:title "Hexmaw" :width 1280 :height 720)
   ;; Sound is set up below instead.
   :initialize-audio NIL))

(defparameter *max-open-files* 2048
  "Files the C runtime may have open at once on Windows (RAISE-OPEN-FILE-LIMIT).")

(defparameter *c-runtimes* '("ucrtbase.dll" "msvcrt.dll")
  "The C runtimes whose open file limit RAISE-OPEN-FILE-LIMIT raises, those loaded.")

(defun raise-open-file-limit ()
  "On Windows, let each C runtime hold *MAX-OPEN-FILES* files open instead of its default 512.
Every sound voice keeps its Vorbis file open (stb_vorbis's fopen, in the Universal C runtime,
ucrtbase.dll), and 0.1.1's clips came to 534 voices, so the voice past the limit failed to open
(FILE-OPEN-FAILURE, at water-lap.ogg) and the level's scene with it. Each runtime keeps its own
limit, and msvcrt.dll, which SBCL's runtime may use, exports _setmaxstdio too: so each runtime's
is asked for by its module (GetModuleHandleA, GetProcAddress), not by name alone, which found
one that wasn't the vorbis DLL's. All of it is looked up when the game starts, not linked when
it is built: foreign symbols of our own crashed the Windows dump (TERMINATE-PROCESS, dist.lisp)."
  #+win32
  (flet ((foreign (name)
           (or (sb-sys:find-foreign-symbol-address name)
               (error "No ~a." name))))
    (handler-case
        (let ((get-module (foreign "GetModuleHandleA"))
              (get-proc (foreign "GetProcAddress")))
          (sb-alien:load-shared-object "ucrtbase.dll" :dont-save T)
          (dolist (runtime *c-runtimes*)
            (let ((module (sb-alien:alien-funcall
                           (sb-alien:sap-alien (sb-sys:int-sap get-module)
                                               (function sb-sys:system-area-pointer sb-alien:c-string))
                           runtime)))
              (unless (zerop (sb-sys:sap-int module))
                (let ((setmax (sb-alien:alien-funcall
                               (sb-alien:sap-alien (sb-sys:int-sap get-proc)
                                                   (function sb-sys:system-area-pointer
                                                             sb-sys:system-area-pointer sb-alien:c-string))
                               module "_setmaxstdio")))
                  (if (zerop (sb-sys:sap-int setmax))
                      (v:warn :hexmaw "No _setmaxstdio in ~a." runtime)
                      (let ((limit (sb-alien:alien-funcall
                                    (sb-alien:sap-alien setmax (function sb-alien:int sb-alien:int))
                                    *max-open-files*)))
                        (if (< 0 limit)
                            (v:info :hexmaw "Open file limit in ~a: ~d." runtime limit)
                            (v:warn :hexmaw "~a refused an open file limit of ~d."
                                    runtime *max-open-files*)))))))))
      (error (e)
        (v:warn :hexmaw "Couldn't raise the open file limit: ~a" e)))))

(defun start-sound (main)
  "Set up sound, as Trial's Harmony MAIN would (its :INITIALIZE-AUDIO is off). Trial falls back
to a silent output on any failure only when compiled as a release (:trial-release), which
this build isn't: otherwise just on DEVICE-NOT-FOUND. A Windows machine with no sound device
fails otherwise (XAudio2: \"Element not found\"), and the game stopped at start behind an error
box. With no sound, play on silently.
The output is the one HEXMAW_AUDIO asks for, if it starts, else DETECT-SOUND-OUTPUT's (audio.lisp)."
  (raise-open-file-limit)
  (let ((initargs (org.shirakumo.fraf.trial.harmony:server-initargs main)))
    (flet ((try (backend device why)
             (v:info :hexmaw "Sound through ~a: ~a." (sound-output-name backend) why)
             (handler-case
                 (progn (apply #'org.shirakumo.fraf.trial.harmony:try-audio-backend main (drain-for backend)
                               (if (and device (eq backend :alsa)) (list* :device device initargs) initargs))
                        T)
               (error (e)
                 (v:warn :hexmaw "~a wouldn't start: ~a" (sound-output-name backend) e)
                 NIL))))
      (multiple-value-bind (forced device) (requested-sound-output)
        (or (and forced
                 (try forced device (format NIL "asked for~@[, device ~a~]" device)))
            (multiple-value-bind (backend why) (detect-sound-output)
              (and (not (eq backend :dummy)) (try backend NIL why)))
            (progn (v:warn :hexmaw "No sound, playing on without.")
                   (org.shirakumo.fraf.trial.harmony:try-audio-backend main :dummy)))))))

(defmethod finalize :around ((server harmony:server))
  ;; At quit, when Trial finalizes the sound server last of all: stop its thread, but leave its
  ;; memory to the process's end. Freeing it corrupted libmixed's heap on Windows, after XAudio2
  ;; had failed and the dummy output had taken over, and the game hung instead of quitting.
  (ignore-errors (mixed:end server))
  server)

;; Before Trial's own: its display's INITIALIZE-INSTANCE sets up the first scene (SETUP-RENDERING,
;; CHANGE-SCENE), and with no sound server yet ADD-SOUNDS made no voices and the music's weren't
;; allocated, so the main menu at launch was silent until a level was built.
(defmethod initialize-instance :before ((main main) &key)
  (start-sound main))

;; The one :AFTER method MAIN may have: another would replace it.
(defmethod initialize-instance :after ((main main) &key)
  ;; On the main thread, where GLFW wants it: makes Trial's monitor objects of GLFW's. Going
  ;; fullscreen at a monitor's own resolution (APPLY-FULLSCREEN) asks the primary one's video
  ;; mode, which only Trial's class answers; asked of GLFW's, it kills the game.
  (list-monitors (context main))
  (when *fullscreen*
    (apply-fullscreen (context main))))

(defparameter *quit-patience* 60
  "Seconds a quit waits for the game thread to finish what it is in, a level being built, to save
the run after it.")

(defmethod stop :around ((main main))
  ;; Trial gives the game thread a second to end and then signals THREAD-DID-NOT-EXIT, again each
  ;; second after. A level takes longer to build, so the window closed during one ended in that
  ;; error (which a build exits on) and the run was never saved. Keep waiting.
  (let ((waited 0))
    (handler-bind ((thread-did-not-exit (lambda (condition)
                                          (when (<= (incf waited) *quit-patience*)
                                            (continue condition)))))
      (call-next-method))))

(defmethod stop :after ((main main))
  ;; However the game is quit (the window's close button, Exit game, QUIT from anywhere), Trial
  ;; finalizes MAIN, which stops the render loop before it takes the scene down. Here the game
  ;; thread has ended and the run is still whole, so it saves itself.
  (save-run)
  (setf *run-save* NIL))

(defvar *window-icon-set* NIL "Whether this process has given the window its icon.")

(defun set-window-icon ()
  "Give the window data/icon/hexmaw-64.png (tools/make_icon.py) as its icon. Around two bugs
in this Trial and its GLFW binding: (SETF ICON) on a pathname still expects LOAD-IMAGE's old
multiple values, and the binding stores the pixels as C chars, so it fails, in the window
thread, on any byte over 127, while Trial's RGBA-ICON takes only unsigned bytes. So the
pixels go as signed bytes straight onto the window thread's queue, as (SETF ICON) of an
RGBA-ICON would put them. An icon that won't load only logs."
  (handler-case
      (let* ((image (load-image (data-path "icon/hexmaw-64.png") T))
             (bytes (org.shirakumo.fraf.imagine:image-data image))
             (signed (make-array (length bytes) :element-type '(signed-byte 8))))
        (dotimes (i (length bytes))
          (let ((b (aref bytes i))) (setf (aref signed i) (if (< 127 b) (- b 256) b))))
        (org.shirakumo.fraf.trial.glfw::push-event-queue
         (org.shirakumo.fraf.trial.glfw::event-queue *context*) :set-icon
         (list (list signed (org.shirakumo.fraf.imagine:image-w image)
                     (org.shirakumo.fraf.imagine:image-h image)))))
    (error (e) (v:warn :hexmaw "No window icon: ~a" e))))

(defmethod setup-scene ((main main) scene)
  ;; Once a process: the context lives as long as it. Between frames, since the first setup
  ;; runs before the window exists. macOS ignores it (Hexmaw.app has its own).
  (unless *window-icon-set*
    (setf *window-icon-set* T)
    (call-in-render-loop #'set-window-icon scene))
  (build-scene-level scene)
  ;; A scene reload makes a fresh player; carry over where it stood and looked, unless
  ;; the reload starts a new run (START-LEVEL).
  (let ((old *player*)
        (new (make-instance 'player)))
    (when old
      (unless *new-run*
        (v<- (feet new) (feet old))
        (v<- (rotation new) (rotation old))
        (setf (mouse-look new) (mouse-look old)))
      ;; In hand at once, whatever its old slot holds on the new hotbar.
      (setf (wanted-slot new) (wanted-slot old))
      (settle-held new))
    (setf *player* new)
    (enter new scene)
    (when *new-run*
      (setf *new-run* NIL
            *game-state* :playing)
      (reset-player new)
      ;; Come down from the level above (DESCEND): what the player carries comes along.
      (when *carried-state*
        (restore-state new *carried-state*)
        (mark-way-down new)
        (migrate-bindings new)
        (migrate-weapon-items new)
        (migrate-enchantments new)
        (migrate-known-effects new)
        (migrate-tempest-runes new)
        (settle-held new)
        (setf *carried-state* NIL))
      ;; A run's level as it is reached, the first too (a load is the moment its save already has).
      (setf *autosave-due* (and *run-save* (eq *level* :generated) (not *pending-load*)))
      (when (eq *level* :generated)
        (play-sound :level-gong)
        (setf *level-banner-left* *level-banner-time*)
        (announce-settlement))
      (when *boss-fight-start*
        (setf *boss-fight-start* NIL)
        (stand-outside-arena new)
        ;; A spear besides the starting kit, on the next free key, to try the boss against it.
        (give-stack new (make-weapon-stack :spear)))
      (capture-mouse new)))
  ;; The arena's gate, outside the block batches so it can move (boss.lisp).
  (add-arena-gate scene)
  ;; A boss's summons are spawned mid-game, and its kind may be nowhere else in the level.
  (let ((boss (and *arena* (arena-boss *arena*))))
    (when boss
      (preload (make-instance (monster-name (creature-template boss))) scene)
      ;; And the sigils they rise from.
      (preload (make-instance 'summon-sigil :centre (vec 0 0 0) :animation (find-fx-animation (summon-look boss)))
               scene)
      ;; And its moves' marks on the floor (omens.lisp), and the lava its turn may pour (turn.lisp).
      (preload-boss-marks scene)
      (preload-turn scene)
      ;; And its arena's torches put out while it sleeps (entrance.lisp).
      (preload (make-instance 'fx-sprite :animation (find-fx-animation 'torch-unlit)) scene)
      ;; And the Black Knight's look without its shield.
      (when (typep boss 'knight-boss)
        (preload-bare-knight scene))
      ;; And the Ogre Warlord's boulders.
      (when (typep boss 'ogre-boss)
        (preload-warlord scene))))
  (add-blood-pool scene)
  ;; Blood for the debug level's bloodroot to drink (bloodroot.lisp).
  (when (and (eq *level* :test) (not *pending-load*))
    (lay-debug-blood))
  ;; And blood in the cult's forges' floor rings (forge-altar.lisp).
  (unless *pending-load*
    (lay-forge-blood))
  (add-skin-floors scene)
  (add-root-floor scene)
  (add-spark-pool scene)
  (add-shard-pools scene)
  (add-prop-pool scene)
  (add-decal-pool scene)
  (add-wyrm-hole-pool scene)
  (add-maw-bite-pool scene)
  (add-phantom-pool scene)
  (add-window-bars scene)
  (add-bolt-lines scene)
  (add-settlement-director scene)
  (add-heart-veil scene)
  (add-hud scene)
  (add-inventory-view scene)
  (add-status-icons scene)
  (add-hands scene)
  (add-weapon-sprites scene)
  ;; Projectiles and impacts are spawned mid-game; load their shaders and sprites up front.
  (preload-spells scene)
  (preload-status-auras scene)
  ;; And a riftwalker's rifts.
  (preload-riftwalker scene)
  ;; And a rime hag's throws.
  (preload-hag scene)
  ;; And an acolyte's firestorm.
  (preload-firestorm scene)
  (preload-flask scene)
  (preload-forging scene)
  ;; And a bloodroot's seeds and snare.
  (preload-bloodroot scene)
  ;; So are raised skeletons.
  (preload (make-instance 'skeleton-warrior) scene)
  ;; And the bars of an Archnecromancer's bone prison.
  (preload (make-instance 'bone-bar) scene)
  ;; And the circle an Archnecromancer's grave-walk draws.
  (preload (make-instance 'walk-circle :spell (find-spell 'grave-walk-circle) :centre (vec 0 0 0)
                                      :animation (find-fx-animation 'grave-circle))
           scene)
  ;; And on the test level the guards STAGE-FIGHT (level.lisp) sets against monsters.
  (when (eq *level* :test)
    (preload (make-npc "guard" (vec 0 0 0) 0.0) scene))
  ;; And the dust an ogre kicks up.
  (preload (make-instance 'upright-fx :animation (find-fx-animation 'ogre-dust)) scene)
  ;; And the loot imps carry off and drop.
  (preload-pickups scene)
  (enter (make-instance 'menu-controller) scene)
  (add-music scene)
  (add-sounds scene)
  ;; The automap screen (map-view.lisp), after the player: its camera mustn't become the scene's.
  (add-map-view scene)
  ;; The world draws into one pass, at the render scale (settings.lisp), and the menus (Alloy)
  ;; into another. The HUD pass draws at the window's size, so its text stays sharp: the world
  ;; scaled up behind it, the HUD, then the menus over everything. It is what reaches the screen.
  (let ((ui (persistent-menu-ui)))
    (setf *render-pass* (make-instance 'game-pass)
          *hud-pass* (make-instance 'hud-pass)
          *output-pass* *hud-pass*)
    (connect (port *render-pass* 'color) (port *hud-pass* 'world-layer) scene)
    (connect (port ui 'color) (port *hud-pass* 'ui-layer) scene))
  (enter (make-instance 'world-backdrop) scene)
  (enter (make-instance 'menu-overlay) scene)
  ;; A loaded game: the save over the level just built from its seed (save.lisp).
  (when *pending-load*
    (unless (restore-run scene)
      (cond ((getf *pending-load* :kept)
             (restart-kept-run))
            (T
             (refuse-load :broken)
             ;; Half laid over the level by then: the test level replaces it on the next tick.
             (setf *loading-countdown* 1)))))
  ;; A load that couldn't be, here or in BUILD-SCENE-LEVEL: the main menu says why.
  (when *refused-load*
    (show-title)
    (show-refusal *refused-load*)
    (setf *refused-load* NIL)))

(define-shader-pass layer-pass (render-pass) ()
  (:documentation "A pass of the scene's objects: Trial's, but with what has a LATE-RANK moved, by
rank, to the start of the frame (below 0: the world behind the HUD) or its end (see-through
water, then whole-screen tints, then the menus), else in the order it came."))

(define-shader-pass game-pass (layer-pass)
  ((color :port-type output :attachment :color-attachment0 :reader color
          :texspec (:width (render-size width) :height (render-size height)
                    :min-filter :nearest :mag-filter :nearest))
   (depth :port-type output :attachment :depth-stencil-attachment :reader depth
          :texspec (:width (render-size width) :height (render-size height))))
  (:documentation "The world, at the render scale's share of the window, scaled up without smoothing
behind the HUD (WORLD-BACKDROP). Drawing every pixel is most of a frame's cost on a slow or
software renderer, so a smaller world is the one setting that makes a large difference there."))

(define-shader-pass hud-pass (layer-pass)
  ((world-layer :port-type input)
   (ui-layer :port-type input))
  (:documentation "The window: the world pass's picture (WORLD-BACKDROP), the HUD (HUD-ELEMENT) and
the hands and weapons over it, and the menu pass's over all (MENU-OVERLAY). Drawing the HUD
straight onto the world spares a pass that reads three pictures the window's size back, which
under software OpenGL cost 40 ms a frame at 1280x720."))

(defmethod object-renderable-p ((element hud-element) (pass game-pass)) NIL)
(defmethod object-renderable-p ((object renderable) (pass hud-pass)) NIL)
(defmethod object-renderable-p ((element hud-element) (pass hud-pass)) T)

;; A preloaded class is entered into every pass (Trial builds its program there): only into the
;; one that draws it, or every world shader is built twice.
(defmethod enter :around ((class shader-entity-class) (pass game-pass))
  (unless (subtypep class 'hud-element)
    (call-next-method)))

(defmethod enter :around ((class shader-entity-class) (pass hud-pass))
  (when (subtypep class 'hud-element)
    (call-next-method)))

(defmethod render :before ((pass hud-pass) target)
  ;; It runs after the menu pass, whose renderer sets its own blending.
  (gl:enable :blend)
  (gl:blend-func :src-alpha :one-minus-src-alpha))

;;; A pass's picture drawn over the whole window by the HUD pass, which binds it as LAYER.

;; RENDERABLE: without it the pass draws it without preparing its program for the pass, and
;; the sampler never gets the layer's texture unit.
(define-shader-entity layer-quad (hud-element renderable)
  ((vertex-array :initform (// 'trial 'fullscreen-square) :accessor vertex-array)))

(defmethod stage :after ((quad layer-quad) (area staging-area))
  (stage (vertex-array quad) area))

;; On the map screen too, whose camera draws only what MAP-DRAWN-P allows.
(defmethod map-drawn-p ((quad layer-quad)) T)

(defmethod render ((quad layer-quad) (program shader-program))
  ;; Over everything, and leaving the depth the HUD's elements sort themselves by.
  (with-pushed-features
    (disable-feature :depth-test)
    (with-depth-mask NIL
      (render (vertex-array quad) program))))

(define-class-shader (layer-quad :vertex-shader)
  "layout (location = TRIAL_V_LOCATION) in vec3 position;
layout (location = TRIAL_V_UV) in vec2 in_uv;
out vec2 layer_uv;

void main(){
  gl_Position = vec4(position.xy, 0.0, 1.0);
  layer_uv = in_uv;
}")

(define-shader-entity world-backdrop (layer-quad)
  ((veil :initform 0.0 :accessor backdrop-veil
         :documentation "0 to 1: how far the world is blocked out behind a screen that wants it
calm (WORLD-VEILED-P), eased over *BACKDROP-VEIL-TIME*.")
   (clock :initform 0 :accessor backdrop-clock :documentation "GET-INTERNAL-REAL-TIME at the last frame.")
   (screen :initform (vec2 1 1) :reader backdrop-screen))
  (:documentation "The world pass's picture, the window's background, each of its pixels a square
of the window's (nearest filtering) at a render scale below 1. Behind the spellforge it is blocked
out: big squares of its colours, greyed and darkened, so the room is still there but no edge or
colour of it fights the panel."))

(defmethod hud-shown-p ((backdrop world-backdrop)) T)
(defmethod late-rank ((backdrop world-backdrop)) -1)

(defparameter *backdrop-veil-time* 0.2 "Seconds the world takes to block out, or come back.")
(defparameter *backdrop-block-rows* 90
  "The blocked-out world's squares: the window's height over this, in screen pixels (8 at 720 rows).")
(defparameter *backdrop-grey* 0.85 "How far the blocked-out world's colours go to grey.")
(defparameter *backdrop-shade* (vec3 0.42 0.39 0.35)
  "What the blocked-out world is multiplied by: dark, and a little warm, toward the panel's browns.")

(defun world-veiled-p ()
  "True while the world behind the screen should be blocked out: the spellforge's panel."
  (eq *game-state* :forge))

(defun step-backdrop-veil (backdrop)
  "Ease BACKDROP's veil toward 1 while WORLD-VEILED-P, else 0, by the real time since the last
frame. Here, not in a tick: the HUD pass's quads get none."
  (let* ((now (get-internal-real-time))
         (dt (min 0.1 (/ (- now (backdrop-clock backdrop)) (float internal-time-units-per-second 0f0))))
         (target (if (world-veiled-p) 1.0 0.0))
         (step (/ dt *backdrop-veil-time*))
         (veil (backdrop-veil backdrop)))
    (setf (backdrop-clock backdrop) now
          (backdrop-veil backdrop) (if (< veil target) (min target (+ veil step)) (max target (- veil step))))))

(defmethod render :before ((backdrop world-backdrop) (program shader-program))
  (step-backdrop-veil backdrop)
  (let ((veil (backdrop-veil backdrop))
        (screen (backdrop-screen backdrop)))
    (setf (uniform program "veil") veil)
    (when (< 0.0 veil)
      (setf (vx screen) (float (width *context*) 0f0)
            (vy screen) (float (height *context*) 0f0))
      (setf (uniform program "screen") screen
            (uniform program "block") (* veil (max 1.0 (float (round (height *context*) *backdrop-block-rows*) 0f0)))
            (uniform program "grey") (float *backdrop-grey* 0f0)
            (uniform program "shade") *backdrop-shade*))))

(define-class-shader (world-backdrop :fragment-shader)
  "uniform sampler2D world_layer;
uniform float veil;
uniform float block;
uniform float grey;
uniform vec2 screen;
uniform vec3 shade;
in vec2 layer_uv;
out vec4 color;

void main(){
  vec3 c = texture(world_layer, layer_uv).rgb;
  if(veil > 0.0){
    // Each square the average of four samples in it, so it is its area's colour, not one pixel's.
    float b = max(1.0, block);
    vec2 cell = floor(gl_FragCoord.xy / b) * b;
    vec3 m = vec3(0.0);
    for(int i = 0; i < 2; i++){
      for(int j = 0; j < 2; j++){
        m += texture(world_layer, (cell + b * vec2(0.25 + 0.5 * float(i), 0.25 + 0.5 * float(j))) / screen).rgb;
      }
    }
    m = m * 0.25;
    float l = dot(m, vec3(0.299, 0.587, 0.114));
    vec3 v = mix(m, vec3(l), grey) * shade;
    c = mix(c, v, veil);
  }
  color = vec4(c, 1.0);
}")

(define-shader-entity menu-overlay (layer-quad) ()
  (:documentation "The menu pass's picture over everything, while a panel is up. Otherwise the menu
pass doesn't draw at all (MAIN's UPDATE): an empty one still cost a pass the window's size."))

(defmethod hud-shown-p ((overlay menu-overlay))
  (and *menu-ui* (active-p *menu-ui*)))

(defmethod late-rank ((overlay menu-overlay)) 100)

(define-class-shader (menu-overlay :fragment-shader)
  "uniform sampler2D ui_layer;
in vec2 layer_uv;
out vec4 color;

void main(){
  color = texture(ui_layer, layer_uv);
}")

(defparameter *depth-prepass-enabled* T
  "True to draw the level's batches depth-only first (GAME-PASS's RENDER-FRAME), so each pixel of
the level is lit once. Its pixels were shaded 1.65 times on average, 2.2 in the rock caves.")

(defmethod render-frame ((pass game-pass) frame)
  ;; Trial's PER-OBJECT-PASS's, with a depth pre-pass: the level's batches (BLOCK-PIECEs) are drawn
  ;; first with no colour and their shader cut short (*DEPTH-PREPASS*), then the frame as ever, so
  ;; the lighting runs only for the nearest surface at each pixel. The same
  ;; program and vertex shader both times, so the depths match exactly.
  (let ((framebuffer (framebuffer pass)))
    (activate framebuffer)
    (bind-textures pass)
    (when *depth-prepass-enabled*
      (let ((*depth-prepass* T))
        (gl:color-mask NIL NIL NIL NIL)
        (unwind-protect
             (loop for (object . program) across frame
                   do (when (typep object 'block-piece)
                        (render-with pass object program)))
          (gl:color-mask T T T T))))
    ;; Trial's depth test is LEQUAL (display.lisp), so the second drawing passes where the first wrote.
    (loop for (object . program) across frame
          do (render-with pass object program))
    (deactivate framebuffer)))

(defvar *late-entries* (make-array 32 :adjustable T :fill-pointer 0)
  "Scratch for LAYER-PASS's SORT-FRAME, kept so a frame allocates nothing.")

(defmethod construct-frame ((pass layer-pass))
  ;; Trial's (shader-pass.lisp) makes a closure a frame, and walks the scene through its bags'
  ;; sequence iterators, two closures a bag. The same frame, made walking the bags' vectors.
  (let* ((frame (frame pass))
         (index 0)
         (total (array-total-size frame))
         (renderable-table (trial::renderable-table pass))
         (camera (camera pass)))
    (labels ((store (object program)
               (when (<= total (incf index))
                 (adjust-array frame (* 2 total))
                 (loop for i from total below (* 2 total)
                       do (setf (aref frame i) (cons NIL NIL)))
                 (setf total (* 2 total)))
               (let ((entry (aref frame (1- index))))
                 (setf (car entry) object
                       (cdr entry) program)))
             (visit (node)
               (when (or (null camera) (in-view-p node camera))
                 (let ((program (gethash node renderable-table)))
                   (when program (store node program))))
               (typecase node
                 (bag
                  ;; Read afresh each step: Trial's iterator allows for the current one leaving.
                  (loop with i of-type fixnum = 0
                        while (< i (slot-value node 'trial::%count))
                        do (let ((child (svref (trial::%objects node) i)))
                             (visit child)
                             (when (eq child (svref (trial::%objects node) i))
                               (incf i)))))
                 (container
                  (org.shirakumo.trivial-extensible-sequences:dosequence (child node)
                    (visit child))))))
      (visit (scene pass)))
    (setf (fill-pointer frame) index)
    (sort-frame pass frame)))

(defmethod sort-frame ((pass layer-pass) frame)
  (let ((late *late-entries*) (j 0) (early 0))
    (shrink-vector late)
    ;; A stable partition in place: each entry is a cons (object . program) the frame reuses.
    (loop for i from 0 below (length frame)
          for entry = (aref frame i)
          do (if (late-rank (car entry))
                 (vector-push-extend entry late)
                 (progn (setf (aref frame j) entry) (incf j))))
    ;; The ranked ones by rank: an insertion sort, stable, and they are few.
    (loop for i from 1 below (length late)
          for entry = (aref late i)
          for rank = (late-rank (car entry))
          do (loop for k downfrom (1- i) to 0
                   while (< rank (late-rank (car (aref late k))))
                   do (setf (aref late (1+ k)) (aref late k))
                   finally (setf (aref late (1+ k)) entry)))
    ;; Those below 0 go first: the rest move up to make room for them.
    (loop while (and (< early (length late)) (< (late-rank (car (aref late early))) 0))
          do (incf early))
    (when (< 0 early)
      (loop for k downfrom (1- j) to 0
            do (setf (aref frame (+ k early)) (aref frame k)))
      (loop for k from 0 below early
            do (setf (aref frame k) (aref late k))))
    (loop for k from early below (length late)
          for at from (+ j early)
          do (setf (aref frame at) (aref late k)))
    frame))

(defparameter *max-ticks-per-frame* 5
  "The most ticks run between two frames. Trial's loop runs as many as the frame took (100 a
second) before it draws, up to 10 s of them, so on a machine too slow to draw a frame in 50 ms
each frame came with more ticks to catch up, which made it slower still: under software OpenGL
(Mesa's llvmpipe on 4 cores) 27 ticks a frame took 80 of every 270 ms. Past this many the rest
are dropped, and the game runs slower than real time instead, as old games did below their
frame rate.")

(defvar *frame-ticks* 0 "Ticks run since the last frame was drawn.")

(defmethod update :around ((main main) tt dt fc)
  (setf *game-thread* (bt:current-thread))
  (when (< *frame-ticks* *max-ticks-per-frame*)
    (incf *frame-ticks*)
    (let ((start (get-internal-real-time)))
      ;; A boss's death slows the world for a moment (entrance.lisp).
      (step-slow-motion dt)
      (handler-bind ((error (lambda (e) (guard-runtime-error e :update))))
        (call-next-method))
      (incf (aref *frame-timing* 0) (- (get-internal-real-time) start))
      (incf (aref *frame-timing* 2)))))

;; Trial's UPDATE for its MAIN, replaced for ours: it fills its pooled tick events through
;; INITIALIZE-INSTANCE with keyword arguments, which conses their list three times a tick. These
;; take the same pooled events and set their three slots. Compare with Trial's main.lisp when the
;; dists are bumped (patches.lisp has the rest of what is redefined).
(defun issue-tick-event (scene class tt dt fc)
  (let ((event (trial::acquire-event (gethash class trial::+event-pools+))))
    (setf (slot-value event 'trial::tt) tt
          (slot-value event 'trial::dt) dt
          (slot-value event 'trial::fc) fc)
    (trial::queue-push event (trial::queue scene))))

(defmethod update ((main main) tt dt fc)
  (let ((scene (scene main)))
    (issue-tick-event scene 'trial::pre-tick tt dt fc)
    (issue-tick-event scene 'trial::tick tt dt fc)
    (issue-tick-event scene 'trial::post-tick tt dt fc)
    (process scene)))

;; Trial's RENDER-LOOP (render-loop.lisp), copied for ours with two changes: the clock goes to UPDATE,
;; and the frame's time into FRAME-TIME, as single floats, so neither is boxed (a double handed to a
;; function or stored in a slot is), 16 bytes each, a tick and a frame. The clock is kept in doubles
;; here; a tick's TT is read by nothing but Trial's powersave ping, which compares it 10 s apart
;; (its DISPLAY's UPDATE :AFTER declared it a double: patches.lisp).
;; Compare with Trial's render-loop.lisp when the dists are bumped.
(defmethod render-loop ((main main))
  (declare (optimize speed))
  (let ((fc 0))
    (declare (type fixnum fc))
    (with-simple-restart (trial::exit-render-loop "Exit the render loop entirely.")
      (trial::with-unwind-protection (v:info :trial.render-loop "Exiting render-loop for ~a." main)
        (v:debug :trial.render-loop "Entering render-loop")
        (trial::with-retry-restart (trial::reset-render-loop "Reset the render loop timing, not catching up with lost frames.")
          (let ((tt 0.0d0)
                (fdt (coerce (trial::delta-time main) 'single-float))
                (dt (coerce (trial::delta-time main) 'double-float))
                (target-frame-time (coerce (trial::target-frame-time main) 'double-float))
                (current-time (trial::current-time))
                ;; Big, so an UPDATE happens before the first RENDER.
                (accumulator 1000.0d0)
                (new-time 0.0d0)
                (frame-time 0.0d0)
                (extra-time 0.0d0))
            (declare (type double-float tt dt current-time accumulator new-time frame-time))
            (trial::with-error-logging (:trial.render-loop "Error in render thread")
              (loop while (trial::thread main)
                    do (loop (setf new-time (trial::current-time))
                             (setf frame-time (- new-time current-time))
                             (setf extra-time (- target-frame-time frame-time))
                             (when (<= extra-time 0.0)
                               (return))
                             (sleep extra-time))
                       (setf current-time new-time)
                       (incf accumulator frame-time)
                       (loop while (<= dt accumulator)
                             do (when (<= 10d0 accumulator)
                                  (setf accumulator dt))
                                (update main (coerce tt 'single-float) fdt fc)
                                (decf accumulator dt)
                                (incf tt dt)
                                (incf fc))
                       (setf (trial::frame-time main) (coerce frame-time 'single-float))
                       (with-simple-restart (abort "Abort the update and retry.")
                         (render main main))))))))))

(defmethod update :after ((main main) tt dt fc)
  ;; Hit-stop runs out only in play, so a menu opened mid-hit doesn't eat it.
  (when (eq *game-state* :playing)
    (setf *hit-stop* (max 0.0 (- *hit-stop* dt))))
  (advance-light-clock dt)
  ;; Clear to the fog colour so geometry fades into the background; the map has its own.
  (when *render-pass*
    (let ((clear (clear-color *render-pass*))
          (color (if (eq *game-state* :map) *map-background* (fog-color))))
      (setf (vx clear) (vx color) (vy clear) (vy color) (vz clear) (vz color) (vw clear) 1.0)))
  ;; The menu pass draws only while a panel is up: an empty one still cost a whole-window pass
  ;; a frame (25 of 190 ms under software OpenGL). MENU-OVERLAY shows it.
  (when *menu-ui*
    (setf (active-p *menu-ui*) (and (trial-alloy:find-panel 'menu-panel) T))))

(defmethod render :before ((main main) target)
  (incf *render-frame*)
  ;; The nearest lights, for every lit shader this frame (lights.lisp). The map draws nothing lit.
  (unless (eq *game-state* :map)
    (gather-lights)))

(defmethod render :around ((main main) target)
  (setf *frame-ticks* 0)
  (let ((start (get-internal-real-time)))
    (handler-bind ((error (lambda (e) (guard-runtime-error e :render))))
      (call-next-method))
    (incf (aref *frame-timing* 1) (- (get-internal-real-time) start))))

(defun level-status ()
  "Which level the player is on and where it is left by, for STATUS."
  (format NIL "~a~@[; ~a~]"
          (if (eq *level* :generated)
              (format NIL "level ~d of ~d, ~:[no exit~;~:*exit at ~{(~,2f ~,2f ~,2f)~^, ~}~]" *run-depth* (run-length)
                      (loop for (at) across *level-exits*
                            append (list (vx at) (vy at) (vz at))))
              (format NIL "level ~(~a~)" *level*))
          (let ((parts (remove NIL (list (arena-status) (settlement-status) (augury-status)))))
            (and parts (format NIL "~{~a~^; ~}" parts)))))

(defun augury-status ()
  "The level's augury shrines and what they foretell (augury.lisp), for STATUS, or NIL without one."
  (when (plusp (length *augury-shrines*))
    (format NIL "~d augury shrine~:p (~{~a~^, ~}) foretelling ~a"
            (length *augury-shrines*)
            (loop for (block) across *augury-shrines*
                  collect (let ((c (v* (v+ (map-block-low block) (map-block-high block)) 0.5)))
                            (format NIL "~a at (~,1f ~,1f)" (map-block-name block) (vx c) (vz c))))
            (augury-summary))))

(defun arena-status ()
  "The arena and its boss, for STATUS, or NIL without one."
  (let* ((arena *arena*)
         (boss (and arena (arena-boss arena))))
    (when arena
      (let ((door (connector-location (arena-door arena))))
        (format NIL "arena door at (~,2f ~,2f ~,2f) ~:[open~;sealed~]~@[, boss ~a~]"
                (vx door) (vy door) (vz door) (sealed arena)
                (and boss (format NIL "~(~a~) ~a ~d/~d hp~:[~; dormant~]~:[~; enraged~] powers ~(~{~a~^ ~}~)~@[ using ~(~a~)~]~
                                       ~@[, move ~(~a~)~]~:[~; released~]~:[~; first~] spent ~,2f gap ~,2f area ~,2f~
                                       , next ~(~a~) #~d waited ~,1f, seen ~(~{~a~^ ~}~), stagger ~,1f/~,1f~
                                       ~:[~;~:*, broken ~,2f~]~:[~;~:*, guard ~,2f~]"
                                  (boss-kind boss) (boss-title boss) (max 0 (health boss)) (max-health boss)
                                  (dormant boss) (enraged boss) (boss-powers boss) (boss-power boss)
                                  (move boss) (move-released boss) (move-first boss) (spent boss) (power-gap boss)
                                  (area-left boss) (next-power boss) (rotation-index boss) (rotation-wait boss)
                                  (seen-powers boss) (break-meter boss) (break-threshold boss)
                                  (and (< 0 (broken boss)) (broken boss))
                                  (and (< 0 (stagger-guard boss)) (stagger-guard boss)))))))))

(defgeneric brain-label (creature)
  (:documentation "What STATUS shows CREATURE doing: its BRAIN, and a knight's charge.")
  (:method ((creature creature)) (brain creature))
  (:method ((knight knight))
    (if (charge knight) (format NIL "~(~a~) charge:~(~a~)" (brain knight) (charge knight)) (brain knight))))

(defun status ()
  "One-line summary of the running game, for agents and the REPL."
  (if (game-running-p)
      (let* ((feet (feet *player*)) (rot (rotation *player*))
             (now (get-internal-real-time))
             (active (count-if (lambda (e) (< (- now (getf e :last-time)) (* 2 internal-time-units-per-second)))
                               *runtime-errors*)))
        (format NIL "running, ~a; ~a; player feet (~,2f ~,2f ~,2f) pitch ~,2f yaw ~,2f grounded ~a~@[ on ~(~a~)~]~:[~; swimming~]~@[ climbing~*~] speed ~,2f hp ~d mana ~d stamina ~,1f~:[~; winded~]~@[ breath ~,1f~] weapon ~(~a~)~@[ casting ~a~] hotbar ~a quickslot ~(~a~) bag ~a; ~
                     creatures ~{~a~^, ~}; ~d runtime error~:p firing now, ~d recorded (tools/hd errors)"
                (case *game-state*
                  (:title "main menu up, world frozen (start with (game (start-game)))")
                  (:paused "paused, world frozen (resume with (game (resume-game)))")
                  (:loading "building a level, world frozen")
                  (:map "map open, world frozen (close with (game (close-map)))")
                  (:inventory "inventory open, world frozen (close with (game (close-inventory)))")
                  (:talk (format NIL "talking to ~a, world frozen (close with (game (end-talk)))" (townsfolk-title *talk-target*)))
                  (:forge "spellforge open, world frozen (close with (game (close-forge)))")
                  (:forging "forging a rune at the spellforge, world frozen (end with (game (end-forging)))")
                  (:dead "player dead, world frozen (leave with (game (exit-to-title)))")
                  (:victory "boss slain, run won, world frozen (leave with (game (exit-to-title)))")
                  (T "playing"))
                (level-status)
                (vx feet) (vy feet) (vz feet) (vx rot) (vy rot) (grounded *player*) (footing *player*)
                (swimming *player*) (climbing *player*)
                (let ((v (velocity *player*))) (sqrt (+ (expt (vx v) 2) (expt (vz v) 2))))
                (health *player*) (floor (mana *player*)) (stamina *player*) (winded *player*)
                (and (< (breath *player*) *breath-time*) (breath *player*)) (weapon *player*)
                (and (held-spell *player*) (spell-title (held-spell *player*)))
                (format NIL "[~{~a~^ ~}]" (loop for stack in (hotbar *player*) for i from 1
                                                collect (format NIL "~d:~a~:[~;*~]" i (stack-label stack)
                                                                (eql (1- i) (wanted-slot *player*)))))
                (let ((*print-pretty* NIL)) (princ-to-string (quickslot *player*)))
                (format NIL "(~{~a~^ ~})" (mapcar #'stack-label (remove NIL (inventory *player*))))
                (map 'list (lambda (c)
                             (format NIL "~(~a~)~@[ elite:~(~a~)~] ~:[~d/~d hp ~(~a~)~;dead~*~*~*~] at (~,2f ~,2f)~@[ on ~(~a~)~]"
                                     (type-of c) (and (typep c 'elite) (elite-trait c))
                                     (dead c) (health c) (max-health c) (brain-label c)
                                     (vx (location c)) (vz (location c)) (footing c)))
                     *creatures*)
                active (length *runtime-errors*)))
      "not running"))

(defparameter *passing-glfw-errors*
  '(:format-unavailable :platform-error :cursor-unavailable :feature-unavailable :feature-unimplemented
    :invalid-value :invalid-enum)
  "GLFW error codes the game logs and carries on past. GLFW keeps an error until the next call asks
for it, which is mostly the input loop's event polling: there a clipboard (X11 selection) another
program owned and GLFW couldn't convert, FORMAT-UNAVAILABLE, stopped the main thread in the debugger
as the window got focus back, and the game froze. Trial ignores polling errors only in a
:TRIAL-RELEASE build, which this isn't. A window that can't be made (:API-UNAVAILABLE,
:VERSION-UNAVAILABLE, :PLATFORM-UNAVAILABLE) and the rest still signal.")

(defvar *glfw-errors-passed* 0 "How many GLFW errors the game has carried on past, for the log.")

(defun pass-glfw-error (error)
  "Log a GLFW ERROR of *PASSING-GLFW-ERRORS* and take its \"Ignore the error\" restart (GLFW
signals with CERROR). The first ten and every hundredth after, so a repeating one doesn't flood
the log."
  (when (member (org.shirakumo.fraf.glfw:code error) *passing-glfw-errors*)
    (let ((n (incf *glfw-errors-passed*)))
      (when (or (<= n 10) (zerop (mod n 100)))
        (v:warn :hexmaw "Carrying on past a GLFW error (~d so far): ~a" n error)))
    (continue error)))

;; Trial's GLFW backend answers a request for the input thread (only the clipboard's read,
;; `(clipboard context)`, asks one) by setting the request's argument to the answer and its type to
;; T, but its AWAIT-EVENT-QUEUE waited for the argument to be T: so the asker waited for ever, unless
;; the answer happened to be T. This one waits on the type, as the input loop marks it, then frees
;; the cell. Redefined here rather than in the library, which isn't checked in; it isn't inlined, so
;; REQUEST-EVENT-QUEUE's callers take it.
(in-package #:org.shirakumo.fraf.trial.glfw)

(defun await-event-queue (queue i)
  (declare (type (simple-vector 128) queue))
  (declare (type (integer 0 127) i))
  (loop for cell = (the request (svref queue i))
        do (if (eq (request-type cell) T)
               (let ((result (shiftf (request-arg cell) +none+)))
                 (setf (request-await cell) NIL
                       (request-type cell) +none+)
                 (return result))
               (sleep 0.0001))))

(in-package #:hexmaw)

(defun launch (&rest args)
  ;; The player's settings (settings.lisp), before the window and the player exist.
  (load-settings-file)
  (remove-old-saves)
  (when (eql 1 (env-integer "HEXMAW_FULLSCREEN"))
    (setf *fullscreen* T))
  ;; Trial's default settings are fullscreen at monitor resolution. Override in
  ;; memory only: saving would write ~/.config/shirakumo/trial/settings.lisp,
  ;; which every Trial game shares. The window opens as a window, and goes
  ;; fullscreen at the monitor's own resolution once it is up (MAIN's
  ;; INITIALIZE-INSTANCE), as Settings' checkbox puts it.
  (let ((org.shirakumo.fraf.trial::*save-settings* NIL))
    (setf (setting :display :fullscreen) NIL))
  ;; Trial's input loop runs in this thread (LAUNCH-WITH-CONTEXT), so the handler covers its polling.
  (handler-bind ((org.shirakumo.fraf.glfw:glfw-error #'pass-glfw-error))
    (apply #'trial:launch 'main args)))

(defun dev-launch ()
  "Entry point for run.sh: eval server (and Swank if asked), then the game.
Quits the process when the window closes."
  (start-eval-server)
  (setf *game-state* (if (eql 1 (env-integer "HEXMAW_SKIP_MENU")) :playing :title))
  (let ((swank-port (env-integer "HEXMAW_SWANK_PORT")))
    (when swank-port
      (ql:quickload :swank :silent T)
      (uiop:symbol-call :swank :create-server :port swank-port :dont-close T)))
  (unwind-protect (launch)
    (stop-eval-server)
    (uiop:quit 0)))

;; Every kind's kit, now that every power is defined (the kinds' own load after boss.lisp).
(dolist (problem (kit-problems))
  (warn "Boss kit: ~a." problem))
