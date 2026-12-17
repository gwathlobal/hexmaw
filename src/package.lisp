(defpackage #:hexmaw
  (:use #:cl+trial)
  ;; IMPACT: a projectile's (spells.lisp), not Trial's physics generic, which our DEFUN
  ;; replaced; a build that loaded Trial's rigidbody again then failed on it.
  (:shadow #:main #:launch #:impact
   ;; UNIFORM: setting one allocates nothing (uniforms.lisp).
   #:uniform)
  (:local-nicknames
   (#:v #:org.shirakumo.verbose)
   (#:alloy #:org.shirakumo.alloy)
   (#:trial-alloy #:org.shirakumo.fraf.trial.alloy)
   (#:simple #:org.shirakumo.alloy.renderers.simple)
   (#:presentations #:org.shirakumo.alloy.renderers.simple.presentations)
   (#:chroma #:org.shirakumo.alloy.chroma)
   (#:harmony #:org.shirakumo.fraf.harmony)
   (#:mixed #:org.shirakumo.fraf.mixed)
   ;; cl-mixed's ALSA output, which Harmony loads on Linux only (audio.lisp).
   #+linux (#:alsa #:org.shirakumo.fraf.mixed.alsa)
   #+linux (#:alsa-cffi #:org.shirakumo.fraf.mixed.alsa.cffi)
   (#:command-line #:org.shirakumo.deploy.command-line))
  (:export #:main #:launch))
