(in-package #:hexmaw)

;;; Menus: the main menu at startup and the pause menu on Esc, built with Alloy,
;;; Trial's UI toolkit. Alloy draws into its own pass (MENU-UI), which setup-scene
;;; blends over the game. *GAME-STATE* (creature.lisp) says which menu is up; the
;;; transition functions below change it and can be called from tools/hd, e.g.
;;; tools/hd '(game (start-game))'. The MENU-CONTROLLER keeps the shown panel in
;;; line with the state, so a scene reset brings the right menu back by itself.

(defparameter *menu-dim* 0.6 "Opacity of the dark backdrop behind a menu.")
(defparameter *menu-width* 320 "Width of the button column, in UI units (pixels at 1280×720).")
(defparameter *menu-row-height* 48)
(defparameter *menu-row-gap* 8)

(define-shader-pass menu-ui (trial-alloy:base-ui) ())

(defparameter *menu-font* "fonts/Jersey15.json"
  "The menus' typeface: an MSDF atlas under data/, made from the OFL font beside it. Alloy's
own default is Arial, which the build leaves out.")

(defmethod simple:request-font ((ui menu-ui) (font (eql :default)) &key)
  (simple:request-font ui (data-path *menu-font*)))

;;; Measuring text in the menu font, as Alloy lays it out: a row too short for its text draws
;;; none of it, and Jersey 15 isn't fixed-width, so counting characters guesses wrong both ways.

(defvar *menu-font-data* NIL "The menu font's metrics, a 3B-BMFONT read once by MENU-FONT-DATA.")

(defun menu-font-data ()
  (or *menu-font-data*
      (setf *menu-font-data* (3b-bmfont:read-bmfont (data-path *menu-font*)))))

(defun menu-font-scale (size)
  "What Alloy's MSDF renderer multiplies the font's own units by to draw it at SIZE (its
TEXT's SCALE, msdf.lisp)."
  (* (/ size (3b-bmfont:base (menu-font-data))) (/ 32 35)))

(defun menu-text-width (text size)
  "TEXT's width in UI units drawn in the menu font at SIZE: its glyphs' advances, as Alloy lays
it out (the font has no kerning)."
  (let ((font (menu-font-data)))
    (* (menu-font-scale size)
       (loop for char across text
             sum (3b-bmfont:glyph-xadvance (3b-bmfont:char-data char font))))))

(defun text-height (lines size)
  "The height, in UI units, Alloy gives LINES lines of the menu font at SIZE."
  (* lines (menu-font-scale size) (3b-bmfont:line-height (menu-font-data))))

(defun wrap-to-width (text width size)
  "TEXT broken at spaces into lines no wider than WIDTH UI units at SIZE, as Alloy wraps it (a
word wider than that alone on its line). A couple of units are kept spare, against rounding."
  (let ((width (- width 2)) (lines ()) (line NIL))
    (dolist (word (loop with start = 0
                        for space = (position #\Space text :start start)
                        for word = (subseq text start space)
                        unless (string= word "") collect word
                        while space do (setf start (1+ space))))
      (let ((longer (if line (concatenate 'string line " " word) word)))
        (cond ((or (null line) (<= (menu-text-width longer size) width)) (setf line longer))
              (T (push line lines) (setf line word)))))
    (nreverse (cons (or line "") lines))))

(defun fit-to-width (text width size &optional (tail "…"))
  "TEXT, or as much of it as fits in WIDTH UI units at SIZE with TAIL after it."
  (if (<= (menu-text-width text size) (- width 2))
      text
      (loop for end downfrom (length text) above 0
            for cut = (concatenate 'string (string-right-trim " " (subseq text 0 end)) tail)
            when (<= (menu-text-width cut size) (- width 2)) return cut
            finally (return tail))))

;; With no panel up there is nothing for Alloy to animate, and its layout's update allocated every
;; tick. MAIN's UPDATE turns the pass on as a panel comes up.
(defmethod trial:handle ((ev trial:tick) (ui menu-ui))
  (when (active-p ui)
    (call-next-method)))

(defvar *menu-ui* NIL "The menu pass, reused by every scene; see PERSISTENT-MENU-UI.")

(defun persistent-menu-ui ()
  "The menu pass for a new scene. Alloy keeps its fonts on the pass, and a fresh pass
re-reads every font from disk (about 300 ms), so a scene rebuild reuses the old one,
cut loose from the old scene's passes."
  (let ((ui *menu-ui*))
    (cond (ui
           ;; A node lives in one container at a time; the old scene is being replaced.
           (when (container ui)
             (leave ui (container ui)))
           (org.shirakumo.flow:sever ui)
           ui)
          (T
           (setf *menu-ui* (make-instance 'menu-ui))))))

;;; Panels.

(defclass menu-backdrop (alloy:grid-layout)
  ((dim :initarg :dim :initform *menu-dim* :reader backdrop-dim
        :documentation "Its veil's opacity: the spellforge's is none, since the world behind it is
blocked out (WORLD-BACKDROP)."))
  (:documentation "Fills the screen with a dark veil and holds the menu in its centre cell."))

(presentations:define-realization (presentations:default-look-and-feel menu-backdrop)
  ((:veil simple:rectangle)
   (alloy:margins)
   :pattern (chroma:color 0 0 0 (backdrop-dim alloy:renderable))))

;; The main menu and the loading screen cover the game with a splash picture
;; (data/splash/, from tools/make_splash.py) instead of the veil.
(defparameter *splash-dim* 0.6 "Opacity of the veil over a splash, so the menu stands out.")
(defparameter *title-menu-top* 150
  "UI units from the top of the screen to the main menu, which puts it in the maw's dark
throat, under the upper fangs of its splash.")

(defclass splash-backdrop (menu-backdrop)
  ((splash :initarg :splash :reader splash
           :documentation "The picture's path under data/splash/, without extension."))
  (:documentation "A MENU-BACKDROP that draws a picture over the whole screen, cropped to cover it."))

(defun splash-image (renderer name)
  ;; The renderer caches images by path, and the menu pass outlives scenes, so each
  ;; picture is read once. Nearest filtering keeps its pixels hard.
  (simple:request-image renderer (data-path (format NIL "splash/~a.png" name))
                        :filtering :nearest))

(presentations:define-realization (presentations:default-look-and-feel splash-backdrop)
  ((:splash simple:icon)
   (alloy:margins)
   (splash-image alloy:renderer (splash alloy:renderable))
   :sizing :cover :halign :middle :valign :middle)
  ((:veil simple:rectangle)
   (alloy:margins)
   :pattern (chroma:color 0 0 0 *splash-dim*)))

(defparameter *menu-text-color* (chroma:color 0.92 0.88 0.78))
(defparameter *menu-button-color* (chroma:color 0.13 0.11 0.10 0.92))
(defparameter *menu-button-hover-color* (chroma:color 0.38 0.20 0.10 0.95))
(defparameter *menu-border-color* (chroma:color 0.60 0.48 0.28))

(defclass menu-title (alloy:label) ())

(presentations:define-realization (presentations:default-look-and-feel menu-title)
  ((:label simple:text)
   (alloy:margins)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 32)
   :halign :middle :valign :middle))

(presentations:define-update (presentations:default-look-and-feel menu-title)
  (:label
   :text alloy:text
   :pattern *menu-text-color*))

(defclass menu-focusable () ()
  (:documentation "A menu row: hovering it with the mouse gives it the keyboard focus."))

;; The mouse moves the keyboard's selection too, so only one row is ever lit.
(defmethod (setf alloy:hovered-p) :after (value (row menu-focusable))
  (when (and value (not (alloy:focus row)))
    (play-sound :menu-hover)
    (setf (alloy:focus row) :weak)))

;; The menu pass sets the cursor, not Alloy. On every mouse move over a button Alloy sets the hand
;; (the button), and then, since nothing in it ever takes a pointer move, the arrow (the layout
;; tree and the ui, for the move that went unhandled): the cursor flickered between the two while
;; the mouse moved, and rested on the arrow. So Alloy's sets are dropped here, and after each move
;; the cursor is the hand over any row the player clicks, the arrow elsewhere, set only when that
;; changes.
(defvar *menu-cursor* :arrow "The cursor the menu pass last set.")

(defmethod (setf alloy:cursor) (value (ui menu-ui))
  value)

(defun set-menu-cursor (shape)
  (unless (eq shape *menu-cursor*)
    (setf *menu-cursor* shape)
    (setf (trial:cursor *context*) shape)))

(defun menu-cursor (ui)
  "The hand while the pointer is on a row (Alloy's hover cache: what the last pointer event
hovered), else the arrow."
  (if (find-if (lambda (element) (typep element 'menu-focusable))
               (alloy::hover-cache (alloy:layout-tree ui)))
      :hand
      :arrow))

(defmethod trial:handle :after ((ev trial:mouse-move) (ui menu-ui))
  (set-menu-cursor (menu-cursor ui)))

(defclass menu-button (menu-focusable alloy:button) ())

(presentations:define-realization (presentations:default-look-and-feel menu-button)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:label simple:text)
   (alloy:margins 1)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :middle :valign :middle))

(presentations:define-update (presentations:default-look-and-feel menu-button)
  (:background
   ;; Hovered with the mouse or selected with the keyboard.
   :pattern (if (or alloy:focus alloy:hovered-p) *menu-button-hover-color* *menu-button-color*))
  (:border
   :pattern *menu-border-color*
   :hidden-p NIL)
  (:label
   :text alloy:text
   :pattern *menu-text-color*))

(defparameter *menu-muted-text-color* (chroma:color 0.52 0.50 0.47))
(defparameter *menu-muted-border-color* (chroma:color 0.34 0.31 0.27))

(defclass menu-muted-button (menu-button) ()
  (:documentation "A button for what can't be used, greyed, which still hovers and clicks to say why:
Load game's row for a save that can't be loaded."))

(presentations:define-update (presentations:default-look-and-feel menu-muted-button)
  (:background
   :pattern (if (or alloy:focus alloy:hovered-p) *menu-button-hover-color* *menu-button-color*))
  (:border
   :pattern *menu-muted-border-color*
   :hidden-p NIL)
  (:label
   :text alloy:text
   ;; Readable on the hover's orange.
   :pattern (if (or alloy:focus alloy:hovered-p) *menu-text-color* *menu-muted-text-color*)))

(defparameter *menu-check-size* 20 "Side of a toggle's check box, in UI units.")

(defclass menu-toggle (menu-focusable alloy:labelled-switch) ()
  (:documentation "A checkbox row the size of a button: the box at the left, its label beside it."))

(presentations:define-realization (presentations:default-look-and-feel menu-toggle)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ;; Rows are *MENU-ROW-HEIGHT* tall, so the box is centred from the bottom edge.
  ((:box simple:rectangle)
   (alloy:extent (alloy:un 16) (alloy:un (/ (- *menu-row-height* *menu-check-size*) 2))
                 (alloy:un *menu-check-size*) (alloy:un *menu-check-size*))
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:check simple:rectangle)
   (alloy:extent (alloy:un 20) (alloy:un (+ 4 (/ (- *menu-row-height* *menu-check-size*) 2)))
                 (alloy:un (- *menu-check-size* 8)) (alloy:un (- *menu-check-size* 8)))
   :pattern *menu-text-color*)
  ((:label simple:text)
   (alloy:margins (+ 16 *menu-check-size* 12) 1 1 1)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :start :valign :middle))

(presentations:define-update (presentations:default-look-and-feel menu-toggle)
  (:background
   :pattern (if (or alloy:focus alloy:hovered-p) *menu-button-hover-color* *menu-button-color*))
  (:border
   :pattern *menu-border-color*
   :hidden-p NIL)
  (:box
   :pattern *menu-border-color*)
  (:check
   :hidden-p (not (alloy:active-p alloy:renderable))
   :pattern *menu-text-color*)
  (:label
   :text alloy:text
   :pattern *menu-text-color*))

;; A labelled switch sizes itself to its label; a toggle fills its row as a button does.
(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (toggle menu-toggle))
  presentations::*fit-to-all-shapes*)

(defparameter *menu-slider-fill-color* (chroma:color 0.46 0.30 0.13 0.95))
(defparameter *menu-slider-step* 0.05 "What a slider moves by on a key or a wheel notch, of its 0 to 1.")

(defclass menu-slider (menu-focusable alloy:ranged-slider)
  ((text :initarg :text :initform "" :accessor alloy:text)
   (describe :initarg :describe :initform NIL :reader slider-describe
             :documentation "A function of the value giving the text at the right, or NIL for a percentage."))
  (:default-initargs :range '(0.0 . 1.0) :step *menu-slider-step* :grid *menu-slider-step*)
  (:documentation "A row the size of a button that is a slider from 0 to 1: filled from the left
as far as its value, its label at the left and the value as a percentage at the right. A click
or drag anywhere on it sets the value, and left and right move it while it has the focus."))

(presentations:define-realization (presentations:default-look-and-feel menu-slider)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:fill simple:rectangle)
   (alloy:extent 0 0 0 (alloy:ph))
   :pattern *menu-slider-fill-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:label simple:text)
   (alloy:margins 16 1 1 1)
   (alloy:text alloy:renderable)
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :start :valign :middle)
  ((:value simple:text)
   (alloy:margins 1 1 16 1)
   ""
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :end :valign :middle))

(presentations:define-update (presentations:default-look-and-feel menu-slider)
  (:background
   :pattern (if (or alloy:focus alloy:hovered-p) *menu-button-hover-color* *menu-button-color*))
  (:fill
   :bounds (alloy:extent 0 0 (alloy:pw (alloy:slider-unit alloy:renderable)) (alloy:ph))
   :pattern *menu-slider-fill-color*)
  (:border
   :pattern *menu-border-color*
   :hidden-p NIL)
  (:label
   :text (alloy:text alloy:renderable)
   :pattern *menu-text-color*)
  (:value
   :text (let ((describe (slider-describe alloy:renderable)))
           (if describe
               (funcall describe (alloy:value alloy:renderable))
               (format NIL "~d%" (round (* 100 (alloy:slider-unit alloy:renderable))))))
   :pattern *menu-text-color*))

;; A slider sizes itself to its border; this one fills its row as a button does.
(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (slider menu-slider))
  presentations::*fit-to-all-shapes*)

(defparameter *menu-stat-height* 30 "Height of a stat row (MENU-STAT), in UI units.")

(defclass menu-stat (alloy:label)
  ((value :initarg :value :reader stat-value))
  (:documentation "A row of text that can't be clicked: the label at the left, its value at the right."))

(presentations:define-realization (presentations:default-look-and-feel menu-stat)
  ((:label simple:text)
   (alloy:margins)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :start :valign :middle)
  ((:value simple:text)
   (alloy:margins)
   (stat-value alloy:renderable)
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :end :valign :middle))

(presentations:define-update (presentations:default-look-and-feel menu-stat)
  (:label
   :text alloy:text
   :pattern *menu-text-color*)
  (:value
   :text (stat-value alloy:renderable)
   :pattern *menu-text-color*))

;; A label sizes itself to its text; a stat fills its row.
(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (stat menu-stat))
  presentations::*fit-to-all-shapes*)

(defclass menu-panel (trial-alloy:panel) ()
  (:documentation "A full-screen menu: a title over a column of buttons."))

(defgeneric panel-title (panel))
(defgeneric panel-splash (panel)
  (:documentation "The splash picture behind PANEL (see SPLASH-BACKDROP), or NIL to dim the game.")
  (:method ((panel menu-panel)) NIL))
(defgeneric panel-top (panel)
  (:documentation "UI units from the top of the screen to PANEL's title, or T to centre it.")
  (:method ((panel menu-panel)) T))
(defgeneric panel-width (panel)
  (:documentation "Width of PANEL's button column, in UI units.")
  (:method ((panel menu-panel)) *menu-width*))
(defgeneric panel-row-height (panel)
  (:documentation "Height of PANEL's buttons, in UI units: one with many rows has lower ones.")
  (:method ((panel menu-panel)) *menu-row-height*))
(defgeneric panel-buttons (panel)
  (:documentation "A list of rows, each (LABEL ACTION), a button: ACTION is a function name,
called on the next tick after a click; (LABEL :TOGGLE VARIABLE), a checkbox that sets the
special variable VARIABLE to T or NIL as it is clicked; or (LABEL :SLIDER VARIABLE [DESCRIBE]), a
slider (MENU-SLIDER) that sets VARIABLE from 0.0 to 1.0 as it moves, its value shown as a
percentage or, with DESCRIBE, as that function of it writes it. A toggle or
slider tells SETTING-CHANGED of each change. A row (:PAIR BUTTON SIDE) is two buttons, each
(LABEL ACTION [CLASS]), the SIDE one narrow, at the right (*MENU-SIDE-BUTTON-WIDTH*)."))
(defgeneric panel-lines (panel)
  (:documentation "A list of (LABEL VALUE) strings, rows of text (MENU-STAT) between PANEL's
title and its buttons.")
  (:method ((panel menu-panel)) ()))

(defgeneric setting-changed (variable)
  (:documentation "Called after a toggle or slider row has set VARIABLE (settings.lisp).")
  (:method ((variable symbol)) NIL))

(defparameter *back-actions* '(resume-game close-settings close-load-menu close-controls keep-save cancel-delete)
  "Menu actions that go back, playing :MENU-BACK rather than :MENU-SELECT.")

(defgeneric build-panel (panel)
  (:documentation "Lay PANEL out and FINISH-STRUCTURE it, when it is made: by default a title
over its lines and a column of its buttons."))

(defgeneric panel-stale-p (panel)
  (:documentation "True if PANEL, on screen, should be made again (the forge's, forge.lisp,
after a change to what it shows). The menu controller remakes it.")
  (:method ((panel menu-panel)) NIL))

(defmethod initialize-instance :after ((panel menu-panel) &key)
  (build-panel panel))

(defun panel-backdrop (panel width &rest initargs)
  "PANEL's backdrop, a grid whose middle column, WIDTH wide, is the screen's whole height, for
PANEL's column (PANEL-COLUMN) in row 0. Nothing is sized from what the rows are guessed to need:
text measures taller than its row (Jersey 15 at 20 is 35 px, at 32 is 55), and a row pushed out
of its layout's bounds is drawn but never clicked, since Alloy sends a pointer event only to
children of a layout that contains it."
  (let ((splash (panel-splash panel)))
    (apply #'make-instance (if splash 'splash-backdrop 'menu-backdrop)
           :col-sizes `(T ,width T) :row-sizes '(T)
           (append (when splash (list :splash splash)) initargs))))

(defclass menu-column (alloy:vertical-linear-layout)
  ((top :initarg :top :initform NIL :reader column-top
        :documentation "UI units from its top to its first row, or NIL to centre its rows."))
  (:documentation "A panel's column of rows, as tall as the screen (PANEL-BACKDROP): its rows
centred, or from TOP down, as far as they leave room, so a panel too tall for its TOP rises
rather than hanging off the screen."))

(defmethod alloy:refit :after ((column menu-column))
  ;; Laid from the very top (:END), then moved down to TOP as far as the rows fit. A move
  ;; keeps each row's size, so it lays out nothing again.
  (when (and (column-top column) (alloy:layout-tree column))
    (alloy:with-unit-parent column
      (let* ((height (alloy:pxh (alloy:bounds column)))
             (rows (alloy:pxh (alloy:suggest-size (alloy:bounds column) column)))
             (shift (max 0.0 (min (alloy:to-px (alloy:un (column-top column))) (- height rows)))))
        (when (< 0 shift)
          (alloy:do-elements (row column)
            (let ((bounds (alloy:bounds row)))
              (setf (alloy:bounds row)
                    (alloy:px-extent (alloy:pxx bounds) (- (alloy:pxy bounds) shift)
                                     (alloy:pxw bounds) (alloy:pxh bounds))))))))))

(defun panel-column (panel &rest initargs)
  "PANEL's column (a MENU-COLUMN), centred or under PANEL-TOP, made with INITARGS."
  (let ((top (panel-top panel)))
    (apply #'make-instance 'menu-column
           :align (if (eq top T) :middle :end) :top (unless (eq top T) top)
           initargs)))

(defparameter *menu-side-button-width* 120 "Width of the narrow button of a :PAIR row, in UI units.")

(defun panel-button (label action focus &optional (class 'menu-button))
  "A button LABEL, of CLASS, that runs ACTION on the next tick, in FOCUS's list."
  (let ((button (alloy:represent-with class (make-instance 'alloy:value-data :value label) :focus-parent focus)))
    (alloy:on (alloy:activate button) ()
      ;; Going back plays its own sound.
      (unless (member action *back-actions*)
        (play-sound :menu-select))
      (queue-menu-action action))
    button))

(defun panel-pair (button side focus column)
  "A :PAIR row in COLUMN: BUTTON filling it but for SIDE's narrow one at the right."
  (let ((row (make-instance 'alloy:grid-layout
                            :col-sizes (list T *menu-row-gap* *menu-side-button-width*)
                            :row-sizes (list *menu-row-height*)
                            :cell-margins (alloy:margins 0))))
    (alloy:enter row column)
    (flet ((enter-button (spec col)
             (destructuring-bind (label action &optional (class 'menu-button)) spec
               (alloy:enter (panel-button label action focus class) row :row 0 :col col))))
      (enter-button button 0)
      (enter-button side 2))))

(defmethod build-panel ((panel menu-panel))
  (let* ((buttons (panel-buttons panel))
         (lines (panel-lines panel))
         ;; Every row has half a gap above it and below it (the column's cell margins).
         (column (panel-column panel
                               :min-size (alloy:size (panel-width panel) (panel-row-height panel))
                               :cell-margins (alloy:margins 0 (/ *menu-row-gap* 2))))
         (backdrop (panel-backdrop panel (panel-width panel)))
         (focus (make-instance 'alloy:focus-list)))
    (alloy:enter column backdrop :row 0 :col 1)
    (let ((title (panel-title panel)))
      (alloy:enter (alloy:represent title 'menu-title) column))
    (when lines
      ;; A column of its own, since the panel's rows are the height of a button.
      (let ((stats (make-instance 'alloy:vertical-linear-layout
                                  :min-size (alloy:size (panel-width panel) *menu-stat-height*)
                                  :cell-margins (alloy:margins 0 0))))
        (alloy:enter stats column)
        (loop for (label value) in lines
              do (let ((label label))
                   (alloy:enter (alloy:represent label 'menu-stat :value value) stats)))))
    (loop for (label action variable describe) in buttons
          ;; REPRESENT binds to the variable itself, so each button needs its own.
          do (let ((label label)
                   (action action)
                   (variable variable))
               (case action
                 ((:toggle :slider)
                  (apply #'alloy:represent-with
                         (if (eq action :toggle) 'menu-toggle 'menu-slider)
                         (make-instance 'alloy:place-data
                                        :getter (lambda () (symbol-value variable))
                                        :setter (lambda (value)
                                                  (unless (eql value (symbol-value variable))
                                                    (play-sound (if (eq action :toggle) :menu-select :menu-slider)))
                                                  (setf (symbol-value variable) value)
                                                  (setting-changed variable)))
                         :text label :layout-parent column :focus-parent focus
                         (when describe (list :describe describe))))
                 (T
                  ;; A pair's LABEL is :PAIR, its ACTION and VARIABLE the two buttons.
                  (if (eq label :pair)
                      (panel-pair action variable focus column)
                      (alloy:enter (panel-button label action focus) column))))))
    (alloy:finish-structure panel backdrop focus)))

(defvar *autosave-due* NIL
  "True from a run's level being built until its controller's first tick saves it: the scene is the
new one only by then.")
(defvar *save-failed* NIL
  "True when Save and exit couldn't save: the pause menu says so and offers to exit without.")
(defvar *refused-load* NIL
  "The save a load has just refused (REFUSE-LOAD, save.lisp) until SETUP-SCENE has the menu say so.")
(defvar *talk-target* NIL "The townsperson being talked to (dialogue.lisp), or NIL.")
(defvar *menu-refresh* NIL "True when the panel on screen must be made again: its rows have changed (dialogue.lisp).")
(defvar *pending-load* NIL
  "A save being loaded (save.lisp): BUILD-LEVEL builds its seed and SETUP-SCENE restores it.")

(defclass main-menu (menu-panel) ())
(defmethod panel-title ((panel main-menu)) "HEXMAW")
(defmethod panel-splash ((panel main-menu)) "title")
(defmethod panel-top ((panel main-menu)) *title-menu-top*)
(defmethod panel-buttons ((panel main-menu))
  (let ((saves (run-saves)))
    `(,@(when (find NIL saves :key #'saved-run-problem) '(("Continue" continue-game)))
      ("New game" start-game)
      ,@(when saves '(("Load game" open-load-menu)))
      ;; The test level is for development only.
      ,@(when *debug-version* '(("Debug level" start-debug-level) ("Boss fight" start-boss-fight)))
      ("Settings" open-settings) ("Exit game" exit-game))))

(defclass loading-screen (menu-panel) ()
  (:documentation "Up while a level is built (:LOADING), which freezes the frame for a second or two."))
(defmethod panel-title ((panel loading-screen)) (if *carried-state* "Descending..." "Building the level..."))
(defmethod panel-splash ((panel loading-screen)) "loading")
(defmethod panel-buttons ((panel loading-screen)) ())

(defclass pause-menu (menu-panel) ())
(defmethod panel-title ((panel pause-menu)) (if *save-failed* "Saving failed" "Paused"))
(defmethod panel-buttons ((panel pause-menu))
  `(("Resume game" resume-game) ("Settings" open-settings)
    ,@(if (and *run-save* (eq *level* :generated))
          `(("Save and exit" save-and-exit)
            ;; Or a full disk would hold the player in the run.
            ,@(when *save-failed* '(("Exit without saving" exit-to-title))))
          '(("Exit to main menu" exit-to-title)))))

(defun cause-of-death (killed-by)
  "What the death screen says killed the player, from PLAYER's KILLED-BY."
  (cond ((eq killed-by :lava) "lava")
        ((eq killed-by :drowning) "drowning")
        ((eq killed-by :fall) "a fall")
        ((eq killed-by :impact) "being thrown")
        ((eq killed-by :own-fire) "your own fire")
        ((null killed-by) "something")
        ;; A creature, named as it died (KILLER-PHRASE, player.lisp).
        ((stringp killed-by) killed-by)
        (T (let ((name (substitute #\Space #\- (string-downcase killed-by))))
             (format NIL "~:[a~;an~] ~a" (find (char name 0) "aeiou") name)))))

(defun play-time-text (seconds)
  (multiple-value-bind (minutes s) (floor (floor seconds) 60)
    (multiple-value-bind (hours m) (floor minutes 60)
      (if (< 0 hours)
          (format NIL "~d:~2,'0d:~2,'0d" hours m s)
          (format NIL "~d:~2,'0d" m s)))))

(defun standing-stat-lines ()
  "A row for each faction the player stood with this run, and what they did for or against it,
wrapped as the dialogue's text is: the deeds' account (DEED-SUMMARY, settlement.lisp)."
  (loop for (faction n) on (reputation *player*) by #'cddr
        append (cons (list (faction-title faction) (standing-word n))
                     (let ((summary (deed-summary *player* faction)))
                       (unless (string= summary "")
                         ;; The death screen's column, 440 wide, holds about 36 of the menu font's.
                         (loop for row in (wrap-text (format NIL "You ~a." summary) 34)
                               collect (list row "")))))))

(defun run-stat-lines (time-label)
  "How the run went, as PANEL-LINES rows, the time under TIME-LABEL: what the death and
victory screens share."
  (let ((totals (run-totals *player*)))
    (list* (list time-label (play-time-text (run-time *player*)))
          (list "Monsters slain" (format NIL "~d of ~d" (getf totals :slain) (getf totals :monsters)))
          (list "Areas explored" (format NIL "~d of ~d" (getf totals :explored) (getf totals :blocks)))
          (list "Damage taken" (format NIL "~d" (round (damage-taken *player*))))
          (append (standing-stat-lines)
                  ;; A seed builds the same levels only on the same version.
                  (list (list "Run seed" (format NIL "~d" (current-run-seed)))
                        (list "Version" (game-version)))))))

(defun death-stats ()
  "The run as the death screen tells it, as PANEL-LINES rows."
  (list* (list "Killed by" (cause-of-death (killed-by *player*)))
         (list "Reached" (format NIL "level ~d of ~d" *run-depth* (run-length)))
         (run-stat-lines "Time survived")))

(defun victory-stats ()
  "The run as the victory screen tells it, as PANEL-LINES rows."
  (let ((boss (and *arena* (arena-boss *arena*))))
    (list* (list "Slew" (if boss (boss-title boss) "the boss"))
           (run-stat-lines "Time"))))

(defclass death-screen (menu-panel) ()
  (:documentation "Up after the player dies on a generated level (:DEAD): how the run went, and the
way out. Death ends the run: its save is gone by then (PLAYER-DIES)."))
(defmethod panel-title ((panel death-screen)) "YOU DIED")
(defmethod panel-splash ((panel death-screen)) "death")
;; Wide enough for the longest killer or boss beside its label: "Threngorn, Archnecromancer" needs
;; about 520 (measured over every name, kind and elite).
(defparameter *run-screen-width* 560 "How wide the death and victory screens' column is.")
(defmethod panel-width ((panel death-screen)) *run-screen-width*)
(defmethod panel-lines ((panel death-screen)) (death-stats))
(defmethod panel-buttons ((panel death-screen)) '(("Return to main menu" exit-to-title)))

(defclass victory-screen (menu-panel) ()
  (:documentation "Up once the boss is dead (:VICTORY, boss.lisp): the run is won. How it went, and the way out."))
(defmethod panel-title ((panel victory-screen)) "VICTORY")
(defmethod panel-splash ((panel victory-screen)) "victory")
(defmethod panel-width ((panel victory-screen)) *run-screen-width*)
(defmethod panel-lines ((panel victory-screen)) (victory-stats))
(defmethod panel-buttons ((panel victory-screen)) '(("Return to main menu" exit-to-title)))

(defvar *settings-open* NIL
  "True while the settings panel covers the main or pause menu, which Back returns to.")
(defvar *controls-open* NIL
  "True while the Controls screen (settings.lisp) covers Settings, which Back returns to.")

(defclass settings-menu (menu-panel) ())
(defmethod panel-title ((panel settings-menu)) "Settings")
;; Over the main menu it keeps the main menu's picture, rather than showing the level.
(defmethod panel-splash ((panel settings-menu)) (when (eq *game-state* :title) "title"))
(defmethod panel-top ((panel settings-menu)) (if (eq *game-state* :title) *title-menu-top* T))
;; Wide enough for "Mouse sensitivity" and its value.
(defmethod panel-width ((panel settings-menu)) 380)
(defmethod panel-buttons ((panel settings-menu))
  `(("Fullscreen" :toggle *fullscreen*)
    ("Render scale" :slider *render-scale-setting* render-scale-text)
    ("Mouse sensitivity" :slider *mouse-sensitivity-setting* sensitivity-text)
    ("Music volume" :slider *music-volume*)
    ("Sound volume" :slider *sound-volume*)
    ("Screen shake" :toggle *screen-shake*)
    ("Low health warning" :toggle *low-health-warning*)
    ("Show FPS" :toggle *show-fps*)
    ,@(when *debug-version* '(("Debug minimap" :toggle *map-debug*)))
    ("Controls" open-controls)
    ("Back" close-settings)))

(defvar *load-menu-open* NIL "True while Load game covers the main menu, which Back returns to.")
(defvar *load-page* 0 "The page of saves Load game shows, from 0.")
(defparameter *load-page-rows* 6 "The saves Load game shows at once.")
(defvar *load-refused* NIL "The SAVED-RUN the refusal over Load game is about, or NIL.")
(defvar *delete-target* NIL "The SAVED-RUN the player is asked whether to delete, or NIL.")
(defvar *delete-failed* NIL "True when deleting *DELETE-TARGET* failed: the question says so.")

(defclass load-menu (menu-panel) ()
  (:documentation "A row per run's save (save.lisp), the one played last first, *LOAD-PAGE-ROWS* at
a time, each with Delete at its right and greyed if it can't be loaded, then the pages' rows and
Back."))
;; It keeps the main menu's picture, as settings does.
(defmethod panel-splash ((panel load-menu)) "title")
(defmethod panel-top ((panel load-menu)) *title-menu-top*)
;; Wide enough for a save's label (SAVE-LABEL) beside its Delete.
(defmethod panel-width ((panel load-menu)) 720)

(defun load-page-count (saves)
  (max 1 (ceiling (length saves) *load-page-rows*)))

(defmethod panel-title ((panel load-menu))
  (let ((pages (load-page-count (run-saves))))
    (if (< 1 pages)
        (format NIL "Load game ~d/~d" (1+ (min *load-page* (1- pages))) pages)
        "Load game")))

(defmethod panel-buttons ((panel load-menu))
  (let* ((saves (run-saves))
         (pages (load-page-count saves))
         (page (min *load-page* (1- pages)))
         (first (* page *load-page-rows*)))
    (append (loop for run in (subseq saves first (min (length saves) (+ first *load-page-rows*)))
                  collect (let ((run run))
                            (list :pair
                                  (list (save-label run) (lambda () (load-run (saved-run-path run)))
                                        (if (saved-run-problem run) 'menu-muted-button 'menu-button))
                                  (list "Delete" (lambda () (ask-delete-run run))))))
            (when (< 0 page)
              (list (list "Previous" (lambda () (show-load-page (1- page))))))
            (when (< (1+ page) pages)
              (list (list "Next" (lambda () (show-load-page (1+ page))))))
            '(("Back" close-load-menu)))))

(defclass save-question (menu-panel) ()
  (:documentation "A question over Load game about one save: which it is, a line about it and two
buttons. No double click deletes: its column is clear of the list's Deletes, and both questions
about a save have as many lines, so Cancel is where the refusal's Delete save was."))
(defmethod panel-splash ((panel save-question)) "title")
(defmethod panel-top ((panel save-question)) *title-menu-top*)
;; Less than the list's, less twice its Delete's width.
(defmethod panel-width ((panel save-question)) 460)

(defclass refused-menu (save-question) ()
  (:documentation "Why a save can't be loaded, and the offer to delete it (*LOAD-REFUSED*)."))
(defmethod panel-title ((panel refused-menu)) "Can't load this run")
(defmethod panel-lines ((panel refused-menu))
  (append (save-question-lines *load-refused*) (list (list (save-problem-text *load-refused*) ""))))
(defmethod panel-buttons ((panel refused-menu)) '(("Keep it" keep-save) ("Delete save" delete-refused-save)))

(defclass delete-menu (save-question) ()
  (:documentation "Whether to delete a save (*DELETE-TARGET*): the only way there is to."))
(defmethod panel-title ((panel delete-menu)) (if *delete-failed* "Deleting failed" "Delete this run?"))
(defmethod panel-lines ((panel delete-menu))
  (append (save-question-lines *delete-target*) '(("It can't be undone." ""))))
(defmethod panel-buttons ((panel delete-menu)) '(("Delete run" confirm-delete) ("Cancel" cancel-delete)))

(defun state-menu ()
  "The panel class that belongs on screen in the current state, or NIL."
  (case *game-state*
    (:title (cond (*controls-open* 'controls-menu)
                  (*settings-open* 'settings-menu)
                  (*delete-target* 'delete-menu)
                  (*load-refused* 'refused-menu)
                  (*load-menu-open* 'load-menu)
                  (T 'main-menu)))
    (:loading 'loading-screen)
    (:forge 'forge-panel)
    ;; After the fall (FALL-DEAD).
    (:dead (when (<= *death-panel-delay* (death-time *player*)) 'death-screen))
    (:victory 'victory-screen)
    ;; Talking to one of the townsfolk (dialogue.lisp).
    ;; Off the settlement, only an encounter's people talk (encounters.lisp).
    (:talk (when *talk-target* (if *settlement* 'dialogue-panel 'encounter-panel)))
    (:paused (cond (*controls-open* 'controls-menu)
                   (*settings-open* 'settings-menu)
                   (T 'pause-menu)))))

;;; Transitions.

(defun reset-player (player)
  "PLAYER back at the spawn point, looking north, with full health, mana and stamina."
  (end-channel player)
  (respawn player)
  (clear-pain)
  (setf (health player) *player-max-health*
        (pain player) 0.0
        (restore-flash player) 0.0
        (mana player) *max-mana*
        (quickslot player) NIL
        (stamina player) *max-stamina*
        (winded player) NIL
        (breath player) *breath-time*
        (drown-timer player) 0.0
        (climbing player) NIL
        (cast-timer player) 0.0
        ;; No cast in progress, or its bolt would leave at the start of the next game.
        (cast-time player) NIL
        (pending-spell player) NIL
        (overcharge player) 0.0
        (last-cast player) NIL
        ;; Nor a maul's charge (maul.lisp).
        (charge-time player) NIL
        (attack-held player) NIL
        (statuses player) ()
        (known-effects player) (copy-list *starting-effects*)
        (wanted-slot player) *starting-slot*
        (enchantments player) ()
        (eye player) *eye-height*
        (weapon-lower player) 0.0
        (run-time player) 0.0
        (damage-taken player) 0
        (level-records player) ()
        (killed-by player) NIL
        (death-time player) 0.0
        (reputation player) ()
        (deeds player) ()
        (letter player) NIL
        (max-health player) *player-max-health*
        (max-mana player) *max-mana*
        (max-stamina player) *max-stamina*
        (blessed player) 0.0
        (snare player) NIL
        (snare-guard player) 0.0
        (chill player) 0.0
        (chill-hold player) 0.0
        (frozen player) 0.0
        (freeze-guard player) 0.0)
  ;; A fresh bag: the starting kit, bound to its keys.
  (give-starting-kit player)
  (let ((rot (rotation player))) (setf (vx rot) 0f0 (vy rot) 0f0 (vz rot) 0f0))
  (place-camera player))

(defvar *new-run* NIL
  "True while the scene is rebuilt for a new run: SETUP-SCENE then puts the new player at
the spawn point, fresh, instead of where the old one stood.")

(defparameter *loading-frames* 3
  "Ticks the loading screen is up before the level is built, so it is on screen while
the build holds the frame.")

(defvar *loading-countdown* NIL "Ticks left before START-LEVEL's rebuild, or NIL.")

(defun load-level ()
  "Put the loading screen up, then rebuild the scene with a fresh player at its spawn point.
SETUP-SCENE starts play."
  (close-load-panels)
  (setf *settings-open* NIL
        *controls-open* NIL
        *pending-load* NIL
        *save-failed* NIL
        *new-run* T
        *game-state* :loading
        *loading-countdown* *loading-frames*))

(defun start-level (level)
  "Leave the main menu for a new run on LEVEL (see *LEVEL*)."
  (setf *level* level
        *run-depth* 1
        *run-seed* NIL
        *run-save* NIL
        *carried-state* NIL)
  (load-level))

(defun start-game ()
  "Start a run on a newly generated level (a new seed unless *LEVEL-SEED* is set), with a save of
its own: other runs keep theirs."
  (start-level :generated)
  (begin-run-save))

(defun descend ()
  "Leave for the next level of the run, for good: only what the player carries goes on."
  (when (and (eq *game-state* :playing) (< *run-depth* (run-length)))
    (settle-departure *player*)
    (settle-encounters *player*)
    (setf (level-records *player*) (cons (level-record) (level-records *player*))
          *carried-state* (carried-state *player*)
          *hit-stop* 0.0)
    (incf *run-depth*)
    (load-level)))

(defun start-debug-level ()
  "Start a run on the greybox test level, where the creatures in development live."
  (start-level :test))

(defvar *boss-fight-start* NIL
  "True while START-BOSS-FIGHT's level is built: SETUP-SCENE then stands the player at the arena's doorway.")

(defun start-boss-fight ()
  "For testing: a new run started on its last level, with the player outside the boss's
arena. *BOSS-OVERRIDE* (boss.lisp) picks the boss. It has no save, since its level wouldn't load
\(STAND-OUTSIDE-ARENA takes monsters out)."
  (start-level :generated)
  (setf *run-depth* (run-length)
        *boss-fight-start* T))

(defun stand-outside-arena (player)
  "Put PLAYER 2 m outside the arena's doorway, facing in, and take every monster but the
boss and its own out of the level: a test of the boss, not of the level's last rooms."
  (when *arena*
    (let* ((door (arena-door *arena*))
           (p (connector-location door))
           (j 0))
      (loop for c across *creatures*
            ;; The boss and what it has laid in its arena (DRESS-ARENA) stay.
            do (if (or (typep c 'boss) (typep (summoner c) 'boss))
                   (progn (setf (aref *creatures* j) c) (incf j))
                   (despawn c)))
      (shrink-vector *creatures* j)
      (multiple-value-bind (dx dz) (direction-step (connector-direction door))
        (setf (vx (feet player)) (float (+ (vx p) (* 2 dx)) 0f0)
              (vy (feet player)) (float (vy p) 0f0)
              (vz (feet player)) (float (+ (vz p) (* 2 dz)) 0f0)
              ;; Facing back in, against the doorway's way out: yaw 0 faces -Z.
              (vy (rotation player)) (float (atan (- dx) dz) 0f0))
        (place-camera player)))))

(defun pause-game ()
  (when (eq *game-state* :playing)
    (setf *game-state* :paused)
    (when *player* (release-mouse *player*))))

(defun resume-game ()
  (when (eq *game-state* :paused)
    (play-sound :menu-back)
    (setf *game-state* :playing
          *save-failed* NIL)
    (when *player* (capture-mouse *player*))))

(defun show-title ()
  (close-load-panels)
  (setf *game-state* :title
        *settings-open* NIL
        *controls-open* NIL
        *save-failed* NIL
        ;; No run is in play on the menu.
        *run-save* NIL
        *autosave-due* NIL)
  (when *player* (release-mouse *player*)))

(defun open-settings ()
  (when (member *game-state* '(:title :paused))
    (setf *settings-open* T)))

(defun close-settings ()
  (play-sound :menu-back)
  (save-settings-file)
  (setf *settings-open* NIL))

(defun close-load-panels ()
  "Load game and its questions put away."
  (setf *load-menu-open* NIL
        *load-refused* NIL
        *delete-target* NIL
        *delete-failed* NIL))

(defun open-load-menu ()
  (when (eq *game-state* :title)
    (close-load-panels)
    (setf *load-menu-open* T
          *load-page* 0)))

(defun close-load-menu ()
  (play-sound :menu-back)
  (close-load-panels))

(defun show-load-page (page)
  (setf *load-page* page
        *menu-refresh* T))

(defun show-saves-left ()
  "Back to the list of saves, or with none left to the main menu."
  (close-load-panels)
  (setf *load-menu-open* (and (run-saves) T)
        *menu-refresh* T))

(defun show-refusal (path)
  "Say over Load game why the save at PATH can't be loaded, and offer to delete it."
  (play-sound :refused)
  (setf *load-menu-open* T
        *load-refused* (find-saved-run path)
        *menu-refresh* T))

(defun load-run (path)
  "Take up the run saved at PATH, or say why it can't be."
  (cond ((load-game path))
        ((probe-file path) (show-refusal path))
        ;; It has gone since the menu was made.
        (T (play-sound :refused)
           (show-saves-left))))

(defun continue-game ()
  "Take up the run played last, of those that can be loaded."
  (when (eq *game-state* :title)
    (let ((newest (newest-loadable-save)))
      (if newest
          (load-run (saved-run-path newest))
          (setf *menu-refresh* T)))))

(defun ask-delete-run (run)
  (setf *delete-target* run
        *delete-failed* NIL))

(defun delete-refused-save ()
  (when *load-refused*
    (ask-delete-run *load-refused*)
    (setf *load-refused* NIL)))

(defun keep-save ()
  (play-sound :menu-back)
  (show-saves-left))

(defun cancel-delete ()
  (play-sound :menu-back)
  (show-saves-left))

(defun confirm-delete ()
  "Delete the save asked about. One that can't be leaves the question up, saying so."
  (when *delete-target*
    (cond ((delete-save (saved-run-path *delete-target*))
           (show-saves-left))
          (T
           (play-sound :refused)
           (setf *delete-failed* T
                 *menu-refresh* T)))))

(defun save-and-exit ()
  "Leave the run for the main menu, saved. A failed save keeps the player in it, paused."
  (cond ((save-run)
         (play-sound :game-saved)
         (exit-to-title))
        (T
         (play-sound :refused)
         (setf *save-failed* T
               *menu-refresh* T))))

(defun reset-run ()
  "Put the level back as it was built, in place: the player at the spawn point, every
creature alive at home, no spells or effects in flight. Rebuilding the scene would do
the same but freezes for half a second (a forced full GC, reloaded resources)."
  (when *player* (reset-player *player*))
  (setf *hit-stop* 0.0)
  (clear-blood)
  (clear-sparks)
  (clear-shards)
  (clear-skins)
  ;; A new run explores the level afresh.
  (clear-map-reveals)
  (restore-pickups)
  ;; What came into the level mid-game (raised skeletons) goes; the rest live again.
  (let ((j 0))
    (loop for creature across *creatures*
          do (cond ((summoned creature) (despawn creature))
                   (T (setf (aref *creatures* j) creature) (incf j))))
    (shrink-vector *creatures* j))
  (loop for creature across *creatures*
        do (revive creature)
           (update-creature-look creature))
  ;; The arena's gate goes up again, and its boss back to sleep (boss.lisp).
  (unseal-arena)
  ;; Broken windows and props whole again (glass.lisp, props.lisp).
  (restore-panes)
  (restore-props)
  (when (and +main+ (scene +main+))
    (let ((leftovers ()))
      (for:for ((entity over (scene +main+)))
        ;; Projectiles and impacts; effect sprites drawn on the HUD stay.
        (when (and (typep entity 'fx-sprite) (not (typep entity '(or hud-element torch pickup forge-glyph))))
          (push entity leftovers)))
      (mapc #'despawn leftovers))))

(defun exit-to-title ()
  "Back to the main menu, the level reset as at launch, saving nothing: what ends a run that is
over or has no save (SAVE-AND-EXIT leaves one in play)."
  (reset-run)
  (show-title))

(defun exit-game ()
  (quit *context*))

;;; The controller: Esc, deferred button actions, and the shown panel.

(defvar *menu-action* NIL "A transition clicked in a menu, run on the next tick.")

(defun queue-menu-action (action)
  ;; Run later rather than inside Alloy's click handling: the same mouse event
  ;; still goes to the player after the UI, and must not see the game already
  ;; resumed (it would fire a bolt).
  (setf *menu-action* action))

(defclass menu-controller (entity listener)
  ((name :initform :menu-controller)
   (fresh :initform T :accessor fresh
          :documentation "True until the first tick. The menu pass outlives scenes, so a new
scene's controller rebuilds whatever panel it finds, picking up changed panel code.")))

(define-handler (menu-controller key-press) (key (repeat trial::repeat))
  (case (if *capturing* :capture key)
    ;; The Controls screen waits for an input to bind (settings.lisp).
    (:capture (unless repeat (capture-input key)))
    (:escape
     (cond (*controls-open* (close-controls))
           (*settings-open* (close-settings))
           (*delete-target* (cancel-delete))
           (*load-refused* (keep-save))
           (*load-menu-open* (close-load-menu))
           ((eq *game-state* :map) (close-map))
           ((eq *game-state* :inventory) (close-inventory))
           ((eq *game-state* :talk) (escape-talk))
           ((eq *game-state* :forge) (close-forge))
           ((eq *game-state* :playing) (pause-game))
           ((eq *game-state* :paused) (resume-game))))))

(define-handler (menu-controller mouse-press) (button)
  (when *capturing*
    (capture-input (mouse-input button))))

(define-handler (menu-controller tick) ()
  (update-capture)
  (let ((action *menu-action*))
    (when action
      (setf *menu-action* NIL)
      (funcall action)))
  (when *loading-countdown*
    (when (<= (decf *loading-countdown*) 0)
      (setf *loading-countdown* NIL)
      (maybe-reload-scene)))
  (when (fresh menu-controller)
    (setf (fresh menu-controller) NIL)
    (when *autosave-due*
      (setf *autosave-due* NIL)
      (save-run))
    (trial-alloy:hide-panel 'menu-panel))
  (let ((wanted (state-menu))
        (shown (trial-alloy:find-panel 'menu-panel)))
    ;; A panel lays itself out once, so one whose rows changed (*MENU-REFRESH*, or PANEL-STALE-P)
    ;; is made again.
    (unless (and shown (eq (type-of shown) wanted) (not *menu-refresh*) (not (panel-stale-p shown)))
      (setf *menu-refresh* NIL)
      (when shown (trial-alloy:hide-panel 'menu-panel))
      (if wanted
          (trial:show (make-instance wanted))
          ;; No hand left over the game or the map.
          (set-menu-cursor :arrow)))))

;;; Checking a panel's layout. Alloy sends a pointer event only to the children of a layout that
;;; contains it, so the part of a row outside its parent's bounds is drawn but can't be hovered
;;; or clicked. Both checks look at the panel on screen; NIL means every row clicks wherever it
;;; is drawn.

(defun element-box (element)
  "ELEMENT's bounds on screen, in pixels from the bottom left: (X Y W H)."
  (multiple-value-bind (x y) (alloy::compute-global-position element)
    (let ((bounds (alloy:bounds element)))
      (list (alloy:to-px x) (alloy:to-px y) (alloy:pxw bounds) (alloy:pxh bounds)))))

(defun element-name (element)
  (if (typep element 'alloy:component)
      (format NIL "~(~a~) ~s" (type-of element) (ignore-errors (princ-to-string (alloy:value element))))
      (string-downcase (type-of element))))

(defun box-clip (box within)
  "The part of BOX inside WITHIN, both (X Y W H); NIL if none."
  (destructuring-bind (x y w h) box
    (destructuring-bind (x2 y2 w2 h2) within
      (let ((left (max x x2)) (bottom (max y y2))
            (right (min (+ x w) (+ x2 w2))) (top (min (+ y h) (+ y2 h2))))
        (when (and (< left right) (< bottom top))
          (list left bottom (- right left) (- top bottom)))))))

(defun menu-layout-problems (&optional (panel (trial-alloy:find-panel 'menu-panel)))
  "Every element of PANEL whose box sticks out of its parent's by more than half a pixel: its
name, its box, its parent's, and for a row the player clicks, how much of its height can be
clicked (what lies inside every layout around it)."
  (let ((problems ()))
    (when panel
      (alloy:with-unit-parent (alloy:layout-element panel)
        (labels ((walk (element parent clip)
                   (let* ((box (element-box element))
                          (visible (if clip (box-clip box clip) box)))
                     (when (and parent (< 0 (third box)) (< 0 (fourth box))
                                (destructuring-bind (x y w h) box
                                  (destructuring-bind (px py pw ph) parent
                                    (or (< (+ x 0.5) px) (< (+ y 0.5) py)
                                        (< (+ px pw 0.5) (+ x w)) (< (+ py ph 0.5) (+ y h))))))
                       (push (list* (element-name element) :box (mapcar #'round box) :parent (mapcar #'round parent)
                                    (when (typep element 'menu-focusable)
                                      (list :clickable (format NIL "~d of ~d px high"
                                                               (round (if visible (fourth visible) 0))
                                                               (round (fourth box))))))
                             problems))
                     (when (typep element 'alloy:layout)
                       (alloy:do-elements (child element)
                         (walk child box (or visible (list 0 0 0 0))))))))
          (walk (alloy:layout-element panel) NIL NIL))))
    (nreverse problems)))

(defun menu-rows (&optional (panel (trial-alloy:find-panel 'menu-panel)))
  "PANEL's rows the player clicks (buttons, toggles, sliders, bindings), in layout order."
  (let ((rows ()))
    (labels ((walk (element)
               (when (typep element 'menu-focusable) (push element rows))
               (when (typep element 'alloy:layout)
                 (alloy:do-elements (child element) (walk child)))))
      (when panel (walk (alloy:layout-element panel))))
    (nreverse rows)))

(defun menu-click-problems (&optional (panel (trial-alloy:find-panel 'menu-panel)))
  "Move the pointer, through the menu pass as the mouse does, over a 5 × 3 grid on each of PANEL's
rows, from 2 pixels inside its edges to its middle, and list the rows and points (in pixels from
the bottom left) where Alloy doesn't call that row hovered. It leaves the last row probed with the
focus. Run it in (GAME ...)."
  (let ((ui (trial-alloy:ui)) (problems ()) (last NIL)
        ;; Each row the pointer reaches plays its hover sound otherwise.
        (*muted* (cons :menu-hover *muted*)))
    (when panel
      (dolist (row (menu-rows panel))
        (destructuring-bind (x y w h) (alloy:with-unit-parent (alloy:layout-element panel) (element-box row))
          (when (and (< 2 w) (< 2 h))
            (let ((misses (loop for py in (list (+ y 2) (+ y (* h 1/2)) (+ y h -2))
                                nconc (loop for px in (list (+ x 2) (+ x (* w 1/4)) (+ x (* w 1/2)) (+ x (* w 3/4)) (+ x w -2))
                                            for pos = (vec2 px py)
                                            do (trial:handle (make-event 'mouse-move :pos pos :old-pos (or last pos)) ui)
                                               (setf last pos)
                                            unless (alloy:hovered-p row)
                                              collect (list (round (vx pos)) (round (vy pos)))))))
              (when misses
                (push (list (element-name row) :box (mapcar #'round (list x y w h)) :missed misses) problems)))))))
    (nreverse problems)))

;;; Checking text. The checks above look at boxes; this one at what is written in them, as Alloy
;;; laid it out: a text wider than its box is cut off, one taller (wrapped onto more lines than
;;; its row holds) is drawn over what is next to it or, much taller, not at all.

(defun visual-line-count (info)
  (loop for line across (alloy::lines info) sum (length (alloy::visual-lines line))))

(defun shape-text-problems (element name shape size)
  "What is wrong with SHAPE, a text of ELEMENT (whose bounds are SIZE) called NAME, as problems
for MENU-TEXT-PROBLEMS, and its alignment, box and laid-out width. Call it with ELEMENT as the
unit parent."
  (let* ((extent (alloy:ensure-extent (simple:bounds shape) size))
         (info (simple::text-info shape))
         ;; As its render does, so this is the width it is wrapped in.
         (text (progn (setf (alloy::max-width info) (max 1 (alloy:pxw extent)))
                      (alloy:bounds info)))
         (lines (max 1 (visual-line-count info)))
         ;; A single line is a little taller than a 32-pixel button and draws whole.
         (spare (* 0.12 (/ (alloy:pxh text) lines)))
         (problems ()))
    (flet ((note (what)
             (push (list (element-name element) name what
                         :box (list (round (alloy:pxw extent)) (round (alloy:pxh extent)))
                         :text (list (round (alloy:pxw text)) (round (alloy:pxh text)))
                         :lines lines)
                   problems)))
      (when (< 0 (alloy:pxw text))
        (when (< (+ (alloy:pxw extent) 0.5) (alloy:pxw text)) (note :too-wide))
        (when (< (+ (alloy:pxh extent) spare) (alloy:pxh text)) (note :too-tall))))
    (values problems (list (simple:halign shape) extent (alloy:pxw text)))))

(defun menu-text-problems (&optional (panel (trial-alloy:find-panel 'menu-panel)))
  "Every text of PANEL that doesn't fit where it is drawn: wider than its box, taller than its box
by more than a line's spare room, or, for a row with a label at its left and a value at its right
(a slider, a stat), the two running into each other. Each is its element, the shape's name, what
is wrong, the box and the text's size in pixels, and its lines. NIL when every text fits."
  (let ((problems ()))
    (labels ((check (element)
               ;; A changed value reaches its shapes as the next frame draws it: as it will draw.
               (when (and (alloy:render-needed-p element) (presentations::realized-p element))
                 (presentations:update-shape (trial-alloy:ui) element T))
               (alloy:with-unit-parent element
                 (let ((size (alloy:bounds element)) (texts ()))
                   (loop for (name . shape) across (presentations::shapes element)
                         when (and (typep shape 'simple:text) (not (presentations:hidden-p shape)))
                           do (multiple-value-bind (found text) (shape-text-problems element name shape size)
                                (setf problems (append found problems))
                                (push text texts)))
                   ;; TEXTS: (HALIGN EXTENT WIDTH) each.
                   (let ((start (find :start texts :key #'first))
                         (end (find :end texts :key #'first)))
                     (when (and start end (< 0 (third start)) (< 0 (third end))
                                (< (- (+ (alloy:pxx (second end)) (alloy:pxw (second end))) (third end))
                                   (+ (alloy:pxx (second start)) (third start) 4)))
                       (push (list (element-name element) :overlap :width (round (alloy:pxw size))
                                   :texts (list (round (third start)) (round (third end))))
                             problems))))))
             (walk (element)
               (when (typep element 'presentations::renderable)
                 (check element))
               (when (typep element 'alloy:layout)
                 (alloy:do-elements (child element) (walk child)))))
      (when panel
        (alloy:with-unit-parent (alloy:layout-element panel)
          (walk (alloy:layout-element panel)))))
    (nreverse problems)))

;;; Checking the cursor. Every value anything gives the window's cursor goes onto *CURSOR-TRACE*
;;; while it is bound, so a check sees each change a mouse move makes, not only the last.

(defvar *cursor-trace* :off "While a list, every cursor set pushes its value here.")

(defmethod (setf trial:cursor) :before (value (context trial:context))
  (unless (eq *cursor-trace* :off)
    (push value *cursor-trace*)))

(defun cursor-shape (value)
  "VALUE as the shape it shows: :HAND, or :ARROW for any of the arrow's names."
  (if (member value '(:hand :pointing-hand)) :hand :arrow))

(defun menu-cursor-problems (&optional (panel (trial-alloy:find-panel 'menu-panel)))
  "Move the pointer, through the menu pass as the mouse does, over the 5 × 3 grid
MENU-CLICK-PROBLEMS uses on each of PANEL's rows and off them to the screen's bottom-left
corner after each, and list every move that set the cursor other than once to the shape it
should change to (the hand over a row, the arrow off one) or at all when that shape is already
showing: its row, the point and the values set. NIL means the cursor changes only as the pointer
enters or leaves a row. Run it in (GAME ...)."
  (let ((ui (trial-alloy:ui)) (problems ()) (last NIL) (shown NIL)
        (*muted* (cons :menu-hover *muted*)))
    (flet ((probe (pos row)
             (let ((*cursor-trace* ()))
               (trial:handle (make-event 'mouse-move :pos pos :old-pos (or last pos)) ui)
               (setf last pos)
               (let* ((sets (reverse *cursor-trace*))
                      (wanted (if row :hand :arrow))
                      (expected (if (eq wanted shown) 0 1)))
                 (when sets (setf shown (cursor-shape (car (last sets)))))
                 (unless (and (= (length sets) expected) (eq shown wanted))
                   (push (list (if row (element-name row) "off the rows")
                               :at (list (round (vx pos)) (round (vy pos)))
                               :set sets :showing shown)
                         problems))))))
      (when panel
        ;; Start off the rows, so the first row's hand is a change.
        (probe (vec2 2 2) NIL)
        (setf problems ())
        (dolist (row (menu-rows panel))
          (destructuring-bind (x y w h) (alloy:with-unit-parent (alloy:layout-element panel) (element-box row))
            (when (and (< 2 w) (< 2 h))
              (dolist (py (list (+ y 2) (+ y (* h 1/2)) (+ y h -2)))
                (dolist (px (list (+ x 2) (+ x (* w 1/4)) (+ x (* w 1/2)) (+ x (* w 3/4)) (+ x w -2)))
                  (probe (vec2 px py) row)))
              (probe (vec2 2 2) NIL))))))
    (nreverse problems)))
