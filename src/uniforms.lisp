(in-package #:hexmaw)

;;; Setting a uniform without allocating. Trial's (SETF UNIFORM) hands a vector's or matrix's
;;; floats to GL as a pointer into the Lisp array, and the pointer (a SAP) is boxed on its way into
;;; cl-opengl's function: 16 bytes for every vector or matrix set, three matrices an entity a frame
;;; besides the vectors our render methods set, about a third of what a running frame allocated.
;;; So the package shadows UNIFORM (package.lisp): this (SETF UNIFORM) passes a vector's components
;;; as floats, and a matrix's through a foreign buffer made once, whose pointer is boxed already. Any
;;; other value goes to Trial's. Reading a uniform is Trial's. Trial's own methods that set uniforms
;;; every frame are redefined to use it in patches.lisp.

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

;;; Streaming vertex data: the blood, sparks, bolts, skins, shards and roots write their buffers
;;; every frame. Trial's UPDATE-BUFFER-DATA conses its &REST arguments and a memory region, about
;;; 95 bytes a call, and handing GL the array's address through any Lisp function boxes it, 16
;;; more. So GL's glNamedBufferSubData is called through its own pointer, in place, with the array
;;; pinned. Without it (GL before 4.5) the address goes through Trial's UPDATE-BUFFER-DATA/PTR.

(defvar *named-buffer-sub-data* NIL
  "glNamedBufferSubData's address, :NONE where GL has no direct state access, or NIL before the
first upload. Forgotten before an image is saved: an address is the process's own.")

(pushnew (lambda () (setf *named-buffer-sub-data* NIL)) sb-ext:*save-hooks*)

(defun named-buffer-sub-data ()
  (or *named-buffer-sub-data*
      (setf *named-buffer-sub-data*
            (if (trial::gl-extension-p :gl-arb-direct-state-access)
                (%gl::gl-get-proc-address "glNamedBufferSubData")
                :none))))

(defun stream-vertex-data (vbo data octets)
  "Upload the first OCTETS bytes of DATA, a vector of single floats, to the start of vertex buffer VBO."
  (cond ((typep data '(simple-array single-float (*)))
         (assert (<= octets (* 4 (length data)) (size vbo)))
         (let ((function (named-buffer-sub-data)))
           (sb-sys:with-pinned-objects (data)
             (if (eq function :none)
                 (trial::update-buffer-data/ptr vbo (sb-sys:vector-sap data) octets)
                 (sb-int:with-float-traps-masked (:invalid :divide-by-zero :overflow :inexact)
                   (cffi:foreign-funcall-pointer function () :uint (gl-name vbo) :intptr 0 :intptr octets
                                                 :pointer (sb-sys:vector-sap data) :void))))))
        (T (update-buffer-data vbo data :count octets))))
