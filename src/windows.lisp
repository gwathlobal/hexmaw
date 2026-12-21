(in-package #:hexmaw)

;;; Windows between blocks. A blueprint marks a window spot on a border wall with a doorway of kind
;;; `window` (`B door window`): 2 m wide on a 1.2 m sill, up to 2.7 m. It is no doorway: the generator
;;; never grows the level through one (GENERATE-LEVEL); it opens only where two blocks happen to be
;;; placed with window spots face to face, and every other is shut with its plug, plain wall. An opened
;;; window is a portal, so light and sound pass between the two rooms, through a 1 m embrasure (two
;;; walls back to back), and is filled by a roll from where it is (POINT-ROLL), so a seed keeps it:
;;;
;;; - iron bars over the whole opening, 1.4 m tall under a lintel: drawn only, no solid. Nothing fits
;;;   through so low an opening (every creature is at least 1.5 m tall) and no one jumps a 1.2 m sill,
;;;   so shots and sight pass the bars and bodies don't;
;;; - a pane of the quarry glass, 1 by 1.5 m, wall either side of it: a window of glass.lisp, which
;;;   blocks sight until broken;
;;; - a slit, 0.5 m wide, wall either side: shots and sight pass, nothing else.
;;;
;;; The walking checks never see a window: nothing walks through one. Nothing is saved but the panes,
;;; as any pane is.

(defparameter *window-fills* '((:bars 50) (:glass 25) (:slit 25))
  "What fills an opened window, and how likely, out of 100.")
(defparameter *window-bars-top* 2.6 "Metres over the floor the bars' lintel starts.")
(defparameter *window-glass-design* "quarry" "The glass design a window of glass has: 1 by 1.5 m.")
(defparameter *window-slit-width* 0.5 "Metres across a slit.")
(defparameter *window-depth* 0.5 "Metres of wall either side of the blocks' boundary: a window is twice this deep.")

(defvar *windows* (make-array 0 :adjustable T :fill-pointer T)
  "The level's opened windows, each (POINT FILL): the middle of its sill's foot on the blocks' boundary
and what fills it. CLEAR-LEVEL empties it.")

(defvar *window-bars* (make-array 0 :adjustable T :fill-pointer T)
  "The level's barred windows, each (X0 Z0 X1 Z1 Y0 Y1 NX NZ): the bars' quad from X0 Z0 to X1 Z1 on the
blocks' boundary, from Y0 to Y1, and its normal. CLEAR-LEVEL empties it.")

(defun window-connector-p (connector)
  "True if CONNECTOR is a window spot, not a doorway."
  (string-equal (connector-kind connector) "window"))

(defun window-fill (point)
  "What fills the window opened at POINT: :BARS, :GLASS or :SLIT (*WINDOW-FILLS*)."
  (let ((roll (point-roll point 4111)))
    (loop for (fill weight) in *window-fills*
          when (< roll weight) return fill
          do (decf roll weight)
          finally (return :bars))))

(defun clear-window-wall (at across half)
  "Take down what hangs on the walls where a window opens at AT, HALF its width either side along
the wall (ACROSS: running along X): decals laid over it and banners or tapestries hung over it, which
were placed with the blocks, before it opened."
  (flet ((over-p (x y z reach)
           ;; Near the walls' plane, within the opening's width and above the sill's foot.
           (and (< (abs (if across (- z (vz at)) (- x (vx at)))) 0.8)
                (< (abs (if across (- x (vx at)) (- z (vz at)))) (+ half reach))
                (< (- (vy at) 0.5) y))))
    (let ((kept (remove-if (lambda (spot) (destructuring-bind (frame x y z &rest rest) spot
                                            (declare (ignore frame rest))
                                            (over-p x (+ y 0.3) z 0.3)))
                           *decal-spots*)))
      (shrink-vector *decal-spots*)
      (map NIL (lambda (spot) (vector-push-extend spot *decal-spots*)) kept))
    ;; And the wyrm's wrung holes, by their picture's bottom middle.
    (let ((kept (remove-if (lambda (hole) (destructuring-bind (x y z &rest rest) hole
                                            (declare (ignore rest))
                                            (over-p x (+ y 0.8) z 0.8)))
                           *wyrm-holes*)))
      (shrink-vector *wyrm-holes*)
      (map NIL (lambda (hole) (vector-push-extend hole *wyrm-holes*)) kept))
    (loop for banner across *banners*
          for l = (location banner)
          when (and (over-p (vx l) (+ (vy l) (sprite-height banner)) (vz l) 0.8)
                    (< (vy l) (+ (vy at) (nth-value 1 (connector-size "window")))))
            do (leave banner (container banner)))))

(defun window-wall (connector)
  "The surface of the wall round the window at CONNECTOR, on its block's side: its theme's wall
(blocks.lisp's *THEMES*, generate.lisp's DRAWN-THEME), else plain wall."
  (intern (string-upcase (or (cdr (assoc "wall" (drawn-theme connector) :test #'string-equal)) "wall")) :keyword))

(defun open-window (container a b)
  "Open the window where connectors A and B met, the generator's pair: fill it (WINDOW-FILL). The wall
round the opening is each block's own wall on its half of the wall's thickness (WINDOW-WALL)."
  (let* ((at (connector-location a))
         (x (vx at)) (y (vy at)) (z (vz at))
         (across (member (connector-direction a) '(:north :south)))
         (half (/ (connector-size "window") 2))
         (sill (+ y (hexmaw.blueprint:connector-sill "window")))
         (top (+ y (nth-value 1 (connector-size "window"))))
         (depth *window-depth*)
         (fill (window-fill at)))
    (clear-window-wall at across half)
    (vector-push-extend (list (vcopy at) fill) *windows*)
    (labels ((half-box (a0 a1 y0 y1 d0 d1 surface)
               (if across
                   (add-box container (+ x a0) y0 (+ z d0) (+ x a1) y1 (+ z d1) :surface surface)
                   (add-box container (+ x d0) y0 (+ z a0) (+ x d1) y1 (+ z a1) :surface surface)))
             (span (a0 a1 y0 y1)
               ;; A box from A0 to A1 along the wall, through it: A's block's half and B's. A faces
               ;; out of its block, so its block lies on the side against its direction.
               (let ((a-minus (member (connector-direction a) '(:south :east))))
                 (half-box a0 a1 y0 y1 (- depth) 0.0 (window-wall (if a-minus a b)))
                 (half-box a0 a1 y0 y1 0.0 depth (window-wall (if a-minus b a)))))
             (sides (open)
               ;; Wall either side of an opening OPEN wide, in the middle.
               (span (- half) (- (/ open 2)) sill top)
               (span (/ open 2) half sill top)))
      (ecase fill
        (:bars
         (let ((lintel (+ y *window-bars-top*)))
           (span (- half) half lintel top)
           (vector-push-extend (if across
                                   (list (- x half) z (+ x half) z sill lintel 0.0 1.0)
                                   (list x (- z half) x (+ z half) sill lintel 1.0 0.0))
                               *window-bars*)))
        (:glass
         (sides 1.0)
         (let* ((thick (/ hexmaw.blueprint:*pane-thickness* 2))
                (y1 (+ sill 1.5)))
           (if across
               (add-pane container *window-glass-design* (vec (- x 0.5) sill (- z thick)) (vec (+ x 0.5) y1 (+ z thick)))
               (add-pane container *window-glass-design* (vec (- x thick) sill (- z 0.5)) (vec (+ x thick) y1 (+ z 0.5))))))
        (:slit
         (sides *window-slit-width*))))
    fill))

;;; The bars: plain iron drawn on a quad by rule, a texel of the 64-a-metre grid at a time, lit as a
;;; wall is from whichever side it is seen. One pool for the level, written once.

(defparameter *window-bar-spacing* 16 "Texels between the bars' middles.")
(defparameter *window-bar-width* 3 "Texels across a bar.")
(defparameter *window-iron* (list (vec 0.36 0.34 0.33) (vec 0.21 0.2 0.2) (vec 0.1 0.09 0.09))
  "The iron's light edge, body and shadow.")
(defparameter *window-bar-vertex-floats* 7 "Position (3), place on the quad in metres (2), normal X and Z (2).")

(define-shader-entity window-bars (lit-entity renderable listener)
  ((count :initform 0 :reader pool-count)
   (vao :reader pool-vao)))

(defmethod initialize-instance :after ((pool window-bars) &key)
  (let* ((floats *window-bar-vertex-floats*)
         (stride (* 4 floats))
         (data (make-array (* (max 1 (length *window-bars*)) 6 floats) :element-type 'single-float :initial-element 0f0))
         (k 0))
    (loop for (x0 z0 x1 z1 y0 y1 nx nz) across *window-bars*
          for width = (+ (abs (- x1 x0)) (abs (- z1 z0)))
          do (loop for (u v) in '((0 0) (1 0) (1 1) (0 0) (1 1) (0 1))
                   for o = (* k floats)
                   do (setf (aref data o) (float (+ x0 (* u (- x1 x0))) 0f0)
                            (aref data (+ o 1)) (float (+ y0 (* v (- y1 y0))) 0f0)
                            (aref data (+ o 2)) (float (+ z0 (* u (- z1 z0))) 0f0)
                            (aref data (+ o 3)) (float (* u width) 0f0)
                            (aref data (+ o 4)) (float (* v (- y1 y0)) 0f0)
                            (aref data (+ o 5)) (float nx 0f0)
                            (aref data (+ o 6)) (float nz 0f0))
                      (incf k)))
    (let ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw)))
      (setf (slot-value pool 'count) k
            (slot-value pool 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                              (,vbo :size 2 :offset 12 :stride ,stride :index 1)
                                                              (,vbo :size 2 :offset 20 :stride ,stride :index 2)))))))

(defmethod stage :after ((pool window-bars) (area staging-area))
  (stage (pool-vao pool) area))

(defun add-window-bars (scene)
  "Enter the level's barred windows, *WINDOW-BARS*, into SCENE as one pool (SETUP-SCENE), if it has any."
  (when (< 0 (length *window-bars*))
    (enter (make-instance 'window-bars) scene)))

(defmethod render ((pool window-bars) (program shader-program))
  (when (< 0 (pool-count pool))
    (setf (uniform program "view_matrix") (view-matrix))
    (setf (uniform program "projection_matrix") (projection-matrix))
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") (float *wall-light-snap* 0f0))
    (setf (uniform program "light_bands") (float *wall-light-bands* 0f0))
    (setf (uniform program "texels_per_metre") (float *texels-per-metre* 0f0)
          (uniform program "spacing") (float *window-bar-spacing* 0f0)
          (uniform program "bar_width") (float *window-bar-width* 0f0))
    (destructuring-bind (light body shadow) *window-iron*
      (setf (uniform program "iron_light") light (uniform program "iron_body") body
            (uniform program "iron_shadow") shadow))
    ;; Seen from either side.
    (gl:disable :cull-face)
    (render-array (pool-vao pool) :vertex-count (pool-count pool))
    (gl:enable :cull-face)))

(define-class-shader (window-bars :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec2 in_uv;
layout (location = 2) in vec2 in_normal;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
out vec2 v_uv;
flat out vec3 v_normal;
out vec3 v_world_position;
out vec3 v_view_position;

void main(){
  vec4 view_position = view_matrix * vec4(position, 1.0);
  gl_Position = projection_matrix * view_position;
  v_uv = in_uv;
  v_normal = vec3(in_normal.x, 0.0, in_normal.y);
  v_world_position = position;
  v_view_position = view_position.xyz;
}")

(define-class-shader (window-bars :fragment-shader)
  "in vec2 v_uv;
flat in vec3 v_normal;
in vec3 v_world_position;
in vec3 v_view_position;
uniform float texels_per_metre;
uniform float spacing;
uniform float bar_width;
uniform vec3 iron_light, iron_body, iron_shadow;
out vec4 color;

void main(){
  vec2 t = floor(v_uv * texels_per_metre);
  // Upright bars every SPACING texels, and two straps across at a third and two thirds of its height.
  float across = mod(t.x - floor(spacing / 2.0) + floor(bar_width / 2.0), spacing);
  float total = floor(1.4 * texels_per_metre);
  float strap_a = floor(total / 3.0), strap_b = floor(2.0 * total / 3.0);
  bool bar = across < bar_width;
  bool strap = (t.y >= strap_a && t.y < strap_a + 3.0) || (t.y >= strap_b && t.y < strap_b + 3.0) || t.y < 2.0;
  if(!bar && !strap) discard;
  vec3 c = iron_body;
  if(bar){
    if(across < 0.5) c = iron_light;
    else if(across > bar_width - 1.5) c = iron_shadow;
  }
  if(strap){
    float s = t.y < 2.0 ? t.y : (t.y < strap_b ? t.y - strap_a : t.y - strap_b);
    c = s < 0.5 ? iron_light : (s > 1.5 ? iron_shadow : iron_body);
    // A rivet where a strap crosses a bar.
    if(bar && s > 0.5 && s < 1.5 && across > 0.5 && across < bar_width - 1.5) c = iron_light;
  }
  vec3 n = gl_FrontFacing ? v_normal : -v_normal;
  vec3 light = band_light(light_at(snap_position(v_world_position), n, 1.0, v_world_position + n * 0.05));
  vec3 lamp = lamp_part(light);
  color = vec4(fog_lit(c * (light - lamp), c * lamp, length(v_view_position)), 1.0);
}")
