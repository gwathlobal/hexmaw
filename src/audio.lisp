(in-package #:hexmaw)

;;; Which sound output the game plays through, and on Linux an ALSA output of its own.
;;;
;;; Harmony (simple.lisp, DETECT-PLATFORM-SEGMENT) picks an output from those loaded: on Linux
;;; PipeWire, then PulseAudio, then ALSA, then the dummy, which plays nothing. Its ALSA step is
;;; cl-mixed-alsa, which in this version can't be used as it is: its PRESENT-P hands
;;; snd_pcm_close the address of its pointer instead of the pointer, so on a machine where ALSA's
;;; default device opens (the very machine with no sound server) it takes a memory fault, START-
;;; SOUND falls back to the dummy and the game is silent. Its drain also asks ALSA for a 1 ms
;;; buffer (harmless through dmix, which keeps its own, but an underrun every few writes on a
;;; card opened directly), offers only float samples (a card that takes 16 or 32-bit integers
;;; refuses), and signals an error in Harmony's mixing thread when a write can't be recovered (a
;;; USB headset pulled out), which stops all sound and hangs the next sound call.
;;;
;;; So on Linux the game chooses itself (DETECT-SOUND-OUTPUT): PipeWire and PulseAudio as
;;; Harmony would, then its own ALSA-DRAIN, then the dummy; and a player can force one with
;;; HEXMAW_AUDIO (alsa, pulse, pipewire, none) and name the ALSA device with HEXMAW_AUDIO_DEVICE
;;; (hw:1,0, plughw:CARD=Headset, dmix ...; naming one implies ALSA). Elsewhere Harmony chooses.

(defparameter *alsa-latency* 0.1
  "Seconds of sound the ALSA output keeps buffered ahead. The mixing thread is Lisp, which a
garbage collection stops for a moment; less than that, and the card runs dry. Through dmix
(ALSA's default) on this machine 0.05 gave 2048 frames and ran dry 5 times a minute in play; 0.1
gives 5120 and never did, but once a level build, during the full GC of the scene swap, while the
loading screen has the music faded out.")

(defparameter *alsa-devices* '("default" "sysdefault")
  "The ALSA devices tried, in order, when the player names none. default is whatever the
system's ALSA setup says (often PulseAudio's or PipeWire's ALSA plugin, which fails with no
server running); sysdefault is the first card's own default, through dmix.")

(defparameter *alsa-formats* '(:float :int32 :int16)
  "The sample formats offered an ALSA device, in order. Through plug any takes the first; a
card opened directly (hw:) may take only an integer one.")

(defparameter *alsa-report-interval* 10.0
  "Seconds between the log's notes of ALSA underruns.")

(defun env-value (name)
  "The environment variable NAME, trimmed, or NIL when unset or empty."
  (let ((value (uiop:getenv name)))
    (when value
      (let ((value (string-trim " " value)))
        (when (string/= value "") value)))))

(defun requested-sound-output ()
  "What the player asked for through the environment: a backend (:ALSA, :PULSE, :PIPEWIRE or
:DUMMY, NIL to choose) and an ALSA device name or NIL. HEXMAW_AUDIO_DEVICE alone means ALSA."
  (let ((name (env-value "HEXMAW_AUDIO"))
        (device (env-value "HEXMAW_AUDIO_DEVICE")))
    (values (cond ((null name) (when device :alsa))
                  ((string-equal name "auto") NIL)
                  ((string-equal name "alsa") :alsa)
                  ((string-equal name "pulse") :pulse)
                  ((string-equal name "pulseaudio") :pulse)
                  ((string-equal name "pipewire") :pipewire)
                  ((find name '("none" "off" "dummy" "silent") :test #'string-equal) :dummy)
                  (T (v:warn :hexmaw "HEXMAW_AUDIO=~a isn't one of alsa, pulse, pipewire or none: choosing as usual." name)
                     NIL))
            device)))

#+linux
(progn
  (defclass alsa-drain (alsa:drain)
    ((xruns :initform 0 :accessor xruns)
     (reported-xruns :initform 0 :accessor reported-xruns)
     (report-time :initform 0 :accessor report-time)
     (dead :initform NIL :accessor dead))
    (:documentation "cl-mixed's ALSA drain with a sane buffer, integer formats when float is
refused, the devices of *ALSA-DEVICES* tried in turn, and a lost device going quiet instead of
erroring in the mixing thread."))

  (defun ensure-libasound ()
    (unless (cffi:foreign-library-loaded-p 'alsa-cffi:libasound)
      (cffi:load-foreign-library 'alsa-cffi:libasound)))

  (defun alsa-problem (code)
    (format NIL "~a (~d)" (alsa-cffi:strerror code) code))

  (defun open-alsa-output (name channels samplerate)
    "Open the ALSA device NAME for playback, interleaved, in the first of *ALSA-FORMATS* it
takes, asking for CHANNELS at SAMPLERATE. Returns the PCM, its format, channels and rate, or NIL
and why not."
    (ensure-libasound)
    (cffi:with-foreign-objects ((handle :pointer)
                                (params :uint8 (alsa-cffi:pcm-hw-params-size))
                                (channels-out :uint)
                                (rate-out :uint)
                                (dir :int))
      (let ((result (alsa-cffi:pcm-open handle name :playback 0)))
        (when (< result 0)
          (return-from open-alsa-output (values NIL (alsa-problem result)))))
      (let ((pcm (cffi:mem-ref handle :pointer))
            (latency (max 1000 (round (* *alsa-latency* 1000000))))
            (result 0))
        (dolist (format *alsa-formats*
                        (progn (alsa-cffi:pcm-close pcm)
                               (values NIL (format NIL "takes none of ~{~(~a~)~^, ~}: ~a"
                                                   *alsa-formats* (alsa-problem result)))))
          (setf result (alsa-cffi:pcm-set-params pcm format :rw-interleaved channels samplerate 1 latency))
          (when (<= 0 result)
            (flet ((check (code)
                     (when (< code 0)
                       (alsa-cffi:pcm-close pcm)
                       (return-from open-alsa-output (values NIL (alsa-problem code))))))
              (check (alsa-cffi:pcm-hw-params-current pcm params))
              (check (alsa-cffi:pcm-hw-params-get-channels params channels-out))
              (check (alsa-cffi:pcm-hw-params-get-rate params rate-out dir)))
            (return (values pcm format (cffi:mem-ref channels-out :uint) (cffi:mem-ref rate-out :uint))))))))

  (defun alsa-output-device (&optional device)
    "The first ALSA device that opens for playback, of DEVICE or else *ALSA-DEVICES*, closed again;
and the failures met on the way, as strings."
    (let ((failures ()))
      (dolist (name (if device (list device) *alsa-devices*) (values NIL (nreverse failures)))
        (multiple-value-bind (pcm problem)
            (handler-case (open-alsa-output name 2 mixed:*default-samplerate*)
              (error (e) (values NIL (princ-to-string e))))
          (cond (pcm (alsa-cffi:pcm-close pcm)
                     (return (values name (nreverse failures))))
                (T (push (format NIL "~a: ~a" name problem) failures)))))))

  ;; Replaces cl-mixed's (alsa.lisp), which INITIALIZE-INSTANCE and (SETF DEVICE) call.
  (defmethod alsa::connect ((drain alsa-drain) device)
    (let ((pack (mixed:pack drain))
          (failures ()))
      (dolist (name (if (or (null device) (eql device :default)) *alsa-devices* (list device))
                    (error "No ALSA device would play: ~{~a~^; ~}" (nreverse failures)))
        (multiple-value-bind (pcm encoding channels rate)
            (open-alsa-output name (mixed:channels pack) (mixed:samplerate pack))
          ;; On failure ENCODING is why.
          (cond (pcm
                 (setf (mixed:encoding pack) encoding
                       (mixed:channels pack) channels
                       (mixed:samplerate pack) rate
                       (alsa::pcm drain) pcm
                       (dead drain) NIL)
                 (v:info :hexmaw "ALSA output on ~a (~a): ~d channels, ~(~a~), ~d Hz."
                         name (alsa-cffi:pcm-name pcm) channels encoding rate)
                 (return pcm))
                (T (push (format NIL "~a: ~a" name encoding) failures)))))))

  (defun note-xruns (drain)
    "Log the underruns since the last note, at most every *ALSA-REPORT-INTERVAL*."
    (let ((now (get-internal-real-time)))
      (when (< (* *alsa-report-interval* internal-time-units-per-second) (- now (report-time drain)))
        (v:warn :hexmaw "ALSA output ran dry ~d time~:p (~d in all): sound may have skipped."
                (- (xruns drain) (reported-xruns drain)) (xruns drain))
        (setf (reported-xruns drain) (xruns drain)
              (report-time drain) now))))

  (defmethod mixed:mix ((drain alsa-drain))
    (mixed:with-buffer-tx (data start size (mixed:pack drain))
      (let* ((pack (mixed:pack drain))
             (frames (floor size (mixed:framesize pack))))
        (cond ((dead drain)
               ;; Play nothing, at the pace sound would have gone, so the thread neither spins
               ;; nor stops.
               (sleep (/ (max frames 240) (float (mixed:samplerate pack))))
               (mixed:finish size))
              ((= 0 frames))
              (T
               ;; Called in place: through ALSA-CFFI:PCM-WRITEI the buffer's address was boxed,
               ;; 16 bytes a mix (patches.lisp has the like for Vorbis and PulseAudio).
               (let ((written (cffi:foreign-funcall "snd_pcm_writei"
                                                    :pointer (alsa::pcm drain)
                                                    :pointer (static-vectors:static-vector-pointer data :offset start)
                                                    :ulong frames
                                                    :long)))
                 (if (<= 0 written)
                     (mixed:finish (* written (mixed:framesize pack)))
                     (let ((recovered (alsa-cffi:pcm-recover (alsa::pcm drain) written 1)))
                       (cond ((<= 0 recovered)
                              (incf (xruns drain))
                              (note-xruns drain))
                             (T
                              (setf (dead drain) (alsa-problem recovered))
                              (v:error :hexmaw "ALSA output lost (~a): playing on silently." (dead drain))))))))))))

  (defmethod mixed:end ((drain alsa-drain))
    (unless (dead drain)
      (call-next-method))))

(defun sound-output-name (backend)
  (case backend
    (:alsa "ALSA") (:pulse "PulseAudio") (:pipewire "PipeWire") (:dummy "none")
    ((T) "the system's")
    (T (princ-to-string backend))))

(defun detect-sound-output ()
  "The output to try when the player asks for none: on Linux :PIPEWIRE or :PULSE with their
server running, else :ALSA with a device that opens, else :DUMMY, and a line saying what was
found; elsewhere T, Harmony's own choice."
  #-linux (values T "chosen by Harmony")
  #+linux
  (flet ((present-p (name)
           (let ((function (find-symbol "PRESENT-P" (format NIL "ORG.SHIRAKUMO.FRAF.MIXED.~a" name))))
             (and function (ignore-errors (funcall function))))))
    (cond ((present-p "PIPEWIRE") (values :pipewire "PipeWire is running"))
          ((present-p "PULSE") (values :pulse "PulseAudio is running"))
          (T (multiple-value-bind (device failures) (alsa-output-device)
               (if device
                   (values :alsa (format NIL "no sound server, ALSA device ~a opens" device))
                   (values :dummy (format NIL "no sound server, and no ALSA device opens~@[ (~{~a~^; ~})~]" failures))))))))

(defun drain-for (backend)
  "What Harmony's :DRAIN takes for BACKEND."
  (case backend
    #+linux (:alsa 'alsa-drain)
    (T backend)))

(defun sound-output-report ()
  "One line saying which output the game would play through, for check."
  (multiple-value-bind (forced device) (requested-sound-output)
    (if forced
        (format NIL "sound: ~a, asked for~@[ (device ~a)~]~@[: ~a~]"
                (sound-output-name forced) device
                #+linux (when (eq forced :alsa)
                          (multiple-value-bind (found failures) (alsa-output-device device)
                            (if found "it opens" (format NIL "it won't open (~{~a~^; ~})" failures))))
                #-linux NIL)
        (multiple-value-bind (backend why) (detect-sound-output)
          (format NIL "sound: ~a (~a)" (sound-output-name backend) why)))))
