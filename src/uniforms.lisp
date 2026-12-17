(in-package #:hexmaw)

;;; Setting a uniform without allocating. Trial's (SETF UNIFORM) hands a vector's or matrix's
;;; floats to GL as a pointer into the Lisp array, and the pointer (a SAP) is boxed on its way into
;;; cl-opengl's function: 16 bytes for every vector or matrix set, three matrices an entity a frame
;;; besides the vectors our render methods set, about a third of what a running frame allocated.
;;; So the package shadows UNIFORM (package.lisp): this (SETF UNIFORM) passes a vector's components
;;; as floats, and a matrix's through a foreign buffer made once, whose pointer is boxed already. Any
;;; other value goes to Trial's. Reading a uniform is Trial's.

(defun uniform (asset name &optional container)
  (trial:uniform asset name container))

(defvar *uniform-buffer* NIL
  "Foreign memory for 16 floats, a matrix on its way to GL; made when first needed, and forgotten
before an image is saved, since foreign memory doesn't outlive the process.")

(pushnew (lambda () (setf *uniform-buffer* NIL)) sb-ext:*save-hooks*)

(declaim (inline uniform-buffer))
(defun uniform-buffer ()
  (or *uniform-buffer*
      (setf *uniform-buffer* (cffi:foreign-alloc :float :count 16))))

(defun %put-uniform (location data)
  "Set the uniform at LOCATION of the program in use to DATA, allocating nothing for a single or
a vector or matrix of single floats."
  (declare (optimize speed)
           (type (signed-byte 32) location))
  (typecase data
    (single-float (%gl:uniform-1f location data))
    (fixnum (%gl:uniform-1i location data))
    (vec4 (%gl:uniform-4f location (vx4 data) (vy4 data) (vz4 data) (vw4 data)))
    (vec3 (%gl:uniform-3f location (vx3 data) (vy3 data) (vz3 data)))
    (vec2 (%gl:uniform-2f location (vx2 data) (vy2 data)))
    (mat4
     (let ((buffer (uniform-buffer))
           (array (marr4 data)))
       (declare (type (simple-array single-float (16)) array))
       (dotimes (i 16)
         (setf (cffi:mem-aref buffer :float i) (aref array i)))
       ;; MARR4 is row-major, so GL transposes it, as Trial asks too.
       (%gl:uniform-matrix-4fv location 1 T buffer)))
    (T (trial::%set-uniform location data)))
  data)

(defun (setf uniform) (data asset name)
  (%put-uniform (trial::uniform-location asset (etypecase name
                                                 (string name)
                                                 (symbol (trial::symbol->c-name name))))
                data))

(define-compiler-macro (setf uniform) (&environment env data asset name)
  ;; A constant name is worked out once, as Trial's own compiler macro does.
  (if (constantp name env)
      `(%put-uniform (trial::uniform-location
                      ,asset (load-time-value (let ((name ,name))
                                                (etypecase name
                                                  (string name)
                                                  (symbol (trial::symbol->c-name name))))))
                     ,data)
      `(%put-uniform (trial::uniform-location ,asset (let ((name ,name))
                                                       (etypecase name
                                                         (string name)
                                                         (symbol (trial::symbol->c-name name)))))
                     ,data)))

;;; Trial's RENDER for a VERTEX-ENTITY, every entity's draw, sets three matrices through its own
;;; (SETF UNIFORM), 48 bytes an entity a frame: redefined here to set them through ours. A newer
;;; Trial that sets uniforms without boxing makes this unneeded; check before updating the dists.
(defmethod render ((entity vertex-entity) (program shader-program))
  (declare (optimize speed))
  (setf (uniform program "model_matrix") (model-matrix))
  (setf (uniform program "view_matrix") (view-matrix))
  (setf (uniform program "projection_matrix") (projection-matrix))
  (render (vertex-array entity) program))

;;; The same for two more of Trial's that every frame meets: a COLORED-ENTITY's colour (the greybox
;;; and HUD quads) and a DEBUG-TEXT's colours (every HUD text).
(defmethod render :before ((obj colored-entity) (program shader-program))
  (setf (uniform program "objectcolor") (color obj)))

(defmethod render :before ((text debug-text) (program shader-program))
  (setf (uniform program "foreground") (foreground text))
  (setf (uniform program "background") (background text)))

;;; Streaming vertex data: the blood, sparks, bolts, skins, shards and roots write their buffers
;;; every frame. Trial's UPDATE-BUFFER-DATA conses its &REST arguments and a memory region, about
;;; 95 bytes a call; this pins the array and hands GL its address, 16 (the address, boxed).

(defun stream-vertex-data (vbo data octets)
  "Upload the first OCTETS bytes of DATA, a vector of single floats, to the start of vertex buffer VBO."
  (cond ((typep data '(simple-array single-float (*)))
         (assert (<= octets (* 4 (length data))))
         (sb-sys:with-pinned-objects (data)
           (trial::update-buffer-data/ptr vbo (sb-sys:vector-sap data) octets)))
        (T (update-buffer-data vbo data :count octets))))
