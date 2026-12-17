(in-package #:hexmaw)

;;; Methods and functions of Trial and the libraries under it (cl-mixed, precise-time), redefined
;;; here so a running game allocates nothing. Each replaces the library's own of the same name,
;;; qualifiers and specializers, for every object, so it must keep doing what the library's does.
;;; Fixes to the libraries go here, not upstream. When the dists are bumped, compare each with the
;;; library's new one (the file is named) and drop any it no longer needs.

;;; helpers.lisp: every entity's draw sets three matrices through Trial's (SETF UNIFORM), 48 bytes
;;; an entity a frame; these go through the game's (uniforms.lisp).
(defmethod render ((entity vertex-entity) (program shader-program))
  (declare (optimize speed))
  (setf (uniform program "model_matrix") (model-matrix))
  (setf (uniform program "view_matrix") (view-matrix))
  (setf (uniform program "projection_matrix") (projection-matrix))
  (render (vertex-array entity) program))

;;; helpers.lisp: a COLORED-ENTITY's colour (the greybox and HUD quads).
(defmethod render :before ((obj colored-entity) (program shader-program))
  (setf (uniform program "objectcolor") (color obj)))

;;; text.lisp: a DEBUG-TEXT's colours (every HUD text).
(defmethod render :before ((text debug-text) (program shader-program))
  (setf (uniform program "foreground") (foreground text))
  (setf (uniform program "background") (background text)))

;;; camera.lisp: the view frustum follows the view by its inverse, which Trial made afresh every
;;; frame with MINV (its DYNAMIC-EXTENT declaration doesn't reach into MINV), 96 bytes.
(defvar *inverse-view* (meye 4) "Scratch: the view matrix's inverse.")

(defmethod project-view :after ((camera 3d-camera))
  (let ((frustum (trial::frustum camera)))
    (!m* (primitive-global-transform frustum) (!minv *inverse-view* *view-matrix*)
         (primitive-local-transform frustum))
    (invalidate-global-bounds-cache frustum)))

;;; power.lisp: every tick added 10 to the powersave timer, a global holding a double, so the sum
;;; was boxed. The same test as a difference of two doubles the compiler knows are doubles.
(defun trial:ping-powersave (tt)
  (let ((tt (float tt 0d0)))
    (when (< 10d0 (- tt (the double-float trial::+powersave-timer+)))
      (setf trial::+powersave-timer+ tt)
      #+nx
      (cffi:foreign-funcall "nxgl_ping_powersave")
      #+windows
      (cffi:foreign-funcall "SetThreadExecutionState"
                            :uint #x80000003 :int)
      #+darwin
      (when trial::+mac-sleep-reason-name+
        (cffi:with-foreign-object (id :uint32)
          (setf (cffi:mem-ref id :uint32) trial::+mac-power-id+)
          (cffi:foreign-funcall "IOPMAssertionDeclareUserActivity"
                                :pointer trial::+mac-sleep-reason-name+
                                :uint 0
                                :pointer id
                                :int)
          (setf trial::+mac-power-id+ (cffi:mem-ref id :uint32))))))
  T)

;;; display.lisp: declared a tick's clock a double; ours is a single float (main.lisp's RENDER-LOOP).
(defmethod update :after ((display display) tt dt fc)
  (declare (ignore dt fc))
  (ping-powersave tt))
