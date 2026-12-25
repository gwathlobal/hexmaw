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

;;; cl-mixed, run in Harmony's mixing thread for every mix buffer of every segment written in Lisp
;;; (each sound playing, the drain), about 850 KB a second in all before these.

;;; segments/virtual.lisp: the mix callback took its segment as a pointer, boxed (16 bytes), and
;;; wrapped its body in a RESTART-CASE, whose restart is made on the heap (16 more). This takes the
;;; segment's address as an integer, as cl-mixed's object table keys it, and catches an error in
;;; the mix with HANDLER-CASE: logged, and the mix reports failure (cl-mixed's handed the error to
;;; the debugger, which in the mixing thread stopped all sound for good). A callback of our own, which
;;; each segment made after this loads is given in place of the library's: SBCL 2.6 (the Windows and
;;; macOS builds') refuses to define a callback again with other argument types. Harmony's server
;;; starts after the game is loaded.
(cffi:defcallback mix-virtual-segment :int ((segment :size))
  (handler-case
      (let ((object (gethash segment org.shirakumo.fraf.mixed::*c-object-table*)))
        (when object
          (mixed:mix object))
        1)
    (error (e)
      (v:error :hexmaw "Error mixing ~a: ~a" (gethash segment org.shirakumo.fraf.mixed::*c-object-table*) e)
      0)))

(defmethod initialize-instance :around ((segment org.shirakumo.fraf.mixed:virtual) &key)
  (prog1 (call-next-method)
    (setf (org.shirakumo.fraf.mixed.cffi:direct-segment-mix (mixed:handle segment))
          (cffi:callback mix-virtual-segment))))

;;; extensions/vorbis.lisp: the decoder was handed the buffer's address through cl-vorbis's
;;; function, boxed. The same call, made in place.
(defmethod mixed:mix ((source org.shirakumo.fraf.mixed.vorbis:source))
  (let ((file (org.shirakumo.fraf.mixed.vorbis::file source)))
    (mixed:with-buffer-tx (data start size (mixed:pack source) :direction :output)
      (when (< 0 size)
        (let* ((channels (org.shirakumo.fraf.vorbis:channels file))
               (frames (cffi:foreign-funcall "stb_vorbis_get_samples_float_interleaved"
                                             :pointer (org.shirakumo.fraf.vorbis::handle file)
                                             :int channels
                                             :pointer (static-vectors:static-vector-pointer data :offset start)
                                             :int (floor size 4)
                                             :int))
               (read (* frames 4 channels)))
          (org.shirakumo.fraf.vorbis::check-file-for-error file)
          (cond ((< 0 read)
                 (incf (mixed:frame-position source) frames)
                 (mixed:finish read))
                ((= 0 (mixed:available-read (mixed:pack source)))
                 (setf (mixed:done-p source) T))))))))

;;; extensions/pulse.lisp: the same for PulseAudio's write.
#+linux
(defmethod mixed:mix ((drain org.shirakumo.fraf.mixed.pulse::drain))
  (mixed:with-buffer-tx (data start size (mixed:pack drain))
    (when (< 0 size)
      (cffi:with-foreign-object (err :int)
        (when (< (let ((sb-sys:*interrupts-enabled* NIL)
                       (sb-kernel:*gc-inhibit* T))
                   (cffi:foreign-funcall "pa_simple_write"
                                         :pointer (org.shirakumo.fraf.mixed.pulse::simple drain)
                                         :pointer (static-vectors:static-vector-pointer data :offset start)
                                         :size size
                                         :pointer err
                                         :int))
                 0)
          (error 'org.shirakumo.fraf.mixed.pulse::pulse-error :code (cffi:mem-ref err :int))))
      (mixed:finish size))))

;;; precise-time's posix.lisp: the monotonic clock read its timespec through CFFI's slot accessors,
;;; functions that box the pointer handed them, 16 bytes a read. It is inline, so Trial's
;;; CURRENT-TIME inlines it twice a frame into the render loop (ours, main.lisp, compiled after
;;; this) and its gamepad poll hundreds of times a second (redefined below for that). The same
;;; read, of the struct's two fields in place: seconds at 0, nanoseconds at 8.
#+linux
(progn
  (declaim (inline org.shirakumo.precise-time:get-monotonic-time))
  (defun org.shirakumo.precise-time:get-monotonic-time ()
    (declare (optimize speed (safety 0)))
    (cffi:with-foreign-object (timespec :int64 2)
      (if (= 0 (cffi:foreign-funcall "clock_gettime" :int org.shirakumo.precise-time::monotonic-clock
                                     :pointer timespec :int))
          (values (cffi:mem-aref timespec :int64 0) (cffi:mem-aref timespec :int64 1))
          (error 'org.shirakumo.precise-time:query-failed
                 :function 'org.shirakumo.precise-time:get-monotonic-time)))))

;;; gamepad.lisp: the poll, as Trial's, compiled again here so it inlines the clock above.
(defmethod poll-input :after ((handler trial::gamepad-input-handler))
  (trial::with-gamepad-failure-handling ()
    (labels ((process (event)
               (typecase event
                 (org.shirakumo.fraf.gamepad:button-down
                  (handle (make-event 'trial::gamepad-press
                                      :button (or (org.shirakumo.fraf.gamepad:event-label event)
                                                  (org.shirakumo.fraf.gamepad:event-code event))
                                      :device (org.shirakumo.fraf.gamepad:event-device event))
                          handler))
                 (org.shirakumo.fraf.gamepad:button-up
                  (handle (make-event 'trial::gamepad-release
                                      :button (or (org.shirakumo.fraf.gamepad:event-label event)
                                                  (org.shirakumo.fraf.gamepad:event-code event))
                                      :device (org.shirakumo.fraf.gamepad:event-device event))
                          handler))
                 (org.shirakumo.fraf.gamepad:axis-move
                  (handle (make-event 'trial::gamepad-move
                                      :pos (org.shirakumo.fraf.gamepad:event-value event)
                                      :old-pos (org.shirakumo.fraf.gamepad:event-old-value event)
                                      :axis (or (org.shirakumo.fraf.gamepad:event-label event)
                                                (org.shirakumo.fraf.gamepad:event-code event))
                                      :device (org.shirakumo.fraf.gamepad:event-device event))
                          handler))))
             (poll (device)
               (org.shirakumo.fraf.gamepad:poll-events device #'process)))
      (declare (dynamic-extent #'process #'poll))
      (org.shirakumo.fraf.gamepad:call-with-devices #'poll))
    (let ((tt (org.shirakumo.precise-time:get-monotonic-time)))
      (when (/= tt (the (unsigned-byte 64) (trial::last-device-probe handler)))
        (setf (trial::last-device-probe handler) tt)
        (labels ((process (action device)
                   (ecase action
                     (:add (v:info :trial.input "New controller:~%  ~a" (trial::describe-gamepad device))
                      (handle (make-event 'trial::gamepad-added :device device) handler))
                     (:remove (v:info :trial.input "Lost controller:~%  ~a" (trial::describe-gamepad device))
                      (handle (make-event 'trial::gamepad-removed :device device) handler)))))
          (declare (dynamic-extent #'process))
          (org.shirakumo.fraf.gamepad:poll-devices :function #'process))))))
